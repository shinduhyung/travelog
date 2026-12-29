import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_items.dart';

/// What makes it the same city, ride or sight when the text is read again.
String _which(TripItem i) => switch (i.kind) {
  TripItemKind.city => '${i['name']}',
  TripItemKind.airport => '${i['iataCode']}',
  TripItemKind.sight => '${i['name']}',
  _ => '${i['origin']}>${i['destination']}',
}.toLowerCase();

/// All the traveller can change in the editor. Notes, photos and whether a city
/// was only passed through are kept apart from this.
String _all(TripItem i) => [
  _which(i),
  if (i.kind == TripItemKind.flight) known(i['airlineName']) ?? '',
  for (final f in i.kind.fields) if (f.key != 'isTransit') known(i[f.key]) ?? '',
].join('|').toLowerCase();

/// Longest common subsequence indices of [was] that remain unchanged in [now].
Set<int> _matchedIndices(List<String> was, List<String> now) {
  final n = was.length, m = now.length;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = was[i] == now[j]
          ? 1 + dp[i + 1][j + 1]
          : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  final kept = <int>{};
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (was[i] == now[j]) {
      kept.add(i);
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return kept;
}

/// [next], just read from the text, with what the traveller had made of
/// [old] since the AI [found] it: what they added or changed stays as they
/// left it, and what they took out does not come back.
AiSummary keepOwn(AiSummary next, AiSummary? old, AiSummary? found, {bool summaryEdited = false}) {
  if (old == null) return next;
  final baseline = found ?? (summaryEdited ? AiSummary() : null);
  if (baseline == null) return next;
  var out = next;
  for (final kind in TripItemKind.values) {
    final was = tripItems(baseline, kind), now = tripItems(old, kind), read = tripItems(next, kind);
    final wasAll = [for (final i in was) _all(i)];
    final nowAll = [for (final i in now) _all(i)];
    final matchedWas = _matchedIndices(wasAll, nowAll);

    final before = [...wasAll];
    final own = <TripItem>[
      for (final i in now)
        if (!before.remove(_all(i))) i,
    ];

    final wasCount = <String, int>{};
    final deletedOccurrences = <String, Set<int>>{};
    final occSeen = <String, int>{};
    for (var idx = 0; idx < was.length; idx++) {
      final k = _which(was[idx]);
      final occ = occSeen[k] ?? 0;
      occSeen[k] = occ + 1;
      wasCount[k] = (wasCount[k] ?? 0) + 1;
      if (!matchedWas.contains(idx)) {
        (deletedOccurrences[k] ??= <int>{}).add(occ);
      }
    }

    final nowByKey = <String, List<TripItem>>{};
    for (final i in now) {
      (nowByKey[_which(i)] ??= <TripItem>[]).add(i);
    }
    final ownKeys = {for (final i in own) _which(i)};
    final touchedKeys = <String>{
      ...ownKeys,
      for (final MapEntry(:key, :value) in wasCount.entries)
        if ((nowByKey[key]?.length ?? 0) != value) key,
    };
    if (touchedKeys.isEmpty) continue;

    final queues = <String, List<TripItem>>{
      for (final k in touchedKeys) k: [...?nowByKey[k]],
    };
    final deletesLeft = <String, int>{
      for (final k in touchedKeys)
        if ((wasCount[k] ?? 0) > (nowByKey[k]?.length ?? 0))
          k: (wasCount[k] ?? 0) - (nowByKey[k]?.length ?? 0),
    };
    final readOcc = <String, int>{};
    final merged = <TripItem>[];

    for (final r in read) {
      final k = _which(r);
      if (!touchedKeys.contains(k)) {
        merged.add(r);
        continue;
      }
      final occ = readOcc[k] ?? 0;
      readOcc[k] = occ + 1;
      final remDeletes = deletesLeft[k] ?? 0;
      if (remDeletes > 0 && (deletedOccurrences[k]?.contains(occ) ?? false)) {
        deletesLeft[k] = remDeletes - 1;
        continue;
      }
      final q = queues[k];
      if (q != null && q.isNotEmpty) {
        merged.add(q.removeAt(0));
      }
    }
    // Append any remaining user-kept/added items in their relative order from `now`.
    final remainingByKey = <String, List<TripItem>>{
      for (final MapEntry(:key, :value) in queues.entries)
        if (value.isNotEmpty) key: value,
    };
    if (remainingByKey.isNotEmpty) {
      for (final i in now) {
        final q = remainingByKey[_which(i)];
        if (q != null && q.isNotEmpty && identical(q.first, i)) {
          merged.add(q.removeAt(0));
        }
      }
      for (final q in remainingByKey.values) {
        merged.addAll(q);
      }
    }
    out = withTripItems(out, kind, merged);
  }
  // Day trips the traveller took out; added ones are kept already.
  String trip(DayTripLog d) => '${d.city}|${d.date}'.toLowerCase();
  final oldTripCounts = <String, int>{};
  for (final d in old.dayTrips) {
    final k = trip(d);
    oldTripCounts[k] = (oldTripCounts[k] ?? 0) + 1;
  }
  final foundTripCounts = <String, int>{};
  for (final d in baseline.dayTrips) {
    final k = trip(d);
    foundTripCounts[k] = (foundTripCounts[k] ?? 0) + 1;
  }
  final removedTrips = <String, int>{
    for (final MapEntry(:key, :value) in foundTripCounts.entries)
      if ((oldTripCounts[key] ?? 0) < value) key: value - (oldTripCounts[key] ?? 0),
  };
  if (removedTrips.isNotEmpty) {
    final keptTrips = <DayTripLog>[];
    for (final d in out.dayTrips) {
      final k = trip(d);
      final drop = removedTrips[k] ?? 0;
      if (drop > 0) {
        removedTrips[k] = drop - 1;
      } else {
        keptTrips.add(d);
      }
    }
    out = AiSummary.fromMap({
      ...out.toMap(),
      'dayTrips': [for (final d in keptTrips) d.toMap()],
    });
  }
  final places = PlaceIndex.last;
  return places == null ? out : followCities(next, out, places);
}
