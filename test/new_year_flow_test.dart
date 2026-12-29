// 새해 업데이트 알림이 사람마다 알맞은 순서로 뜨는지, 앱이 부르는 그대로 따라가 본다.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/screens/update_details_screen.dart';
import 'package:jidoapp/screens/city_changes_screen.dart';
import 'package:jidoapp/main.dart' as app;
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/services/app_open_notices.dart';
import 'package:jidoapp/utils/city_changes.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/widgets/city_agree_dialog.dart';
import 'package:jidoapp/widgets/notices/app_open_notice_dialogs.dart';
import 'package:jidoapp/widgets/notices/new_year_notices.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Cities extends ChangeNotifier implements CityProvider {
  _Cities(this.cityChanges, this.totalVisitedCount);
  @override
  final CityChanges? cityChanges;
  @override
  final int totalVisitedCount;
  @override
  bool isLoading = false;
  @override
  final List<City> allCities = const [];
  @override
  City? getCityDetail(String cityName) => null;
  @override
  Future<void> markCityChangesSeen() async => cityChanges!.seen = true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  final list = CityListV2.parse(File('assets/city_v2/cities_v2.json').readAsStringSync());
  setUp(() {
    CityListV2.use(list);
    app.isOnboardingActive = false;
  });
  tearDown(() {
    CityListV2.use(null);
    app.isOnboardingActive = true;
  });

  CityChanges of(List<String> names, {bool wished = false}) => CityChanges()
    ..collect({
      for (final n in names)
        n: CityVisitDetail(
          name: n,
          isWishlisted: wished,
          visitDateRanges: wished ? [] : [DateRange(arrival: null)],
        ).toJson(),
    }, first: true);

  Future<bool? Function()> start(WidgetTester tester, _Cities cities, {Map<String, Object> saved = const {}}) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // 이 기능이 생기기 전부터 쓰던 사람
    SharedPreferences.setMockInitialValues(saved.isEmpty ? {'return_visit_signal_done': true} : saved);
    await tester.pumpWidget(ChangeNotifierProvider<CityProvider>.value(
      value: cities,
      child: MaterialApp(
        navigatorKey: app.navigatorKey,
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        home: const Scaffold(),
      ),
    ));
    bool? shown;
    AppOpenNotices.maybeShow().then((v) => shown = v);
    return () => shown;
  }

  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await wait(tester);
    await tester.tap(what.last);
    await wait(tester);
  }

  /// 남은 창을 끝까지 넘긴다. 열린 채로 두면 다음 시험의 알림이 막힌다.
  Future<void> finish(WidgetTester tester) async {
    if (find.byType(CityListNoticeDialog).evaluate().isNotEmpty) await tap(tester, find.text('Next'));
    app.navigatorKey.currentState!.pop(find.byType(CityAgreeDialog).evaluate().isNotEmpty);
    await wait(tester);
    expect(find.byType(Dialog), findsNothing);
  }

  final affected = {
    '합쳐진 도시': () => of(['Brooklyn', 'Paris']),
    '가고 싶은 곳만 합쳐짐': () => of(['Brooklyn'], wished: true),
    '이름만 바뀜': () => of(['Köln']),
    '목록에서 빠졌지만 남긴 도시': () => of(['Grogol']),
  };
  for (final MapEntry(key: who, value: make) in affected.entries) {
    testWidgets('Skip해도 도시 창이 뜬다: $who', (tester) async {
      final cities = _Cities(make(), 2);
      expect(cities.cityChanges!.isEmpty, isFalse);
      await start(tester, cities);
      await tap(tester, find.text('Skip'));
      expect(find.byType(TripLogsNoticeDialog), findsNothing);
      expect(find.byType(CityListNoticeDialog), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsNothing, reason: '그냥 닫을 수 없다');
      await tap(tester, find.text('Next'));
      expect(find.byType(CityListNoticeDialog), findsNothing);
      expect(
        find.byType(CityAgreeDialog).evaluate().length + find.byType(CityChangesDialog).evaluate().length,
        1,
      );
      await finish(tester);
      expect(cities.cityChanges!.seen, isTrue);
    });
  }

  for (final (who, names, shown) in [('바뀌는 도시가 있으면 본인 도시가', ['Brooklyn'], true), ('없으면 항목이 안', <String>[], false)]) {
    testWidgets('도시 자세히 보기에 $who 나온다', (tester) async {
      await start(tester, _Cities(shown ? of(names) : null, 1), saved: {
        'return_visit_signal_done': true,
        AppOpenNotices.newYearKey: true,
      });
      await tap(tester, find.text('See details'));
      await wait(tester);
      final title = find.text('What happens to your cities');
      if (shown) {
        await tester.scrollUntilVisible(title, 300, scrollable: find.descendant(of: find.byType(UpdateDetailsScreen), matching: find.byType(Scrollable)).first);
        expect(find.byType(CityChoices), findsOneWidget);
        expect(find.text('Brooklyn'), findsOneWidget);
      } else {
        for (var i = 0; i < 20; i++) {
          await tester.drag(find.descendant(of: find.byType(UpdateDetailsScreen), matching: find.byType(Scrollable)).first, const Offset(0, -600));
          await tester.pump();
        }
        expect(title, findsNothing);
      }
      app.navigatorKey.currentState!.pop();
      await wait(tester);
      if (shown) {
        await finish(tester);
      } else {
        await tap(tester, find.text('Done'));
        expect(find.byType(Dialog), findsNothing);
      }
    });
  }

  testWidgets('1월 1일 뒤에 처음 들어온 사람에게는 안 뜬다', (tester) async {
    int at(DateTime t) => t.millisecondsSinceEpoch;
    final keys = {
      for (final k in [AppOpenNotices.introKey, AppOpenNotices.landmarksKey, AppOpenNotices.christmasKey, AppOpenNotices.newYearSaleKey,
        AppOpenNotices.topLandmarksKey, AppOpenNotices.citiesKey, AppOpenNotices.topPicksKey, AppOpenNotices.mapsKey, AppOpenNotices.flightsKey, AppOpenNotices.unescoKey]) k: true,
    };
    final done = await start(tester, _Cities(null, 5), saved: {...keys, 'return_visit_first_open_ms': at(DateTime(2027, 1, 1, 0, 1))});
    await wait(tester);
    expect(find.byType(Dialog), findsNothing);
    expect(done(), isFalse);
  });

  testWidgets('12월 31일에 처음 들어온 사람에게는 뜨고, 도중에 꺼도 두 번은 안 뜬다', (tester) async {
    await start(tester, _Cities(null, 5), saved: {
      AppOpenNotices.christmasKey: true,
      AppOpenNotices.newYearSaleKey: true,
      'return_visit_first_open_ms': DateTime(2026, 12, 31, 23, 59).millisecondsSinceEpoch,
    });
    await wait(tester);
    expect(find.byType(NewYearIntroDialog), findsOneWidget);
    // 뜨는 순간 이미 본 것으로 남는다.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppOpenNotices.newYearKey), isTrue);
    await tap(tester, find.text("See what's new"));
    expect(find.byType(TripLogsNoticeDialog), findsOneWidget);
    expect(prefs.getBool(AppOpenNotices.newYearTripsKey), isTrue);
    await tap(tester, find.byIcon(Icons.close_rounded));
    expect(find.byType(CityListNoticeDialog), findsOneWidget);
    app.navigatorKey.currentState!.pop();
    await wait(tester);
    bool? again;
    AppOpenNotices.maybeShow().then((v) => again = v);
    await wait(tester);
    expect(find.byType(NewYearIntroDialog), findsNothing);
    expect(find.byType(TripLogsNoticeDialog), findsNothing);
    expect(again, isFalse);
  });

  for (final visited in [5, 0]) {
    testWidgets('바뀌는 도시가 없어도(간 도시 $visited곳) Skip하면 도시 창은 본다', (tester) async {
      final done = await start(tester, _Cities(null, visited));
      await tap(tester, find.text('Skip'));
      expect(find.byType(CityListNoticeDialog), findsOneWidget);
      app.navigatorKey.currentState!.pop();
      await wait(tester);
      expect(find.byType(Dialog), findsNothing);
      expect(done(), isTrue);
    });
  }

  testWidgets('도시 창을 보기 전에 앱을 끄면 다음에 도시 창부터 뜨고, 그 뒤로는 안 뜬다', (tester) async {
    await start(tester, _Cities(null, 5), saved: {
      'return_visit_signal_done': true,
      for (final k in [
        AppOpenNotices.newYearKey, AppOpenNotices.newYearTripsKey, AppOpenNotices.newYearStatesKey, AppOpenNotices.introKey,
        AppOpenNotices.landmarksKey, AppOpenNotices.christmasKey, AppOpenNotices.newYearSaleKey, AppOpenNotices.topLandmarksKey,
        AppOpenNotices.citiesKey, AppOpenNotices.topPicksKey, AppOpenNotices.mapsKey, AppOpenNotices.flightsKey, AppOpenNotices.unescoKey,
      ])
        k: true,
    });
    await wait(tester);
    expect(find.byType(NewYearIntroDialog), findsNothing);
    expect(find.byType(CityListNoticeDialog), findsOneWidget);
    app.navigatorKey.currentState!.pop();
    await wait(tester);
    bool? again;
    AppOpenNotices.maybeShow().then((v) => again = v);
    await wait(tester);
    expect(find.byType(Dialog), findsNothing);
    expect(again, isFalse);
  });

  testWidgets('Trip Logs나 StateDex를 X로 닫아도 영향받는 사람은 도시 창을 본다', (tester) async {
    await start(tester, _Cities(of(['Brooklyn']), 1));
    await tap(tester, find.text("See what's new"));
    await tap(tester, find.text('Next'));
    expect(find.byType(TripVideoNoticeDialog), findsOneWidget);
    await tap(tester, find.text('Next'));
    expect(find.byType(StateDexNoticeDialog), findsOneWidget);
    await tap(tester, find.byIcon(Icons.close_rounded));
    expect(find.byType(CityListNoticeDialog), findsOneWidget);
    await finish(tester);
  });

  testWidgets('기록을 읽는 데 오래 걸려도 그날 뜬다', (tester) async {
    final cities = _Cities(of(['Brooklyn']), 1)..isLoading = true;
    await start(tester, cities);
    await tap(tester, find.text('Skip'));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(CityListNoticeDialog), findsNothing);
    cities.isLoading = false;
    await wait(tester);
    expect(find.byType(CityListNoticeDialog), findsOneWidget);
    await finish(tester);
  });

  testWidgets('확인하지 않고 앱을 끄면 다음에 다시 뜨고, 확인했으면 안 뜬다', (tester) async {
    final seen = {
      for (final k in [
        AppOpenNotices.newYearKey, AppOpenNotices.newYearTripsKey, AppOpenNotices.newYearStatesKey, AppOpenNotices.newYearCitiesKey,
      ])
        k: true,
    };
    final cities = _Cities(of(['Brooklyn']), 1);
    final first = await start(tester, cities, saved: seen);
    await wait(tester);
    expect(find.byType(CityListNoticeDialog), findsOneWidget);
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Agree'));
    expect(first(), isTrue);
    expect(cities.cityChanges!.seen, isTrue);
    AppOpenNotices.maybeShow();
    await wait(tester);
    expect(find.byType(CityListNoticeDialog), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
