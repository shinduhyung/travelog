import 'dart:convert';
import 'dart:math' as math;

import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/trip_places.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:uuid/uuid.dart';

/// A city in the trip builder and how long the traveller stayed.
class PlanStop {
  PlanStop({required this.name, required this.iso, this.point, this.nights = 2, this.transit});

  factory PlanStop.city(City city, String iso) =>
      PlanStop(name: city.name, iso: iso, point: LatLng(city.latitude, city.longitude));

  final String name;
  final String? iso;
  final LatLng? point;
  int nights;

  /// Only on the way; null while the traveller has not said.
  bool? transit;

  TripStop get asStop => TripStop(name: name, iso: iso, point: point, transit: transit);
}

DateTime _after(DateTime day, int days) => DateTime(day.year, day.month, day.day + days);

/// The stops of a saved trip, ready to be changed. A gap between two stops
/// counts as nights at the first, so the dates of the others stay put.
List<PlanStop> planStops(TripFacts facts) {
  final s = facts.route;
  return [
    for (var i = 0; i < s.length; i++)
      PlanStop(
        name: s[i].name,
        iso: s[i].iso,
        point: s[i].point,
        transit: s[i].transit,
        nights: (i + 1 < s.length && s[i].arrival != null && s[i + 1].arrival != null
                ? daysBetween(s[i].arrival!, s[i + 1].arrival!)
                : s[i].nights ?? 1)
            .clamp(0, 365),
      ),
  ];
}

/// Arrival and departure of every stop when the trip starts on [start].
List<TripStop> planDates(DateTime? start, List<PlanStop> stops) {
  var day = start;
  return [
    for (final s in stops)
      () {
        final from = day;
        if (from != null) day = _after(from, s.nights);
        return TripStop(name: s.name, iso: s.iso, point: s.point, arrival: from, departure: day, transit: s.transit);
      }(),
  ];
}

/// The trip made of [stops]. Whatever else [base] holds, such as flights,
/// sights, notes and photos, stays.
TripLogEntry planTrip({
  TripLogEntry? base,
  required String title,
  required DateTime? start,
  required List<PlanStop> stops,
  required PlaceIndex places,
}) {
  String text(DateTime? d) => d == null ? 'Unknown' : d.toIso8601String().substring(0, 10);
  final dated = planDates(start, stops);
  final countries = <CountryLog>[], groups = <CitiesInCountry>[];
  // What was saved about a stay, such as the time of arrival, stays with it.
  final saved = [
    for (final g in base?.summary?.cities ?? const <CitiesInCountry>[])
      for (final c in g.cities) (places.stay(g.countryName, c.name), c),
  ];
  final reuse = <int, CityVisitDetail>{};
  for (final sameDay in [true, false]) {
    for (final (i, s) in dated.indexed) {
      if (reuse.containsKey(i)) continue;
      final at = saved.indexWhere((o) =>
          o.$1.$1 == s.name && o.$1.$2 == s.iso && (!sameDay || o.$2.arrivalDate == text(s.arrival)));
      if (at >= 0) reuse[i] = saved.removeAt(at).$2;
    }
  }
  for (var i = 0; i < dated.length; i++) {
    final s = dated[i];
    final country = places.country(s.iso);
    final group = '${country?.name ?? ''}(${s.iso ?? ''})';
    final city = (reuse[i] ?? CityVisitDetail(name: s.name)).copyWith(
      name: s.name,
      arrivalDate: text(s.arrival),
      departureDate: text(s.departure),
      duration: s.arrival == null ? 'Unknown' : '${stops[i].nights * 24} hours',
      transit: s.transit,
    );
    // A country visited twice is listed twice: this keeps the order.
    if (groups.isNotEmpty && groups.last.countryName == group) {
      groups.last.cities.add(city);
    } else {
      groups.add(CitiesInCountry(countryName: group, cities: [city]));
    }
  }
  // Those only passed through are no countries of the trip.
  final visited = dated.any((s) => s.transit != true) ? [for (final s in dated) if (s.transit != true) s] : dated;
  for (final iso in {for (final s in visited) ?s.iso}) {
    final country = places.country(iso);
    if (country == null) continue;
    final there = visited.where((s) => s.iso == iso);
    final from = there.first.arrival, to = there.last.departure;
    countries.add(CountryLog(
      name: '${country.name}(${country.isoA3})',
      arrivalDate: text(from),
      duration: from == null || to == null ? 'Unknown' : '${daysBetween(from, to) + 1} days',
    ));
  }
  final old = base?.summary ?? AiSummary();
  // Countries the notes name without a city have no stop to stand for them.
  final was = base == null ? null : TripFacts.of(base, places);
  final had = {for (final s in was?.stops ?? const <TripStop>[]) ?s.iso};
  final now = {for (final s in visited) ?s.iso}, seen = {for (final s in was?.route ?? const <TripStop>[]) ?s.iso};
  final code = RegExp(r'\(([A-Za-z]{2,3})\)');
  if (old.cities.isNotEmpty) {
    for (final c in old.countries) {
      final iso = (places.country(code.firstMatch(c.name)?.group(1)) ??
              places.countryNamed(c.name.replaceAll(code, '').trim()))
          ?.isoA2.toUpperCase();
      if (iso != null && !had.contains(iso) && !seen.contains(iso) && !now.contains(iso)) countries.add(c);
    }
  }
  final summary = AiSummary(
    countries: countries,
    cities: groups,
    airports: old.airports,
    flights: old.flights,
    trains: old.trains,
    buses: old.buses,
    ferries: old.ferries,
    cars: old.cars,
    landmarks: old.landmarks,
    dayTrips: old.dayTrips,
    dayNotes: old.dayNotes,
    transitAirports: old.transitAirports,
    startLocation: old.startLocation,
    endLocation: old.endLocation,
    mapMarkers: old.mapMarkers,
    mapRoutes: old.mapRoutes,
  );
  // Days before the first stop and after the last one stay part of the trip.
  var from = start, end = dated.lastOrNull?.departure ?? start;
  if (was != null && start != null && end != null) {
    final arrived = was.route.firstOrNull?.arrival, left = was.route.lastOrNull?.departure;
    if (was.start != null && arrived != null) {
      from = _after(start, -math.max(0, daysBetween(was.start!, arrived)));
    }
    if (was.end != null && left != null) {
      end = _after(end, math.max(0, daysBetween(left, was.end!)));
    } else if (was.start != null && was.end != null) {
      // The stops had no dates of their own: the trip keeps its length.
      final whole = _after(start, daysBetween(was.start!, was.end!));
      if (whole.isAfter(end)) end = whole;
    }
  }
  if (base == null) {
    return TripLogEntry(
      id: const Uuid().v4(),
      title: title,
      content: jsonEncode([{'insert': '\n'}]),
      date: DateTime.now(),
      startDate: start,
      endDate: end,
      summary: summary,
      found: AiSummary(),
      analysis: TripAnalysis.done,
      summaryEdited: true,
    );
  }
  return base.copyWith(
    title: title,
    summary: summary,
    found: base.found ?? AiSummary(),
    startDate: () => from,
    endDate: () => end,
    // Flags picked by hand stay, but follow the cities.
    flags: () => base.flags == null
        ? null
        : {
            for (final f in base.flags!) if (now.contains(f.toUpperCase()) || !had.contains(f.toUpperCase())) f,
            ...now.difference(had),
          }.toList(),
    analysis: TripAnalysis.done,
    summaryEdited: true,
    generatedItinerary: () => base.itineraryEdited ? base.generatedItinerary : null,
  );
}

