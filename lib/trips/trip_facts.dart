import 'dart:convert';

import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/city_match.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:latlong2/latlong.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/trip_places.dart';

DateTime? _day(String? text) {
  final d = DateTime.tryParse((text ?? '').split(' ').first);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

/// The airport code in "ICN", "ICN Incheon Airport" or "Incheon (ICN)".
String? tripAirportCode(String text) {
  final found = RegExp(r'^([A-Z]{3})\b|\(([A-Z]{3})\)').firstMatch(text.trim());
  return found?.group(1) ?? found?.group(2);
}

/// Whole days from [a] to [b], unaffected by summer time.
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

class TripStop {
  final String name;
  final String? iso;
  final LatLng? point;
  final DateTime? arrival, departure;

  /// Only on the way; null while the traveller has not said.
  final bool? transit;

  const TripStop({
    required this.name,
    this.iso,
    this.point,
    this.arrival,
    this.departure,
    this.transit,
  });

  int? get nights => arrival == null || departure == null
      ? null
      : daysBetween(arrival!, departure!);
}

/// Where cities and countries are. Built once per loaded list.
class PlaceIndex {
  PlaceIndex(List<City> cities, List<Country> countries) : _all = cities {
    for (final c in countries) {
      _byIso[c.isoA2.toUpperCase()] = c;
      _byIso[c.isoA3.toUpperCase()] = c;
      _byName[c.name.toLowerCase()] = c;
    }
    for (final c in cities) {
      (_cities[c.name.toLowerCase()] ??= []).add(c);
    }
    spots = [for (final p in TripPlaces.all) p.inCountry(country(p.countryIsoA2)?.name ?? TripPlace.territories[p.countryIsoA2] ?? '')];
    for (final p in spots) {
      _spots['${p.name.toLowerCase()}|${p.countryIsoA2}'] = p;
    }
  }

  static PlaceIndex? _last;

  /// The three-letter code of a country, once the places are loaded.
  static String? iso3(String? iso) => _last?.country(iso)?.isoA3.toUpperCase();
  static List<City>? _lastCities;
  static int _lastCount = -1, _lastCountries = -1;

  static PlaceIndex of(List<City> cities, List<Country> countries) {
    if (_last == null ||
        !identical(_lastCities, cities) ||
        _lastCount != cities.length ||
        _lastCountries != countries.length) {
      _last = PlaceIndex(cities, countries);
      _lastCities = cities;
      _lastCount = cities.length;
      _lastCountries = countries.length;
    }
    return _last!;
  }

  final _byIso = <String, Country>{};
  final _byName = <String, Country>{};
  final _cities = <String, List<City>>{};
  final _spots = <String, TripPlace>{};

  /// Places that are no cities but can be stops of a trip, such as Petra.
  late final List<TripPlace> spots;
  final _centres = <String, LatLng?>{};

  Country? country(String? code) => _byIso[code?.toUpperCase()];
  Country? countryNamed(String name) => _byName[name.toLowerCase()];

  late final _matcher = CityMatcher(_all, spots, (iso) => country(iso)?.name);
  final List<City> _all;

  /// The places last asked for, once a screen has loaded them.
  static PlaceIndex? get last => _last;

  /// The city called [name], or the [TripPlace] of that name in [iso]. Other
  /// names and slips of the pen are found too; [near] is where it should be,
  /// for cities that share a name.
  City? city(String name, [String? iso, LatLng? near]) {
    iso = country(iso)?.isoA2.toUpperCase() ?? iso?.toUpperCase();
    if (near == null) {
      if (_named(name, iso) case final c?) return c;
    }
    return _matcher.find(name.trim(), iso, near: near);
  }

  /// The other cities of the same name in the same country.
  List<City> namesakes(City city) => _namesakes.putIfAbsent('${cityLabel(city.name)}|${city.countryIsoA2}', () => [
    for (final c in _all)
      if (c.countryIsoA2 == city.countryIsoA2 && cityLabel(c.name) == cityLabel(city.name)) c,
  ]);
  final _namesakes = <String, List<City>>{};

  City? _named(String name, String? iso) {
    if (iso != null && _spots.isNotEmpty) {
      final spot = _spots['${name.trim().toLowerCase()}|${(country(iso)?.isoA2 ?? iso).toUpperCase()}'];
      if (spot != null) return spot;
    }
    final found = _cities[cityKeyNow(name.trim()).toLowerCase()];
    if (found == null) return null;
    if (iso != null) {
      final there = found.where((c) =>
          c.countryIsoA2.toUpperCase() == iso ||
          country(iso)?.name == c.country);
      if (there.isNotEmpty) return there.first;
      return null;
    }
    return found.reduce((a, b) => b.population > a.population ? b : a);
  }

  static final _code = RegExp(r'\(([A-Za-z]{2,3})\)');

  String? iso(String text) =>
      (country(_code.firstMatch(text)?.group(1)) ?? countryNamed(text.replaceAll(_code, '').trim()))?.isoA2.toUpperCase();

  /// The name, country and city meant by [written] in the [group] of a
  /// country, as the AI and the builder save them.
  (String, String?, City?) stay(String group, String written) {
    final parts = written.split('|');
    final own = parts.length > 1 ? country(parts[1].trim())?.isoA2.toUpperCase() : null;
    final wanted = own ?? iso(group) ?? iso(written);
    // Cities that share a name are "Portland" and "Portland(1)" in the app:
    // that number is part of the name. Anything else in brackets is not.
    final plain = parts.first.trim();
    final name = RegExp(r'\(\d+\)$').hasMatch(plain) ? plain : plain.replaceAll(RegExp(r'\s*\([^)]*\)$'), '').trim();
    // A territory the app does not list as a country, such as Réunion, is
    // still written behind the name of a place.
    final code = wanted ?? _code.firstMatch(group)?.group(1)?.toUpperCase();
    final found = name.isEmpty ? null : _spots['${name.toLowerCase()}|$code'] ?? city(name, wanted);
    return (name, wanted ?? found?.countryIsoA2.toUpperCase(), found);
  }

  /// The middle of the country's largest piece of land.
  LatLng? centre(String iso) => _centres.putIfAbsent(iso, () {
    final land = country(iso)?.polygonsData;
    List<LatLng>? biggest;
    var size = 0.0;
    for (final piece in land ?? const <List<List<LatLng>>>[]) {
      if (piece.isEmpty || piece.first.length < 3) continue;
      var a = 0.0;
      final ring = piece.first;
      for (var i = 0; i < ring.length; i++) {
        final p = ring[i], q = ring[(i + 1) % ring.length];
        a += p.longitude * q.latitude - q.longitude * p.latitude;
      }
      if (a.abs() > size) {
        size = a.abs();
        biggest = ring;
      }
    }
    if (biggest == null) return null;
    var la = 0.0, lo = 0.0;
    for (final p in biggest) {
      la += p.latitude;
      lo += p.longitude;
    }
    return LatLng(la / biggest.length, lo / biggest.length);
  });
}

/// Everything the trip screens show about one log, worked out in one place.
class TripFacts {
  final DateTime? start, end;
  final List<String> flags;

  /// The places visited.
  final List<TripStop> stops;
  final double km;
  final List<TripStop>? _route;

  /// The [stops] and, between them, the cities only passed through.
  List<TripStop> get route => _route ?? stops;

  const TripFacts({
    required this.start,
    required this.end,
    required this.flags,
    required this.stops,
    required this.km,
    List<TripStop>? route,
  }) : _route = route;

  int? get days => start == null || end == null ? null : daysBetween(start!, end!) + 1;

  /// Stops that can be drawn.
  List<TripStop> get mapped => [for (final s in stops) if (s.point != null) s];

  factory TripFacts.of(TripLogEntry entry, PlaceIndex places) {
    final summary = entry.summary ?? AiSummary();
    var stops = <TripStop>[];
    for (final group in summary.cities) {
      for (final c in group.cities) {
        final (name, iso, city) = places.stay(group.countryName, c.name);
        if (name.isEmpty) continue;
        stops.add(TripStop(
          name: name,
          iso: iso,
          point: city == null ? null : LatLng(city.latitude, city.longitude),
          arrival: _day(c.arrivalDate),
          departure: _day(c.departureDate),
          transit: c.transit,
        ));
      }
    }
    // Where the notes only say the trip set out from, unless home is given. A
    // city without a day of arrival was left there, not gone to.
    final home = entry.home;
    final set = home != null ? null : _place(summary.startLocation, places);
    final came = home != null ? null : _place(summary.endLocation, places);
    bool only(TripStop s, ({String name, String? iso})? place) =>
        place != null && plainName(s.name) == plainName(place.name) && (place.iso == null || s.iso == null || s.iso == place.iso);
    if (stops.length > 1 && stops.first.arrival == null && stops.first.departure != null && only(stops.first, set)) {
      stops.removeAt(0);
    }
    if (stops.length > 1 && set != null && set == came && stops.last.departure == null && stops.last.arrival != null && only(stops.last, came)) {
      stops.removeLast();
    }
    if (stops.length > 1 && stops.every((s) => s.arrival != null)) {
      final order = {for (var i = 0; i < stops.length; i++) stops[i]: i};
      stops.sort((a, b) {
        var by = a.arrival!.compareTo(b.arrival!);
        if (by == 0) by = (a.departure ?? a.arrival!).compareTo(b.departure ?? b.arrival!);
        return by != 0 ? by : order[a]!.compareTo(order[b]!);
      });
    }

    // Home is where the trip starts and ends, not a place it went to.
    bool isHome(TripStop s, TripHome? home) =>
        home != null &&
        s.name.toLowerCase() == home.city.toLowerCase() &&
        (home.iso == null || s.iso == null || s.iso == home.iso!.toUpperCase());
    if (stops.length > 1 && isHome(stops.first, home?.from)) stops.removeAt(0);
    if (stops.length > 1 && isHome(stops.last, home?.to)) stops.removeLast();
    // A city changed planes in is on the way, not visited. A trip of nothing
    // but such cities went to them after all.
    final route = stops;
    if (route.any((s) => s.transit != true)) stops = [for (final s in route) if (s.transit != true) s];
    // Nor are their countries, unless another stop is in them.
    final passed = {
      ?home?.iso?.toUpperCase(),
      ?home?.back?.iso?.toUpperCase(),
      ?set?.iso,
      ?came?.iso,
      for (final s in route) if (s.transit == true) ?s.iso,
    };
    bool abroad(String? iso) => !passed.contains(iso) || stops.isEmpty || stops.any((s) => s.iso == iso);

    // Kept flags too lose the countries of home, which came with the trip
    // before its ends were known.
    final ends = {?home?.iso?.toUpperCase(), ?home?.back?.iso?.toUpperCase()};
    List<String>? kept = entry.flags;
    if (kept != null && ends.isNotEmpty) {
      final went = {for (final s in stops) ?s.iso?.toUpperCase(), for (final d in summary.dayTrips) ?d.iso?.toUpperCase()};
      final rest = [for (final f in kept) if (!ends.contains(f.toUpperCase()) || went.contains(f.toUpperCase())) f];
      if (rest.isNotEmpty) kept = rest;
    }
    final flags = kept ??
        <String>{
          for (final s in stops) ?s.iso,
          for (final c in summary.countries)
            if (places.iso(c.name) case final iso? when abroad(iso)) iso,
          for (final d in summary.dayTrips) ?d.iso?.toUpperCase(),
        }.toList();

    if (stops.isEmpty) {
      // Only countries are known: show those.
      stops = [
        for (final code in flags)
          if (places.country(code) case final c?)
            TripStop(name: c.name, iso: code, point: places.centre(code)),
      ];
    }

    final dates = <DateTime>[
      for (final s in route) ...[?s.arrival, ?s.departure],
      for (final c in summary.countries)
        if (abroad(places.iso(c.name))) ..._countryDates(c),
      for (final d in summary.dayTrips) ?_day(d.date),
      for (final a in summary.flights)
        for (final f in a.flights) ?_day(f.flightDate),
      for (final t in summary.trains) ?_day(t.date),
      for (final b in summary.buses) ?_day(b.date),
      for (final f in summary.ferries) ?_day(f.date),
      for (final c in summary.cars) ?_day(c.date),
    ]..sort();
    final start = entry.startDate ?? dates.firstOrNull;
    final end = entry.endDate ?? (entry.startDate != null ? entry.startDate : dates.lastOrNull);

    var km = 0.0;
    final points = [for (final s in stops) ?s.point];
    for (var i = 1; i < points.length; i++) {
      km += const Distance().as(LengthUnit.Kilometer, points[i - 1], points[i]);
    }
    return TripFacts(start: start, end: end, flags: flags, stops: stops, km: km, route: route.isEmpty ? null : route);
  }

  /// The countries the notes say the trip set out from and came back to, when
  /// home is not given.
  static Set<String> writtenEnds(TripLogEntry entry, PlaceIndex places) => entry.home != null
      ? const {}
      : {?_place(entry.summary?.startLocation, places)?.iso, ?_place(entry.summary?.endLocation, places)?.iso};

  /// What "ICN", "ICN Incheon Airport", "Incheon (ICN)" or "Seoul" stands for.
  static ({String name, String? iso})? _place(String? text, PlaceIndex places) {
    final name = text?.trim() ?? '';
    if (name.isEmpty || name == 'N/A' || name.startsWith('Unknown')) return null;
    final code = tripAirportCode(name);
    if (code != null) {
      if (Airport.countryOf(code) case final iso?) return (name: code, iso: iso);
    }
    final city = places.city(name);
    return (name: city?.name ?? name, iso: city?.countryIsoA2.toUpperCase());
  }

  static List<DateTime> _countryDates(CountryLog c) {
    final from = _day(c.arrivalDate);
    if (from == null) return const [];
    final days = int.tryParse(RegExp(r'(\d+)\s*d').firstMatch(c.duration)?.group(1) ?? '');
    return [from, if (days != null && days > 1) DateTime(from.year, from.month, from.day + days - 1)];
  }
}

/// Whether the cities or flights differ, which is what an itinerary is made of.
bool changesItinerary(AiSummary before, AiSummary after) {
  String parts(AiSummary s) {
    final map = s.toMap();
    // A city on the way is in the plan all the same.
    return jsonEncode([map['cities'], map['flights']]).replaceAll(RegExp(r',"transit":(true|false)'), '');
  }

  return parts(before) != parts(after);
}

/// A day-by-day plan in the format the itinerary view reads, without the AI.
/// A trip without dates is its places in order, on one page.
String itineraryFromSummary(AiSummary summary) {
  final days = <DateTime, List<String>>{};
  void add(DateTime? day, String line) {
    if (day != null) (days[day] ??= []).add(line);
  }

  for (final a in summary.flights) {
    for (final f in a.flights) {
      add(_day(f.flightDate), '✈️ ${f.flightNumber} ${f.origin} → ${f.destination}'.replaceAll('  ', ' '));
    }
  }
  for (final group in summary.cities) {
    for (final CityVisitDetail c in group.cities) {
      final from = _day(c.arrivalDate), to = _day(c.departureDate);
      if (from == null) continue;
      final nights = to == null ? 0 : daysBetween(from, to);
      for (var i = 0; i <= nights && i < 60; i++) {
        final day = DateTime(from.year, from.month, from.day + i);
        // The day of moving on belongs to the next stop.
        if (i == nights && i > 0 && _arrivesElsewhere(summary, c, day)) break;
        add(day, '${i == 0 ? '🛬' : '⛰️'} ${cityLabel(c.name)}');
      }
    }
  }
  if (days.isNotEmpty) {
    for (final l in summary.landmarks) {
      add(_day(l.visitDate), '🏛️ ${l.name}');
    }
  } else {
    final cities = [
      for (final group in summary.cities)
        for (final c in group.cities) cityLabel(c.name.split('|').first.trim()),
    ];
    final countries = [
      for (final c in summary.countries) c.name.replaceAll(RegExp(r'\s*\([^)]*\)$'), '').trim(),
    ];
    return [for (final name in cities.isEmpty ? countries : cities) if (name.isNotEmpty) '📍 $name'].join('\n');
  }
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return [
    for (final day in days.keys.toList()..sort()) ...[
      '📅 ${day.toIso8601String().substring(0, 10)} (${names[day.weekday - 1]})',
      ...days[day]!,
      '',
    ],
  ].join('\n');
}

bool _arrivesElsewhere(AiSummary summary, CityVisitDetail from, DateTime day) =>
    summary.cities.any((g) => g.cities.any((c) => !identical(c, from) && _day(c.arrivalDate) == day));
