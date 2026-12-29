import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_landmarks.dart';
import 'package:jidoapp/trips/trip_photo_picker.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:jidoapp/trips/trip_search.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_timeline.dart';
import 'package:jidoapp/trips/trip_transit.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/utils/city_content_name.dart' show cityDistanceKm;
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

// ─── Changing a trip ────────────────────────────────────────────────────────

/// Changes to the days of a trip. Everything they do not touch stays.
extension TripDayEdits on AiSummary {
  AiSummary _with(String key, List<Map<String, dynamic>> rows) => AiSummary.fromMap({...toMap(), key: rows});

  AiSummary withSights(List<AiLandmarkLog> all) => _with('landmarks', [for (final l in all) l.toMap()]);

  AiSummary withDayTrips(List<DayTripLog> all) => _with('dayTrips', [for (final d in all) d.toMap()]);

  /// Null, for a day trip, leaves its sights and rides on the day.
  AiSummary putSight(int index, AiLandmarkLog? sight) => withSights([
    for (final (i, l) in landmarks.indexed) if (i != index) l else ?sight,
  ]);

  AiSummary putDayTrip(int index, DayTripLog? trip) => withDayTrips([
    for (final (i, d) in dayTrips.indexed) if (i != index) d else ?trip,
  ]);

  /// The notes of [date]; an empty one goes.
  AiSummary putDayNote(TripDayNote note) => _with('dayNotes', [
    ...[
      for (final n in dayNotes) if (n.date != note.date) n,
      if (!note.isEmpty) note,
    ].map((n) => n.toMap()),
  ]);

  /// A day out on another day, with what was seen on it and the rides.
  AiSummary moveDayTrip(TripOuting outing, String? date, String? base) {
    final log = outing.log;
    final sights = {for (final s in outing.sights) s.index};
    var next = putDayTrip(outing.index, DayTripLog(
      city: log.city, iso: log.iso, date: date, base: base ?? log.base, note: log.note, photos: log.photos,
    )).withSights([
      for (final (i, l) in landmarks.indexed)
        sights.contains(i) ? l.copyWith(visitDate: () => date, city: () => log.city) : l,
    ]);
    for (final leg in [...outing.out, ...outing.back]) {
      final items = tripItems(next, leg.itemKind);
      final idx = _find(
            items,
            leg.index,
            (item) =>
                (item['origin'] ?? '').toLowerCase() == leg.from.toLowerCase() &&
                (item['destination'] ?? '').toLowerCase() == leg.to.toLowerCase() &&
                (leg.date == null || item.date == null || daysBetween(leg.date!, item.date!) == 0),
          ) ??
          _find(
            items,
            leg.index,
            (item) =>
                (item['origin'] ?? '').toLowerCase() == leg.from.toLowerCase() &&
                (item['destination'] ?? '').toLowerCase() == leg.to.toLowerCase(),
          );
      if (idx == null) continue;
      items[idx] = TripItem(leg.itemKind, {...items[idx].data, leg.itemKind.dateKey: date});
      next = withTripItems(next, leg.itemKind, items);
    }
    return next;
  }
}

final _last = Expando<Future<void>>();

/// Saves [change], one after the other: each starts from what the one before
/// it left. Null changes nothing.
Future<void> editTrip(TripLogProvider logs, String id, AiSummary? Function(AiSummary now) change, {String? newLand}) =>
    _last[logs] = (_last[logs] ?? Future.value()).catchError((_) {}).then((_) async {
      final entry = logs.entryById(id);
      final next = entry == null ? null : change(entry.summary ?? AiSummary());
      if (next == null) return;
      // Flags picked by hand do not follow a new country by themselves.
      final flags = entry!.flags;
      await logs.updateEntrySummary(id, next, flags: [
        ...?flags,
        if (flags != null && newLand != null && !flags.contains(newLand)) newLand,
      ].nullIfNone(flags));
    });

extension on List<String> {
  List<String>? nullIfNone(List<String>? before) => before == null || length == before.length ? null : this;
}

/// Where [was] is now: the list may have changed while a sheet was open.
int? _find<T>(List<T> all, int index, bool Function(T) same) {
  if (index < all.length && same(all[index])) return index;
  final i = all.indexWhere(same);
  return i < 0 ? null : i;
}

// ─── The app's own sights ───────────────────────────────────────────────────

