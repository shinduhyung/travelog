// 화면에서 바로 그리는 나라 지도 23종(기본 지도까지 24종): 실제 나라 자료로 그리고, 나라를 누르고,
// 메뉴에서 구경할 때와 안에서 고를 때의 차이를 본다.
// DRAWN_SHOTS=<폴더>를 주면 그림으로, DRAWN_THUMBS=1이면 고르는 창 그림도 남긴다.
// ignore_for_file: implementation_imports
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/src/google_fonts_base.dart' as fonts;
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/countries_map_screen.dart';
import 'package:jidoapp/services/ad_service.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_globe.dart';
import 'package:jidoapp/utils/premium_lock.dart';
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
  List<String> listAssets() => [for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'test-fonts/Poppins-$w.ttf'];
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

const _been = {'KOR', 'JPN', 'THA', 'SGP', 'TUR', 'FRA', 'ITA', 'ESP', 'PRT', 'GBR', 'CZE', 'AUT', 'NLD', 'EGY', 'ZAF', 'ARE', 'USA', 'MEX', 'BRA', 'AUS'};
final _cities = [
  GlobeCity('Paris', 48.86, 2.35), GlobeCity('London', 51.5, -.12), GlobeCity('Rome', 41.9, 12.5), GlobeCity('Istanbul', 41, 29),
  GlobeCity('Cairo', 30.06, 31.25), GlobeCity('Dubai', 25.08, 55.31), GlobeCity('Lisbon', 38.7, -9.14), GlobeCity('Cape Town', -33.9, 18.4),
  GlobeCity('Bangkok', 13.75, 100.5), GlobeCity('Tokyo', 35.7, 139.7), GlobeCity('Sydney', -33.9, 151.2),
];

class _Provider extends ChangeNotifier implements CountryProvider {
  final details = {for (final c in _countries) if (_been.contains(c.isoA3)) c.name: VisitDetails(isVisited: true)};
  @override
  bool get isLoading => false;
  @override
  List<Country> get allCountries => _countries;
  @override
  Map<String, VisitDetails> get visitDetails => details;
  @override
  Set<String> get visitedCountries => {for (final e in details.entries) if (e.value.isVisited) e.key};
  @override
  String? get homeCountryIsoA3 => null;
  @override
  Map<String, Color> get continentColors => const {};
  @override
  void setVisitedStatus(String name, bool value) {
    details[name] = VisitDetails(isVisited: value);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _live = [...MapTheme.globes, ...MapTheme.modern].where((t) => t.look != null).toList();

Widget _view(MapTheme t, {GlobalKey? key, String? selected, ValueChanged<String?>? onTap, EdgeInsets pad = EdgeInsets.zero}) => t.isGlobe
    ? VisitedGlobe(key: key, countries: _countries, visited: _been, look: t.look, cities: _cities, centre: (38, 24), overlayPadding: pad, selectedIso: selected, onTapCountry: onTap)
    : DrawnWorldMap(key: key, look: t.look!, countries: _countries, visited: _been, selectedIso: selected, onTapCountry: onTap);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 1));
  }
}

