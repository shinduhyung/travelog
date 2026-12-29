// 여행 여권: 디자인, 스티커 배치, 도시 넣고 빼기. TRIP_SHOTS가 있으면 그림으로 남긴다.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_passport.dart';
import 'package:jidoapp/trips/trip_passport_design.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _at = {
  'Paris': ('FR', 48.86, 2.35), 'London': ('GB', 51.5, -.12), 'Tokyo': ('JP', 35.7, 139.7), 'Kyoto': ('JP', 35.0, 135.8),
  'Rome': ('IT', 41.9, 12.5), 'Florence': ('IT', 43.77, 11.25), 'Bangkok': ('TH', 13.75, 100.5), 'Sydney': ('AU', -33.9, 151.2),
  'Barcelona': ('ES', 41.4, 2.17), 'Lisbon': ('PT', 38.7, -9.14), 'Istanbul': ('TR', 41.0, 29.0), 'Prague': ('CZ', 50.1, 14.4),
};
final _places = PlaceIndex([
  for (final MapEntry(key: name, value: (iso, la, lo)) in _at.entries)
    City(name: name, country: iso, countryIsoA2: iso, continent: '', population: 1, latitude: la, longitude: lo),
], const []);

TripLogEntry _trip(String id, List<String> cities, String from, String to, [List<DayTripLog> days = const []]) => TripLogEntry(
  id: id, title: cities.join(' · '), content: 'x', date: DateTime.parse(from), startDate: DateTime.parse(from), endDate: DateTime.parse(to),
  summary: AiSummary(dayTrips: days, cities: [
    for (final c in cities)
      CitiesInCountry(countryName: _at[c]!.$1, cities: [CityVisitDetail(name: '$c|${_at[c]!.$1}', arrivalDate: from, departureDate: to, duration: '')]),
  ]),
);