/// Finds the app's entry for the sights of a trip. Putting thousands of them
/// in order takes a while, so it is kept for all trips.
abstract final class TripSights {
  static PlaceMatcher<Landmark>? _matcher;
  static List<Landmark>? _all;
  static int _count = -1;
  static final _found = <String, Landmark?>{};

  static Landmark? find(List<Landmark> all, String name, Set<String> countries) {
    if (_matcher == null || !identical(_all, all) || _count != all.length) {
      _all = all;
      _count = all.length;
      _found.clear();
      _matcher = PlaceMatcher<Landmark>(
        all,
        name: (l) => l.name,
        countries: (l) => l.countriesIsoA3,
        rank: (l) => l.global_rank,
      );
    }
    final written = plainSight(name);
    if (written.isEmpty) return null;
    return _found.putIfAbsent('$written ${countries.join(',')}', () => _matcher!.find(written, countries));
  }
}

/// The name without what the AI put in brackets behind it.
String plainSight(String name) {
  final plain = name.replaceAll(RegExp(r'\s*\(.*\)\s*$'), '').trim();
  return plain.isEmpty ? name.trim() : plain;
}

extension TripSightContext on BuildContext {
  /// The app's entry for a sight of the trip, null when it has none.
  Landmark? tripSight(AiLandmarkLog sight, List<String> flags) {
    final places = tripPlaces;
    return TripSights.find(
      read<LandmarksProvider>().allLandmarks,
      sight.name,
      {for (final f in flags) ?places.country(f)?.isoA3},
    );
  }

  static final _cities = <String, String?>{};
  static List<Airport>? _airports;
  static int _airportCount = -1;

  /// The trip in the order it happened, with what the app knows of its places.
  TripTimeline tripTimeline(TripLogEntry entry) {
    final airports = read<AirportProvider>().allAirports;
    if (!identical(_airports, airports) || _airportCount != airports.length) {
      _airports = airports;
      _airportCount = airports.length;
      _cities
        ..clear()
        ..addAll({for (final a in airports) a.iataCode.toUpperCase(): a.city});
    }
    final flags = tripFacts(entry).flags;
    return TripTimeline.of(
      entry,
      tripPlaces,
      cityOf: (code) => _cities[code],
      near: tripAirportNear,
      sightAt: (l) => switch (tripSight(l, flags)) {
        final s? when s.latitude != 0 || s.longitude != 0 => LatLng(s.latitude, s.longitude),
        _ => null,
      },
    );
  }
}

/// The sight search. Those in and around [stop] come first, the ones the trip
/// [has] are left out.
Future<String?> pickTripSight(BuildContext context, {TripStop? stop, Set<String> has = const {}}) {
  final all = context.read<LandmarksProvider>().allLandmarks;
  final iso3 = context.tripPlaces.country(stop?.iso)?.isoA3;
  final city = stop == null ? null : plainName(stop.name.replaceAll(RegExp(r'\s*\(\d+\)$'), ''));
  final rows = <(Landmark, String, String)>[];
  bool there(Landmark l) => iso3 == null || l.countriesIsoA3.contains(iso3);
  bool here(Landmark l) =>
      city != null && there(l) && plainName(l.city) == city ||
      stop?.point != null &&
          (l.latitude != 0 || l.longitude != 0) &&
          cityDistanceKm(stop!.point!.latitude, stop.point!.longitude, l.latitude, l.longitude) < 25;
  int rank(Landmark l) => l.global_rank == 0 ? 1 << 30 : l.global_rank;
  TripChoice<String> choice(Landmark l) => TripChoice(
    l.name,
    l.name,
    subtitle: placeName(l.city),
    leading: TripPicture(icon: TripItemKind.sight.icon, urls: landmarkImageUrlCandidates(l), size: 46),
  );
  return showTripSearch<String>(
    context,
    hint: tr('Search landmarks'),
    custom: (t) => t,
    find: (q) {
      if (q.isEmpty) {
        final near = {
          if (stop?.point case final p?) ...TripLandmarks.near(p, iso3: iso3, count: 60),
          for (final l in all) if (city != null && there(l) && plainName(l.city) == city) l,
        };
        return [for (final l in near.where((l) => !has.contains(l.name)).take(60)) choice(l)];
      }
      if (rows.isEmpty) {
        for (final l in all) {
          rows.add((l, plainName(l.name), plainName(tr(l.name))));
        }
      }
      final p = plainName(q);
      if (p.isEmpty) return const [];
      final found = [
        for (final r in rows)
          if (r.$2.contains(p) || r.$3.contains(p)) (here(r.$1) ? 0 : iso3 != null && there(r.$1) ? 1 : 2, r.$1),
      ]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : rank(a.$2).compareTo(rank(b.$2)));
      return [for (final f in found.take(30)) choice(f.$2)];
    },
  );
}