/// Every city with its names ready to search: working them out takes a while,
/// so it is done once and not on every letter.
class CityIndex {
  /// With [spots], places such as Petra are found too.
  CityIndex(List<City> cities, String Function(String) translate, {List<TripPlace> spots = const []})
      : _rows = [
          for (final c in cities) (c, _names(c.name, translate), {for (final a in cityAliases(c.name)) plainName(a)}),
          for (final p in spots) (p, _names(p.name, translate), {for (final a in p.aliases) plainName(a)}),
        ];

  static Set<String> _names(String name, String Function(String) translate) {
    final label = cityListV2Active ? cityLabel(name) : name;
    return {plainName(name), for (final n in {label, translate(name), translate(label)}) if (n != name) plainName(n)};
  }

  final List<(City, Set<String>, Set<String>)> _rows;

  /// Cities whose name, or its translation, has [query]; the likeliest first.
  List<City> search(String query, {int limit = 8}) => _search(_rows, query, limit);
}

int _weight(City c) => c is TripPlace ? c.weight : c.population;

List<City> searchCities(List<City> cities, String query, String Function(String) translate, {int limit = 8}) =>
    CityIndex(cities, translate).search(query, limit: limit);

List<City> _search(List<(City, Set<String>, Set<String>)> rows, String query, int limit) {
  final q = plainName(query);
  if (q.isEmpty) return const [];
  final found = <(int, City)>[];
  for (final (c, names, aliases) in rows) {
    final rank = names.contains(q)
        ? 0
        : aliases.contains(q)
        ? 1
        : names.any((n) => n.startsWith(q))
        ? 2
        : aliases.any((n) => n.startsWith(q))
        ? 3
        : names.any((n) => n.contains(' $q'))
        ? 4
        : q.length > 2 && names.any((n) => n.contains(q))
        ? 5
        : -1;
    if (rank >= 0) found.add((rank, c));
  }
  found.sort((a, b) {
    final r = a.$1.compareTo(b.$1);
    return r != 0 ? r : _weight(b.$2).compareTo(_weight(a.$2));
  });
  return [for (final f in found.take(limit)) f.$2];
}
