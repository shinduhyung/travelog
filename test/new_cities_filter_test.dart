import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/new_cities_screen.dart';
import 'package:provider/provider.dart';

class _Country extends Fake implements Country {
  _Country(this.name, this.isoA3, this.isoA2, this.continent);
  @override
  final String name, isoA3, isoA2;
  @override
  final String? continent;
}

City _city(String name, String iso) => City(
      name: name,
      country: iso,
      countryIsoA2: iso,
      continent: '',
      population: 1,
      latitude: 0,
      longitude: 0,
    );

class _Cities extends ChangeNotifier implements CityProvider {
  @override
  final List<City> allCities = [_city('Hallstatt', 'AT'), _city('Banff', 'CA')];
  @override
  bool isVisited(String name) => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  final List<Country> allCountries = [
    _Country('Austria', 'AUT', 'AT', 'Europe'),
    _Country('Canada', 'CAN', 'CA', 'North America'),
  ];
  @override
  Map<String, Country> get countriesByIso => {
        for (final c in allCountries) ...{c.isoA2: c, c.isoA3: c},
      };
  @override
  Set<String> get visitedCountries => {};
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('new cities can be narrowed to a continent', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CityProvider>(create: (_) => _Cities()),
        ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
      ],
      child: const MaterialApp(home: NewCitiesScreen()),
    ));
    for (var i = 0; i < 20 && find.text('Hallstatt').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('Hallstatt'), findsOneWidget);
    expect(find.text('Banff'), findsOneWidget);

    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Europe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Hallstatt'), findsOneWidget);
    expect(find.text('Banff'), findsNothing);
  });
}
