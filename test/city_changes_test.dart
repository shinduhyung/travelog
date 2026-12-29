// 도시 목록이 바뀐 사람에게 보여 줄 내역과, 합쳐진 곳을 다시 따로 두는 계산을 본다.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/screens/city_changes_screen.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/utils/city_changes.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/widgets/city_agree_dialog.dart';
import 'package:jidoapp/widgets/notices/app_open_notice_dialogs.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> visit(String name, {String? arrival, String memo = '', List<String> photos = const [], double rating = 0, bool home = false}) =>
    CityVisitDetail(
      name: name,
      memo: memo,
      photos: [...photos],
      rating: rating,
      isHome: home,
      visitDateRanges: [DateRange(arrival: arrival == null ? null : DateTime.parse(arrival))],
    ).toJson();

final raw = <String, dynamic>{
  'Brooklyn': visit('Brooklyn', arrival: '2024-05-01', memo: 'Pizza', photos: ['b.jpg'], rating: 5),
  'New York City': visit('New York City', memo: 'First trip', rating: 3),
  'Manhattan': visit('Manhattan'),
  'Queens': visit('Queens', photos: ['q.jpg']),
  'Shinagawa': visit('Shinagawa'),
  'Sevilla': visit('Sevilla'),
  'Köln': visit('Köln'),
  'Taoyuan City': visit('Taoyuan City'),
  'Grogol': visit('Grogol'),
  'Paris': visit('Paris'),
};

class _Cities extends ChangeNotifier implements CityProvider {
  _Cities(this.cityChanges, this.allCities);
  @override
  final CityChanges? cityChanges;
  @override
  final List<City> allCities;
  @override
  bool get isLoading => false;
  @override
  int get totalVisitedCount => 6 + (cityChanges?.moves.values.where((m) => m.separate != null).length ?? 0);
  final asked = <(List<String>, bool)>[];
  @override
  Future<void> setCitiesSeparate(Iterable<String> oldKeys, bool separate) async {
    asked.add((oldKeys.toList(), separate));
    for (final k in oldKeys) {
      cityChanges!.moves[k]!.separate = separate ? '$k(1)' : null;
    }
    notifyListeners();
  }

  @override
  Future<void> markCityChangesSeen() async => cityChanges!.seen = true;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  final list = CityListV2.parse(File('assets/city_v2/cities_v2.json').readAsStringSync());
  setUp(() => CityListV2.use(list));
  tearDown(() => CityListV2.use(null));

  CityChanges fresh() => CityChanges()..collect(raw, first: true);
  String enc(CityVisitDetail d) => json.encode(d.toJson());

  test('합쳐짐·이름 바뀜·남긴 도시를 나누고, 저장했다 읽어도 같다', () {
    final c = fresh();
    expect(c.before, raw.length);
    expect(c.merged.keys.first, 'New York City');
    expect(c.merged['New York City']!.map((m) => m.from), {'Brooklyn', 'Manhattan', 'Queens'});
    expect(c.names, containsAll([('Sevilla', 'Seville'), ('Köln', 'Cologne'), ('Taoyuan City', 'Taoyuan')]));
    expect(c.kept, {'Grogol'});
    expect(json.encode(c.toJson()), isNot(contains('Paris')));
    final again = CityChanges.fromJson(json.decode(json.encode(c.toJson())) as Map<String, dynamic>);
    expect(json.encode(again.toJson()), json.encode(c.toJson()));
    // 이미 적은 뒤에는 새로 체크한 이름 바뀐 도시를 더하지 않는다.
    expect(again.collect({'Luzern': visit('Luzern'), 'Paris': visit('Paris')}, first: false), isFalse);
    expect(again.renamed, isNot(contains('Luzern')));
  });

