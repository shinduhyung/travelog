import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/itinerary_entry_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/trips/trip_days.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_suggestions.dart';
import 'package:latlong2/latlong.dart' show LatLng;

/// What the calendar can show. The names are saved with the settings.
enum CalKind { trip, flight, landmark, unesco, airport, plan, memo }

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Day of the calendar as one number; also the order of days.
int dayId(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

/// "2026-05-03", how days are saved.
String dayText(DateTime d) =>
    '${'${d.year}'.padLeft(4, '0')}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// One thing on one day.
class CalItem {
  const CalItem(this.kind, this.title, this.source, {
    this.subtitle = '',
    this.time,
    this.note = '',
    this.photos = const [],
    this.iso,
    this.index = 0,
  });

  final CalKind kind;
  final String title, subtitle, note;

  /// "09:05"
  final String? time;
  final List<String> photos;
  final String? iso;

  /// The record itself: a [FlightLog], [Landmark], [UnescoSite]...
  final Object source;

  /// Which visit of [source] this is.
  final int index;
}

/// Something that lasts days and is drawn as a ribbon.
class CalTrip {
  CalTrip({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    this.flags = const [],
    this.stops = const [],
    this.entry,
    this.found,
    this.plan,
    this.memo,
  });

  final String id, title;
  final DateTime start, end;
  final List<String> flags;
  final List<TripStop> stops;

  /// Exactly one of these is where the trip comes from.
  final TripLogEntry? entry;
  final TripSuggestion? found;
  final ItineraryEntry? plan;
  final CalendarMemoModel? memo;

  /// Neighbours in time get different colours.
  int color = 0;

  int get days => daysBetween(start, end) + 1;
  CalKind get kind => plan != null ? CalKind.plan : memo != null ? CalKind.memo : CalKind.trip;
  bool covers(DateTime day) => !day.isBefore(start) && !day.isAfter(end);
}

/// Where the traveller was on a day: the [index]th of [length] days at [stop].
class CalStay {
  const CalStay(this.trip, this.stop, this.index, this.length);
  final CalTrip trip;
  final TripStop stop;
  final int index, length;
  TripStopNote? get note => trip.entry?.stops[stop.name];
}

class CalDay {
  CalDay(this.date);
  final DateTime date;
  final items = <CalItem>[];
  final trips = <CalTrip>[];
  CalStay? stay;

  /// Pictures the traveller took that day.
  List<String> get photos => {for (final i in items) ...i.photos}.toList();
  bool get isEmpty => items.isEmpty && trips.isEmpty;
}

/// A place whose saved date is only the day it was ticked off in the app, and
/// the one stay it belongs to.
class PlaceMatch {
  const PlaceMatch(this.place, this.index, this.trip, this.stop, this.day);

  /// A [Landmark] or an [UnescoSite].
  final Object place;

  /// Index in its visitDates.
  final int index;
  final CalTrip trip;
  final TripStop stop;
  final DateTime day;

  String get name => place is Landmark ? (place as Landmark).name : (place as UnescoSite).displayName;
}

class CalYear {
  final countries = <String, int>{};
  final cities = <String>{};
  int days = 0, flights = 0, places = 0, trips = 0;
}

/// More places than this on one day, away from any trip, were ticked off in
/// the app and not visited that day.
const _mostPlacesADay = 8;

/// Every dated record of the app, by day.
class CalendarBook {
  CalendarBook._(this.home);

  final String? home;
  final Map<int, CalDay> days = {};
  final List<CalTrip> trips = [];
  final List<PlaceMatch> matches = [];

  /// How many places each day leaves out because its date is only when they
  /// were ticked off.
  final Map<int, int> ticked = {};

  factory CalendarBook.build({
    required PlaceIndex places,
    List<TripLogEntry> logs = const [],
    List<VisitSpan> visits = const [],
    List<ItineraryEntry> plans = const [],
    List<FlightLog> flights = const [],
    Map<String, List<AirportVisitEntry>> airports = const {},
    List<Landmark> landmarks = const [],
    List<UnescoSite> sites = const [],
    List<CalendarMemoModel> memos = const [],
    Set<CalKind> hidden = const {},
    Set<int> trusted = const {},
    String? home,
    int? untilYear,
  }) {
    final book = CalendarBook._(home);
    bool shows(CalKind k) => !hidden.contains(k);

    if (shows(CalKind.trip)) book._addTrips(places, logs, visits);
    if (shows(CalKind.plan)) book._addPlans(plans);
    if (shows(CalKind.flight)) book._addFlights(flights);
    if (shows(CalKind.airport)) book._addAirports(airports, flights);
    book._addPlaces(places, landmarks, sites, shows(CalKind.landmark), shows(CalKind.unesco), trusted);
    if (shows(CalKind.memo)) book._addMemos(memos, untilYear ?? DateTime.now().year + 2);

    book.trips.sort((a, b) {
      final by = a.start.compareTo(b.start);
      return by != 0 ? by : b.days.compareTo(a.days);
    });
    for (final (i, t) in book.trips.indexed) {
      t.color = i;
      for (var d = t.start; !d.isAfter(t.end); d = addDays(d, 1)) {
        book._on(d).trips.add(t);
      }
    }
    for (final day in book.days.values) {
      day.items.sortBy((i) => i.time ?? '~');
    }
    book._addStays();
    return book;
  }

  CalDay? day(DateTime d) => days[dayId(d)];
  CalDay _on(DateTime d) => days.putIfAbsent(dayId(d), () => CalDay(dayOnly(d)));

  static bool _sane(DateTime d) => d.year >= 1900 && d.year <= 2100;

  void _addTrips(PlaceIndex places, List<TripLogEntry> logs, List<VisitSpan> visits) {
    final taken = <TripFacts>[];
    for (final e in logs) {
      final f = TripFacts.of(e, places);
      taken.add(f);
      final start = f.start, end = f.end ?? f.start;
      if (start == null || !_sane(start) || !_sane(end!)) continue;
      // A wrong year in one date must not paint decades.
      final last = daysBetween(start, end) > 400 ? addDays(start, 400) : end;
      trips.add(CalTrip(id: e.id, title: e.title, start: start, end: last, flags: f.flags, stops: f.stops, entry: e));
      // "Day 1" is the first day of the trip, not the day it was written down.
      if ((e.generatedItinerary ?? '').trim().isNotEmpty) {
        for (final (date, text) in _dayPlans(e.generatedItinerary!, start)) {
          _on(date).items.add(CalItem(CalKind.plan, e.title, e, note: text));
        }
      }
      for (final s in f.stops) {
        final note = e.stops[s.name];
        if (note == null || note.note.isEmpty && note.photos.isEmpty) continue;
        _on(s.arrival ?? start).items.add(
          CalItem(CalKind.trip, s.name, e, note: note.note, photos: note.photos, iso: s.iso),
        );
      }
      if (e.photos.isNotEmpty) {
        _on(start).items.add(CalItem(CalKind.trip, e.title, e, photos: e.photos));
      }
    }
    // Visits that no log tells about yet, grouped into trips.
    final found = suggestTrips(visits, today: DateTime(2100), taken: taken);
    for (final t in found) {
      if (!_sane(t.start) || !_sane(t.end)) continue;
      trips.add(CalTrip(
        id: 'visit|${t.key}',
        title: t.visits.map((v) => v.title).firstWhereOrNull((s) => s.isNotEmpty) ?? '',
        start: t.start,
        end: t.end,
        flags: t.countries,
        stops: [
          for (final v in t.cities)
            TripStop(name: v.city!, iso: v.iso, point: _point(places.city(v.city!, v.iso)), arrival: v.start, departure: v.end),
        ],
        found: t,
      ));
    }
    for (final v in visits) {
      if (v.memo.isEmpty && v.photos.isEmpty || !_sane(v.start)) continue;
      _on(v.start).items.add(CalItem(
        CalKind.trip, v.city ?? places.country(v.iso)?.name ?? v.iso, v,
        note: v.memo, photos: v.photos, iso: v.iso,
      ));
    }
  }

  static LatLng? _point(City? c) => c == null ? null : LatLng(c.latitude, c.longitude);

  /// The text of each day, whether days are written as dates or as "Day 2".
  static List<(DateTime, String)> _dayPlans(String text, DateTime start) {
    final dated = [
      for (final d in readDays(text))
        if (d.date != null && _sane(d.date!) && d.activities.isNotEmpty)
          (dayOnly(d.date!), d.activities.map((a) => '${a.emoji} ${a.text}').join('\n')),
    ];
    if (dated.isNotEmpty) return dated;
    return [
      for (final p in ItineraryEntry.parseFromText(text, DateTime.utc(start.year, start.month, start.day)))
        if (_sane(p.date)) (dayOnly(p.date), p.content.trim()),
    ];
  }

  void _addPlans(List<ItineraryEntry> plans) {
    for (final e in plans) {
      final all = [for (final p in e.effectiveDailyPlans) if (_sane(p.date)) p]..sort((a, b) => a.date.compareTo(b.date));
      if (all.isEmpty) continue;
      final start = dayOnly(all.first.date);
      var end = dayOnly(all.last.date);
      if (daysBetween(start, end) > 400) end = addDays(start, 400);
      trips.add(CalTrip(id: 'plan|${e.id}', title: e.title, start: start, end: end, plan: e));
      final seen = <int>{};
      for (final p in all) {
        if (!seen.add(dayId(p.date))) continue;
        _on(p.date).items.add(CalItem(CalKind.plan, e.title, e, note: p.content.trim()));
      }
    }
  }

  void _addFlights(List<FlightLog> flights) {
    for (final f in flights) {
      final date = DateTime.tryParse(f.date);
      if (date == null || !_sane(date)) continue;
      _on(date).items.add(CalItem(
        CalKind.flight,
        f.flightNumber,
        f,
        subtitle: f.airlineName ?? '',
        time: clock(f.scheduledDepartureTime),
        note: (f.memo ?? '').trim(),
        photos: f.photos ?? const [],
      ));
    }
  }

  void _addAirports(Map<String, List<AirportVisitEntry>> airports, List<FlightLog> flights) {
    // The flight already tells about its two airports.
    final flown = {
      for (final f in flights)
        if (DateTime.tryParse(f.date) case final d?)
          for (final code in [f.departureIata, f.arrivalIata]) '$code ${dayId(d)}',
    };
    airports.forEach((code, all) {
      for (final (i, v) in all.indexed) {
        if (v.year == null || v.month == null || v.day == null) continue;
        final date = v.date;
        if (date == null || !_sane(date)) continue;
        final photos = [...v.photos, ...v.loungePhotos];
        final note = [v.memo, v.loungeMemo].whereType<String>().where((s) => s.trim().isNotEmpty).join('\n');
        if (flown.contains('$code ${dayId(date)}') && photos.isEmpty && note.isEmpty && !v.isLoungeUsed) continue;
        _on(date).items.add(CalItem(CalKind.airport, code, v, note: note, photos: photos, index: i));
      }
    });
  }

  static DateTime? _dateOf(VisitDate v) {
    if (v.year == null || v.month == null || v.day == null) return null;
    final d = DateTime(v.year!, v.month!, v.day!);
    return _sane(d) && d.day == v.day ? d : null;
  }

  /// Whether two points are less than [km] apart.
  static bool _within(LatLng a, LatLng b, double km) {
    const rad = math.pi / 180;
    final dLat = (a.latitude - b.latitude).abs() * rad;
    if (dLat * 6371 >= km) return false;
    final x = math.sin(dLat / 2), y = math.sin((a.longitude - b.longitude) * rad / 2);
    final h = x * x + math.cos(a.latitude * rad) * math.cos(b.latitude * rad) * y * y;
    return 2 * 6371 * math.asin(math.min(1, math.sqrt(h))) < km;
  }

  void _addPlaces(PlaceIndex places, List<Landmark> landmarks, List<UnescoSite> sites, bool showSights, bool showSites,
      Set<int> trusted) {
    // (place, visit index, visit, country, position)
    final all = <(Object, int, VisitDate, String?, LatLng?)>[];
    void collect(Object place, List<VisitDate> visits, List<String> countries, double lat, double lon) {
      if (visits.isEmpty) return;
      final iso = countries.isEmpty ? null : places.country(countries.first)?.isoA2.toUpperCase();
      final at = lat == 0 && lon == 0 || lat.abs() > 90 || lon.abs() > 180 ? null : LatLng(lat, lon);
      for (final (i, v) in visits.indexed) {
        all.add((place, i, v, iso, at));
      }
    }

    for (final l in landmarks) {
      collect(l, l.visitDates, l.countriesIsoA3, l.latitude, l.longitude);
    }
    for (final s in sites) {
      collect(s, s.visitDates, s.countriesIsoA3, s.latitude, s.longitude);
    }

    final byDay = groupBy(all, (p) => switch (_dateOf(p.$3)) { final d? => dayId(d), null => 0 });
    byDay.forEach((id, there) {
      final date = id == 0 ? null : DateTime(id ~/ 10000, id ~/ 100 % 100, id % 100);
      final away = date == null ? const <String>{} : _countriesOn(date);
      final stops = date == null ? const <LatLng>[] : _stopsOn(date);
      final points = [for (final p in there) ?p.$5];
      final oneOuting = there.length <= _mostPlacesADay && points.every((p) => _within(points.first, p, 400));
      for (final p in there) {
        final (place, index, visit, iso, at) = p;
        final written = (visit.memo ?? '').trim().isNotEmpty || visit.photos.isNotEmpty;
        // Ticking places off saves today's date. Many at once, far from each
        // other or from where the traveller was, are no visits of that day.
        final real = date != null &&
            (written ||
                trusted.contains(id) ||
                iso != null && away.contains(iso) ||
                at != null && stops.any((s) => _within(s, at, 300)) ||
                oneOuting && (away.isEmpty || iso != null && iso == home));
        if (real) {
          final site = place is UnescoSite;
          if (site ? !showSites : !showSights) continue;
          _on(date).items.add(CalItem(
            site ? CalKind.unesco : CalKind.landmark,
            site ? place.displayName : (place as Landmark).name,
            place,
            subtitle: site ? place.city : (place as Landmark).city,
            note: (visit.memo ?? '').trim(),
            photos: visit.photos,
            iso: iso,
            index: index,
          ));
          continue;
        }
        if (date != null) ticked[id] = (ticked[id] ?? 0) + 1;
        if (at == null || visit.year != null && date == null) continue;
        // The one stay close enough to have been the visit.
        final stays = <(CalTrip, TripStop)>[
          for (final t in trips)
            for (final s in t.stops)
              if (s.point != null && s.arrival != null && _within(s.point!, at, 40)) (t, s),
        ];
        if (stays.length != 1 || matches.any((m) => identical(m.place, place))) continue;
        final (trip, stop) = stays.single;
        // Ticked off before the trip: it was another visit.
        if (date != null && date.isBefore(stop.arrival!)) continue;
        // The visit during that stay is written down already.
        final visits = place is Landmark ? place.visitDates : (place as UnescoSite).visitDates;
        if (visits.any((v) => switch (_dateOf(v)) { final d? => trip.covers(d), null => false })) continue;
        matches.add(PlaceMatch(place, index, trip, stop, stop.arrival!));
      }
    });
  }

  /// Countries the traveller was in on [day], home left out.
  Set<String> _countriesOn(DateTime day) {
    final all = <String>{};
    for (final t in trips) {
      if (!t.covers(day)) continue;
      final near = [
        for (final s in t.stops)
          if (s.arrival != null &&
              daysBetween(s.arrival!, day) >= -1 &&
              daysBetween(day, s.departure ?? s.arrival!) >= -1) ?s.iso,
      ];
      all.addAll(near.isEmpty ? t.flags : near);
    }
    return all;
  }

  List<LatLng> _stopsOn(DateTime day) => [
    for (final t in trips)
      if (t.covers(day))
        for (final s in t.stops) ?s.point,
  ];

  void _addMemos(List<CalendarMemoModel> memos, int untilYear) {
    for (final m in memos) {
      final parsed = DateTime.tryParse(m.date);
      if (parsed == null || !_sane(parsed)) continue;
      final first = dayOnly(parsed);
      final length = math.max(0, math.min(400, daysBetween(first, DateTime.tryParse(m.endDate ?? '') ?? first)));
      void put(DateTime start) {
        if (length > 0) {
          trips.add(CalTrip(id: 'memo|${m.id}|${start.year}', title: m.title ?? '', start: start, end: addDays(start, length), memo: m));
        }
        _on(start).items.add(CalItem(CalKind.memo, m.title ?? '', m,
            subtitle: m.place ?? '', time: m.time, note: m.content, photos: m.allPhotos));
      }

      put(first);
      if (!m.yearly) continue;
      for (var y = first.year + 1; y <= math.min(untilYear, 2100); y++) {
        final again = DateTime(y, first.month, first.day);
        // February 29 comes back only in leap years.
        if (again.day == first.day) put(again);
      }
    }
  }

  void _addStays() {
    for (final t in trips) {
      if (t.stops.isEmpty) continue;
      TripStop? last;
      var run = <CalDay>[];
      void close() {
        for (final (i, d) in run.indexed) {
          d.stay ??= CalStay(t, last!, i, run.length);
        }
        run = [];
      }

      for (var d = t.start; !d.isAfter(t.end); d = addDays(d, 1)) {
        final s = stopOn(t.stops, d);
        if (!identical(s, last)) {
          if (last != null) close();
          run = [];
          last = s;
        }
        if (s != null) run.add(_on(d));
      }
      if (last != null) close();
    }
  }

  /// The country of a day away from home.
  String? awayOn(DateTime d) {
    final day = this.day(d);
    if (day == null) return null;
    final iso = day.stay?.stop.iso ??
        day.trips.where((t) => t.flags.isNotEmpty).map((t) => t.flags.firstWhereOrNull((f) => f != home)).firstOrNull;
    return iso == home ? null : iso;
  }

  /// Figures of a year, or of one [month] of it. Days to come do not count.
  CalYear figures(int year, {int? month, DateTime? today}) {
    final f = CalYear();
    final now = dayId(today ?? DateTime.now());
    bool within(DateTime d) => d.year == year && (month == null || d.month == month);
    for (final e in days.entries) {
      final d = e.value.date;
      if (!within(d) || month == null && e.key > now) continue;
      final iso = awayOn(d);
      if (iso != null) {
        f.days++;
        f.countries[iso] = (f.countries[iso] ?? 0) + 1;
      }
      if (e.value.stay case final s? when s.stop.iso != home) f.cities.add(s.stop.name);
      for (final i in e.value.items) {
        if (i.kind == CalKind.flight && !(i.source as FlightLog).isCanceled) f.flights++;
        if (i.kind == CalKind.landmark || i.kind == CalKind.unesco) f.places++;
      }
    }
    f.trips = trips.where((t) => t.kind == CalKind.trip && within(t.start) && (month != null || dayId(t.start) <= now)).length;
    return f;
  }

  /// The same day in other years, the latest first.
  List<CalDay> onThisDay(DateTime day) => [
    for (final d in days.values)
      if (d.date.month == day.month && d.date.day == day.day && d.date.year < day.year &&
          (d.stay != null || d.items.any((i) => i.kind != CalKind.memo || !(i.source as CalendarMemoModel).yearly)))
        d,
  ]..sort((a, b) => b.date.compareTo(a.date));

  /// The next trip, plan or counted-down event, with today's if it is on.
  CalNext? next(DateTime today) {
    final day = dayOnly(today);
    final all = [
      for (final t in trips)
        if ((t.memo == null || t.memo!.countdown) && t.end.compareTo(day) >= 0) CalNext(t.start, t, null),
      for (final d in days.values)
        if (d.date.compareTo(day) >= 0)
          for (final i in d.items)
            if (i.source case final CalendarMemoModel m when m.countdown && m.endDate == null) CalNext(d.date, null, i),
    ]..sort((a, b) => a.day.compareTo(b.day));
    return all.firstOrNull;
  }

  (int, int) years(DateTime today) {
    var first = math.min(2010, today.year - 10), last = today.year + 10;
    for (final d in days.values) {
      first = math.min(first, d.date.year);
      last = math.max(last, d.date.year);
    }
    return (first, last);
  }
}

class CalNext {
  const CalNext(this.day, this.trip, this.item);
  final DateTime day;
  final CalTrip? trip;
  final CalItem? item;
}

/// "9:05 AM", "2026-05-03 09:05" and "0905" all read as "09:05".
String? clock(String? text) {
  final m = RegExp(r'(\d{1,2}):(\d{2})(?::\d{2})?\s*([AaPp])?').firstMatch(text ?? '') ??
      RegExp(r'^(\d{2})(\d{2})()$').firstMatch(text ?? '');
  if (m == null) return null;
  var h = int.parse(m[1]!);
  final half = m[3]?.toLowerCase();
  if (half == 'p' && h < 12) h += 12;
  if (half == 'a' && h == 12) h = 0;
  if (h > 23 || int.parse(m[2]!) > 59) return null;
  return '${'$h'.padLeft(2, '0')}:${m[2]}';
}

/// The days of the month's grid, whole weeks starting on [weekStart]
/// ([DateTime.monday]..[DateTime.sunday]).
List<DateTime> monthGrid(DateTime month, int weekStart) {
  final first = DateTime(month.year, month.month);
  final before = (first.weekday - weekStart) % 7;
  final length = DateTime(month.year, month.month + 1, 0).day;
  final weeks = ((before + length) / 7).ceil();
  return [for (var i = 0; i < weeks * 7; i++) addDays(first, i - before)];
}

/// ISO week number.
int weekNumber(DateTime d) {
  final thursday = addDays(d, 4 - d.weekday);
  return daysBetween(DateTime(thursday.year), thursday) ~/ 7 + 1;
}

/// Which line under its week each trip is drawn on; the same in every week.
Map<CalTrip, int> tripLanes(List<CalTrip> trips) {
  final lanes = <CalTrip, int>{}, ends = <DateTime>[];
  for (final t in trips) {
    var lane = ends.indexWhere((e) => e.isBefore(t.start));
    if (lane == -1) {
      lane = ends.length;
      ends.add(t.end);
    } else {
      ends[lane] = t.end;
    }
    lanes[t] = lane;
  }
  return lanes;
}
