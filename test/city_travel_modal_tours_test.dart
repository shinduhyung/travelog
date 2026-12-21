import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/widgets/city_travel_modal.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #allCountries ? <Never>[] : super.noSuchMethod(i);
}

class _Airports extends ChangeNotifier implements AirportProvider {
  @override
  String? get currentHubIata => null;

  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #allAirports ? <Never>[] : super.noSuchMethod(i);
}

City _city(String name, String country, String iso) => City(
    name: name, country: country, countryIsoA2: iso, continent: 'Asia',
    population: 1000000, latitude: 36, longitude: 117);

void main() {
  Future<void> open(WidgetTester tester, City city) async {
    SharedPreferences.setMockInitialValues({});
    // The photo cache asks for folders.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => Directory.systemTemp.path);
    tester.view.physicalSize = const Size(1200, 9000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
        ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCityTravelModal(context, city),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  testWidgets('a city with a GetYourGuide page shows only that card', (tester) async {
    await open(tester, _city('Jinan', 'China', 'CN'));
    expect(find.text('Stays'), findsOneWidget);
    expect(find.text('GetYourGuide'), findsOneWidget);
    expect(find.text('Klook'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1)); // the photo cache's clean-up timer
  });

  testWidgets('a city without GetYourGuide tours has no tours section', (tester) async {
    await open(tester, _city('Moscow', 'Russia', 'RU'));
    expect(find.text('Stays'), findsOneWidget);
    expect(find.text('GetYourGuide'), findsNothing);
    expect(find.text('Tours & Activities'), findsNothing);
  });

  testWidgets('a city we have no GetYourGuide page for shows no tours, never a search link', (tester) async {
    await open(tester, _city('Nha Trang', 'Vietnam', 'VN'));
    expect(find.text('Stays'), findsOneWidget);
    expect(find.text('SIMs'), findsOneWidget);
    expect(find.text('Tours & Activities'), findsNothing);
    expect(find.text('GetYourGuide'), findsNothing);
  });

  testWidgets('a country Airalo does not sell has no SIM section', (tester) async {
    await open(tester, _city('Moscow', 'Russia', 'RU'));
    expect(find.text('Stays'), findsOneWidget);
    expect(find.text('SIMs'), findsNothing);
  });
}
