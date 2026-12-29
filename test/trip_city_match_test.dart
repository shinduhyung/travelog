// The cities the AI writes down, found by other names and slips of the pen,
// and never mixed up with a city of the same name somewhere else.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:jidoapp/trips/city_match.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/trip_places.dart';
import 'package:latlong2/latlong.dart';

/// What is written, its country, and where that city is.
const _written = <(String, String, double, double)>[
  // Other names.
  ('NYC', 'US', 40.7, -74.0), ('New York', 'US', 40.7, -74.0), ('Saigon', 'VN', 10.8, 106.6), ('HCMC', 'VN', 10.8, 106.6),
  ('Bombay', 'IN', 19.1, 72.9), ('Calcutta', 'IN', 22.6, 88.4), ('Bangalore', 'IN', 13.0, 77.6), ('Madras', 'IN', 13.1, 80.3),
  ('New Delhi', 'IN', 28.6, 77.2), ('Peking', 'CN', 39.9, 116.4), ('Canton', 'CN', 23.1, 113.3), ('Kiev', 'UA', 50.4, 30.5),
  ('Rangoon', 'MM', 16.8, 96.2), ('Constantinople', 'TR', 41.0, 28.9), ('Brooklyn', 'US', 40.7, -73.9),
  ('Wien', 'AT', 48.2, 16.4), ('München', 'DE', 48.1, 11.6), ('Köln', 'DE', 50.9, 6.95), ('Cologne', 'DE', 50.9, 6.95),
  ('Nuremberg', 'DE', 49.45, 11.1), ('Firenze', 'IT', 43.8, 11.25), ('Venezia', 'IT', 45.4, 12.3), ('Napoli', 'IT', 40.85, 14.3),
  ('Milano', 'IT', 45.5, 9.2), ('Roma', 'IT', 41.9, 12.5), ('Torino', 'IT', 45.1, 7.7), ('Praha', 'CZ', 50.1, 14.4),
  ('Sevilla', 'ES', 37.4, -6.0), ('Lisboa', 'PT', 38.7, -9.1), ('Porto', 'PT', 41.15, -8.6), ('Oporto', 'PT', 41.15, -8.6),
  ('Warszawa', 'PL', 52.2, 21.0), ('Cracow', 'PL', 50.06, 19.9), ('Danzig', 'PL', 54.35, 18.65), ('Bruges', 'BE', 51.2, 3.2),
  ('Brugge', 'BE', 51.2, 3.2), ('Antwerpen', 'BE', 51.2, 4.4), ('Gent', 'BE', 51.05, 3.7), ('Bruxelles', 'BE', 50.85, 4.35),
  ('Den Haag', 'NL', 52.1, 4.3), ('The Hague', 'NL', 52.1, 4.3), ('København', 'DK', 55.7, 12.6), ('Göteborg', 'SE', 57.7, 12.0),
  ('Genève', 'CH', 46.2, 6.1), ('Zürich', 'CH', 47.4, 8.5), ('Luzern', 'CH', 47.05, 8.3), ('Lucerne', 'CH', 47.05, 8.3),
  ('Athina', 'GR', 38.0, 23.7), ('Thessaloniki', 'GR', 40.6, 22.9), ('Moskva', 'RU', 55.75, 37.6), ('St. Petersburg', 'RU', 59.9, 30.3),
  ('București', 'RO', 44.4, 26.1), ('Beograd', 'RS', 44.8, 20.5), ('Marrakesh', 'MA', 31.6, -8.0), ('Marrakech', 'MA', 31.6, -8.0),
  ('Fes', 'MA', 34.0, -5.0), ('Fez', 'MA', 34.0, -5.0), ('Mexico City', 'MX', 19.4, -99.1), ('CDMX', 'MX', 19.4, -99.1),
  ('Rio', 'BR', -22.9, -43.2), ('Cusco', 'PE', -13.5, -72.0), ('Cuzco', 'PE', -13.5, -72.0), ('Pusan', 'KR', 35.2, 129.0),
  ('Jeju City', 'KR', 33.5, 126.5), ('Jeju', 'KR', 33.5, 126.5), ('Kyongju', 'KR', 35.85, 129.2), ('Tel Aviv', 'IL', 32.1, 34.8),
  // The same names in letters of their own.
  ('서울', 'KR', 37.57, 126.98), ('부산', 'KR', 35.2, 129.0), ('東京', 'JP', 35.7, 139.7), ('大阪', 'JP', 34.7, 135.5), ('Москва', 'RU', 55.75, 37.6),
  // Marks, spaces and additions.
  ('Zurich', 'CH', 47.4, 8.5), ('Krakow', 'PL', 50.06, 19.9), ('Sao Paulo', 'BR', -23.5, -46.6), ('Bogota', 'CO', 4.7, -74.1),
  ('Medellin', 'CO', 6.25, -75.6), ('Cancun', 'MX', 21.15, -86.85), ('Malaga', 'ES', 36.7, -4.4), ('Reykjavik', 'IS', 64.1, -21.9),
  ('Tromso', 'NO', 69.65, 18.95), ('Malmo', 'SE', 55.6, 13.0), ('Dusseldorf', 'DE', 51.2, 6.8), ('Duesseldorf', 'DE', 51.2, 6.8),
  ('Da Nang', 'VN', 16.05, 108.2), ('Danang', 'VN', 16.05, 108.2), ('Đà Nẵng', 'VN', 16.05, 108.2), ('Hue', 'VN', 16.46, 107.6),
  ('Huế', 'VN', 16.46, 107.6), ('Hanoi', 'VN', 21.0, 105.8), ('Ha Noi', 'VN', 21.0, 105.8), ('Hoi An', 'VN', 15.88, 108.33),
  ('Nha Trang', 'VN', 12.2, 109.2), ('Xian', 'CN', 34.3, 108.9), ("Xi'an", 'CN', 34.3, 108.9), ('Quebec City', 'CA', 46.8, -71.2),
  ('Québec', 'CA', 46.8, -71.2), ('Montreal', 'CA', 45.5, -73.6), ('Panama City', 'PA', 9.0, -79.5), ('Kuwait City', 'KW', 29.4, 48.0),
  ('Luxembourg City', 'LU', 49.6, 6.1), ('Guatemala City', 'GT', 14.6, -90.5), ('Washington DC', 'US', 38.9, -77.0),
  ('Washington, D.C.', 'US', 38.9, -77.0), ('Washington', 'US', 38.9, -77.0), ('Frankfurt', 'DE', 50.1, 8.7),
  ('Palma de Mallorca', 'ES', 39.6, 2.65), ('Palma', 'ES', 39.6, 2.65), ('Santiago de Chile', 'CL', -33.45, -70.7),
  ('Saint Louis', 'US', 38.6, -90.2), ('St Louis', 'US', 38.6, -90.2), ('Old Delhi', 'IN', 28.65, 77.2), ('Kyoto City', 'JP', 35.0, 135.8),
  // Slips of the pen.
  ('Barcelonna', 'ES', 41.4, 2.2), ('Amsterdaam', 'NL', 52.4, 4.9), ('Edinburg', 'GB', 55.95, -3.2), ('Budapst', 'HU', 47.5, 19.0),
  ('Copenhaguen', 'DK', 55.7, 12.6), ('Dubrovnic', 'HR', 42.65, 18.1), ('Istambul', 'TR', 41.0, 28.95), ('Marseilles', 'FR', 43.3, 5.4),
  ('Strassbourg', 'FR', 48.6, 7.75), ('Singapur', 'SG', 1.3, 103.85), ('Kuala Lumper', 'MY', 3.1, 101.7), ('Manilla', 'PH', 14.6, 121.0),
  // Territories written under the country they belong to, or on their own.
  ('Hong Kong', 'HK', 22.3, 114.2), ('Hong Kong', 'CN', 22.3, 114.2), ('Macau', 'MO', 22.2, 113.55), ('Macao', 'MO', 22.2, 113.55),
  ('San Juan', 'PR', 18.4, -66.1), ('Honolulu', 'US', 21.3, -157.85), ('Taipei', 'TW', 25.05, 121.5),
  // One name, many cities.
  ('Paris', 'FR', 48.85, 2.35), ('Paris', 'US', 33.66, -95.55), ('London', 'GB', 51.5, -0.1), ('London', 'CA', 43.0, -81.25),
  ('Córdoba', 'ES', 37.9, -4.8), ('Cordoba', 'ES', 37.9, -4.8), ('Cordoba', 'AR', -31.4, -64.2), ('Valencia', 'ES', 39.5, -0.4),
  ('Valencia', 'VE', 10.2, -68.0), ('San Jose', 'US', 37.3, -121.9), ('San Jose', 'CR', 9.9, -84.1), ('Santiago', 'CL', -33.45, -70.7),
  ('Granada', 'ES', 37.2, -3.6), ('Granada', 'NI', 11.9, -86.0), ('Birmingham', 'GB', 52.5, -1.9), ('Birmingham', 'US', 33.5, -86.8),
  ('Naples', 'IT', 40.85, 14.3), ('Naples', 'US', 26.1, -81.8), ('Venice', 'IT', 45.4, 12.3), ('Athens', 'GR', 38.0, 23.7),
  ('Athens', 'US', 33.95, -83.4), ('Cambridge', 'GB', 52.2, 0.1), ('Cambridge', 'US', 42.4, -71.1), ('Manchester', 'GB', 53.5, -2.2),
  ('Manchester', 'US', 43.0, -71.45), ('Melbourne', 'AU', -37.8, 145.0), ('Sydney', 'AU', -33.9, 151.2), ('Sydney', 'CA', 46.1, -60.2),
  ('Vancouver', 'CA', 49.25, -123.1), ('Vancouver', 'US', 45.6, -122.6), ('Alexandria', 'EG', 31.2, 29.9), ('Alexandria', 'US', 38.8, -77.05),
  ('Tripoli', 'LY', 32.9, 13.2), ('Tripoli', 'LB', 34.4, 35.8), ('Hyderabad', 'IN', 17.4, 78.5), ('Hyderabad', 'PK', 25.4, 68.4),
  ('Toledo', 'ES', 39.9, -4.0), ('Toledo', 'US', 41.65, -83.5), ('Merida', 'MX', 20.97, -89.6), ('Merida', 'ES', 38.9, -6.3),
  ('Leon', 'ES', 42.6, -5.6), ('Leon', 'MX', 21.1, -101.7), ('Leon', 'NI', 12.4, -86.9), ('Georgetown', 'GY', 6.8, -58.2),
  ('George Town', 'MY', 5.4, 100.3), ('Victoria', 'CA', 48.4, -123.4), ('Victoria', 'SC', -4.6, 55.45), ('Petra', 'JO', 30.3, 35.4),
  ('Portland', 'US', 45.5, -122.7), ('Perth', 'AU', -31.95, 115.9), ('Perth', 'GB', 56.4, -3.4), ('Cartagena', 'CO', 10.4, -75.5),
  ('Cartagena', 'ES', 37.6, -1.0), ('Suzhou', 'CN', 31.3, 120.6), ('Hiroshima', 'JP', 34.4, 132.45),
];

