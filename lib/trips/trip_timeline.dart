import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:latlong2/latlong.dart' show Distance, LatLng, LengthUnit;

/// A sight and its place in `summary.landmarks`, for editing it.
typedef TripSight = ({int index, AiLandmarkLog log});

/// A day out from a stop, with how the traveller went there and came back.
class TripOuting {
  TripOuting(this.index, this.log, this.point);

  /// Its place in `summary.dayTrips`.
  final int index;
  final DayTripLog log;
  final LatLng? point;
  final out = <TripLeg>[], back = <TripLeg>[];
  final sights = <TripSight>[];
}

/// One day at a stop.
class TripStayDay {
  TripStayDay(this.date, this.note);

  final DateTime date;
  final TripDayNote? note;
  final outings = <TripOuting>[];
  final legs = <TripLeg>[];
  final sights = <TripSight>[];

  bool get isEmpty => note == null && outings.isEmpty && legs.isEmpty && sights.isEmpty;
}

/// A stop with its days, and the ways that led to it.
class TripStay {
  TripStay(this.stop, this.days);

  final TripStop stop;

  /// Empty when the stop has no dates.
  final List<TripStayDay> days;
  final arrivedBy = <TripLeg>[];

  /// Cities passed through on the way here.
  final via = <TripStop>[];

  /// The rides and those cities in the order they came.
  List<Object> way = const [];

  /// Belongs here, but the day is not known.
  final sights = <TripSight>[];
  final outings = <TripOuting>[];

  TripStayDay? on(DateTime? day) =>
      day == null ? null : days.where((d) => daysBetween(d.date, day) == 0).firstOrNull;
}

/// The trip in the order it happened: each stop with its days, what was seen
/// and the days out, and the rides between them.
class TripTimeline {
  TripTimeline._(this.home, this.stays);

  final TripHome? home;
  final List<TripStay> stays;

  /// From the last stop, usually back home.
  final leaving = <TripLeg>[];
  final leavingVia = <TripStop>[];
  List<Object> leavingWay = const [];

  /// What could not be placed anywhere.
  final looseLegs = <TripLeg>[];
  final looseSights = <TripSight>[];
  final looseOutings = <TripOuting>[];

  /// [cityOf] gives the city of an airport code, and [sightAt] where a sight
  /// is, when the app knows them.
  factory TripTimeline.of(
    TripLogEntry entry,
    PlaceIndex places, {
    String? Function(String airport)? cityOf,
    LatLng? Function(AiLandmarkLog)? sightAt,
    bool Function(String airport, TripStop stop)? near,
  }) {
    final summary = entry.summary ?? AiSummary();
    // Countries alone are no stops to stay at.
    final facts = TripFacts.of(entry, places);
    final stops = summary.cities.every((g) => g.cities.isEmpty) ? const <TripStop>[] : facts.stops;
    final notes = {for (final n in summary.dayNotes) if (!n.isEmpty) n.date: n};
    final stays = [
      for (final (i, s) in stops.indexed) TripStay(s, _days(s, i + 1 < stops.length ? stops[i + 1] : null, notes)),
    ];
    final line = TripTimeline._(entry.home, stays);
    if (stays.isNotEmpty) {
      var next = 0;
      for (final s in facts.route) {
        if (next < stops.length && identical(s, stops[next])) {
          next++;
        } else {
          (next < stays.length ? stays[next].via : line.leavingVia).add(s);
        }
      }
    }

    final outings = <TripOuting>[];
    for (final (i, d) in summary.dayTrips.indexed) {
      final city = places.city(d.city, d.iso?.toUpperCase());
      final outing = TripOuting(i, d, city == null ? null : LatLng(city.latitude, city.longitude));
      outings.add(outing);
      final day = _date(d.date);
      final based = stays.where((s) => d.base != null && _same(d.base!, s.stop.name)).toList();
      final stay = based.where((s) => s.on(day) != null).firstOrNull ?? based.firstOrNull ?? line._stayOn(day);
      if (stay == null) {
        line.looseOutings.add(outing);
      } else {
        (stay.on(day)?.outings ?? stay.outings).add(outing);
      }
    }

    line._placeSights(summary, outings, sightAt);
    line._placeLegs(summary, outings, cityOf, near);
    return line;
  }

