import 'dart:convert';
import 'dart:io';

import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';

class _Country extends Fake implements Country {
  _Country(this.name, this.isoA3, this.isoA2, this.continent);
  @override
  final String name, isoA3, isoA2;
  @override
  final String? continent;
}

final _fr = _Country('France', 'FRA', 'FR', 'Europe');
final _de = _Country('Germany', 'DEU', 'DE', 'Europe');
final _jp = _Country('Japan', 'JPN', 'JP', 'Asia');
final _places = <RegionPlace>[
  (countries: [_fr], city: 'Paris'),
  (countries: [_fr], city: 'Paris'),
  (countries: [_fr], city: 'Lyon'),
  (countries: [_fr, _de], city: 'Various'),
  (countries: [_jp], city: 'Tokyo'),
  (countries: const <Country>[], city: ''),
];

void main() {
  int count(RegionFilter f) => _places.where(f.matches).length;

  test('filters by continent, country and city', () {
    expect(count(const RegionFilter()), 6);
    expect(count(const RegionFilter(continent: 'Europe')), 4);
    expect(count(const RegionFilter(country: 'DEU')), 1);
    expect(count(const RegionFilter(country: 'FRA', city: 'Paris')), 2);
    expect(count(const RegionFilter(continent: 'Asia', country: 'FRA')), 0);
  });

  testWidgets('choices narrow later pickers and clear', (tester) async {
    var filter = const RegionFilter();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => RegionFilterButton(
            filter: filter,
            places: () => _places,
            onChanged: (v) => setState(() => filter = v),
          ),
        ),
      ),
    ));
    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    // Cities wait for a country.
    await tester.tap(find.text('City'));
    await tester.pumpAndSettle();
    expect(find.text('Paris'), findsNothing);

    await tester.tap(find.text('Continent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Europe'));
    await tester.pumpAndSettle();
    expect(filter.continent, 'Europe');

    await tester.tap(find.text('Country'));
    await tester.pumpAndSettle();
    expect(find.text('Japan'), findsNothing);
    await tester.tap(find.text('France'));
    await tester.pumpAndSettle();
    expect(filter.country, 'FRA');

    await tester.tap(find.text('City'));
    await tester.pumpAndSettle();
    expect(find.text('Various'), findsNothing);
    // Every city carries its country's flag.
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Lyon'),
        matching: find.byType(CountryFlag),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Paris'));
    await tester.pumpAndSettle();
    expect(filter.city, 'Paris');

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(filter.isEmpty, isTrue);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Reset'), findsNothing);
  });

  test('bundled landmark countries are ISO A3 codes', () {
    final items = jsonDecode(File('assets/all_landmarks.json').readAsStringSync()) as List;
    for (final item in items) {
      for (final iso in item['countriesIsoA3'] as List) {
        expect(iso, matches(RegExp(r'^[A-Z]{3}$')), reason: '${item['name']}');
      }
    }
  });
}
