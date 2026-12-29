import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/city_match.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:latlong2/latlong.dart';

/// Brings a log saved by an older version to the names of the city list, once:
/// their pictures and stickers are found by them, and a part of a city, such as
/// Shinjuku, is no city of its own. New logs are written that way already.
TripLogEntry settleTrip(TripLogEntry entry, PlaceIndex places) {
  if (entry.settled) return entry;
  final summary = entry.summary;
  if (summary == null) return entry.copyWith(settled: true);
  final at = _twins(summary, places);
  String now(String name) => _cityNow(summary, name, places, at) ?? name;
  final stops = <String, TripStopNote>{};
  entry.stops.forEach((name, note) {
    final key = now(name);
    stops[key] = stops[key] == null ? note : mergeStopNotes(stops[key]!, note);
  });
  return entry.copyWith(
    summary: settleCities(summary, places, at),
    found: entry.found == null ? null : settleCities(entry.found!, places, at),
    stops: stops,
    settled: true,
  );
}

String? _cityNow(AiSummary summary, String name, PlaceIndex places, Map<String, LatLng> at) {
  for (final g in summary.cities) {
    for (final c in g.cities) {
      final (stop, iso, _) = places.stay(g.countryName, c.name);
      if (stop == name) return places.city(name, iso, at[cityAt(name, iso)])?.name;
    }
  }
  for (final d in summary.dayTrips) {
    if (d.city == name) return places.city(name, d.iso, at[cityAt(name, d.iso)])?.name;
  }
  return null;
}

TripStopNote mergeStopNotes(TripStopNote a, TripStopNote b) => TripStopNote(
  note: [a.note, b.note].where((n) => n.trim().isNotEmpty).join('\n'),
  photos: {...a.photos, ...b.photos}.toList(),
  cover: a.cover ?? b.cover,
  lodgings: {...a.lodgings, ...b.lodgings}.toList(),
);

const _distance = Distance();

/// Where the cities are that share their name with another of the country: the
/// one on the way. Portland between Boston and Burlington is the one in Maine.
Map<String, LatLng> _twins(AiSummary summary, PlaceIndex places) {
  LatLng at(City c) => LatLng(c.latitude, c.longitude);
  double km(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b) / 1000;
  final all = [
    for (final g in summary.cities)
      for (final c in g.cities)
        if (places.stay(g.countryName, c.name) case (final name, final iso, final city?)) (name: name, iso: iso, city: city),
    for (final d in summary.dayTrips)
      if (places.city(d.city, d.iso) case final city?) (name: d.city, iso: d.iso, city: city),
  ];
  final sure = [for (final s in all) if (!CityListV2.isShared(s.city.name)) at(s.city)];
  final out = <String, LatLng>{};
  // The largest first: what it is called settles which of the smaller ones are
  // meant, also when every city of the trip has a namesake.
  final shared = [for (final s in all) if (CityListV2.isShared(s.city.name)) s]
    ..sort((a, b) => b.city.population.compareTo(a.city.population));
  for (final s in shared) {
    if (sure.isEmpty || s.name != cityLabel(s.city.name)) {
      sure.add(at(s.city));
      continue;
    }
    double off(City c) => [for (final p in sure) km(at(c), p)].reduce((a, b) => a < b ? a : b);
    var best = s.city;
    for (final c in places.namesakes(s.city)) {
      if (off(c) < off(best)) best = c;
    }
    // Only where the larger one is far out of the way.
    if (best.name != s.city.name && off(s.city) > 600 && off(best) < 300) {
      out[cityAt(s.name, s.iso)] = at(best);
    } else {
      best = s.city;
    }
    sure.add(at(best));
  }
  return out;
}

/// Two stays in a row that turned out to be in one city are one.
List<CityVisitDetail> joinStays(List<(CityVisitDetail, bool renamed)> stays) {
  final out = <(CityVisitDetail, bool)>[];
  DateTime? day(String text) => DateTime.tryParse(text.split(' ').first);
  for (final (c, renamed) in stays) {
    if (out.lastOrNull case (final last, final was)? when (renamed || was) && last.name == c.name) {
      final from = day(last.arrivalDate), to = day(last.departureDate), a = day(c.arrivalDate), d = day(c.departureDate);
      final next = a ?? d, end = to ?? from;
      if (next == null || end == null || daysBetween(end, next) <= 1) {
        final first = from == null || a != null && a.isBefore(from), later = to == null || d != null && d.isAfter(to);
        out.last = (
          last.copyWith(
            arrivalDate: first && a != null ? c.arrivalDate : null,
            arrivalTime: first && a != null ? c.arrivalTime : null,
            departureDate: later && d != null ? c.departureDate : null,
            departureTime: later && d != null ? c.departureTime : null,
          ),
          true,
        );
        continue;
      }
    }
    out.add((c, renamed));
  }
  return [for (final (c, _) in out) c];
}
