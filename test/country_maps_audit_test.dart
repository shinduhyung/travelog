import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/screens/countries_map_screen.dart';
import 'package:jidoapp/screens/country_detail_screen.dart';
import 'package:jidoapp/widgets/visited_globe.dart';
import 'package:latlong2/latlong.dart' show LatLng;

City _city(String name, String iso, int population) => City.fromMapJson({
      'name': name,
      'country_code': iso,
      'population': population,
      'latitude': 0.0,
      'longitude': 0.0,
    }, const {});

void main() {
  test('map colour ranges pick the highest range reached', () {
    const ranges = [1, 2, 3, 4, 5];
    int pick(num value) => mapColorRangeFor(ranges, value, (r) => r);
    expect(pick(1), 1);
    expect(pick(3), 3);
    expect(pick(9), 5);
    expect(pick(0.5), 1); // 최저 구간보다 작으면 첫 구간
    expect(mapColorRangeFor(const [30, 1, 7], 10, (r) => r), 7); // 순서와 무관
  });

  test('major cities match the country, not only the name', () {
    final cities = [
      _city('Medina', 'US', 26339),
      _city('Madinah', 'SA', 1300000),
      _city('George Town', 'KY', 29370),
      _city('George Town(1)', 'MY', 158336),
      _city('Hamilton', 'BM', 902),
      _city('Hamilton(1)', 'NZ', 192000),
      _city('Hamilton(2)', 'GB', 54080),
    ];
    expect(findMajorCity(cities, 'George Town', 'MY')?.name, 'George Town(1)');
    expect(findMajorCity(cities, 'George Town', 'KY')?.name, 'George Town');
    expect(findMajorCity(cities, 'Medina', 'SA')?.name, 'Madinah');
    expect(findMajorCity(cities, 'Hamilton', 'nz')?.name, 'Hamilton(1)');
    expect(findMajorCity(cities, 'Hamilton', 'CA'), isNull);
  });

  test('ratings saved on the old 0-10 scale are read as 0-5 once', () {
    expect(VisitDetails.fromJson({'rating': 8.0}).rating, 4.0);
    expect(VisitDetails.fromJson({'rating': 10}).rating, 5.0);
    expect(VisitDetails.fromJson({'rating': 4.5}).rating, 4.5);
    expect(VisitDetails.fromJson({'rating': 5.0}).rating, 5.0);
    expect(VisitDetails.fromJson({}).rating, 0.0);
    final once = VisitDetails.fromJson({'rating': 8.0});
    expect(VisitDetails.fromJson(once.toJson()).rating, 4.0);
  });

  testWidgets('globe taps reach a country enclosed by another one', (tester) async {
    Country square(String iso, List<List<double>> boxes) => Country(
          name: iso,
          isoA2: iso.substring(0, 2),
          isoA3: iso,
          populationEst: 0,
          gdpMd: 0,
          polygonsData: [
            [
              for (final b in boxes)
                [LatLng(b[0], b[0]), LatLng(b[0], b[1]), LatLng(b[1], b[1]), LatLng(b[1], b[0]), LatLng(b[0], b[0])],
            ],
          ],
          area: 0, avgTemp: 0, avgPrecipitation: 0, islandCount: 0, coastlineLength: 0, lakeCount: 0,
          elevationHighest: 0, elevationAverage: 0, centroidLat: 0, northLat: 0, southLat: 0, capitalLat: 0,
          isTerritory: false, countryPopularity: 0,
        );
    String? tapped;
    await tester.pumpWidget(MaterialApp(
      home: VisitedGlobe(
        countries: [
          square('ZAF', [[-20, 20], [-5, 5]]),
          square('LSO', [[-5, 5]]),
        ],
        visited: const {'ZAF'},
        centre: (0, 0),
        onTapCountry: (iso) => tapped = iso,
      ),
    ));
    final centre = tester.getCenter(find.byType(VisitedGlobe));
    await tester.tapAt(centre);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tapped, 'LSO');
    await tester.tapAt(centre + const Offset(45, 0));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tapped, 'ZAF');
  });
}
