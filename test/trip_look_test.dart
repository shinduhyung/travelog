// 여행 메인 화면의 17가지 모양: 실제 나라 자료로 그리고, TRIP_SHOTS가 있으면 그림으로 남긴다.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/screens/trip_log_list_screen.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_look.dart';
import 'package:jidoapp/trips/trip_look_header.dart';
import 'package:jidoapp/trips/trip_orb.dart';
import 'package:jidoapp/trips/trip_passport.dart';
import 'package:latlong2/latlong.dart';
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

final _trips = [
  _trip('a', ['Paris', 'London'], '2026-10-03', '2026-10-12'),
  _trip('b', ['Tokyo', 'Kyoto'], '2026-04-04', '2026-04-11'),
  _trip('c', ['Rome', 'Florence'], '2025-09-12', '2025-09-21'),
  _trip('d', ['Bangkok'], '2025-05-02', '2025-05-07'),
  _trip('e', ['Sydney'], '2025-01-18', '2025-01-28'),
  _trip('f', ['Barcelona', 'Lisbon'], '2024-10-05', '2024-10-13'),
  _trip('g', ['Istanbul'], '2024-06-14', '2024-06-18'),
  _trip('h', ['New York'], '2024-02-09', '2024-02-15'),
  _trip('i', ['Prague', 'Amsterdam'], '2023-09-22', '2023-09-30'),
  _trip('j', ['Singapore'], '2023-03-03', '2023-03-06'),
  _trip('k', ['Cape Town'], '2022-11-10', '2022-11-20'),
];

TripLookData _data(List<TripLogEntry> trips, [void Function(String)? open]) => TripLookData(
  trips: [for (final t in trips) (t, TripFacts.of(t, _places))],
  countries: _countries, places: _places, onOpen: open ?? (_) {},
);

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