void main() {
  final list = CityListV2.parse(File('assets/city_v2/cities_v2.json').readAsStringSync());
  final raw = File('assets/city_v2/trip_places.json').readAsStringSync();
  final cities = [
    for (final c in list.cities)
      City(name: c.key, country: '', countryIsoA2: c.iso, continent: '', population: c.population, latitude: c.latitude, longitude: c.longitude),
  ];
  Country country(String iso, String name) => Country(
        name: name, isoA2: iso, isoA3: '${iso}X', populationEst: 0, gdpMd: 0, polygonsData: const [],
        area: 0, avgTemp: 0, avgPrecipitation: 0, islandCount: 0, coastlineLength: 0, lakeCount: 0,
        elevationHighest: 0, elevationAverage: 0, centroidLat: 0, northLat: 0, southLat: 0, capitalLat: 0,
        isTerritory: false, countryPopularity: 0,
      );
  final shapes = (json.decode(File('assets/custom.geo.json').readAsStringSync()) as Map)['features'] as List;
  final countries = [
    for (final MapEntry(:key, :value) in {
      for (final f in shapes) (f as Map)['properties']['iso_a2'] as String: '${f['properties']['name']}',
    }.entries)
      if (key.length == 2) country(key, value),
  ];
  late PlaceIndex places;
  setUpAll(() {
    CityListV2.use(list);
    TripPlaces.use(raw);
    places = PlaceIndex(cities, countries);
  });
  tearDownAll(() {
    CityListV2.use(null);
    TripPlaces.use(null);
  });
  bool at(City? c, double lat, double lon) => c != null && (c.latitude - lat).abs() < .6 && (c.longitude - lon).abs() < .8;

  test('other names, slips and namesakes lead to the right city', () {
    final wrong = [
      for (final (name, iso, lat, lon) in _written)
        if (places.stay('($iso)', name).$3 case final c when !at(c, lat, lon)) '$name ($iso) -> ${c == null ? 'nothing' : '${c.name} ${c.countryIsoA2}'}',
    ];
    stdout.writeln('RESULT ${_written.length - wrong.length}/${_written.length}');
    expect(wrong, isEmpty);
  });

  test('where the AI says a city is tells namesakes apart', () {
    for (final (name, iso, lat, lon) in const [
      ('Portland', 'US', 43.66, -70.26), ('Portland', 'US', 45.5, -122.7), ('Springfield', 'US', 39.78, -89.65),
      ('Springfield', 'US', 42.1, -72.59), ('Springfield', 'US', 37.2, -93.3), ('Columbia', 'US', 34.0, -81.03),
      ('Columbia', 'US', 38.95, -92.33), ('Kansas City', 'US', 39.1, -94.58), ('Charleston', 'US', 38.35, -81.63),
      ('Charleston', 'US', 32.78, -79.93), ('Rochester', 'US', 43.16, -77.6), ('Rochester', 'US', 44.02, -92.47),
      ('Taizhou', 'CN', 28.66, 121.42), ('Taizhou', 'CN', 32.46, 119.92), ('Fuzhou', 'CN', 26.07, 119.3),
      // Named under the wrong country.
      ('Hong Kong', 'CN', 22.32, 114.17), ('San Juan', 'US', 18.45, -66.07), ('Granada', 'ES', 11.93, -85.96), ('Paris', 'FR', 33.66, -95.55),
    ]) {
      expect(at(places.city(name, iso, LatLng(lat, lon)), lat, lon), isTrue, reason: '$name $lat $lon');
    }
  });

  test('a place the app does not have stays unknown', () {
    for (final (name, iso) in const [('Hogwarts', 'GB'), ('Zzyzxville', 'US'), ('Naro', 'JP'), ('Somewhere', 'FR'), ('Unknown', 'DE'), ('Old Town', 'CZ')]) {
      expect(places.city(name, iso)?.name, isNull, reason: name);
    }
  });

  // What the AI answered to made-up notes.
  test('answers of the AI end up at the right cities', () async {
    PlaceIndex.of(cities, countries);
    Future<List<String>> read(String answer) async {
      final s = settleCities(await AiService().parseSummary(answer, const {}, null), PlaceIndex.last, readCoordinates(answer));
      for (final l in s.landmarks) {
        if (l.city case final c?) expect([for (final g in s.cities) for (final c in g.cities) c.name, for (final d in s.dayTrips) d.city], contains(c));
      }
      return [for (final g in s.cities) for (final c in g.cities) c.name, for (final d in s.dayTrips) '${d.city} < ${d.base}'];
    }

    expect(await read('''
Countries: United States(Arrival:2025-03-02, Duration: 9 days)
Cities: New York(US)(Arrival:2025-03-02 Unknown, Departure:2025-03-06 Unknown, Duration: 96 hours); Boston(US)(Arrival:2025-03-06 Unknown, Departure:2025-03-08 Unknown, Duration: 48 hours); Portland(US)(Arrival:2025-03-08 Unknown, Departure:2025-03-10 Unknown, Duration: 48 hours)
DayTrips: Cambridge(US)(Unknown, From:Boston)
Trains: (2025-03-06, New York-Boston, Unknown-Unknown, Duration:Unknown, Sequence: 1)
Landmarks: Harvard(Unknown, City:Cambridge)
Coordinates: New York(US)(40.7128, -74.0060); Boston(US)(42.3601, -71.0589); Portland(US)(43.6591, -70.2568); Cambridge(US)(42.3736, -71.1097)
'''), ['New York City', 'Boston', 'Portland(1)', 'Cambridge(2) < Boston']);
    expect(await read('''
Countries: Spain(Arrival:2026-05-01, Duration: 8 days)
Cities: Sevilla(ES)(Arrival:2026-05-01, Departure:2026-05-04, Duration: 72 hours); Granada(ES)(Arrival:2026-05-04, Departure:2026-05-06, Duration: 48 hours); Valencia(ES)(Arrival:2026-05-06, Departure:2026-05-09, Duration: 72 hours)
DayTrips: Cordoba(ES)(2026-05-03, From:Sevilla)
Landmarks: Mezquita(2026-05-03, City:Cordoba); Alhambra(Unknown, City:Granada)
Coordinates: Sevilla(ES)(37.3891, -5.9845); Granada(ES)(37.1773, -3.5986); Valencia(ES)(39.4699, -0.3763); Cordoba(ES)(37.8882, -4.7794)
'''), ['Sevilla', 'Granada', 'Valencia', 'Córdoba(1) < Sevilla']);
    expect(await read('''
Countries: Vietnam(Arrival:2026-01-10, Duration: 9 days)
Cities: Ho Chi Minh City(VN)(Arrival:2026-01-10, Departure:2026-01-13, Duration: 72 hours); Da Nang(VN)(Arrival:2026-01-13, Departure:2026-01-15, Duration: 48 hours); Hoi An(VN)(Arrival:2026-01-15, Departure:2026-01-16, Duration: 24 hours); Hanoi(VN)(Arrival:2026-01-17, Departure:2026-01-20, Duration: 72 hours)
DayTrips: Hue(VN)(2026-01-16, From:Hoi An)
Landmarks: Ha Long Bay(Unknown, City:Hanoi)
Coordinates: Ho Chi Minh City(VN)(10.8231, 106.6297); Da Nang(VN)(16.0544, 108.2022); Hoi An(VN)(15.8801, 108.3380); Hue(VN)(16.4637, 107.5909); Hanoi(VN)(21.0278, 105.8342)
'''), ['Ho Chi Minh City', 'Da Nang', 'Hoi An', 'Hanoi', 'Hue < Hoi An']);
    expect(await read('''
Countries: Costa Rica(Arrival:2026-02-01, Duration: Unknown); Nicaragua(Arrival:Unknown, Duration: Unknown); Malaysia(Arrival:Unknown, Duration: Unknown); China(Arrival:Unknown, Duration: Unknown); Hong Kong(Arrival:Unknown, Duration: Unknown)
Cities: San José(CR)(Arrival:2026-02-01, Departure:2026-02-03, Duration: 48 hours); León(NI)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Granada(NI)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); George Town(MY)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Macau(MO)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Hong Kong(HK)(Arrival:Unknown, Departure:Unknown, Duration: Unknown)
Coordinates: San José(CR)(9.9281, -84.0907); León(NI)(12.4344, -86.8783); Granada(NI)(11.9299, -85.9560); George Town(MY)(5.4141, 100.3288); Macau(MO)(22.1987, 113.5439); Hong Kong(HK)(22.3193, 114.1694)
'''), ['San José', 'León', 'Granada(1)', 'George Town(1)', 'Macau', 'Hong Kong']);
    expect(await read('''
Countries: Germany(Arrival:Unknown, Duration: 2 days); Austria(Arrival:Unknown, Duration: 4 days); Slovakia(Arrival:Unknown, Duration: Unknown); Hungary(Arrival:Unknown, Duration: 3 days); Croatia(Arrival:Unknown, Duration: 3 days)
Cities: Munich(DE)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Salzburg(AT)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Vienna(AT)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Budapest(HU)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Zagreb(HR)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Dubrovnik(HR)(Arrival:Unknown, Departure:Unknown, Duration: Unknown)
DayTrips: Bratislava(SK)(Unknown, From:Vienna)
Coordinates: Munich(DE)(48.1351, 11.5820); Salzburg(AT)(47.8095, 13.0550); Vienna(AT)(48.2082, 16.3738); Budapest(HU)(47.4979, 19.0402); Zagreb(HR)(45.8150, 15.9819); Dubrovnik(HR)(42.6507, 18.0944)
'''), ['Munich', 'Salzburg', 'Vienna', 'Budapest', 'Zagreb', 'Dubrovnik', 'Bratislava < Vienna']);
    expect(await read('''
Countries: United States(Unknown, Duration: Unknown)
Cities: Springfield(US-IL)(Unknown, Unknown, Duration: Unknown); St Louis(US-MO)(Unknown, Unknown, Duration: Unknown); Memphis(US-TN)(Unknown, Unknown, Duration: Unknown); Birmingham(US-AL)(Unknown, Unknown, Duration: Unknown); Athens(US-GA)(Unknown, Unknown, Duration: Unknown); Charleston(US-SC)(Unknown, Unknown, Duration: Unknown); Savannah(US-GA)(Unknown, Unknown, Duration: Unknown); Naples(US-FL)(Unknown, Unknown, Duration: Unknown)
Landmarks: Lincoln Home(Unknown, City:Springfield)
Coordinates: Springfield(US-IL)(39.7817, -89.6501); St Louis(US-MO)(38.6270, -90.1994); Memphis(US-TN)(35.1495, -90.0490); Birmingham(US-AL)(33.5186, -86.8104); Athens(US-GA)(33.9519, -83.3576); Charleston(US-SC)(32.7765, -79.9311); Savannah(US-GA)(32.0809, -81.0912); Naples(US-FL)(26.1423, -81.7948)
'''), ['Springfield(2)', 'St. Louis', 'Memphis', 'Birmingham(1)', 'Athens(1)', 'Charleston', 'Savannah', 'Naples(1)']);
  });

  test('slow phones too can look for many cities', () {
    final fresh = PlaceIndex(cities, countries), watch = Stopwatch()..start();
    fresh.city('Barcelonna', 'ES');
    final first = watch.elapsedMilliseconds;
    for (var i = 0; i < 200; i++) {
      fresh.city('Nowhere $i', 'US');
    }
    stdout.writeln('TIME first $first ms, 200 unknown ${watch.elapsedMilliseconds - first} ms');
  });
}
