// 도시 지도 화면의 디자인 16종: 실제 나라·도시로 그리고, 고른 디자인이 남는지,
// 그 상태에서 도시를 더하고 뺄 수 있는지 본다.
// CITY_SHOTS=<폴더>를 주면 그림으로 남긴다.
// ignore_for_file: implementation_imports
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_fonts/src/google_fonts_base.dart' as fonts;
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/cities_screen.dart';
import 'package:jidoapp/services/ad_service.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:jidoapp/widgets/city_looks.dart';
import 'package:jidoapp/widgets/visited_globe.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Fonts implements AssetManifest {
  @override
  List<String> listAssets() => [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'test-fonts/Poppins-$w.ttf',
    'test-fonts/BarlowCondensed-ExtraBold.ttf',
  ];
  @override
  List<AssetMetadata>? getAssetVariants(String key) => null;
}

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3, this.continent, this.polygonsData);
  @override
  final String name, isoA2, isoA3;
  @override
  final String? continent;
  @override
  final List<List<List<LatLng>>> polygonsData;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

final _countries = () {
  final json = jsonDecode(File('assets/custom.geo.json').readAsStringSync()) as Map<String, dynamic>;
  return <Country>[
    for (final f in (json['features'] as List).cast<Map<String, dynamic>>())
      if (f['properties'] case final Map<String, dynamic> p when p['iso_a2'] != 'AQ')
        _Land('${p['name']}', '${p['iso_a2_eh'] ?? p['iso_a2']}', '${p['adm0_a3']}', p['continent'] as String?, [
          for (final poly in (f['geometry']['type'] == 'MultiPolygon' ? f['geometry']['coordinates'] : [f['geometry']['coordinates']]) as List)
            [for (final ring in poly as List) [for (final q in ring as List) LatLng(((q as List)[1] as num).toDouble().clamp(-90, 90), (q[0] as num).toDouble())]],
        ]),
  ];
}();

City _c(String name, String country, String iso, double lat, double lon, int people) =>
    City(name: name, country: country, countryIsoA2: iso, continent: '', population: people, latitude: lat, longitude: lon);

final _all = [
  _c('Shanghai', 'China', 'CN', 31.2, 121.5, 24900000), _c('Beijing', 'China', 'CN', 39.9, 116.4, 21800000),
  _c('Istanbul', 'Turkey', 'TR', 41, 29, 15700000), _c('Mumbai', 'India', 'IN', 19.1, 72.9, 12400000),
  _c('Cairo', 'Egypt', 'EG', 30.06, 31.25, 10200000), _c('Tokyo', 'Japan', 'JP', 35.7, 139.7, 9700000),
  _c('Seoul', 'South Korea', 'KR', 37.57, 127, 9400000), _c('London', 'United Kingdom', 'GB', 51.5, -.12, 9100000),
  _c('New York City', 'United States', 'US', 40.7, -74, 8300000), _c('Bangkok', 'Thailand', 'TH', 13.75, 100.5, 8300000),
  _c('Rio de Janeiro', 'Brazil', 'BR', -22.9, -43.2, 6700000), _c('Singapore', 'Singapore', 'SG', 1.35, 103.8, 5900000),
  _c('Sydney', 'Australia', 'AU', -33.9, 151.2, 5300000), _c('Cape Town', 'South Africa', 'ZA', -33.9, 18.4, 4700000),
  _c('Los Angeles', 'United States', 'US', 34.05, -118.2, 3900000), _c('Berlin', 'Germany', 'DE', 52.5, 13.4, 3600000),
  _c('Dubai', 'United Arab Emirates', 'AE', 25.08, 55.31, 3500000), _c('Rome', 'Italy', 'IT', 41.9, 12.5, 2700000),
  _c('Paris', 'France', 'FR', 48.86, 2.35, 2100000), _c('Vienna', 'Austria', 'AT', 48.2, 16.4, 1900000),
  _c('Barcelona', 'Spain', 'ES', 41.4, 2.17, 1600000), _c('Kyoto', 'Japan', 'JP', 35, 135.8, 1400000),
  _c('Prague', 'Czechia', 'CZ', 50.1, 14.4, 1300000), _c('Amsterdam', 'Netherlands', 'NL', 52.4, 4.9, 900000),
  _c('Lisbon', 'Portugal', 'PT', 38.7, -9.14, 500000), _c('Florence', 'Italy', 'IT', 43.77, 11.25, 360000),
];

CityVisitDetail _went(String name, {int days = 0, int month = 5, bool wish = false}) => CityVisitDetail(
  name: name,
  arrivalDate: 'Unknown', departureDate: 'Unknown', duration: 'Unknown',
  isWishlisted: wish,
  visitDateRanges: [if (days > 0) DateRange(arrival: DateTime(2026, month, 3), departure: DateTime(2026, month, 2 + days))],
);