  test('합쳐진 기록에는 어디서 왔는지 남고, 그 도시에 직접 준 평점이 이긴다', () {
    final ny = CityProvider.parseVisitDetails(raw)['New York City']!;
    expect(ny.memo, 'First trip\nBrooklyn: Pizza');
    expect(ny.rating, 3);
    expect(ny.photos.toSet(), {'b.jpg', 'q.jpg'});
    // 빈 방문은 하나로, 날짜가 있는 브루클린 방문은 이름을 달고 따로.
    expect(ny.visitDateRanges.length, 2);
    expect(ny.visitDateRanges.where((r) => r.arrival != null).single.title, 'Brooklyn');
  });

  test('따로 두면 그곳의 몫만 빠지고 원본이 그대로 돌아온다', () {
    final c = fresh(), ny = CityProvider.parseVisitDetails(raw)['New York City']!;
    expect(enc(c.joined('New York City')), enc(ny));
    final b = c.moves['Brooklyn']!..separate = 'Brooklyn(1)';
    final left = c.without(ny, b);
    expect(left.memo, 'First trip');
    expect(left.photos, ['q.jpg']);
    expect(left.visitDateRanges.length, 1);
    expect(b.original.memo, 'Pizza');
    expect(b.original.rating, 5);
    expect(b.original.photos, ['b.jpg']);
  });

  test('그 뒤 사용자가 고치거나 더한 것은 따로 두어도 남는다', () {
    final c = fresh(), ny = CityProvider.parseVisitDetails(raw)['New York City']!;
    final edited = ny.copyWith(
      memo: '${ny.memo}\nAgain!',
      rating: 4,
      photos: [...ny.photos, 'new.jpg'],
      visitDateRanges: [...ny.visitDateRanges, DateRange(arrival: DateTime(2026, 6))],
    );
    final left = c.without(edited, c.moves['Brooklyn']!..separate = 'x');
    expect(left.memo, 'First trip\nAgain!');
    expect(left.rating, 4);
    expect(left.photos, ['q.jpg', 'new.jpg']);
    expect(left.visitDateRanges.length, 2);
  });

  test('큰 도시에 원래 기록이 없었으면, 모두 따로 둘 때 빈 도시가 남지 않는다', () {
    final c = fresh(), tokyo = CityProvider.parseVisitDetails(raw)['Tokyo']!;
    expect(c.without(tokyo, c.moves['Shinagawa']!..separate = 'x').isEmpty, isTrue);
  });

  test('새 이름은 목록에도 옛 목록에도 없는 번호를 쓴다', () {
    final key = freeCityKey('Brooklyn', {'Brooklyn(1)'});
    expect(key, isNot('Brooklyn(1)'));
    expect(list.moved.containsKey(key), isFalse);
    expect(cityKeyNow(key), key);
    expect(cityLabel(key), 'Brooklyn');
  });

