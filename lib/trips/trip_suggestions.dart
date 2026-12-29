import 'dart:convert';

import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_landmarks.dart';
import 'package:latlong2/latlong.dart' show Distance, LatLng, LengthUnit;
import 'package:uuid/uuid.dart';

/// One saved visit with a date: a country, or a city in it.
class VisitSpan {
  final String iso;
  final String? city;
  final DateTime start, end;
  final String title, memo;
  final List<String> photos;

  const VisitSpan({
    required this.iso,
    this.city,
    required this.start,
    required this.end,
    this.title = '',
    this.memo = '',
    this.photos = const [],
  });
}

/// A trip pieced together from visits the traveller already saved.
class TripSuggestion {
  final DateTime start, end;
  final List<VisitSpan> visits;
  const TripSuggestion(this.start, this.end, this.visits);

  /// Countries in the order they were reached.
  List<String> get countries => {for (final v in visits) v.iso}.toList();
  List<VisitSpan> get cities => [for (final v in visits) if (v.city != null) v];
  List<String> get photos => {for (final v in visits) ...v.photos}.toList();

  String get key =>
      '${start.toIso8601String().substring(0, 10)}|${(countries..sort()).join(',')}';
}

/// Longer stays are living somewhere, not a trip.
const _longestVisit = 90;

/// Visits this few days apart belong to the same trip: people often leave out
/// a stop or a travel day.
const _gap = 3;

/// All dated visits. [isoOf] turns a country name, [cityIso] a city name into
/// its two-letter code.
List<VisitSpan> collectVisits({
  required Map<String, VisitDetails> countries,
  required Map<String, CityVisitDetail> cities,
  required String? Function(String country) isoOf,
  required String? Function(String city) cityIso,
  String? homeIso,
}) {
  final spans = <VisitSpan>[];
  void add(DateRange r, String iso, String? city) {
    final from = r.arrival;
    if (from == null || r.isLayover || r.isTransfer) return;
    final start = DateTime(from.year, from.month, from.day);
    var to = r.departure ?? DateTime(start.year, start.month, start.day + (r.userDefinedDuration ?? 1) - 1);
    to = DateTime(to.year, to.month, to.day);
    if (to.isBefore(start)) to = start;
    if (daysBetween(start, to) > _longestVisit) return;
    spans.add(VisitSpan(
      iso: iso, city: city, start: start, end: to,
      title: r.title.trim(), memo: r.memo.trim(), photos: r.photos,
    ));
  }

  for (final e in countries.entries) {
    final iso = isoOf(e.key)?.toUpperCase();
    // "Home" as a whole is no trip; a dated city at home can be one.
    if (iso == null || !e.value.isVisited || iso == homeIso) continue;
    for (final r in e.value.visitDateRanges) {
      add(r, iso, null);
    }
  }
  for (final e in cities.entries) {
    if (e.value.isHome || e.value.hasLived) continue;
    final iso = cityIso(e.key)?.toUpperCase();
    if (iso == null) continue;
    for (final r in e.value.visitDateRanges) {
      add(r, iso, e.key);
    }
  }
  return spans;
}

/// Groups visits into trips, newest first, leaving out the ones already logged
/// ([taken]) or dismissed ([hidden] holds [TripSuggestion.key]s).
List<TripSuggestion> suggestTrips(
  List<VisitSpan> visits, {
  DateTime? today,
  Iterable<TripFacts> taken = const [],
  Set<String> hidden = const {},
}) {
  final ref = today ?? DateTime.now();
  final cutoff = DateTime(ref.year, ref.month, ref.day);
  final sorted = [for (final v in visits) if (!v.start.isAfter(cutoff)) v]
    ..sort((a, b) {
      final by = a.start.compareTo(b.start);
      if (by != 0) return by;
      // The country before its cities.
      return (a.city == null ? 0 : 1) - (b.city == null ? 0 : 1);
    });
  final trips = <TripSuggestion>[];
  var group = <VisitSpan>[];
  DateTime? end;
  void close() {
    if (group.isEmpty) return;
    trips.add(TripSuggestion(group.first.start, end!, group));
    group = [];
    end = null;
  }

  for (final v in sorted) {
    if (end != null && daysBetween(end!, v.start) > _gap) close();
    group.add(v);
    if (end == null || v.end.isAfter(end!)) end = v.end;
  }
  close();

  final result = [
    for (final t in trips)
      if (!hidden.contains(t.key) &&
          !taken.any((f) =>
              f.start != null &&
              !f.start!.isAfter(t.end) &&
              !(f.end ?? f.start!).isBefore(t.start) &&
              (f.flags.isEmpty || f.flags.any(t.countries.contains))))
        t,
  ];
  return result..sort((a, b) => b.start.compareTo(a.start));
}

/// The stay a one-day visit was a day trip from: nights in another city around
/// that day. On the first or last day only when no other stay begins or ends
/// then, as that would be moving on.
VisitSpan? _baseOf(VisitSpan day, List<VisitSpan> cities) {
  if (day.start != day.end) return null;
  final stays = [
    for (final s in cities)
      if (s.city != day.city && s.end.isAfter(s.start) && !s.start.isAfter(day.start) && !s.end.isBefore(day.start)) s,
  ];
  return stays.where((s) => s.start.isBefore(day.start) && s.end.isAfter(day.start)).firstOrNull ??
      (stays.length == 1 ? stays.single : null);
}

