// 비구독자의 StateDex: 무료 30개국만 열리고, 잠긴 나라의 지역 내용은 어떤 길로도 보이지 않는다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/screens/state_art_screen.dart';
import 'package:jidoapp/screens/state_dex_list_view.dart';
import 'package:jidoapp/screens/state_dex_screen.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/services/country_region_access.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/country_region_access_gate.dart';
import 'package:jidoapp/widgets/state_dex/state_detail_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Store extends InAppPurchasePlatform {
  @override
  Stream<List<PurchaseDetails>> get purchaseStream => const Stream.empty();
  @override
  Future<bool> isAvailable() async => false;
}

class _Country implements Country {
  _Country(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  Color? get themeColor => Colors.indigo;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _peru = _Country('Peru', 'PE', 'PER');
final _all = [
  _Country('Japan', 'JP', 'JPN'),
  _Country('South Korea', 'KR', 'KOR'),
  _Country('Kenya', 'KE', 'KEN'),
  _Country('Norway', 'NO', 'NOR'),
  _peru,
];

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  List<Country> get allCountries => _all;
  @override
  Set<String> get visitedCountries => const {'Peru'};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Visits extends ChangeNotifier implements SubregionProvider {
  @override
  bool isAreaMarked(AdminRegion region, String area) => false;
  final visited = {'KR-11', 'NO-03'};
  @override
  List<DateRange> regionRecords(AdminRegion r) => const [];
  @override
  bool isRegionVisited(String iso3, AdminRegion r) => visited.contains(r.iso31662);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Cities extends ChangeNotifier implements CityProvider {
  @override
  List<City> get allCities => const [];
  @override
  bool isVisited(String name) => false;
  @override
  bool isDistrictVisited(String city, String d) => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Landmarks extends ChangeNotifier implements LandmarksProvider {
  @override
  Set<String> get visitedLandmarks => const {};
  @override
  List<Landmark> get allLandmarks => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Unesco extends ChangeNotifier implements UnescoProvider {
  @override
  List<UnescoSite> get allSites => const [];
  @override
  Set<String> get visitedSites => const {};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = _Store();
  final temp = Directory.systemTemp.createTempSync('state_dex_lock');
  setUp(() {
    InAppPurchasePlatform.instance = store;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => temp.path); // 국기 그림의 저장 폴더
  });

  Future<void> premium(WidgetTester tester, bool on) async {
    SharedPreferences.setMockInitialValues(
        {'is_premium': on, if (on) 'active_product_id': 'travelog_premium_monthly'});
    await SubscriptionService.instance.initialize();
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// 국기 저장소가 남긴 10초짜리 정리 타이머를 흘려보낸다.
  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 11));
  }

  Widget app(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
          ChangeNotifierProvider<SubregionProvider>(create: (_) => _Visits()),
          ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Landmarks()),
          ChangeNotifierProvider<CityProvider>(create: (_) => _Cities()),
          ChangeNotifierProvider<UnescoProvider>(create: (_) => _Unesco()),
        ],
        child: MaterialApp(debugShowCheckedModeBanner: false, home: Scaffold(body: child)),
      );

  Future<void> load(WidgetTester tester) => tester.runAsync(() async {
        await AdminRegionRepository.loadAll();
        await StateDexRepository.infoFor('PE');
        await StateArt.countries();
      });

  Future<void> list(WidgetTester tester, StateDexListSort sort) async {
    await load(tester);
    await tester.pumpWidget(app(StateDexListView(key: ValueKey(sort), sort: sort, accent: Colors.teal)));
    await settle(tester);
  }

  test('안내 숫자는 앱 자료와 맞고, 잠긴 그림마다 흐린 그림이 있다', () async {
    final regions = await AdminRegionRepository.loadAll();
    expect(StateDexRepository.supportedCountries.difference(regions.keys.toSet()), isEmpty);
    final art = (json.decode(File('assets/statedex/art/index.json').readAsStringSync()) as Map).keys.toSet();
    expect(await StateArt.countries(), art);
    for (final iso in art.difference(CountryRegionAccess.freeCountryCodes)) {
      // 없으면: python -X utf8 tool/statedex/lock/thumbs.py
      expect(File('assets/statedex/lock/${'$iso'.toLowerCase()}.jpg').existsSync(), isTrue, reason: '$iso');
    }
  });