  /// [legs] with each city of [via] after the ride that led there.
  static List<Object> _inOrder(List<TripLeg> legs, List<TripStop> via, bool Function(String, TripStop) at) {
    final left = [...legs];
    return [
      for (final v in via) ...[
        for (final l in legs)
          if (at(l.to, v) && left.remove(l)) l,
        v,
      ],
      ...left,
    ];
  }

  /// The way that leads through a city [leg] starts or ends in: its rides.
  List<TripLeg>? _through(TripLeg leg, bool Function(String, TripStop) at) {
    List<TripLeg>? best;
    var least = 1 << 30;
    for (var i = 0; i <= stays.length; i++) {
      final last = i == stays.length;
      final via = last ? leavingVia : stays[i].via;
      if (!via.any((v) => at(leg.from, v) || at(leg.to, v))) continue;
      bool named(String written, String? city) => city != null && at(written, TripStop(name: city));
      bool lives(String written, TripHome? home) =>
          home != null && (written.trim().toUpperCase() == home.airport || named(written, home.city));
      final day = last ? via.first.arrival : stays[i].stop.arrival;
      final off = leg.date == null || day == null ? 0 : daysBetween(day, leg.date!).abs();
      final fits = (i == 0 ? lives(leg.from, home?.from) : named(leg.from, stays[i - 1].stop.name)) ||
          (last ? lives(leg.to, home?.to) : named(leg.to, stays[i].stop.name));
      final score = off * 2 + (fits ? 0 : 1);
      if (score < least) (best, least) = (last ? leaving : stays[i].arrivedBy, score);
    }
    return best;
  }

  /// The nights' days. The day of moving on belongs to the next stop, the last
  /// day of the trip to the last one.
  static List<TripStayDay> _days(TripStop s, TripStop? next, Map<String, TripDayNote> notes) {
    final from = s.arrival;
    if (from == null) return [];
    final nights = (s.nights ?? 0).clamp(0, 366);
    final moves = next?.arrival != null && s.departure != null && daysBetween(next!.arrival!, s.departure!) >= 0;
    final count = nights > 0 && moves ? nights : nights + 1;
    return [
      for (var i = 0; i < count; i++)
        if (DateTime(from.year, from.month, from.day + i) case final day) TripStayDay(day, notes[tripDayKey(day)]),
    ];
  }

  TripStay? _stayOn(DateTime? day) =>
      day == null ? null : stays.where((s) => s.on(day) != null).lastOrNull;

  void _placeSights(AiSummary summary, List<TripOuting> outings, LatLng? Function(AiLandmarkLog)? sightAt) {
    for (final (i, l) in summary.landmarks.indexed) {
      final sight = (index: i, log: l);
      final day = _date(l.visitDate);
      bool dated(TripOuting o) => day == null || _date(o.log.date) == null || daysBetween(day, _date(o.log.date)!) == 0;

      TripOuting? outing;
      TripStay? stay;
      if (l.city case final city?) {
        // On the day itself first: a city can be both a stop and a day out.
        final there = stays.where((s) => _same(city, s.stop.name)).toList();
        stay = there.where((s) => s.on(day) != null).firstOrNull;
        if (stay == null) outing = outings.where((o) => _same(city, o.log.city) && dated(o)).firstOrNull;
        if (outing == null) stay ??= there.firstOrNull;
      }
      if (stay == null && outing == null) {
        if (sightAt?.call(l) case final at?) {
          var best = 60.0;
          for (final o in outings) {
            if (o.point == null || !dated(o)) continue;
            final km = _km(at, o.point!);
            if (km < best) (best, outing, stay) = (km, o, null);
          }
          for (final s in stays) {
            if (s.stop.point == null || day != null && s.on(day) == null && _stayOn(day) != null) continue;
            final km = _km(at, s.stop.point!);
            if (km < best) (best, outing, stay) = (km, null, s);
          }
        }
      }
      if (outing != null) {
        outing.sights.add(sight);
        continue;
      }
      stay ??= _stayOn(day);
      if (stay == null) {
        looseSights.add(sight);
      } else {
        (stay.on(day)?.sights ?? stay.sights).add(sight);
      }
    }
  }