/// The city search for a day out from [base], with the cities around it first.
Future<City?> pickTripOuting(BuildContext context, TripStop? base) {
  final places = context.tripPlaces, all = context.read<CityProvider>().allCities;
  CityIndex? index;
  final at = base?.point;
  final near = <City>[
    if (at != null)
      for (final c in [...all, ...places.spots])
        if (c.name != base!.name && cityDistanceKm(at.latitude, at.longitude, c.latitude, c.longitude) < 200) c,
  ]..sort((a, b) {
      final by = b.annualVisitors.compareTo(a.annualVisitors);
      return by != 0 ? by : b.population.compareTo(a.population);
    });
  return showTripSearch<City>(
    context,
    hint: tr('Where did you go for the day?'),
    find: (q) => [
      for (final c in q.isEmpty ? near.take(20) : (index ??= CityIndex(all, tr, spots: places.spots)).search(q, limit: 30))
        TripChoice(
          c,
          placeName(c.name),
          subtitle: tr(places.country(c.countryIsoA2)?.name ?? c.country),
          leading: TripThumb(stop: PlanStop.city(c, c.countryIsoA2.toUpperCase()).asStop, size: 46),
        ),
    ],
  );
}

// ─── Choosing a day ─────────────────────────────────────────────────────────

/// A day of the trip, and the stop or day trip it is spent at.
typedef TripSpot = ({DateTime? date, String? city});

/// The days of the trip to choose from, by city, and any other date. With
/// [outings] a day trip can be chosen, too.
Future<TripSpot?> pickTripSpot(BuildContext context, TripTimeline line, {TripSpot? now, bool outings = false}) =>
    showModalBottomSheet<TripSpot>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: tripSheetShape,
      builder: (_) => _Spots(line: line, now: now, outings: outings),
    );

const tripSheetShape = RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)));

class _Spots extends StatelessWidget {
  const _Spots({required this.line, required this.now, required this.outings});

  final TripTimeline line;
  final TripSpot? now;
  final bool outings;

  Future<void> _calendar(BuildContext context) async {
    final navigator = Navigator.of(context);
    var day = now?.date ?? line.stays.map((s) => s.stop.arrival).nonNulls.firstOrNull ?? DateTime.now();
    final maxStayYear = line.stays
        .expand((s) => [s.stop.arrival?.year, s.stop.departure?.year])
        .nonNulls
        .fold<int>(DateTime.now().year, math.max);
    final first = DateTime(math.min(1920, day.year));
    final last = DateTime(math.max(maxStayYear + 5, math.max(DateTime.now().year + 10, day.year + 5)), 12, 31);
    if (day.isBefore(first)) day = first;
    if (day.isAfter(last)) day = last;
    final picked = await showAppDatePicker(context: context, initialDate: day, firstDate: first, lastDate: last);
    if (picked == null || !navigator.mounted) return;
    final stay = line.stays.where((s) => s.on(picked) != null).lastOrNull;
    navigator.pop((date: picked, city: stay?.stop.name ?? now?.city));
  }

