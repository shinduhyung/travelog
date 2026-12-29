// 여행 메인 화면의 17가지 모양: 실제 나라 자료로 그리고, TRIP_SHOTS가 있으면 그림으로 남긴다.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show FlutterMap;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/screens/trip_log_list_screen.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_globe.dart';
import 'package:jidoapp/trips/trip_globe_map.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_orb.dart';
import 'package:jidoapp/trips/trip_pins.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3, this.continent, this.polygonsData, this.themeColor);
  @override
  final String name, isoA2, isoA3;
  @override
  final String? continent;
  @override
  final Color? themeColor;
  @override
  final List<List<List<LatLng>>> polygonsData;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

final _countries = () {
  final colors = {
    for (final c in jsonDecode(File('assets/country_color.json').readAsStringSync()) as List)
      '${(c as Map)['iso_a2']}': c,
  };
  Color? theme(Map<String, dynamic> p) {
    for (final c in colors.values) {
      if (c['iso_a2'] == p['iso_a2']) {
        for (final v in [c['theme_color_hex']]) {
          if (v is String && v.startsWith('#')) return Color(int.parse('FF${v.substring(1)}', radix: 16));
        }
      }
    }
    return null;
  }

  final json = jsonDecode(File('assets/custom.geo.json').readAsStringSync()) as Map<String, dynamic>;
  return <Country>[
    for (final f in (json['features'] as List).cast<Map<String, dynamic>>())
      if (f['properties'] case final Map<String, dynamic> p when p['name'] != 'Ashmore and Cartier Is.')
        _Land('${p['name']}', '${p['iso_a2_eh'] ?? p['iso_a2']}', '${p['adm0_a3']}', p['continent'] as String?, [
          for (final poly in (f['geometry']['type'] == 'MultiPolygon' ? f['geometry']['coordinates'] : [f['geometry']['coordinates']]) as List)
            [for (final ring in poly as List) [for (final q in ring as List) LatLng(((q as List)[1] as num).toDouble().clamp(-90, 90), (q[0] as num).toDouble())]],
        ], theme(p)),
  ];
}();

const _at = {
  'Paris': ('FR', 48.86, 2.35), 'London': ('GB', 51.5, -.12), 'Tokyo': ('JP', 35.7, 139.7), 'Kyoto': ('JP', 35.0, 135.8),
  'Rome': ('IT', 41.9, 12.5), 'Florence': ('IT', 43.77, 11.25), 'Bangkok': ('TH', 13.75, 100.5), 'Sydney': ('AU', -33.9, 151.2),
  'Barcelona': ('ES', 41.4, 2.17), 'Lisbon': ('PT', 38.7, -9.14), 'Istanbul': ('TR', 41.0, 29.0), 'New York': ('US', 40.7, -74.0),
  'Prague': ('CZ', 50.1, 14.4), 'Amsterdam': ('NL', 52.4, 4.9), 'Singapore': ('SG', 1.35, 103.8), 'Cape Town': ('ZA', -33.9, 18.4),
};

final _places = PlaceIndex([
  for (final MapEntry(key: name, value: (iso, la, lo)) in _at.entries)
    City(name: name, country: iso, countryIsoA2: iso, continent: '', population: 1, latitude: la, longitude: lo),
], _countries);

TripLogEntry _trip(String id, List<String> cities, String from, String to) => TripLogEntry(
  id: id, title: cities.join(' · '), content: 'x', date: DateTime.parse(from),
  startDate: DateTime.parse(from), endDate: DateTime.parse(to),
  summary: AiSummary(cities: [
    for (final c in cities)
      CitiesInCountry(countryName: _at[c]!.$1, cities: [CityVisitDetail(name: '$c|${_at[c]!.$1}', arrivalDate: from, departureDate: to, duration: '')]),
  ]),
);

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  List<Country> get allCountries => _countries;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

final _provider = _Countries();

ImageProvider _picture(String url) {
  final name = Uri.decodeComponent(url).split('/').last.split('.').first.replaceFirst('thumb_', '');
  final sticker = url.contains('top_cities');
  for (final path in [
    if (sticker) 'outputs/trip_logs_v2/img/app_st_$name.png',
    if (!sticker) 'outputs/trip_logs_v2/img/$name.jpg',
  ]) {
    if (File(path).existsSync()) return MemoryImage(File(path).readAsBytesSync());
  }
  return MemoryImage(Uint8List(0));
}

final _key = GlobalKey();

