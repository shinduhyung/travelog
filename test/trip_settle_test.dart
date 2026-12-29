// Logs saved by older versions are brought to the names of the city list, and a
// description is never half translated.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_settle.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/trip_places.dart';

TripLogEntry _trip(String land, List<(String, String, String)> cities, {Map<String, TripStopNote> stops = const {}, List<Map<String, dynamic>> dayTrips = const []}) =>
    TripLogEntry.fromMap({
      'id': 'x', 'title': 't', 'content': 'c', 'date': '2026-01-01',
      'summary': json.encode({
        'cities': [
          {
            'countryName': land,
            'cities': [for (final (n, a, d) in cities) {'name': n, 'arrivalDate': a, 'departureDate': d, 'duration': 'Unknown'}],
          },
        ],
        'dayTrips': dayTrips,
      }),
      'extra': json.encode({'analysis': 'done', 'stops': stops.map((k, v) => MapEntry(k, v.toMap()))}),
    });

List<String> _names(TripLogEntry e) => [for (final g in e.summary!.cities) for (final c in g.cities) c.name];

void main() {
  late PlaceIndex places;
  setUpAll(() {
    final list = CityListV2.parse(File('assets/city_v2/cities_v2.json').readAsStringSync());
    CityListV2.use(list);
    TripPlaces.use(File('assets/city_v2/trip_places.json').readAsStringSync());
    places = PlaceIndex([
      for (final c in list.cities)
        City(name: c.key, country: '', countryIsoA2: c.iso, continent: '', population: c.population, latitude: c.latitude, longitude: c.longitude),
    ], [
      for (final (iso, iso3, name) in const [('JP', 'JPN', 'Japan'), ('US', 'USA', 'United States')])
        Country(
          name: name, isoA2: iso, isoA3: iso3, populationEst: 0, gdpMd: 0, polygonsData: const [],
          area: 0, avgTemp: 0, avgPrecipitation: 0, islandCount: 0, coastlineLength: 0, lakeCount: 0,
          elevationHighest: 0, elevationAverage: 0, centroidLat: 0, northLat: 0, southLat: 0, capitalLat: 0,
          isTerritory: false, countryPopularity: 0,
        ),
    ]);
  });
  tearDownAll(() {
    CityListV2.use(null);
    TripPlaces.use(null);
  });

  test('a part of a city becomes the city, and its stay is joined', () {
    final old = _trip('Japan(JP)', [('Tokyo', '2026-03-16', '2026-03-20'), ('Shinjuku', '2026-03-20', '2026-03-22')],
        stops: {'Shinjuku': const TripStopNote(note: 'Neon'), 'Tokyo': const TripStopNote(note: 'Towers')});
    expect(old.settled, isFalse);
    final now = settleTrip(old, places);
    expect(_names(now), ['Tokyo']);
    final stay = now.summary!.cities.single.cities.single;
    expect((stay.arrivalDate, stay.departureDate), ('2026-03-16', '2026-03-22'));
    expect(now.stops.keys, ['Tokyo']);
    expect(now.stops['Tokyo']!.note, allOf(contains('Neon'), contains('Towers')));
    expect(now.settled, isTrue);
    expect(TripLogEntry.fromMap(now.toMap()).settled, isTrue);
    expect(identical(settleTrip(now, places), now), isTrue);
  });

  test('a city seen again later stays two stays', () {
    final now = settleTrip(_trip('Japan(JP)', [('Tokyo', '2026-03-16', '2026-03-18'), ('Kyoto', '2026-03-18', '2026-03-20'), ('Shibuya', '2026-03-20', '2026-03-22')]), places);
    expect(_names(now), ['Tokyo', 'Kyoto', 'Tokyo']);
  });

  test('of cities with one name, the one on the way is meant', () {
    final now = settleTrip(_trip('United States(US)', [
      ('Boston', '2026-09-20', '2026-09-22'), ('Portland', '2026-09-22', '2026-09-25'), ('Burlington', '2026-09-25', '2026-09-27'),
    ]), places);
    expect(_names(now)[1], 'Portland(1)');
    final west = settleTrip(_trip('United States(US)', [('Seattle', '2026-09-20', '2026-09-22'), ('Portland', '2026-09-22', '2026-09-25')]), places);
    expect(_names(west), ['Seattle', 'Portland']);
  });

  test('a district is no day trip out of its own city', () {
    final now = settleTrip(_trip('Japan(JP)', [('Tokyo', '2026-03-16', '2026-03-22')], dayTrips: [
      {'city': 'Shinjuku', 'iso': 'JP', 'date': '2026-03-17', 'base': 'Tokyo'},
      {'city': 'Kamakura', 'iso': 'JP', 'date': '2026-03-18', 'base': 'Tokyo'},
    ]), places);
    expect([for (final d in now.summary!.dayTrips) d.city], ['Kamakura']);
  });
}