Future<Uint8List> _png(WidgetTester tester, double ratio) async => (await tester.runAsync(() async {
  final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot'))).toImage(pixelRatio: ratio);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}))!;

void main() {
  final shots = Platform.environment['DRAWN_SHOTS'];
  setUpAll(() async {
    AdService.instance.setUiOverlayActive();
    fonts.assetManifest = _Fonts();
    // 글꼴만 가짜로 주고, 나머지 자산은 진짜 파일에서 읽는다.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', (message) async {
      final key = Uri.decodeFull(utf8.decode(message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes)));
      if (key == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<Object?, Object?>{});
      }
      if (key == 'AssetManifest.json') {
        return ByteData.sublistView(utf8.encode('{}'));
      }
      if (key.startsWith('test-fonts/')) {
        final f = File('C:/Windows/Fonts/segoeui.ttf');
        return f.existsSync() ? ByteData.sublistView(f.readAsBytesSync()) : null;
      }
      final built = File('build/unit_test_assets/$key');
      if (built.existsSync()) return ByteData.sublistView(built.readAsBytesSync());
      final direct = File(key);
      return direct.existsSync() ? ByteData.sublistView(direct.readAsBytesSync()) : null;
    });
    TripArt.debugProvider = (url) {
      final name = Uri.decodeFull(url).split('/').last.split('.').first;
      final file = File('outputs/city_map_designs/img/st_$name.png');
      return file.existsSync() ? FileImage(file) : MemoryImage(Uint8List(0));
    };
    SharedPreferences.setMockInitialValues({});
    await TripGlobe.loadEarth();
    expect(TripGlobe.earth, isNotNull);
    await (FontLoader('TripAntique')..addFont(rootBundle.load('assets/trips/trip_antique.ttf'))).load();
    final segoe = File('C:/Windows/Fonts/segoeui.ttf');
    if (segoe.existsSync()) {
      await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(segoe.readAsBytesSync())))).load();
    }
  });

  for (final t in _live) {
    testWidgets('${t.id} is drawn, answers taps and can be shared', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 780)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      String? tapped = 'none';
      final key = GlobalKey();
      Widget app(String? selected) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(key: const ValueKey('shot'), child: _view(t, key: key, selected: selected, onTap: (iso) => tapped = iso, pad: const EdgeInsets.only(top: 90, bottom: 130))),
      );
      await tester.pumpWidget(app(null));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      if (shots != null) File('$shots/${t.id}.png').writeAsBytesSync(await _png(tester, 1.5));
      // 지구본은 가운데가 그리스 근처, 평면은 적도 아프리카 근처.
      final at = tester.getCenter(find.byKey(key)) + (t.look == DrawnLook.sunrise ? const Offset(0, 60) : t.isGlobe ? const Offset(20, 20) : const Offset(20, 0));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tapped, isNot('none'));
      await tester.pumpWidget(app('EGY'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      final card = ShareCard(kicker: 'My travel map', title: t.name, done: 20, total: 200, style: ShareStyle.of(t.id, old: false));
      final png = await tester.runAsync(() => t.isGlobe ? (key.currentState! as VisitedGlobeState).exportPng(card) : (key.currentState! as DrawnWorldMapState).exportPng(card));
      expect(png!.length, greaterThan(20000));
      if (shots != null) File('$shots/${t.id}_share.png').writeAsBytesSync(png);
    });
  }

  if (Platform.environment['DRAWN_THUMBS'] != null) {
    testWidgets('pictures for the picker', (tester) async {
      tester.view
        ..physicalSize = const Size(480, 326)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final t in _live) {
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(key: const ValueKey('shot'), child: _view(t, key: GlobalKey(), pad: t.isGlobe && t.look != DrawnLook.sunrise ? const EdgeInsets.symmetric(vertical: 8) : EdgeInsets.zero)),
        ));
        await _settle(tester);
        File('$shots/thumb_${t.id}.png').writeAsBytesSync(await _png(tester, 1));
      }
    });
  }

  test('neighbours never share a colour in the atlas', () {
    final shapes = DrawnShapes.of(_countries);
    Color c(String iso) => shapes.atlasColor(iso, been: false);
    for (final (a, b) in const [('FR', 'DE'), ('FR', 'ES'), ('US', 'CA'), ('US', 'MX'), ('CN', 'IN'), ('BR', 'AR'), ('EG', 'LY'), ('RU', 'KZ')]) {
      expect(c(a), isNot(c(b)), reason: '$a $b');
    }
    expect(shapes.at(const LatLng(46.5, 2.5)), 'FRA');
    expect(shapes.at(const LatLng(0, -30)), isNull);
  });

  Future<_Provider> open(WidgetTester tester, {MapTheme? preview}) async {
    final provider = _Provider();
    await tester.pumpWidget(ChangeNotifierProvider<CountryProvider>.value(
      value: provider,
      child: MaterialApp(home: CountriesMapScreen(preview: preview)),
    ));
    await _settle(tester);
    return provider;
  }

  testWidgets('the default map comes first and makes 24 with the drawn ones', (tester) async {
    expect(MapTheme.insideFlat.length, 12);
    expect(MapTheme.insideFlat.first, isNull);
    expect(MapTheme.insideGlobes.length, 12);
    SharedPreferences.setMockInitialValues({mapThemePrefKey: 'd_sky'});
    tester.view
      ..physicalSize = const Size(390, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);
    await tester.tap(find.byIcon(Icons.palette_outlined));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Historic maps'), findsNothing);
    expect(find.byType(Tab), findsNWidgets(2));
    final classic = tester.getTopLeft(find.text('Classic')), sky = tester.getTopLeft(find.text('Clear Sky').last);
    expect(classic.dy, sky.dy);
    expect(classic.dx, lessThan(sky.dx));
    await tester.tap(find.text('Classic'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(DrawnWorldMap), findsNothing);
    expect((await SharedPreferences.getInstance()).getString(mapThemePrefKey), isNull);
    if (shots != null) {
      await _settle(tester);
      final view = tester.binding.renderViews.first;
      final png = await tester.runAsync(() async {
        final image = await (view.debugLayer! as OffsetLayer).toImage(view.paintBounds, pixelRatio: 2);
        return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      });
      File('$shots/classic.png').writeAsBytesSync(png!);
    }
  });

  testWidgets('the menu and the map keep separate designs', (tester) async {
    PremiumLock.debugSubscribed = true;
    addTearDown(() => PremiumLock.debugSubscribed = null);
    // 메뉴에만 있는 디자인은 안에 적용되지 않는다.
    for (final id in ['globe', 'night', 'wald', 'pixel']) {
      expect(MapTheme.usable(id), isNull, reason: id);
    }
    expect(MapTheme.usable('g_stickers')?.id, 'g_stickers');
    expect(MapTheme.menuGlobes.any((t) => t.id == 'g_stickers'), isFalse);
    // 안에서 바꾼 색은 메뉴에서 구경하는 지도에 옮겨 가지 않는다.
    SharedPreferences.setMockInitialValues({mapThemePrefKey: 'd_sky', 'mapThemeColorMode_d_sky': 'single', 'mapThemeColor_d_sky': 0xFF00FF00});
    DrawnWorldMap map() => tester.widget(find.byType(DrawnWorldMap));
    await open(tester);
    expect(map().tints, isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    await open(tester, preview: MapTheme.byId('d_sky'));
    expect(map().tints, isEmpty);
  });

  testWidgets('a design seen from the menu is not kept, and nothing can be changed there', (tester) async {
    SharedPreferences.setMockInitialValues({mapThemePrefKey: 'd_sky'});
    await open(tester, preview: MapTheme.byId('d_atlas'));
    expect(tester.widget<DrawnWorldMap>(find.byType(DrawnWorldMap)).look, DrawnLook.atlas);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byIcon(Icons.palette_outlined), findsNothing);
    tester.widget<DrawnWorldMap>(find.byType(DrawnWorldMap)).onTapCountry!('EGY');
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(mapThemePrefKey), 'd_sky');
    // 구경을 마치고 나가도 적용해 둔 디자인은 그대로.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(prefs.getString(mapThemePrefKey), 'd_sky');
  });

  testWidgets('a design picked inside stays, and countries are added and removed on it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final provider = await open(tester);
    expect(find.byType(DrawnWorldMap), findsNothing);
    await tester.tap(find.byIcon(Icons.palette_outlined));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Modern maps'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Clear Sky'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    DrawnWorldMap map() => tester.widget(find.byType(DrawnWorldMap));
    expect(map().look, DrawnLook.sky);
    expect((await SharedPreferences.getInstance()).getString(mapThemePrefKey), 'd_sky');
    expect(find.byType(FloatingActionButton), findsOneWidget);

    map().onTapCountry!('LBY');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.radio_button_unchecked_rounded));
    await tester.pump();
    expect(map().visited, contains('LBY'));
    expect(map().look, DrawnLook.sky);
    await tester.tap(find.byIcon(Icons.check_circle_rounded));
    await tester.pump();
    expect(map().visited, isNot(contains('LBY')));
    expect(provider.visitedCountries, isNot(contains('Libya')));

    // 나갔다 다시 열어도 그대로.
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(map().look, DrawnLook.sky);
  });
}
