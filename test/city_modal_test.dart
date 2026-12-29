import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_info_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_info_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_info_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_info_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/personality_provider.dart';
import 'package:jidoapp/screens/cities_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

City _city(String name, String iso) => City(
  name: name, country: iso, countryIsoA2: iso, continent: '', population: 1000, latitude: 47, longitude: 13,
);

class _Cities extends ChangeNotifier implements CityProvider {
  CityVisitDetail? note;
  @override
  final List<City> allCities = [_city('Hallstatt', 'AT'), _city('Paris', 'FR')];
  @override
  CityVisitDetail? getCityVisitDetail(String name) => note;
  @override
  String? get homeCityName => null;
  @override
  bool isVisited(String name) => false;
  @override
  List<City> get largestCities => const [];
  @override
  void updateCityMemoAndPhotos(String name, String memo, List<String> photos) {
    note = CityVisitDetail(name: name, memo: memo, photos: photos);
    notifyListeners();
  }
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  final List<Country> allCountries = [];
  @override
  bool get isLoading => true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Sights extends ChangeNotifier implements LandmarksProvider {
  @override
  List<Landmark> get allLandmarks => const [];
  @override
  Set<String> get visitedLandmarks => const {};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Taste extends ChangeNotifier implements PersonalityProvider {
  @override
  dynamic noSuchMethod(Invocation i) => i.isGetter ? null : super.noSuchMethod(i);
}

class _CityInfos extends ChangeNotifier implements CityInfoProvider {
  @override
  CityInfo? getByName(String name) => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _CountryInfos extends ChangeNotifier implements CountryInfoProvider {
  @override
  List<CountryInfo> get allCountriesInfo => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final city in [_city('Hallstatt', 'AT'), _city('Paris', 'FR')]) {
    testWidgets('${city.name} opens the same sheet everywhere, with its note', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final cities = _Cities()..note = CityVisitDetail(name: city.name, memo: 'The lake at six in the morning');
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<CityProvider>.value(value: cities),
          ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
          ChangeNotifierProvider<PersonalityProvider>(create: (_) => _Taste()),
          ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Sights()),
          ChangeNotifierProvider<CityInfoProvider>(create: (_) => _CityInfos()),
          ChangeNotifierProvider<CountryInfoProvider>(create: (_) => _CountryInfos()),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showExternalCityDetailsModal(context, city),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      // The sheet of Trip Logs can be dragged; the old one could not.
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(find.text('Favorite'), findsOneWidget);
      final memo = find.text('The lake at six in the morning');
      await tester.ensureVisible(memo);
      await tester.pump();
      await tester.tap(memo);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextFormField).last, 'Better at dusk');
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(cities.note!.memo, 'Better at dusk');
      expect(find.text('Better at dusk'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  for (final year in [DateTime.now().year + 1, DateTime.now().year + 6, 1931]) {
    testWidgets('a visit in $year opens with its dates', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final city = _city('Hallstatt', 'AT');
      final cities = _Cities()
        ..note = CityVisitDetail(name: city.name, visitDateRanges: [DateRange(title: 'My visit', arrival: DateTime(year, 1, 16), departure: DateTime(year, 1, 19))]);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<CityProvider>.value(value: cities),
          ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
          ChangeNotifierProvider<PersonalityProvider>(create: (_) => _Taste()),
          ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Sights()),
          ChangeNotifierProvider<CityInfoProvider>(create: (_) => _CityInfos()),
          ChangeNotifierProvider<CountryInfoProvider>(create: (_) => _CountryInfos()),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showExternalCityDetailsModal(context, city),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.ensureVisible(find.text('My visit'));
      await tester.pump();
      await tester.tap(find.text('My visit'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.text('$year'), findsWidgets);
    });
  }
}
