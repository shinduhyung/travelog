// 도시 메뉴의 구경·공유용 디자인: 도시가 찍히고, 공유 그림이 나오고, 안쪽 디자인을 건드리지 않는지 본다.
// GALLERY_SHOTS=<폴더>를 주면 그림으로 남긴다.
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
import 'package:jidoapp/screens/city_map_gallery_screen.dart';
import 'package:jidoapp/services/ad_service.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:jidoapp/widgets/city_looks.dart';
import 'package:jidoapp/widgets/drawn_globes.dart';
import 'package:jidoapp/widgets/drawn_map.dart';
import 'package:jidoapp/widgets/share_card.dart';
import 'package:jidoapp/widgets/themed_map_view.dart';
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
  final shots = Platform.environment['GALLERY_SHOTS'];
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

  Widget app(Widget home) => MultiProvider(
    providers: [
      ChangeNotifierProvider<CityProvider>.value(value: _Cities()),
      ChangeNotifierProvider<CountryProvider>.value(value: _Countries()),
    ],
    child: MaterialApp(debugShowCheckedModeBanner: false, home: RepaintBoundary(key: const ValueKey('shot'), child: home)),
  );
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 1));
    }
  }

  Future<void> shot(WidgetTester tester, String name, double ratio) async {
    if (shots == null) return;
    final png = await tester.runAsync(() async {
      final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot'))).toImage(pixelRatio: ratio);
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    });
    File('$shots/$name.png').writeAsBytesSync(png!);
  }

  void size(WidgetTester tester, double w, double h) {
    tester.view
      ..physicalSize = Size(w, h)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  for (final t in [...MapTheme.cityFlat, ...MapTheme.cityGlobes]) {
    testWidgets('${t.id} shows the cities and is shared, keeping nothing', (tester) async {
      SharedPreferences.setMockInitialValues({cityLookPrefKey: 'dots', mapThemePrefKey: 'd_sky'});
      size(tester, 390, 780);
      await tester.pumpWidget(app(CityMapGalleryScreen(theme: t)));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('22 cities in 19 countries'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsNothing);
      expect(find.byIcon(Icons.palette_outlined), findsNothing);
      await shot(tester, t.id, 1.5);

      final card = ShareCard(kicker: 'My travel map', title: t.name, done: 22, total: 0, note: 'cities in 19 countries', style: ShareStyle.of(t.id, old: false));
      final png = await tester.runAsync(() => t.isGlobe
          ? tester.state<VisitedGlobeState>(find.byType(VisitedGlobe)).exportPng(card)
          : tester.state<DrawnWorldMapState>(find.byType(DrawnWorldMap)).exportPng(card));
      expect(png!.length, greaterThan(20000));
      if (shots != null) File('$shots/${t.id}_share.png').writeAsBytesSync(png);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(cityLookPrefKey), 'dots');
      expect(prefs.getString(mapThemePrefKey), 'd_sky');

      if (shots != null) {
        size(tester, 480, 326);
        final color = cityPinColor(t.look!), been = [for (final c in _all) if (_Cities().been.contains(c.name)) c];
        final pins = [if (color != null) for (final c in been) CityPin(c, color: color, size: 4)];
        final lands = {for (final c in been) ?_Countries().countriesByIso[c.countryIsoA2]?.isoA3};
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app(t.isGlobe
            ? VisitedGlobe(countries: _countries, visited: lands, look: t.look, cities: [for (final c in been) GlobeCity(c.name, c.latitude, c.longitude)], centre: (38, 24), pins: pins, city: CityLook.clean, dress: PinDress.dots, overlayPadding: t.look == DrawnLook.sunrise ? EdgeInsets.zero : const EdgeInsets.symmetric(vertical: 8))
            : DrawnWorldMap(look: t.look!, countries: _countries, visited: lands, pins: pins)));
        await settle(tester);
        await shot(tester, 'thumb_cities_${t.id}', 1);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the picker opens the map, and back returns to the picker', (tester) async {
    PremiumLock.debugSubscribed = true;
    SharedPreferences.setMockInitialValues({});
    size(tester, 390, 780);
    await tester.pumpWidget(app(Builder(builder: (context) => TextButton(onPressed: () => openCityMapGallery(context), child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Classic'), findsNothing);
    expect(find.text('Historic maps'), findsNothing);
    await tester.tap(find.text('School Atlas'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CityMapGalleryScreen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Clear Sky'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<DrawnWorldMap>(find.byType(DrawnWorldMap)).look, DrawnLook.sky);
    expect((await SharedPreferences.getInstance()).getKeys().intersection({cityLookPrefKey, mapThemePrefKey}), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
}