/// The dated visits to sights during [trip], with their notes and photos.
List<AiLandmarkLog> _sightsOf(TripSuggestion trip, PlaceIndex places, Iterable<Landmark>? all) {
  final cities = [
    for (final v in trip.cities)
      if (places.city(v.city!, v.iso) case final c?) (v, LatLng(c.latitude, c.longitude)),
  ];
  final iso3 = {for (final iso in trip.countries) ?places.country(iso)?.isoA3.toUpperCase()};
  final found = <(DateTime, AiLandmarkLog)>[];
  final near = all ?? {for (final (v, p) in cities) ...TripLandmarks.near(p, iso3: places.country(v.iso)?.isoA3, count: 1 << 30)};
  for (final l in near) {
    if (!l.countriesIsoA3.any(iso3.contains)) continue;
    for (final d in l.visitDates) {
      if (d.year == null || d.month == null || d.day == null) continue;
      final day = DateTime(d.year!, d.month!, d.day!);
      if (day.isBefore(trip.start) || day.isAfter(trip.end)) continue;
      String? city;
      var best = 60.0;
      for (final (v, p) in cities) {
        if (day.isBefore(v.start) || day.isAfter(v.end)) continue;
        final km = const Distance().as(LengthUnit.Meter, p, LatLng(l.latitude, l.longitude)) / 1000;
        if (km < best) (best, city) = (km, v.city);
      }
      found.add((day, AiLandmarkLog(name: l.name, visitDate: _iso8601(day), city: city, note: d.memo?.trim() ?? '', photos: [...d.photos])));
    }
  }
  found.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.name.compareTo(b.$2.name));
  return [for (final f in found) f.$2];
}

String _iso8601(DateTime d) => d.toIso8601String().substring(0, 10);

/// Turns a suggestion into a finished trip log: no typing and no AI. Without
/// [sights], those in and near the cities are looked through.
TripLogEntry tripFromVisits(
  TripSuggestion trip, {
  required String title,
  required PlaceIndex places,
  Iterable<FlightLog> flights = const [],
  Iterable<Landmark>? sights,
}) {
  final outings = <VisitSpan, VisitSpan>{
    for (final v in trip.cities) v: ?_baseOf(v, trip.cities),
  };
  final summaryCountries = <CountryLog>[], groups = <CitiesInCountry>[];
  for (final iso in trip.countries) {
    final country = places.country(iso);
    if (country == null) continue;
    final there = trip.visits.where((v) => v.iso == iso).toList();
    final from = there.map((v) => v.start).reduce((a, b) => a.isBefore(b) ? a : b);
    final to = there.map((v) => v.end).reduce((a, b) => a.isAfter(b) ? a : b);
    summaryCountries.add(CountryLog(
      name: '${country.name}(${country.isoA3})',
      arrivalDate: _iso8601(from),
      duration: '${daysBetween(from, to) + 1} days',
    ));
    final cities = there.where((v) => v.city != null && !outings.containsKey(v)).toList();
    if (cities.isNotEmpty) {
      groups.add(CitiesInCountry(countryName: '${country.name}($iso)', cities: [
        for (final v in cities)
          CityVisitDetail(
            name: v.city!,
            arrivalDate: _iso8601(v.start),
            departureDate: _iso8601(v.end),
            duration: '${daysBetween(v.start, v.end) * 24} hours',
          ),
      ]));
    }
  }

  final airlines = <String, List<FlightDetail>>{};
  for (final f in flights) {
    final day = DateTime.tryParse(f.date);
    if (day == null || f.isCanceled) continue;
    if (daysBetween(trip.start, day) < -1 || daysBetween(trip.end, day) > 1) continue;
    (airlines[f.airlineName ?? 'Unknown Airline'] ??= []).add(FlightDetail(
      flightNumber: f.flightNumber,
      origin: f.departureIata ?? '',
      destination: f.arrivalIata ?? '',
      flightDate: _iso8601(day),
      departureTime: f.scheduledDepartureTime,
      arrivalTime: f.scheduledArrivalTime,
      duration: f.duration,
    ));
  }

  final notes = [
    for (final v in trip.visits)
      if (v.city == null && v.memo.isNotEmpty) v.memo,
  ].join('\n\n');
  final stops = <String, TripStopNote>{};
  for (final v in trip.cities) {
    if (outings.containsKey(v)) continue;
    final old = stops[v.city!] ?? const TripStopNote();
    final note = TripStopNote(
      note: [old.note, v.memo].where((s) => s.isNotEmpty).join('\n\n'),
      photos: {...old.photos, ...v.photos}.toList(),
      cover: old.cover,
      lodgings: old.lodgings,
    );
    if (!note.isEmpty) stops[v.city!] = note;
  }

  return TripLogEntry(
    id: const Uuid().v4(),
    title: title,
    content: jsonEncode([{'insert': '$notes\n'}]),
    date: DateTime.now(),
    startDate: trip.start,
    endDate: trip.end,
    summary: AiSummary(
      countries: summaryCountries,
      cities: groups,
      flights: [
        for (final e in airlines.entries) AirlineLog(airlineName: e.key, flights: e.value),
      ],
      landmarks: _sightsOf(trip, places, sights),
      dayTrips: [
        for (final MapEntry(key: v, value: base) in outings.entries)
          DayTripLog(
            city: v.city!,
            iso: v.iso,
            date: _iso8601(v.start),
            base: base.city,
            note: v.memo,
            photos: v.photos,
          ),
      ],
    ),
    photos: {
      for (final v in trip.visits) if (v.city == null) ...v.photos,
    }.toList(),
    stops: stops,
    analysis: TripAnalysis.done,
    fromVisits: true,
  );
}