  final shots = Platform.environment['CITY_SHOTS'];
  setUpAll(() async {
    TripArt.debugProvider = (_) => FileImage(File('assets/icons/city.webp'));
    if (shots == null) return;
    ByteData read(String path) => ByteData.sublistView(File(path).readAsBytesSync());
    final text = FontLoader('Roboto');
    for (final f in ['segoeui', 'seguisb', 'segoeuib']) {
      text.addFont(Future.value(read('C:/Windows/Fonts/$f.ttf')));
    }
    await text.load();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(read(
              '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts/MaterialIcons-Regular.otf'))))
        .load();
    TripArt.debugProvider =
        (url) => FileImage(File('$shots/art/${Uri.decodeFull(url).split('/').last.split('.').first}.jpg'));
  });
  tearDownAll(() => TripArt.debugProvider = null);

  final keys = {'New York City', 'Tokyo', 'Taoyuan', 'Sevilla', 'Köln', 'Grogol'};
  final cities = [
    for (final c in [...list.cities, ...list.retired])
      if (keys.contains(c.key))
        City(name: c.key, country: '', countryIsoA2: c.iso, continent: '', population: 0, latitude: c.latitude, longitude: c.longitude),
  ];

  Future<void> pump(WidgetTester tester, Widget home, _Cities provider, GlobalKey shot, Size size) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<CityProvider>.value(
      value: provider,
      child: RepaintBoundary(
        key: shot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          // 앱 자료 없이 돌려도 물결 효과 파일을 찾지 않게 한다.
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: home,
        ),
      ),
    ));
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> save(WidgetTester tester, GlobalKey shot, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$shots/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  testWidgets('확인 화면: 하나씩, 한꺼번에 따로 둘 수 있다', (tester) async {
    final p = _Cities(fresh(), cities), shot = GlobalKey();
    await pump(tester, const CityChangesScreen(), p, shot, Size(390, shots == null ? 3000 : 1500));
    expect(tester.takeException(), isNull);
    for (final t in ['Brooklyn', 'Shinagawa', 'Seville', 'Grogol', 'Keep all 4 places separate']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    await save(tester, shot, '2_page');
    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();
    expect(p.asked.single.$1, ['Brooklyn']);
    expect(p.asked.single.$2, isTrue);
    await save(tester, shot, '3_page_separate');
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(p.asked.last.$1.length, 4);
    expect(tester.widgetList<Switch>(find.byType(Switch)).every((s) => s.value), isTrue);
  });

  testWidgets('하단 버튼은 동의를 받은 뒤에만 끝나고, 모두 따로 두면 묻지 않는다', (tester) async {
    final p = _Cities(fresh(), cities), shot = GlobalKey();
    await pump(tester, const CityChangesScreen(), p, shot, const Size(390, 780));
    await tester.tap(find.text('Confirm changes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('may be deleted'), findsOneWidget);
    await save(tester, shot, '5_agree');
    await tester.tap(find.text('Review changes'));
    await tester.pumpAndSettle();
    expect(p.cityChanges!.seen, isFalse);
    await tester.tap(find.text('Confirm changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agree'));
    await tester.pumpAndSettle();
    expect(p.cityChanges!.seen, isTrue);

    final q = _Cities(fresh(), cities);
    await q.setCitiesSeparate([for (final m in q.cityChanges!.moves.values) if (!m.samePlace) m.from], true);
    await pump(tester, const CityChangesScreen(), q, GlobalKey(), const Size(390, 780));
    await tester.tap(find.text('Confirm changes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('may be deleted'), findsNothing);
    expect(q.cityChanges!.seen, isTrue);
  });

  testWidgets('안내창: 작은 화면과 큰 글씨에서도 넘치지 않고, 이름만 바뀐 사람에게도 맞다', (tester) async {
    final c = fresh(), shot = GlobalKey(), iso = {for (final x in cities) x.name: x.countryIsoA2};
    Widget dialog(CityChanges changes, int now) => ColoredBox(
          color: const Color(0xFF8A8F99),
          child: CityChangesDialog(changes: changes, now: now, isoOf: (k) => iso[k]),
        );
    await pump(tester, dialog(c, 6), _Cities(c, cities), shot, const Size(390, 780));
    expect(tester.takeException(), isNull);
    expect(find.text('Brooklyn and 2 more are now part of New York City'), findsOneWidget);
    await save(tester, shot, '1_popup');
    await pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(size: Size(320, 568), textScaler: TextScaler.linear(1.5)),
        child: dialog(c, 6),
      ),
      _Cities(c, cities),
      GlobalKey(),
      const Size(320, 568),
    );
    expect(tester.takeException(), isNull);
    for (final size in const [Size(320, 568), Size(700, 340)]) {
      await pump(
        tester,
        MediaQuery(
          data: MediaQueryData(size: size, textScaler: const TextScaler.linear(1.6)),
          child: CityAgreeDialog(changes: c, now: 6, isoOf: (k) => iso[k]),
        ),
        _Cities(c, cities),
        GlobalKey(),
        size,
      );
      expect(tester.takeException(), isNull, reason: '$size');
    }
    final only = CityChanges()..collect({'Sevilla': visit('Sevilla')}, first: true);
    await pump(tester, dialog(only, 1), _Cities(only, cities), shot, const Size(390, 780));
    expect(tester.takeException(), isNull);
    expect(find.text('Sevilla is now called Seville'), findsOneWidget);
    expect(find.textContaining('count'), findsNothing);
    await save(tester, shot, '4_popup_name_only');
  });
}