  testWidgets('목록: 잠긴 나라는 아래에 한 줄로만 있고, 지역은 어떤 정렬·찾기·거르기에도 나오지 않는다', (tester) async {
    for (final sort in StateDexListSort.values) {
      await list(tester, sort);
      expect(find.text('1 / 64'), findsOneWidget); // 일본 47 + 한국 17
      await tester.enterText(find.byType(TextField), 'cusco');
      await tester.pump();
      expect(find.byType(StateDexTile), findsNothing);
      expect(find.text('Peru'), findsOneWidget);
      expect(find.textContaining('Cusco'), findsNothing);
      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.text('Visited'));
      await tester.pump();
      expect(find.byType(StateDexTile), findsOneWidget); // 서울만. 노르웨이는 잠긴 줄로
      expect(find.text('Norway'), findsOneWidget);
      expect(find.textContaining('1 saved'), findsOneWidget);
      expect(find.text('Peru'), findsNothing);
      expect(find.textContaining('Oslo'), findsNothing);
    }
    expect(tester.takeException(), isNull);
    await done(tester);
  });

  testWidgets('목록: 위의 단추로 잠긴 나라까지 내려가고, 기록·가 본 나라가 먼저다', (tester) async {
    await list(tester, StateDexListSort.name);
    expect(find.text('Norway'), findsNothing);
    await tester.tap(find.text('3 more with Premium'));
    await tester.pumpAndSettle();
    expect(find.text('3 more countries'), findsOneWidget);
    final y = [for (final c in ['Norway', 'Peru', 'Kenya']) tester.getTopLeft(find.text(c)).dy];
    expect(y, orderedEquals([...y]..sort()));
    expect(find.text('47 counties'), findsOneWidget);
    expect(find.textContaining('· 2 Art Maps'), findsOneWidget);
    await done(tester);
  });

  testWidgets('잠긴 나라를 누르면 그 나라 안내가 뜨고, 숫자는 그림 목록을 센 값이다', (tester) async {
    await list(tester, StateDexListSort.country);
    final art = (await tester.runAsync(StateArt.countries))!.length;
    await tester.ensureVisible(find.text('Peru'));
    await tester.tap(find.text('Peru'));
    await settle(tester);
    expect(find.text('26 departments'), findsOneWidget);
    expect(find.text('All $art Art Maps'), findsOneWidget);
    expect(find.text('All ${StateDexRepository.supportedCountries.length} countries and territories'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.byType(StateDexListView), findsOneWidget);
    await done(tester);
  });

  testWidgets('구독이 끝나면 열어 둔 지역 창과 나라 화면이 안내로 바뀌고 목록도 다시 잠긴다', (tester) async {
    await load(tester);
    await premium(tester, true);
    addTearDown(() async {
      SharedPreferences.setMockInitialValues({'is_premium': false});
      await SubscriptionService.instance.initialize();
    });
    final region = (await tester.runAsync(() => AdminRegionRepository.regionsFor('PE')))!.first;
    await tester.pumpWidget(app(Builder(
      builder: (context) => TextButton(
        onPressed: () => showStateDetailSheet(context, country: _peru, region: region, info: null, regionTotal: 26),
        child: const Text('open'),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pump();
    tester.takeException(); // 이 틀에는 도시·지도 자료가 다 있지 않다. 여기서는 잠금만 본다.
    expect(find.text('Unlock the regions of Peru'), findsNothing);
    await premium(tester, false);
    await tester.pump(const Duration(milliseconds: 500));
    tester.takeException();
    expect(find.text('Unlock the regions of Peru'), findsOneWidget);

    await premium(tester, true);
    await tester.pumpWidget(const SizedBox());
    await list(tester, StateDexListSort.country);
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
    expect(find.text('Free'), findsNothing);
    await premium(tester, false);
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));
    await done(tester);
  });

  testWidgets('잠긴 나라의 그림 지도와 나라 화면은 직접 열어도 안내만 나온다', (tester) async {
    await load(tester);
    for (final screen in [StateArtScreen(country: _peru), StateDexScreen(country: _peru)]) {
      await tester.pumpWidget(app(screen));
      await settle(tester);
      expect(find.byType(CountryRegionAccessGate), findsOneWidget);
      expect(find.text('Unlock the regions of Peru'), findsOneWidget);
      expect(find.byType(StateDexTile), findsNothing);
    }
    await done(tester);
  });

  final shots = Platform.environment['LOCK_SHOTS'];
  testWidgets('화면 찍기', skip: shots == null, (tester) async {
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await tester.runAsync(() async {
      for (final (name, files) in [
        ('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']),
        ('MaterialIcons', ['MaterialIcons-Regular.otf']),
      ]) {
        final f = FontLoader(name);
        for (final x in files) {
          f.addFont(File('$fonts/$x').readAsBytes().then((b) => ByteData.sublistView(b)));
        }
        await f.load();
      }
    });
    tester.view
      ..physicalSize = const Size(780, 1600)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    var n = 0;
    Future<void> shot() async {
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          final image = (e.widget as Image).image;
          if (image is AssetImage) await precacheImage(image, e);
        }
      });
      await tester.pump();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('$shots/${++n}.png'));
    }

    await list(tester, StateDexListSort.country);
    await shot();
    for (final c in ['Peru', 'Kenya']) {
      await tester.tap(find.text(c));
      await settle(tester);
      await shot();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byType(TextField), 'nor');
    await tester.pump();
    await shot();
    await tester.pumpWidget(app(StateDexScreen(country: _peru)));
    await settle(tester);
    await shot();
    await done(tester);
  });
}