  void _placeLegs(AiSummary summary, List<TripOuting> outings, String? Function(String)? cityOf,
      bool Function(String, TripStop)? near) {
    final legs = tripLegs(summary);
    final cities = <String, String?>{};
    bool at(String written, String city) {
      final w = plainName(written), n = plainName(city.replaceAll(RegExp(r'\s*\(\d+\)$'), ''));
      if (n.isEmpty) return false;
      if (' $w '.contains(' $n ')) return true;
      if (!RegExp(r'^[A-Za-z]{3}$').hasMatch(written.trim())) return false;
      final known = cities.putIfAbsent(written, () => cityOf?.call(written.trim().toUpperCase()));
      return known != null && ' ${plainName(known)} '.contains(' $n ');
    }

    bool reaches(String written, TripStop s) => at(written, s.name) || (near?.call(written, s) ?? false);

    // The day out of its own first, so its rides do not look like moving on.
    for (final leg in legs) {
      if (_toOuting(leg, outings, at)) continue;
      final day = leg.date;

      // From one stop to the next; of a pair travelled twice, the nearest day.
      final pairs = [
        for (var i = 1; i < stays.length; i++)
          if (at(leg.from, stays[i - 1].stop.name) && at(leg.to, stays[i].stop.name)) stays[i],
      ];
      TripStay? to;
      if (pairs.isNotEmpty) {
        int off(TripStay s) => day == null || s.stop.arrival == null
            ? (s.arrivedBy.isEmpty ? 0 : 9999)
            : daysBetween(s.stop.arrival!, day).abs();
        to = pairs.reduce((a, b) => off(b) < off(a) ? b : a);
      }
      if (to == null) {
        if (_through(leg, reaches) case final way?) {
          way.add(leg);
          continue;
        }
      }
      if (to == null && day == null) {
        if (stays.isNotEmpty && at(leg.from, stays.last.stop.name)) {
          leaving.add(leg);
          continue;
        }
        to = stays.where((s) => at(leg.to, s.stop.name)).firstOrNull;
      }
      if (to == null && day != null && stays.isNotEmpty) {
        final last = stays.last, end = last.stop.departure ?? last.stop.arrival;
        final first = stays.first.stop.arrival;
        final homeward = end != null && daysBetween(end, day) >= 0 && !at(leg.to, last.stop.name);
        if (first != null && daysBetween(first, day) < 0) {
          to = stays.first;
        } else if (homeward && (at(leg.from, last.stop.name) || daysBetween(end, day) > 0 || last.stop.nights != 0)) {
          leaving.add(leg);
          continue;
        } else {
          // Changes on the way arrive on the day of the stop.
          to = stays.where((s) => s.stop.arrival != null && daysBetween(s.stop.arrival!, day) == 0 && !at(leg.from, s.stop.name)).lastOrNull;
          if (to == null) {
            final here = _stayOn(day)?.on(day);
            (here?.legs ?? looseLegs).add(leg);
            continue;
          }
        }
      }
      (to?.arrivedBy ?? looseLegs).add(leg);
    }
    for (final s in stays) {
      s.way = _inOrder(s.arrivedBy, s.via, reaches);
    }
    leavingWay = _inOrder(leaving, leavingVia, reaches);
  }

  static bool _toOuting(TripLeg leg, List<TripOuting> outings, bool Function(String, String) at) {
    for (final o in outings) {
      final day = _date(o.log.date);
      if (leg.date != null && day != null && daysBetween(day, leg.date!) != 0) continue;
      if (at(leg.to, o.log.city)) {
        o.out.add(leg);
        return true;
      }
      if (at(leg.from, o.log.city)) {
        o.back.add(leg);
        return true;
      }
    }
    return false;
  }
}

/// "2026-10-05", as days are saved.
String tripDayKey(DateTime day) => DateTime.utc(day.year, day.month, day.day).toIso8601String().substring(0, 10);

DateTime? _date(String? text) => DateTime.tryParse((text ?? '').split(' ').first);

bool _same(String a, String b) => a == b || plainName(a) == plainName(b);

double _km(LatLng a, LatLng b) => const Distance().as(LengthUnit.Meter, a, b) / 1000;