  @override
  Widget build(BuildContext context) {
    Widget row(String title, TripSpot spot, {IconData? icon}) {
      final here = now != null &&
          now!.city == spot.city &&
          (now!.date == null ? spot.date == null : spot.date != null && daysBetween(now!.date!, spot.date!) == 0);
      return ListTile(
        onTap: () => Navigator.of(context).pop(spot),
        contentPadding: EdgeInsetsDirectional.only(start: icon == null ? 20 : 36, end: 20),
        minTileHeight: 50,
        leading: icon == null ? null : Icon(icon, size: 20, color: tripMuted),
        title: Text(title, style: TripText.body.copyWith(color: tripInk, height: 1.3, fontWeight: here ? FontWeight.w700 : null)),
        trailing: here ? const Icon(Icons.check_rounded, color: tripAccent) : null,
      );
    }

    final all = <Widget>[
      for (final s in line.stays) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
          child: Text(placeName(s.stop.name), style: TripText.title),
        ),
        for (final d in s.days) ...[
          row(tripDay(d.date), (date: d.date, city: s.stop.name)),
          if (outings)
            for (final o in d.outings)
              row(placeName(o.log.city), (date: d.date, city: o.log.city), icon: Icons.subdirectory_arrow_right_rounded),
        ],
        if (outings)
          for (final o in s.outings)
            row(placeName(o.log.city), (date: DateTime.tryParse(o.log.date ?? ''), city: o.log.city), icon: Icons.subdirectory_arrow_right_rounded),
        row(tr('No date'), (date: null, city: s.stop.name)),
      ],
      if (outings)
        for (final o in line.looseOutings)
          row(placeName(o.log.city), (date: DateTime.tryParse(o.log.date ?? ''), city: o.log.city)),
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TripHandle(),
            Padding(padding: _side, child: Text(tr('Choose a day'), style: TripText.section)),
            if (all.isNotEmpty) Flexible(child: ListView(shrinkWrap: true, children: all)),
            const Divider(height: 1, color: tripLine),
            SafeArea(
              top: false,
              child: ListTile(
                onTap: () => _calendar(context),
                contentPadding: _side,
                minTileHeight: 58,
                leading: const Icon(Icons.calendar_month_outlined, color: tripInk),
                title: Text(tr('Pick another date'), style: TripText.title.copyWith(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _side = EdgeInsets.symmetric(horizontal: 20);
}

// ─── Notes and photos ───────────────────────────────────────────────────────

/// The note, photos and day of a sight. Saves by itself.
Future<void> showTripSightSheet(BuildContext context, String entryId, TripSight sight, {TripSpot? spot}) {
  final logs = context.read<TripLogProvider>();
  final entry = logs.entryById(entryId);
  if (entry == null) return Future.value();
  final known = context.tripSight(sight.log, context.tripFacts(entry).flags);
  var log = sight.log;
  int? at(AiSummary s) => _find(s.landmarks, sight.index, (l) => l.name == log.name && l.visitDate == log.visitDate && l.city == log.city);
  return _open(context, _NoteSheet(
    title: known?.name ?? plainSight(log.name),
    hint: tr('What do you want to remember?'),
    images: [if (known != null) for (final u in landmarkImageUrlCandidates(known)) TripArt.network(u)],
    icon: TripItemKind.sight.icon,
    note: log.note,
    photos: log.photos,
    spot: spot ?? (date: DateTime.tryParse(log.visitDate ?? ''), city: log.city),
    onInfo: known == null ? null : (context) => showLandmarkDetailSheet(context, known, tripAccent),
    pickSpot: (context, now) async => switch (_lineOf(context, entryId)) {
      final line? => pickTripSpot(context, line, now: now, outings: true),
      null => null,
    },
    onSpot: (to) => editTrip(logs, entryId, (s) {
      final i = at(s);
      if (i == null) return null;
      log = movedSight(s.landmarks[i], to);
      return s.putSight(i, log);
    }),
    onSave: (note, photos) => editTrip(logs, entryId, (s) {
      final i = at(s);
      // Gone while this was open: what was written stays.
      if (i == null) return s.withSights([...s.landmarks, log.copyWith(note: note, photos: photos)]);
      return s.putSight(i, s.landmarks[i].copyWith(note: note, photos: photos));
    }),
    onDelete: () => editTrip(logs, entryId, (s) => switch (at(s)) { final i? => s.putSight(i, null), null => null }),
  ));
}

AiLandmarkLog movedSight(AiLandmarkLog sight, TripSpot to) => sight.copyWith(
  visitDate: () => to.date == null ? null : tripDayKey(to.date!),
  city: () => to.city ?? sight.city,
);

/// Asks for the day of [sight] and moves it there.
Future<void> moveTripSight(BuildContext context, String entryId, TripSight sight, {TripSpot? now}) async {
  final logs = context.read<TripLogProvider>();
  final line = _lineOf(context, entryId);
  if (line == null) return;
  final to = await pickTripSpot(context, line, now: now, outings: true);
  if (to == null) return;
  await editTrip(logs, entryId, (s) => switch (_find(s.landmarks, sight.index, (l) => l.name == sight.log.name)) {
    final i? => s.putSight(i, movedSight(s.landmarks[i], to)),
    null => null,
  });
}

/// The note, photos and day of a day trip. Saves by itself.
Future<void> showTripOutingSheet(BuildContext context, String entryId, TripOuting outing, {TripSpot? spot}) {
  final logs = context.read<TripLogProvider>();
  var log = outing.log;
  int? at(AiSummary s) => _find(s.dayTrips, outing.index, (d) => d.city == log.city && d.date == log.date);
  return _open(context, _NoteSheet(
    title: placeName(log.city),
    hint: tr('What do you want to remember?'),
    images: TripArt.stop(TripStop(name: log.city, iso: log.iso, point: outing.point)),
    icon: Icons.location_city_rounded,
    note: log.note,
    photos: log.photos,
    spot: spot ?? (date: DateTime.tryParse(log.date ?? ''), city: log.base),
    pickSpot: (context, now) async => switch (_lineOf(context, entryId)) {
      final line? => pickTripSpot(context, line, now: now),
      null => null,
    },
    onSpot: (to) async {
      // As it is now: sights and rides may have come since.
      final line = context.mounted ? _lineOf(context, entryId) : null;
      final now = line == null ? null : _outingAt(line, at);
      await editTrip(logs, entryId, (s) {
        final i = at(s);
        if (i == null) return null;
        final next = s.moveDayTrip(now ?? TripOuting(i, s.dayTrips[i], null), to.date == null ? null : tripDayKey(to.date!), to.city);
        log = next.dayTrips[i];
        return next;
      });
    },
    onSave: (note, photos) => editTrip(logs, entryId, (s) {
      final i = at(s);
      final next = DayTripLog(city: log.city, iso: log.iso, date: log.date, base: log.base, note: note, photos: photos);
      return i == null ? s.withDayTrips([...s.dayTrips, next]) : s.putDayTrip(i, next);
    }),
    askFirst: outing.sights.isEmpty && outing.out.isEmpty && outing.back.isEmpty
        ? null
        : tr('Its landmarks and rides stay in the trip.'),
    onDelete: () => editTrip(logs, entryId, (s) => switch (at(s)) { final i? => s.putDayTrip(i, null), null => null }),
  ));
}

TripOuting? _outingAt(TripTimeline line, int? Function(AiSummary) at) {
  final all = [
    for (final s in line.stays) ...[...s.outings, for (final d in s.days) ...d.outings],
    ...line.looseOutings,
  ]..sort((a, b) => a.index.compareTo(b.index));
  final i = at(AiSummary(dayTrips: [for (final o in all) o.log]));
  return i == null ? null : all[i];
}

/// The note and photos of a day. Saves by itself.
Future<void> showTripDayNoteSheet(BuildContext context, String entryId, DateTime day) {
  final logs = context.read<TripLogProvider>();
  final key = tripDayKey(day);
  final note = logs.entryById(entryId)?.summary?.dayNotes.where((n) => n.date == key && !n.isEmpty).lastOrNull;
  return _open(context, _NoteSheet(
    title: tripDay(day),
    hint: tr('What do you want to remember?'),
    note: note?.note ?? '',
    photos: note?.photos ?? const [],
    onSave: (text, photos) =>
        editTrip(logs, entryId, (s) => s.putDayNote(TripDayNote(date: key, note: text, photos: photos))),
    onDelete: note == null ? null : () => editTrip(logs, entryId, (s) => s.putDayNote(TripDayNote(date: key))),
  ));
}

TripTimeline? _lineOf(BuildContext context, String entryId) {
  final entry = context.read<TripLogProvider>().entryById(entryId);
  return entry == null ? null : context.tripTimeline(entry);
}

Future<void> _open(BuildContext context, Widget sheet) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.white,
  shape: tripSheetShape,
  builder: (_) => sheet,
);

/// Stands in for the photo library in tests.
@visibleForTesting
Future<List<String>> Function()? debugPickPhotos;

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({
    required this.title,
    required this.hint,
    required this.note,
    required this.photos,
    required this.onSave,
    this.images,
    this.icon = Icons.image_outlined,
    this.spot,
    this.pickSpot,
    this.onSpot,
    this.onInfo,
    this.onDelete,
    this.askFirst,
  });

  final String title, hint, note;
  final List<String> photos;

  /// Null for no picture at all.
  final List<ImageProvider>? images;
  final IconData icon;
  final TripSpot? spot;
  final Future<TripSpot?> Function(BuildContext, TripSpot?)? pickSpot;
  final Future<void> Function(TripSpot)? onSpot;
  final void Function(BuildContext)? onInfo;
  final Future<void> Function(String note, List<String> photos) onSave;
  final Future<void> Function()? onDelete;

  /// What to say before deleting, even when nothing is written here.
  final String? askFirst;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _text = TextEditingController(text: widget.note);
  late var _photos = [...widget.photos];
  late var _spot = widget.spot;
  bool _done = false;
  bool _picking = false;

  /// Closing the sheet any other way keeps what was written, too.
  void _save() {
    final note = _text.text.trim();
    if (_done || note == widget.note && listEquals(_photos, widget.photos)) return;
    _done = true;
    unawaited(widget.onSave(note, _photos));
  }

  @override
  void dispose() {
    _save();
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_picking) return;
    _picking = true;
    try {
      final picked = await (debugPickPhotos?.call() ??
          ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 88).then((all) async => [
            for (final p in all)
              if (await keepPhoto(p) case final kept?) kept.path,
          ]));
      if (mounted && picked.isNotEmpty) setState(() => _photos = [..._photos, ...picked]);
    } on PlatformException catch (e) {
      debugPrint('Sight photo picker failed: $e');
    } finally {
      _picking = false;
    }
  }

