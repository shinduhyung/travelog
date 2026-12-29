// 여행 지도의 핀 10개와 선 10개, 교통수단 표시. TRIP_SHOTS가 있으면 그림으로 남긴다.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show FlutterMap, MapOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_pace.dart';
import 'package:jidoapp/trips/trip_pin_style.dart';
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
  void plain() {
    TripMapStyle.chosen.value = TripMapStyle.countries;
    TripPinStyle.chosen.value = TripPinStyle.photo;
    TripLineStyle.chosen.value = TripLineStyle.ribbon;
    TripRideIcons.shown.value = true;
  }

  setUp(plain);
  tearDown(plain);

  void view(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  const cities = ['Lisbon', 'Barcelona', 'Paris', 'Amsterdam', 'Prague', 'Rome'];
  const rides = [Icons.flight_rounded, Icons.train_rounded, Icons.train_rounded, Icons.flight_rounded, Icons.flight_rounded];
  List<TripStop> stops([List<String> names = cities]) => [
    for (final (i, n) in names.indexed) TripStop(name: n, iso: _at[n]!.$1, arrival: DateTime(2026, 5, 1), departure: DateTime(2026, 5, 1 + const [2, 4, 3, 2, 3, 5][i % 6]), point: LatLng(_at[n]!.$2, _at[n]!.$3)),
  ];
  Widget map({List<TripStop>? at, List<IconData?> by = rides, int? selected, ValueChanged<int>? onStop}) {
    final all = at ?? stops();
    return _app(TripMap(
      stops: all,
      images: _images(all),
      rides: by,
      interactive: true,
      pin: 42,
      selected: selected,
      onStop: onStop,
      buttons: 55,
      padding: const EdgeInsets.fromLTRB(64, 125, 64, 230),
    ));
  }

  Finder marks() => find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Standing');

  for (final style in TripPinStyle.values) {
    testWidgets('pins: ${style.name}', (tester) async {
      view(tester, const Size(390, 844));
      TripPinStyle.chosen.value = style;
      for (final ground in [TripMapStyle.countries, TripMapStyle.night, TripMapStyle.globeDay]) {
        TripMapStyle.chosen.value = ground;
        await tester.pumpWidget(map());
        await _settle(tester);
        expect(tester.takeException(), isNull);
        if (!style.hangs) expect(marks(), findsNWidgets(6));
        await _shot(tester, 'pin_${style.name}_${ground.name}');
      }
      TripMapStyle.chosen.value = TripMapStyle.countries;
      // One chosen, and a city that was seen twice.
      var tapped = -1;
      final twice = stops(['Paris', 'Rome', 'Paris']);
      await tester.pumpWidget(map(at: twice, selected: 1, onStop: (i) => tapped = i));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      if (!style.hangs) {
        expect(marks(), findsNWidgets(2));
        await tester.tap(find.descendant(of: marks().last, matching: find.byType(GestureDetector)).first);
        expect(tapped, 1, reason: 'the chosen one lies on top');
      }
      if (style == TripPinStyle.numbers) expect(find.text('1·3'), findsOneWidget);
      if (style == TripPinStyle.nights) expect(find.text('5'), findsOneWidget);
      await _shot(tester, 'pin_${style.name}_chosen');
    });
  }

  for (final style in TripLineStyle.values) {
    testWidgets('lines: ${style.name}', (tester) async {
      view(tester, const Size(390, 844));
      TripPinStyle.chosen.value = TripPinStyle.dots;
      TripLineStyle.chosen.value = style;
      for (final ground in [TripMapStyle.countries, TripMapStyle.night, TripMapStyle.globeDay]) {
        TripMapStyle.chosen.value = ground;
        await tester.pumpWidget(map());
        await _settle(tester);
        expect(tester.takeException(), isNull);
        // Short legs, as all are on a globe, have no room for a sign.
        if (!ground.globe) expect(find.byIcon(Icons.train_rounded), findsOneWidget);
        await _shot(tester, 'line_${style.name}_${ground.name}');
      }
      TripMapStyle.chosen.value = TripMapStyle.countries;
      await _settle(tester);
      expect(find.byIcon(Icons.train_rounded), findsOneWidget);
      TripRideIcons.shown.value = false;
      await tester.pump();
      expect(find.byIcon(Icons.train_rounded), findsNothing);
      expect(find.byIcon(Icons.flight_rounded), findsNothing);
    });
  }

  for (final on in [true, false]) {
    testWidgets('a trip that plays: rides ${on ? 'show only on their way' : 'stay away'}', (tester) async {
      view(tester, const Size(390, 844));
      TripRideIcons.shown.value = on;
      TripPinStyle.chosen.value = TripPinStyle.numbers;
      TripLineStyle.chosen.value = TripLineStyle.metro;
      final all = stops();
      final pace = TripPace(all, rides);
      await tester.pumpWidget(ChangeNotifierProvider<CountryProvider>.value(
        value: _provider,
        child: RepaintBoundary(
          key: _key,
          child: MaterialApp(home: TripMap(stops: all, images: _images(all), rides: rides, animate: true, padding: const EdgeInsets.fromLTRB(64, 125, 64, 230))),
        ),
      ));
      const step = 50;
      final seen = <IconData>{}, ms = <int, int>{};
      var shot = false;
      for (var t = 0; t < pace.total + 1500; t += step) {
        await tester.pump(const Duration(milliseconds: step));
        final way = pace.way((t + step) / pace.total), leg = way.floor(), moving = way != leg;
        final plane = find.byIcon(Icons.flight_rounded).evaluate().length, train = find.byIcon(Icons.train_rounded).evaluate().length;
        expect(plane + train, lessThanOrEqualTo(1), reason: 'at $t');
        if (!on) {
          expect(plane + train, 0);
          continue;
        }
        if (!moving) expect(plane + train, 0, reason: 'nobody travels at $t');
        // At the edges of a leg a frame may round either way.
        if (moving && way - leg > .05 && way - leg < .95) {
          expect(rides[leg] == Icons.flight_rounded ? plane : train, 1, reason: 'leg $leg at $t');
          seen.add(rides[leg]);
          ms[leg] = (ms[leg] ?? 0) + step;
          if (!shot && leg == 1 && way > 1.4) {
            shot = true;
            await _shot(tester, 'playing');
          }
        }
      }
      expect(seen, on ? {Icons.flight_rounded, Icons.train_rounded} : isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('a train takes longer than a plane over the same way', () {
    expect(TripPace.rideMs(600, Icons.train_rounded), greaterThan(TripPace.rideMs(600, Icons.flight_rounded)));
  });

  testWidgets('marks and names never cover each other', (tester) async {
    view(tester, const Size(390, 844));
    final many = [
      for (var i = 0; i < 20; i++)
        TripStop(name: 'Town $i', iso: 'IT', arrival: DateTime(2026, 5, 1), departure: DateTime(2026, 5, 2 + i % 6), point: LatLng(43 + (i % 5) * .7, 9 + (i ~/ 5) * .9 + i * .05)),
    ];
    for (final style in [TripPinStyle.flag, TripPinStyle.numbers, TripPinStyle.nights, TripPinStyle.names]) {
      TripPinStyle.chosen.value = style;
      await tester.pumpWidget(map(at: many, by: const []));
      await _settle(tester);
      final words = [for (final e in find.byWidgetPredicate((w) => w.runtimeType.toString() == 'PinWord').evaluate()) tester.getRect(find.byWidget(e.widget))];
      expect(words.length, greaterThan(4), reason: style.name);
      for (var i = 0; i < words.length; i++) {
        for (var j = i + 1; j < words.length; j++) {
          expect(words[i].deflate(1).overlaps(words[j].deflate(1)), isFalse, reason: '${style.name} $i $j');
        }
      }
      expect(tester.takeException(), isNull);
      await _shot(tester, 'many_${style.name}');
    }
  });

  testWidgets('the sheet switches between map, pins and lines', (tester) async {
    view(tester, const Size(390, 844));
    await tester.pumpWidget(_app(Stack(children: [
      Positioned.fill(child: TripMap(stops: stops(), images: _images(stops()), rides: rides, interactive: true, pin: 42, padding: const EdgeInsets.fromLTRB(64, 90, 64, 330))),
      Center(child: Builder(builder: (context) => TextButton(onPressed: () => showTripMapStyles(context), child: const Text('go')))),
    ])));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    for (final s in TripMapStyle.values) {
      expect(find.text(s.label), findsOneWidget);
    }
    await tester.tap(find.text('Pins'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sticker'));
    await _settle(tester);
    expect(TripPinStyle.chosen.value, TripPinStyle.sticker);
    await _shot(tester, 'sheet_pins');
    await tester.tap(find.text('Lines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Colors'));
    await tester.pumpAndSettle();
    expect(find.byType(Switch), findsNothing);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect([for (final s in tester.widgetList<Switch>(find.byType(Switch))) s.value], [true, true]);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 0);
    await _shot(tester, 'sheet_settings');
    final bar = tester.getRect(find.byType(Slider));
    await tester.tapAt(Offset(bar.right - 26, bar.center.dy));
    await tester.pumpAndSettle();
    expect(TripPlayback.speed.value, 2.5);
    await tester.tapAt(Offset(bar.left + 26, bar.center.dy));
    await tester.pumpAndSettle();
    expect(TripPlayback.speed.value, closeTo(.4, .001));
    await tester.tap(find.text('Match length of stay'));
    await tester.pumpAndSettle();
    expect(TripPlayback.byNights.value, isFalse);
    await tester.tap(find.byType(Switch).first);
    await _settle(tester);
    expect((TripLineStyle.chosen.value, TripRideIcons.shown.value), (TripLineStyle.colors, false));
    await _shot(tester, 'sheet_lines');
    final prefs = await SharedPreferences.getInstance();
    expect([prefs.get('trip_pin_style'), prefs.get('trip_line_style'), prefs.get('trip_ride_icons')], ['sticker', 'colors', false]);
    expect([prefs.get('trip_play_by_nights'), prefs.get('trip_play_speed')], [false, closeTo(.4, .001)]);
    await TripPlayback.stayByNights(true);
    await TripPlayback.run(1);
    expect(tester.takeException(), isNull);
  });

  test('stays by their nights, or all the same', () async {
    TripStop at(String name, double lon, int nights) =>
        TripStop(name: name, point: LatLng(45, lon), arrival: DateTime(2026, 5, 1), departure: DateTime(2026, 5, 1 + nights));
    TripPace pace() => TripPace([at('a', 0, 1), at('b', 5, 6), at('c', 9, 1), at('d', 12, 1)], const [null, null, null]);
    int rest(TripPace p, int stop) => [for (var i = 0; i <= 4000; i++) if (p.way(i / 4000) == stop) i].length * p.total ~/ 4000;
    // The first place holds a little longer, so that the start is seen.
    expect(rest(pace(), 1) / rest(pace(), 2), closeTo(6, .3));
    expect(pace().way(pace().when(1.5)), closeTo(1.5, .001));
    // Once up and down for every night, and never on the way.
    final p = pace(), ups = <int, int>{};
    var was = 0.0;
    for (var i = 0; i <= 8000; i++) {
      final (stop, lift) = p.beat(i / 8000);
      if (lift > .5 && was <= .5) ups[stop] = (ups[stop] ?? 0) + 1;
      if (lift > 0) expect(p.way(i / 8000), closeTo(stop, .001));
      was = lift;
    }
    expect(ups, {0: 1, 1: 6, 2: 1, 3: 1});
    await TripPlayback.stayByNights(false);
    expect(rest(pace(), 1) / rest(pace(), 2), closeTo(1, .05));
    await TripPlayback.stayByNights(true);
    await TripPlayback.run(2);
    expect(TripPlayback.ms(1000), 500);
    await TripPlayback.run(1);
  });

  testWidgets('previews', (tester) async {
    view(tester, const Size(224, 192));
    Future<void> tile(String name, List<TripStop> all, EdgeInsets padding) async {
      await tester.pumpWidget(_app(TripMap(key: ValueKey(name), stops: all, images: _images(all), padding: padding, pin: 52, credit: false), size: const Size(224, 192)));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _shot(tester, 'tile_$name');
    }

    for (final s in TripPinStyle.values) {
      TripPinStyle.chosen.value = s;
      TripLineStyle.chosen.value = TripLineStyle.fine;
      // The place lies low, so that a picture has room over it.
      final low = s.hangs ? 4.1 : s == TripPinStyle.round ? 2.4 : s == TripPinStyle.flag ? 1.2 : 0.0;
      final paris = stops(const ['Paris', 'Rome', 'Barcelona']).first;
      await tester.pumpWidget(_app(
        FlutterMap(
          key: ValueKey(s),
          options: MapOptions(initialCenter: LatLng(48.86 + low, 2.35), initialZoom: 4),
          children: [
            const TripTiles(visited: {'FR', 'ES', 'IT', 'DE', 'GB'}),
            TripPins(
              scale: s.hangs ? 1.12 : s == TripPinStyle.round ? 1.9 : 1.6,
              nameScale: s.hangs ? 1 : 1.3,
              spots: [PinSpot(id: 0, point: paris.point!, name: 'Paris', note: '4 nights', weight: 4, turn: '1', flag: 'FR', images: _images([paris])['Paris']!)],
            ),
          ],
        ),
        size: const Size(224, 192),
      ));
      await _settle(tester);
      await _shot(tester, 'tile_pin_${s.name}');
    }
    TripPinStyle.chosen.value = TripPinStyle.dots;
    for (final s in TripLineStyle.values) {
      TripLineStyle.chosen.value = s;
      await tile('line_${s.name}', stops(const ['Lisbon', 'Paris', 'Rome']), const EdgeInsets.all(38));
    }
  });
}