class _Cities extends ChangeNotifier implements CityProvider {
  final been = {for (final c in _all) if (!const {'Shanghai', 'Beijing', 'Mumbai', 'Berlin'}.contains(c.name)) c.name};
  late final details = {
    for (final (i, n) in been.indexed) n: _went(n, days: 3 + i % 8, month: 1 + i % 11),
    'Mumbai': _went('Mumbai', wish: true),
  };
  @override
  bool get isLoading => false;
  @override
  List<City> get allCities => _all;
  @override
  Map<String, CityVisitDetail> get visitDetails => details;
  @override
  String? get homeCityName => 'Seoul';
  @override
  bool getCityHomeStatus(String name) => name == 'Seoul';
  @override
  bool isVisited(String name) => been.contains(name);
  @override
  void setVisitedStatus(String name, bool value) {
    value ? been.add(name) : been.remove(name);
    value ? details[name] = _went(name) : details.remove(name);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  bool get isLoading => false;
  @override
  List<Country> get allCountries => _countries;
  @override
  late final Map<String, Country> countriesByIso = {for (final c in _countries) ...{c.isoA2: c, c.isoA3: c}};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  final shots = Platform.environment['CITY_SHOTS'];
  setUpAll(() async {
    AdService.instance.setUiOverlayActive();
    await initializeDateFormatting();
    fonts.assetManifest = _Fonts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', (message) async {
      final key = Uri.decodeFull(utf8.decode(message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes)));
      final file = File(
        key.contains('Barlow') ? 'C:/Windows/Fonts/impact.ttf' : key.startsWith('test-fonts/') ? 'C:/Windows/Fonts/segoeui.ttf' : 'build/unit_test_assets/$key',
      );
      return file.existsSync() ? ByteData.sublistView(file.readAsBytesSync()) : null;
    });
    TripArt.debugProvider = (url) {
      final name = Uri.decodeFull(url).split('/').last.split('.').first;
      for (final f in [if (url.contains('top_cities')) 'outputs/city_map_designs/img/st_$name.png', 'outputs/city_map_designs/img/${url.contains('square') ? 'sq' : 'wd'}_$name.jpg', 'outputs/city_map_designs/img/sq_$name.jpg']) {
        if (File(f).existsSync()) return FileImage(File(f));
      }
      return MemoryImage(Uint8List(0));
    };
    for (final (family, file) in [('Roboto', 'segoeui.ttf'), ('Roboto', 'segoeuib.ttf')]) {
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(File('C:/Windows/Fonts/$file').readAsBytesSync())))).load();
    }
    await (FontLoader('TripAntique')..addFont(Future.value(ByteData.sublistView(File('assets/trips/trip_antique.ttf').readAsBytesSync())))).load();
    final icons = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
    }
  });
  tearDown(() => PremiumLock.debugSubscribed = null);

  Future<_Cities> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);
    final cities = _Cities();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CityProvider>.value(value: cities),
        ChangeNotifierProvider<CountryProvider>.value(value: _Countries()),
      ],
      child: const MaterialApp(debugShowCheckedModeBanner: false, home: RepaintBoundary(key: ValueKey('shot'), child: CitiesScreen())),
    ));
    for (var i = 0; i < 16; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 25));
    }
    return cities;
  }

  for (final look in CityLook.values) {
    testWidgets('${look.name} opens with its map, list and pins', (tester) async {
      PremiumLock.debugSubscribed = true;
      SharedPreferences.setMockInitialValues({cityLookPrefKey: look.name, 'filterVisited': look.startsVisited});
      await open(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(VisitedGlobe), look.globe ? findsOneWidget : findsNothing);
      expect(find.byType(CityPinLayer), look.globe ? findsNothing : findsOneWidget);
      final rows = tester.widgetList<CityLookRow>(find.byType(CityLookRow));
      expect(rows, isNotEmpty);
      expect(rows.every((r) => r.look == look), isTrue);
      if (shots != null) {
        final png = await tester.runAsync(() async {
          final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot'))).toImage(pixelRatio: 2);
          return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        });
        File('$shots/${look.index + 1}_${look.name}.png').writeAsBytesSync(png!);
      }
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('a design picked inside stays, and cities are added and removed on it', (tester) async {
    PremiumLock.debugSubscribed = true;
    SharedPreferences.setMockInitialValues({});
    final cities = await open(tester);
    CityLookRow row(String name) => tester.widget<CityLookRow>(find.byWidgetPredicate((w) => w is CityLookRow && w.city.name == name));
    expect(row('Shanghai').look, CityLook.clean);
    await tester.tap(find.byIcon(Icons.palette_outlined));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Visited Countries'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(row('Shanghai').look, CityLook.painted);

    await tester.tap(find.descendant(of: find.byWidget(row('Shanghai')), matching: find.text('Visited?')));
    await tester.pump();
    expect(cities.isVisited('Shanghai'), isTrue);
    expect(row('Shanghai').visited, isTrue);
    expect(row('Shanghai').look, CityLook.painted);
    row('Shanghai').onVisited(false);
    await tester.pump();
    expect(cities.isVisited('Shanghai'), isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await open(tester);
    expect(row('Shanghai').look, CityLook.painted);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('locked designs ask for the subscription and fall back', (tester) async {
    PremiumLock.debugSubscribed = false;
    expect(CityLook.read('lights'), CityLook.clean);
    expect(CityLook.read('painted'), CityLook.painted);
    expect(CityLook.values.where((l) => l.free).length, 3);
  });

  testWidgets('the pin size slider is always in the settings', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await open(tester);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pin size'), findsOneWidget);
    expect(find.byType(Slider), findsWidgets);
    double pin() => tester.widget<CityPinLayer>(find.byType(CityPinLayer)).pins.firstWhere((p) => p.city.name == 'Paris').size;
    final before = pin();
    tester.widget<Slider>(find.byType(Slider).first).onChanged!(2);
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(pin(), closeTo(before * 2, .001));
    expect((await SharedPreferences.getInstance()).getDouble('cityPinScale'), 2);
  });

  for (final name in ['marble', 'lights', 'stickers']) {
    testWidgets('finding a city on the $name globe puts a pin on it, also one not visited', (tester) async {
      PremiumLock.debugSubscribed = true;
      SharedPreferences.setMockInitialValues({cityLookPrefKey: name, 'filterVisited': false});
      await open(tester);
      VisitedGlobeState globe() => tester.state(find.byType(VisitedGlobe));
      expect(globe().debugMark, isNull);
      tester.widgetList<CityLookRow>(find.byType(CityLookRow)).first.onCenter();
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(globe().debugMark, isNotNull);
      expect((Offset.zero & tester.getSize(find.byType(VisitedGlobe))).contains(globe().debugMark!), isTrue);
      if (shots != null) {
        final png = await tester.runAsync(() async {
          final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot'))).toImage(pixelRatio: 2);
          return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        });
        File('$shots/find_$name.png').writeAsBytesSync(png!);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('switching between flat maps and globes keeps working', (tester) async {
    PremiumLock.debugSubscribed = true;
    SharedPreferences.setMockInitialValues({});
    await open(tester);
    if (shots != null) {
      await tester.tap(find.byIcon(Icons.palette_outlined));
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 60));
      }
      final view = tester.binding.renderViews.first;
      final png = await tester.runAsync(() async {
        final image = await (view.debugLayer! as OffsetLayer).toImage(view.paintBounds);
        return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      });
      File('$shots/../app_picker.png').writeAsBytesSync(png!);
      Navigator.of(tester.element(find.byType(CitiesScreen))).pop();
      await tester.pump(const Duration(seconds: 1));
    }
    for (final name in ['glass', 'clean']) {
      final look = CityLook.read(name);
      await tester.tap(find.byIcon(Icons.palette_outlined));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final item = find.text(look.title);
      await tester.scrollUntilVisible(item, 200, scrollable: find.descendant(of: find.byType(GridView), matching: find.byType(Scrollable)).first);
      await tester.ensureVisible(item);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(item);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(find.byType(VisitedGlobe), look.globe ? findsOneWidget : findsNothing);
      final row = tester.widget<CityLookRow>(find.byType(CityLookRow).first);
      row.onCenter();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }
  });

  test('months are written even in a language without date words', () {
    expect(monthLabel(DateTime(2026, 3), 'ko'), contains('2026'));
    expect(monthLabel(DateTime(2026, 3), 'xx'), contains('2026'));
  });

  test('only the second map gathers pins into a number', () {
    expect([for (final l in CityLook.values) if (l.gathers) l], [CityLook.painted]);
  });

  test('pins that cover each other are counted together', () {
    final a = CityPin(_all[17], color: Colors.red, size: 4), b = CityPin(_all[25], color: Colors.red, size: 4), far = CityPin(_all[5], color: Colors.red, size: 4);
    final spots = gatherPins([(a, const Offset(10, 10)), (b, const Offset(13, 10)), (far, const Offset(200, 10))], (p) => pinRadius(p, PinDress.flags));
    expect([for (final s in spots) s.count], [2, 1]);
  });
}