  Future<void> _move() async {
    final to = await widget.pickSpot!(context, _spot);
    if (to == null || !mounted) return;
    setState(() => _spot = (date: to.date, city: to.city ?? _spot?.city));
    await widget.onSpot!(to);
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context), route = ModalRoute.of(context);
    if (widget.askFirst != null || _text.text.trim().isNotEmpty || _photos.isNotEmpty) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(tr('Delete this?')),
          content: Text(widget.askFirst ?? tr('Its note and photos go, too.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(tr('Cancel'))),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(tr('Delete'), style: const TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );
      if (sure != true || !mounted) return;
    }
    _done = true;
    unawaited(widget.onDelete!());
    if (route?.isCurrent ?? false) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final spot = _spot;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TripHandle(),
              Row(
                children: [
                  if (widget.images case final images?) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: SizedBox.square(
                        dimension: 68,
                        child: ArtImage(images, square: true, decode: 260, fallback: ColoredBox(
                          color: tripPaper,
                          child: Icon(widget.icon, color: tripMuted, size: 28),
                        )),
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(child: Text(widget.title, style: TripText.section)),
                  if (widget.onDelete != null)
                    IconButton(
                      onPressed: _delete,
                      tooltip: tr('Delete'),
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (widget.pickSpot != null || widget.onInfo != null) ...[
                Material(
                  color: tripPaper,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      if (widget.pickSpot != null)
                        _row(
                          Icons.calendar_today_outlined,
                          [
                            spot?.date == null ? tr('Set the day') : tripDates(spot!.date, null),
                            if (spot?.city case final c?) placeName(c),
                          ].join('  ·  '),
                          _move,
                          strong: spot?.date == null,
                        ),
                      if (widget.onInfo != null) ...[
                        const Divider(height: 1, color: tripLine, indent: 16, endIndent: 16),
                        _row(Icons.info_outline_rounded, tr('About this place'), () => widget.onInfo!(context)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              TripPhotoPicker(
                photos: _photos,
                onAdd: _add,
                onRemove: (p) => setState(() => _photos = [for (final o in _photos) if (o != p) o]),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _text,
                minLines: 4,
                maxLines: 9,
                style: TripText.body,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: widget.hint,
                  hintStyle: TripText.body.copyWith(color: const Color(0xFF8A95A5)),
                  filled: true,
                  fillColor: tripPaper,
                  contentPadding: const EdgeInsets.all(16),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  // Once: a second tap would close the page below.
                  if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
                },
                style: tripPrimary(height: 54),
                child: TripLabel(tr('Save')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(IconData icon, String text, VoidCallback onTap, {bool strong = false}) => ListTile(
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    minTileHeight: 54,
    leading: Icon(icon, size: 21, color: strong ? tripAccent : tripInk),
    title: Text(text, style: TripText.title.copyWith(fontSize: 16, color: strong ? tripAccent : tripInk)),
    trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFA9B3C0)),
  );
}