List<TripWithFacts> _year(int trips) => [
  for (final t in [
    _trip('a', ['Paris', 'London', 'Lisbon'], '2025-10-03', '2025-10-12', [DayTripLog(city: 'Sintra', iso: 'PT', date: '2025-10-11')]),
    _trip('b', ['Tokyo', 'Kyoto'], '2025-04-04', '2025-04-11'),
    _trip('c', ['Rome', 'Florence'], '2025-09-12', '2025-09-21'),
    _trip('d', ['Istanbul', 'Prague', 'Barcelona', 'Bangkok'], '2025-05-02', '2025-05-17'),
  ].take(trips)) (t, TripFacts.of(t, _places)),
];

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
      child: Scaffold(backgroundColor: Colors.white, body: child),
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

  void view(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PassportDesign.forget();
  });

  test('stickers stay on the page however many there are', () {
    for (final layout in PassportLayout.values) {
      for (var n = 1; n <= 40; n++) {
        final (spots, tall) = arrangeStickers(layout, n);
        expect(spots, hasLength(n), reason: '$layout $n');
        for (final s in spots) {
          expect(s.x, inInclusiveRange(s.size * .4, 1 - s.size * .4), reason: '$layout $n');
          expect(s.y, inInclusiveRange(s.size * .4, tall - s.size * .4), reason: '$layout $n');
        }
      }
    }
  });

  test('untouched it is the first nine cities with a night', () {
    final year = TripTotals(_year(4)).year;
    expect(year.all, hasLength(12));
    expect(const PassportDesign().shown(year), year.all.take(9));
    expect(year.all.last, 'Sintra');
    expect(const PassportDesign().shown(TripTotals(_year(1)).year), ['Paris', 'London', 'Lisbon']);
  });

  test('cities without a sticker of their own come last', () {
    addTearDown(() => TripArt.stickers = const {});
    TripArt.stickers = {'rome', 'tokyo', 'sintra'};
    final year = TripTotals(_year(4)).year;
    expect(year.first.take(4), ['Tokyo', 'Rome', 'Paris', 'London']);
    expect(year.all.take(3), ['Tokyo', 'Rome', 'Sintra']);
    expect(const PassportDesign().shown(year).take(3), ['Tokyo', 'Rome', 'Paris']);
    // Chosen by hand, a city keeps its place.
    expect(const PassportDesign(cities: ['Paris', 'Rome']).shown(year), ['Paris', 'Rome']);
  });

  test('the list of stickers is in the app', () {
    final names = File('assets/trips/stickers.txt').readAsStringSync().trim().split('\n').toSet();
    expect(names.length, greaterThan(4000));
    TripArt.stickers = names;
    addTearDown(() => TripArt.stickers = const {});
    for (final c in ['Paris', 'New York City', 'Seoul']) {
      expect(TripArt.hasSticker(c), isTrue, reason: c);
    }
    expect(TripArt.hasSticker('Nowhere at All'), isFalse);
  });

  test('cities come and go, and a design survives being saved', () async {
    final year = TripTotals(_year(4)).year;
    var d = const PassportDesign().toggled('Paris', year).toggled('Sintra', year);
    expect(d.shown(year), isNot(contains('Paris')));
    expect(d.shown(year).last, 'Sintra');
    d = d.loosened(year).moved('Rome', const StickerSpot(.2, .3, .4, .5)).copyWith(style: PassportStyle.gold);
    // One more in a page laid by hand finds a place of its own.
    d = d.toggled('Paris', year);
    expect(d.placed(year).$1.map((s) => s.$1), containsAll(['Paris', 'Sintra', 'Rome']));
    expect(d.free.keys.last, 'Rome');
    await d.save(2025);
    PassportDesign.forget();
    final again = await PassportDesign.load(2025);
    expect(again.toJson(), d.toJson());
    // A trip deleted since takes its city along; the last sticker stays.
    expect(again.shown((all: ['Tokyo'], first: ['Tokyo'])), ['Tokyo']);
    expect(const PassportDesign(cities: ['Tokyo']).toggled('Tokyo', year).shown(year), ['Tokyo']);
    expect(PassportDesign.read('{"style":"gone","free":{"Rome":[1]},"tall":"x"}').style, PassportStyle.night);
  });

  for (final style in PassportStyle.values) {
    testWidgets('${style.name} draws', (tester) async {
      view(tester, const Size(390, 900));
      for (final (name, size, text, trips, layout) in [
        (style.name, const Size(390, 900), 1.0, 4, PassportLayout.grid),
        ('${style.name}_scatter', const Size(390, 900), 1.0, 4, PassportLayout.scatter),
        ('', const Size(320, 700), 1.6, 1, PassportLayout.big),
        ('', const Size(390, 900), 1.0, 0, PassportLayout.grid),
      ]) {
        await tester.pumpWidget(_app(
          SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: TripPassportCard(year: 2025, trips: _year(trips), design: PassportDesign(style: style, layout: layout)))),
          size: size, text: text,
        ));
        await _settle(tester);
        expect(tester.takeException(), isNull);
        if (name.isNotEmpty) await _shot(tester, 'pp_$name');
      }
    });
  }

  testWidgets('design, layout and stickers are changed and kept', (tester) async {
    view(tester, const Size(390, 844));
    await tester.pumpWidget(_app(TripPassportScreen(year: 2025, trips: _year(4))));
    await _settle(tester);
    expect(find.byType(TripSticker), findsNWidgets(9));
    await tester.tap(find.text('Design'));
    await _settle(tester);
    await _shot(tester, 'pp_edit_style');
    await tester.tap(find.text('Suitcase'));
    await tester.tap(find.text('Layout'));
    await _settle(tester);
    await tester.tap(find.text('Scatter'));
    await _settle(tester);
    await _shot(tester, 'pp_edit_layout');
    await tester.tap(find.text('Stickers'));
    await _settle(tester);
    await _shot(tester, 'pp_edit_stickers');
    final page = find.byType(PassportStickers);
    int onPage() => find.descendant(of: page, matching: find.byType(TripSticker)).evaluate().length;
    await tester.tap(find.text('Paris'));
    await _settle(tester);
    expect(onPage(), 8);

    // A finger moves the sticker under it, and only that one.
    Finder sticker(String c) => find.descendant(of: page, matching: find.byWidgetPredicate((w) => w is TripSticker && w.city == c));
    final rome = tester.getCenter(sticker('Rome')), tokyo = tester.getCenter(sticker('Tokyo'));
    await tester.timedDrag(sticker('Rome'), const Offset(60, 70), const Duration(milliseconds: 400));
    await _settle(tester);
    expect((tester.getCenter(sticker('Rome')) - rome).distance, greaterThan(40));
    expect((tester.getCenter(sticker('Tokyo')) - tokyo).distance, lessThan(1));
    await _shot(tester, 'pp_edit_moved');
    await tester.tap(find.text('Done'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Share'), findsOneWidget);

    PassportDesign.forget();
    final kept = await PassportDesign.load(2025);
    expect((kept.style, kept.layout), (PassportStyle.suitcase, PassportLayout.free));
    expect(kept.free.keys.last, 'Rome');
  });

  testWidgets('small phone, large letters', (tester) async {
    view(tester, const Size(320, 568));
    await tester.pumpWidget(_app(TripPassportScreen(year: 2025, trips: _year(4)), size: const Size(320, 568), text: 1.6));
    await _settle(tester);
    await tester.tap(find.text('Design'));
    await _settle(tester);
    for (final tab in ['Layout', 'Stickers', 'Style']) {
      await tester.tap(find.text(tab));
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('the banner holds its name in one line', (tester) async {
    view(tester, const Size(320, 300));
    await tester.pumpWidget(_app(Align(alignment: Alignment.topCenter, child: TripPassportBanner(year: 2025, trips: _year(4))), size: const Size(320, 300), text: 1.3));
    await _settle(tester);
    expect(find.textContaining('2025 PASSPORT', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'pp_banner');
  });

  testWidgets('days and distance stay in one line, however long', (tester) async {
    // Round the world again and again: six digits of distance.
    final far = [
      for (var i = 0; i < 12; i++)
        for (final t in [_trip('$i', ['Paris', 'Sydney', 'London', 'Tokyo', 'Lisbon', 'Bangkok'], '2026-01-01', '2026-04-24')]) (t, TripFacts.of(t, _places)),
    ];
    for (final (width, text) in [(390.0, 1.0), (360.0, 1.0), (320.0, 1.0), (320.0, 1.6)]) {
      view(tester, Size(width, 200));
      await tester.pumpWidget(_app(
        Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.all(14), child: TripPassportBanner(year: 2026, trips: far))),
        size: Size(width, 200), text: text,
      ));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      final line = find.textContaining(' km');
      expect(tester.widget<Text>(line).data, matches(RegExp(r'\d{3},\d{3} km')));
      expect(tester.renderObject<RenderParagraph>(find.descendant(of: line, matching: find.byType(RichText))).didExceedMaxLines, isFalse);
      final right = [for (final e in find.byType(TripSticker).evaluate()) tester.getRect(find.byWidget(e.widget)).left].reduce((a, b) => a < b ? a : b);
      expect(tester.getRect(line).right, lessThanOrEqualTo(right + 4), reason: '$width $text');
      if (width == 360) await _shot(tester, 'pp_banner_long');
    }
  });

  testWidgets('the banner wears the style of its passport', (tester) async {
    view(tester, const Size(390, 620));
    for (final (i, style) in PassportStyle.values.indexed) {
      await PassportDesign(style: style).save(2020 + i);
    }
    await tester.pumpWidget(_app(
      SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          for (final (i, _) in PassportStyle.values.indexed) Padding(padding: const EdgeInsets.only(bottom: 14), child: TripPassportBanner(year: 2020 + i, trips: _year(4).sublist(i % 4))),
        ]),
      ),
      size: const Size(390, 620),
    ));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(TripPassportBanner).first).height, lessThan(80));
    await _shot(tester, 'pp_banners');
  });
}