Widget _app(Widget child, {Size size = const Size(390, 844), double text = 1}) => RepaintBoundary(
  key: _key,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Roboto'),
    home: MediaQuery(
      data: MediaQueryData(size: size, padding: const EdgeInsets.only(top: 47), disableAnimations: true, textScaler: TextScaler.linear(text)),
      child: Scaffold(backgroundColor: Colors.white, body: SingleChildScrollView(child: child)),
    ),
  ),
);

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
  testWidgets('passport shows stickers without paper', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    TripArt.debugProvider = _picture;
    final data = _data(_trips);
    await tester.pumpWidget(_app(Column(children: [
      TripPassportBanner(year: 2026, trips: data.trips),
      const SizedBox(height: 16),
      TripPassportCard(year: 2026, trips: data.trips),
    ]), size: const Size(390, 1000)));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(TripSticker), findsNWidgets(12));
    expect(
      find.descendant(of: find.byType(TripSticker), matching: find.byWidgetPredicate((w) => w is DecoratedBox)),
      findsNothing,
    );
    await _shot(tester, 'passport');
  });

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
  tearDown(() => TripLook.chosen.value = TripLook.lights);

  void view(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  for (final look in TripLook.values) {
    testWidgets('${look.name} draws', (tester) async {
      view(tester, const Size(390, 844));
      TripLook.chosen.value = look;
      final opened = <String>[];
      await tester.pumpWidget(_app(TripLookHeader(data: _data(_trips, opened.add), onSearch: () {})));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _shot(tester, look.name);

      // Narrow phone with large letters, a tablet, one trip and none.
      for (final (size, scale, trips) in [
        (const Size(320, 640), 1.6, _trips),
        (const Size(820, 1180), 1.0, _trips),
        (const Size(390, 844), 1.0, _trips.take(1).toList()),
        (const Size(390, 844), 1.0, <TripLogEntry>[]),
      ]) {
        view(tester, size);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(TripLookHeader(data: _data(trips), onSearch: () {}), size: size, text: scale));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: '$size with ${trips.length} trips');
        if (size.width == 820) await _shot(tester, 'tablet_${look.name}');
        if (trips.length == 1 && Platform.environment['TRIP_SHOTS'] != null) {
          await _settle(tester);
          await _shot(tester, 'one_${look.name}');
        }
      }
    });
  }

  testWidgets('a look is chosen, shown at once and remembered', (tester) async {
    view(tester, const Size(390, 844));
    await tester.pumpWidget(_app(TripLookHeader(data: _data(_trips), onSearch: () {})));
    await tester.tap(find.byTooltip('Choose a style'));
    await tester.pumpAndSettle();
    await _settle(tester);
    expect(find.byType(TripLookSheet), findsOneWidget);
    // The pen drawing was left out on purpose.
    expect(TripLook.values.where((l) => l.isGlobe).length, 9);
    expect(TripLook.values.where((l) => !l.isGlobe).length, 8);
    await _shot(tester, 'sheet');
    await tester.tap(find.text('Suitcase').last);
    await tester.pump();
    expect(TripLook.chosen.value, TripLook.suitcase);
    TripLook.chosen.value = TripLook.lights;
    await TripLook.load();
    expect(TripLook.chosen.value, TripLook.suitcase);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a choice it is another globe every time', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final lately = <TripLook>[], seen = <TripLook>{};
    for (var i = 0; i < 120; i++) {
      await TripLook.load();
      final now = TripLook.chosen.value;
      expect(now.isGlobe, isTrue);
      // None comes again within five times.
      expect(lately.reversed.take(5), isNot(contains(now)));
      lately.add(now);
      seen.add(now);
    }
    expect(lately.first, TripLook.continents);
    expect(seen.length, 9);
    // One that is kept stays, until random is chosen again.
    view(tester, const Size(390, 844));
    await tester.pumpWidget(_app(TripLookHeader(data: _data(_trips), onSearch: () {})));
    await tester.tap(find.byTooltip('Choose a style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Antique').last);
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await TripLook.load();
      expect((TripLook.chosen.value, TripLook.random.value), (TripLook.antique, false));
    }
    await tester.tap(find.text('Random'));
    await tester.pump();
    expect(TripLook.random.value, isTrue);
    expect(TripLook.chosen.value, isNot(TripLook.antique));
    await _settle(tester);
    await _shot(tester, 'sheet_random');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('the overseas parts of France are not a trip to France', () {
    final world = TripWorld.of(_countries, ['FR']);
    expect(world.visited.length, 1);
    expect(world.visited.single.rings.every((r) => r[2] > .6), isTrue);
    expect(world.others.where((l) => l.country.isoA2 == 'FR').length, 1);
    expect(const TripLogListScreen(), isA<Widget>());
  });

  testWidgets('a globe turns by hand and by itself', (tester) async {
    view(tester, const Size(390, 844));
    TripLook.chosen.value = TripLook.raised;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: TripLookHeader(data: _data(_trips), onSearch: () {})))));
    final watch = Stopwatch()..start();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    debugPrint('40 pictures in ${watch.elapsedMilliseconds} ms');
    await tester.drag(find.byType(TripOrb), const Offset(-120, 0));
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a cover, a strip and a month open their trip', (tester) async {
    view(tester, const Size(390, 1200));
    final opened = <String>[];
    Future<void> show(TripLook look) async {
      TripLook.chosen.value = look;
      await tester.pumpWidget(_app(TripLookHeader(data: _data(_trips, opened.add), onSearch: () {}), size: const Size(390, 1200)));
      await tester.pump(const Duration(milliseconds: 400));
    }

    await show(TripLook.cover);
    await tester.tapAt(const Offset(200, 260));
    await show(TripLook.calendar);
    await tester.tap(find.text('JPN'));
    await show(TripLook.strips);
    await tester.tap(find.text('SYDNEY'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(opened, ['a', 'b']);
    await tester.tap(find.text('SYDNEY'));
    expect(opened, ['a', 'b', 'e']);
  });
}
