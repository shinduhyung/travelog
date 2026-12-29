// 페트라처럼 도시가 아닌 여행지: Trip Logs에서만 도시처럼 고르고, 도시 수에는 들어가지 않는지 본다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/trip_places.dart';

void main() {
  final list = CityListV2.parse(File('assets/city_v2/cities_v2.json').readAsStringSync());
  final raw = File('assets/city_v2/trip_places.json').readAsStringSync();
  final cities = [
    for (final c in list.cities)
      City(name: c.key, country: '', countryIsoA2: c.iso, continent: '', population: c.population,
          latitude: c.latitude, longitude: c.longitude),
  ];
  String same(String s) => s;
  Country country(String iso) => Country(
        name: 'Country $iso', isoA2: iso, isoA3: '${iso}X', populationEst: 0, gdpMd: 0, polygonsData: const [],
        area: 0, avgTemp: 0, avgPrecipitation: 0, islandCount: 0, coastlineLength: 0, lakeCount: 0,
        elevationHighest: 0, elevationAverage: 0, centroidLat: 0, northLat: 0, southLat: 0, capitalLat: 0,
        isTerritory: false, countryPopularity: 0,
      );
  // 앱의 나라 목록과 같은 코드. 레위니옹 같은 해외 영토는 여기에 없다.
  final countries = [
    for (final iso in {
      for (final f in (json.decode(File('assets/custom.geo.json').readAsStringSync()) as Map)['features'] as List)
        (f as Map)['properties']['iso_a2'] as String,
    })
      if (iso.length == 2) country(iso),
  ];

  tearDown(() {
    CityListV2.use(null);
    TripPlaces.use(null);
  });
  void on() {
    CityListV2.use(list);
    TripPlaces.use(raw);
  }

  test('꺼져 있으면 아무것도 달라지지 않는다', () {
    expect(TripPlaces.all, isEmpty);
    expect(PlaceIndex(cities, countries).spots, isEmpty);
    expect(PlaceIndex(cities, countries).city('Petra', 'JO'), isNull);
    expect(cityAliases('Wadi Musa'), isEmpty);
    expect(TripArt.city('Petra', iso: 'JO'), contains('ranked_cities%2Fpetra.jpg.jpg'));
  });

  test('Trip Logs에서 검색하면 여행지와 근처 도시가 함께 나온다', () {
    on();
    final watch = Stopwatch()..start();
    final places = PlaceIndex(cities, countries);
    final index = CityIndex(cities, same, spots: places.spots);
    print('색인 ${watch.elapsedMilliseconds}ms');
    final plain = CityIndex(cities, same);
    List<String> find(CityIndex i, String q) =>
        [for (final c in i.search(q, limit: 30)) '${c.name}|${c.countryIsoA2}'];
    for (final (q, place, city) in [
      ('petra', 'Petra|JO', 'Wadi Musa|JO'),
      ('machu picchu', 'Machu Picchu|PE', 'Aguas Calientes|PE'),
    ]) {
      final got = find(index, q);
      expect(got.first, place);
      expect(got, contains(city));
      final cityOnly = find(plain, q);
      expect(cityOnly, contains(city));
      expect(cityOnly, isNot(contains(place)));
    }
    expect(find(index, 'mach').take(5), contains('Machu Picchu|PE'));
    expect(find(index, 'leavenworth'), containsAll(['Leavenworth|US', 'Leavenworth, Washington|US']));
    expect(find(index, 'paris').first, 'Paris|FR');
    expect(cityNameContains('Wadi Musa', 'petra'), isTrue);
  });

  test('모든 여행지는 저장한 뒤 다시 읽어도 같은 자리에 있다', () {
    on();
    final places = PlaceIndex(cities, countries);
    for (final p in places.spots) {
      final (name, iso, found) = places.stay('(${p.countryIsoA2})', p.name);
      expect((name, iso, found), (p.name, p.countryIsoA2, same(p.name) == p.name ? p : null));
    }
    final reunion = places.spots.firstWhere((p) => p.countryIsoA2 == 'RE');
    final trip = planTrip(title: 'x', start: null, places: places, stops: [PlanStop.city(reunion, 'RE')]);
    final stop = TripFacts.of(trip, places).stops.single;
    expect((stop.name, stop.iso, stop.point != null), (reunion.name, 'RE', true));
    // 도시는 하나도 여행지로 바뀌지 않는다.
    expect([for (final c in cities) if (places.city(c.name, c.countryIsoA2) is TripPlace) c.name], isEmpty);
  });

  test('이름만 같은 다른 나라 도시의 그림을 쓰지 않는다', () {
    on();
    expect(TripArt.city('Petra', iso: 'JO'), contains('/trip_places%2Fjo_petra.jpg?'));
    expect(TripArt.city('Petra', iso: 'JO', thumb: true), contains('/square_trip_places%2Fjo_petra.jpg?'));
    expect(TripArt.city('Petra', iso: 'ES'), contains('ranked_cities'));
    final bare = TripPlaces.all.firstWhere((p) => p.file.isEmpty);
    expect(TripArt.city(bare.name, iso: bare.countryIsoA2), isNull);
  });

  test('여행에 넣으면 지도에 자리가 생긴다', () {
    on();
    final places = PlaceIndex(cities, countries);
    final petra = places.city('Petra', 'JO')!;
    final trip = planTrip(title: 'x', start: DateTime(2026, 5, 1), places: places, stops: [PlanStop.city(petra, 'JO')]);
    final stop = TripFacts.of(trip, places).stops.single;
    expect((stop.name, stop.iso, stop.point?.latitude), ('Petra', 'JO', petra.latitude));
    expect(TripPlaces.named('petra')?.countryIsoA2, 'JO');
    expect(trip, isA<TripLogEntry>());
  });
}