Widget _app(Widget child, {Size size = const Size(390, 844)}) => ChangeNotifierProvider<CountryProvider>.value(
  value: _provider,
  child: RepaintBoundary(
    key: _key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto'),
      home: MediaQuery(
        data: MediaQueryData(size: size, padding: const EdgeInsets.only(top: 47), disableAnimations: true),
        child: Scaffold(backgroundColor: Colors.white, body: child),
      ),
    ),
  ),
);

List<TripStop> _stops(List<String> names) => [
  for (final n in names) TripStop(name: n, iso: _at[n]!.$1, point: LatLng(_at[n]!.$2, _at[n]!.$3)),
];

Map<String, List<ImageProvider>> _images(List<TripStop> stops) => {
  for (final s in stops) s.name: [_picture('ranked_cities/${s.name.toLowerCase().replaceAll(' ', '_')}.jpg')],
};

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  final folder = Platform.environment['TRIP_SHOTS'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final image = await (_key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    Future<void> font(String family, String path) async {
      if (!File(path).existsSync()) return;
      final bytes = File(path).readAsBytesSync();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }

    await font('TripBold', 'assets/trips/trip_bold.ttf');
    await font('TripSemi', 'assets/trips/trip_semi.ttf');
    await font('TripAntique', 'assets/trips/trip_antique.ttf');
    await font('TravelogCondensed', 'assets/flight_covers/condensed.ttf');
    final roboto = FontLoader('Roboto');
    for (final f in ['segoeui', 'segoeuib', 'seguisb']) {
      final file = File('C:/Windows/Fonts/$f.ttf');
      if (file.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await roboto.load();
    await font('MaterialIcons', '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts/MaterialIcons-Regular.otf');
    TripArt.debugProvider = _picture;
  });
  tearDownAll(() => TripArt.debugProvider = null);
  setUp(() => TripMapStyle.chosen.value = TripMapStyle.countries);
  tearDown(() => TripMapStyle.chosen.value = TripMapStyle.countries);

  void view(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  final globes = [for (final s in TripMapStyle.values) if (s.globe) s];

  test('the way over the globe ends at both places and hides behind it', () {
    const camera = GlobeCamera(size: Size(400, 400), middle: Offset(200, 200), r: 150, lat: 45, lon: 0);
    const paris = LatLng(48.86, 2.35), york = LatLng(40.7, -74), sydney = LatLng(-33.9, 151.2);
    final (at, z) = camera.place(const LatLng(45, 0));
    expect((at - const Offset(200, 200)).distance, lessThan(.01));
    expect(z, closeTo(1, .001));
    expect(camera.place(sydney).$2, lessThan(0));
    final (path, from, to) = camera.leg(paris, york)!;
    expect((from, to), (0, 1));
    final m = path.computeMetrics().single;
    expect((m.getTangentForOffset(0)!.position - camera.place(paris).$1).distance, lessThan(.5));
    expect((m.getTangentForOffset(m.length)!.position - camera.place(york).$1).distance, lessThan(.5));
    final far = camera.leg(paris, sydney)!;
    expect(far.$2, 0);
    expect(far.$3, inExclusiveRange(.2, .9));
    expect(camera.leg(paris, paris), isNull);
  });

  for (final style in globes) {
    testWidgets('${style.name} draws trips far and near', (tester) async {
      view(tester, const Size(390, 844));
      await tester.runAsync(TripGlobe.loadEarth);
      TripMapStyle.chosen.value = style;
      for (final (name, cities) in [
        ('far', ['London', 'New York', 'Tokyo']),
        ('near', ['Paris', 'Amsterdam', 'Prague', 'Rome']),
        ('one', ['Lisbon']),
      ]) {
        final stops = _stops(cities);
        await tester.pumpWidget(_app(TripMap(
          key: ValueKey(name),
          stops: stops,
          images: _images(stops),
          rides: const [Icons.flight_rounded, Icons.flight_rounded, Icons.train_rounded],
          interactive: true,
          pin: 42,
          buttons: 55,
          padding: const EdgeInsets.fromLTRB(64, 125, 64, 300),
        )));
        await _settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(FlutterMap), findsNothing);
        expect(find.byType(TripGlobeMap), findsOneWidget);
        await _shot(tester, '${style.name}_$name');
      }
      // On a stamp, as in the list.
      await tester.pumpWidget(_app(Center(
        child: SizedBox(width: 126, height: 114, child: TripMap(stops: _stops(['Paris', 'Rome']), dots: true, labels: false, credit: false, padding: const EdgeInsets.all(20))),
      )));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _shot(tester, '${style.name}_stamp');
    });
  }

  testWidgets('a globe turns, comes nearer, and shows the trip again', (tester) async {
    view(tester, const Size(390, 844));
    TripMapStyle.chosen.value = TripMapStyle.globeNight;
    final stops = _stops(['Paris', 'Rome']);
    GlobeCamera camera() => (tester.widgetList<CustomPaint>(find.descendant(of: find.byType(TripGlobeMap), matching: find.byType(CustomPaint)))
        .firstWhere((p) => p.painter is TripGlobePainter).painter! as TripGlobePainter).camera;
    var tapped = -1;
    Widget map(int? selected) => _app(TripMap(stops: stops, interactive: true, selected: selected, onStop: (i) => tapped = i));
    await tester.pumpWidget(map(null));
    await _settle(tester);
    final before = camera();
    await tester.drag(find.byType(TripGlobeMap), const Offset(120, 0), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(camera().lon, lessThan(before.lon - 5));
    // Two fingers.
    final middle = tester.getCenter(find.byType(TripGlobeMap));
    final a = await tester.startGesture(middle - const Offset(0, 250)), b = await tester.startGesture(middle + const Offset(0, 250));
    await a.moveBy(const Offset(0, -30));
    await b.moveBy(const Offset(0, 100));
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(camera().r, greaterThan(before.r * 1.1));
    await tester.pumpWidget(map(1));
    await _settle(tester);
    expect(camera().lon, closeTo(12.5, .01));
    expect(camera().lat, closeTo(41.9, .01));
    await tester.pumpWidget(map(null));
    await _settle(tester);
    expect(camera().lon, closeTo(before.lon, .01));
    await tester.tap(find.byWidgetPredicate((w) => w is PinPicture && w.spot.name == 'Rome'));
    expect(tapped, 1);
    // Back to a flat map and to the globe again.
    TripMapStyle.chosen.value = TripMapStyle.paper;
    await _settle(tester);
    expect(find.byType(FlutterMap), findsOneWidget);
    TripMapStyle.chosen.value = TripMapStyle.globeDay;
    await _settle(tester);
    expect(find.byType(TripGlobeMap), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('previews of the globes', (tester) async {
    view(tester, const Size(400, 216));
    await tester.runAsync(TripGlobe.loadEarth);
    for (final style in globes) {
      const size = Size(400, 216);
      await tester.pumpWidget(RepaintBoundary(
        key: _key,
        child: CustomPaint(
          size: size,
          painter: TripGlobePainter(
            style,
            const GlobeCamera(size: size, middle: Offset(200, 108), r: 92, lat: 22, lon: 18),
            TripWorld.of(_countries, const ['FR', 'IT', 'EG']),
            TripGlobe.earth,
          ),
        ),
      ));
      await _shot(tester, 'preview_${style.name}');
    }
  });

  testWidgets('one city fills its card, more cities bring the map', (tester) async {
    view(tester, const Size(390, 900));
    Widget card(List<String> cities) {
      final entry = _trip(cities.join(), cities, '2026-04-04', '2026-04-11');
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: TripCard(entry: entry, facts: TripFacts.of(entry, _places), onTap: () {}, onRetry: () {}, onEdit: () {}, onFlags: () {}, onDelete: () {}),
      );
    }

    await tester.pumpWidget(_app(card(['Lisbon'])));
    await _settle(tester);
    expect(find.byType(TripMap), findsNothing);
    final picture = find.descendant(of: find.byType(TripCollage), matching: find.byType(ArtImage));
    expect(picture, findsOneWidget);
    expect(tester.getSize(picture), const Size(350, 230));
    await tester.pumpWidget(_app(SingleChildScrollView(child: Column(children: [card(['Lisbon']), card(['Tokyo', 'Kyoto'])]))));
    await _settle(tester);
    expect(find.byType(TripMap), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'cards');
  });

  testWidgets('the choice of looks', (tester) async {
    view(tester, const Size(390, 1100));
    await tester.pumpWidget(_app(Builder(builder: (context) => TextButton(onPressed: () => showTripMapStyles(context), child: const Text('go'))), size: const Size(390, 1100)));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await _settle(tester);
    expect(tester.getTopLeft(find.text('Countries')).dx, lessThan(tester.getTopLeft(find.text('Satellite')).dx));
    for (final s in globes) {
      expect(find.text(s.label), findsOneWidget);
    }
    await _shot(tester, 'styles');
  });
}
