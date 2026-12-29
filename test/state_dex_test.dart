// StateDex 자료(지도·도시·깃발)가 서로 맞는지, 전체 목록 화면이 뜨는지 본다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/point_in_polygon.dart';
import 'package:jidoapp/utils/state_units.dart';
import 'package:jidoapp/widgets/state_dex/city_districts.dart';
import 'package:jidoapp/widgets/state_dex/state_areas.dart';
import 'package:jidoapp/widgets/state_dex/state_detail_sheet.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

class _Country implements Country {
  _Country(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  Color? get themeColor => Colors.indigo;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  final List<Country> allCountries = [
    _Country('Japan', 'JP', 'JPN'),
    _Country('South Korea', 'KR', 'KOR'),
    _Country('France', 'FR', 'FRA'),
  ];
  @override
  Set<String> get visitedCountries => const {};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Visits extends ChangeNotifier implements SubregionProvider {
  final visited = {'KR-11', 'KR-41'};

  final areas = <String>{};
  @override
  bool isAreaMarked(AdminRegion r, String area) => areas.contains('${r.iso31662}/$area');
  @override
  Future<void> setAreaMarked(String iso3, AdminRegion r, String area, bool marked) async {
    if (marked) visited.add(r.iso31662);
    marked ? areas.add('${r.iso31662}/$area') : areas.remove('${r.iso31662}/$area');
    notifyListeners();
  }

  @override
  List<DateRange> regionRecords(AdminRegion r) => const [];
  @override
  bool isRegionVisited(String iso3, AdminRegion r) => visited.contains(r.iso31662);
  @override
  void setRegionVisited(String iso3, AdminRegion r, bool v) {
    v ? visited.add(r.iso31662) : visited.remove(r.iso31662);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Cities extends ChangeNotifier implements CityProvider {
  _Cities(this.allCities);
  @override
  final List<City> allCities;
  final visited = <String>{};
  @override
  bool isVisited(String name) => visited.contains(name);
  final districts = <String>{};
  @override
  void setVisitedStatus(String name, bool v) {
    v ? visited.add(name) : visited.remove(name);
    if (!v) districts.removeWhere((d) => d.startsWith('$name/')); // 기록과 함께 사라진다
    notifyListeners();
  }

  @override
  bool isDistrictVisited(String city, String d) => districts.contains('$city/$d');
  @override
  void setDistrictVisited(String city, String d, bool v) {
    if (v) visited.add(city);
    v ? districts.add('$city/$d') : districts.remove('$city/$d');
    notifyListeners();
  }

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

class _Landmarks extends ChangeNotifier implements LandmarksProvider {
  @override
  Set<String> get visitedLandmarks => const {};
  @override
  List<Landmark> get allLandmarks => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final list = CityListV2.parse(File('assets/city_v2/cities_v2.json').readAsStringSync());

  Future<Map<String, Set<String>>> citiesByRegion(String iso) async {
    final regions = await AdminRegionRepository.regionsFor(iso);
    final fix = await StateDexRepository.cityFixFor(iso);
    final out = {for (final r in regions) r.stableKey: <String>{}};
    for (final c in list.cities.where((c) => c.iso == iso)) {
      if (fix[c.key] case final code?) {
        out[code]?.add(c.key);
        continue;
      }
      for (final r in regions) {
        if (isPointInRegion(LatLng(c.latitude, c.longitude), r.polygonsData)) out[r.stableKey]!.add(c.key);
      }
    }
    return out;
  }

  test('경기도에는 31개 시·군이 있고 광명은 서울이 아니라 경기도다', () async {
    final kr = await citiesByRegion('KR');
    expect(kr['KR-11'], {'Seoul'});
    expect(kr['KR-41']!.length, 31, reason: '${kr['KR-41']}');
    expect(kr['KR-41'], containsAll(['Gwangmyeong', 'Bucheon-si', 'Gimpo', 'Yeoncheon', 'Gwangju(1)']));
  });

  test('모든 나라의 도시는 꼭 한 지역에만 들어가고, 지역 정보와 깃발 파일이 있다', () async {
    final own = ((jsonDecode(File('assets/statedex/statedex.json').readAsStringSync()) as Map)['countries'] as Map).keys;
    for (final iso in StateDexRepository.supportedCountries) {
      final by = await citiesByRegion(iso);
      final info = await StateDexRepository.infoFor(iso);
      expect(info.keys.toSet(), by.keys.toSet(), reason: iso);
      final count = <String, int>{};
      for (final cities in by.values) {
        for (final c in cities) {
          count[c] = (count[c] ?? 0) + 1;
        }
      }
      expect(count.entries.where((e) => e.value > 1), isEmpty, reason: iso);
      final lost = [
        for (final c in list.cities.where((c) => c.iso == iso))
          if (!count.containsKey(c.key)) c.key,
      ];
      expect(lost, anyOf(isEmpty, ['Sansha']), reason: iso);
      if (own.contains(iso)) {
        expect([for (final e in by.entries) if (e.value.isEmpty && !e.key.endsWith('~')) e.key], isEmpty, reason: iso);
      }
      for (final s in info.values) {
        if (s.flagAsset case final f?) expect(File(f).existsSync(), isTrue, reason: f);
      }
    }
    expect(own.length, 14);
  });

  test('나라마다 그림 화면이 있고, 그림의 지역이 앱의 지역과 꼭 맞는다', () async {
    final index = jsonDecode(File('assets/statedex/art/index.json').readAsStringSync()) as Map;
    expect(StateDexRepository.supportedCountries, containsAll(index.keys));
    for (final iso in index.keys.cast<String>()) {
      final f = 'assets/statedex/art/${iso.toLowerCase()}';
      final html = File('$f.html').readAsStringSync();
      expect('<!--APP-->'.allMatches(html).length, 1, reason: iso);
      expect(html.contains('fonts.googleapis.com'), isFalse, reason: iso); // 인터넷 없이 열린다
      final art = (await StateArt.load(iso))!;
      final keys = (await AdminRegionRepository.regionsFor(iso))
          .where((r) => r.name != 'Paracel Islands')
          .map((r) => r.stableKey)
          .toSet();
      expect(art.regions.values.map((r) => r.stableKey).toSet(), keys, reason: iso);
      expect(art.regions.length, keys.length, reason: iso);
    }
  });

  test('그림 화면은 앱의 방문 기록으로 시작한다', () async {
    final art = (await StateArt.load('GB'))!;
    final page = art.page(_Country('United Kingdom', 'GB', 'GBR'), (r) => r.name == 'Scotland');
    final code = art.regions.entries.firstWhere((e) => e.value.name == 'Scotland').key;
    expect(page, contains('visited:["$code"]'));
    expect(page.indexOf('window.SLapp={'), lessThan(page.indexOf('window.SL=')));
  });

  testWidgets('여러 나라의 주·도가 한 목록에 뜨고 찾기·접기·거르기가 된다', (tester) async {
    await tester.runAsync(() async {
      await AdminRegionRepository.loadAll();
      await StateDexRepository.infoFor('KR');
    });
    final visits = _Visits();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
        ChangeNotifierProvider<SubregionProvider>.value(value: visits),
        ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Landmarks()),
        ChangeNotifierProvider<CityProvider>(create: (_) => _Cities(const [])),
      ],
      child: const MaterialApp(
          home: Scaffold(body: StateDexListView(sort: StateDexListSort.country, accent: Colors.teal))),
    ));
    for (var i = 0; i < 20 && find.text('2 / 82').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    // 그림이 없는 프랑스도 뜨지만 그림 단추는 일본·한국에만 있다.
    expect(find.byIcon(Icons.map_outlined), findsNWidgets(3));
    expect(find.byIcon(Icons.auto_awesome_rounded), findsNWidgets(2));
    // 숫자 자릿수가 달라도 지도 아이콘은 같은 세로줄에 선다.
    for (final icon in [Icons.map_outlined, Icons.auto_awesome_rounded]) {
      final icons = find.byIcon(icon);
      expect({for (var k = 0; k < icons.evaluate().length; k++) tester.getTopLeft(icons.at(k)).dx}.length, 1);
    }
    expect(find.text('2 / 82'), findsOneWidget);
    expect(find.text('South Korea'), findsOneWidget); // 가 본 곳이 많은 나라부터
    expect(find.byType(StateDexTile), findsNothing); // 처음에는 접혀 있다
    await tester.tap(find.text('South Korea'));
    await tester.pump();
    expect(find.byType(StateDexTile), findsWidgets);

    await tester.tap(find.text('Visited'));
    await tester.pump();
    expect(find.byType(StateDexTile), findsNWidgets(2));

    await tester.tap(find.text('All'));
    await tester.enterText(find.byType(TextField), 'hokkaido');
    await tester.pump();
    expect(find.byType(StateDexTile), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(visits.visited, contains('JP-01'));
    expect(tester.takeException(), isNull);
  });

  test('한국은 법적 시·군·구를 센다', () async {
    final info = await StateDexRepository.infoFor('KR');
    int n(String code) => info[code]!.units.length;
    expect([n('KR-11'), n('KR-26'), n('KR-28'), n('KR-41'), n('KR-49')], [25, 16, 11, 31, 2]);
    expect(info.values.fold<int>(0, (s, i) => s + i.units.length), 230);
    expect(info['KR-41']!.units, contains('Seongnam-si'));
    expect(info['KR-47']!.units, isNot(contains('Hahoe Village')));
    final keys = {for (final c in list.cities) c.key};
    expect([for (final i in info.values) for (final u in i.units) if (!keys.contains(u.split('/').first)) u], isEmpty);
    final districts = await StateDexRepository.districtsFor('KR');
    expect(districts['Seongnam-si'], unorderedEquals(['Bundang-gu', 'Sujeong-gu', 'Jungwon-gu']));
    expect((await StateDexRepository.infoFor('JP')).values.expand((i) => i.units), isEmpty);
  });

  for (final (code, city, district, before, after) in [
    ('KR-41', 'Seongnam-si', 'Bundang-gu', '0 / 31', '1 / 31'),
    ('KR-11', 'Seoul', 'Jongno-gu', '0 / 25', '1 / 25'),
  ]) {
    testWidgets('$code: 구를 켜면 도시와 지역도 방문이 되고, 도시를 끄면 구도 빠진다', (tester) async {
      tester.view.physicalSize = const Size(1080, 12000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      late AdminRegion region;
      StateInfo? info;
      await tester.runAsync(() async {
        region = (await AdminRegionRepository.regionsFor('KR')).firstWhere((r) => r.iso31662 == code);
        info = (await StateDexRepository.infoFor('KR'))[code];
      });
      final country = _Country('South Korea', 'KR', 'KOR');
      final visits = _Visits()..visited.clear();
      final cities = _Cities([
        for (final c in list.cities)
          if (c.iso == 'KR')
            City(name: c.key, country: 'South Korea', countryIsoA2: 'KR', continent: 'Asia',
                population: c.population, latitude: c.latitude, longitude: c.longitude),
      ]);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SubregionProvider>.value(value: visits),
          ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Landmarks()),
          ChangeNotifierProvider<UnescoProvider>(create: (_) => _Unesco()),
          ChangeNotifierProvider<CityProvider>.value(value: cities),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showStateDetailSheet(context, country: country, region: region, info: info, regionTotal: 17),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      expect(find.text(before), findsNWidgets(2)); // 위 카드와 도시 목록 머리줄
      // 처음에는 8곳만 보이고, 눌러야 모두 보인다.
      final more = find.textContaining(code == 'KR-11' ? 'See all districts (25)' : 'See all cities (');
      final folded = find.byType(Switch).evaluate().length;
      expect(folded, lessThanOrEqualTo(11));
      await tester.tap(more);
      await tester.pump();
      expect(find.byType(Switch).evaluate().length, greaterThan(folded + 10));
      if (code == 'KR-41') {
        expect(find.text(district), findsNothing); // 도시 안의 구는 접혀 있다
        await tester.tap(find.textContaining(RegExp(r'^Seongnam.* \(')));
        await tester.pump();
        expect(find.text('Suji-gu'), findsNothing); // 용인은 그대로 접혀 있다
      }
      if (code == 'KR-41') {
        final layer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
        expect(layer.markers.length, greaterThanOrEqualTo(31)); // 도시가 빠짐없이 찍힌다
        for (final m in layer.markers) {
          expect(m.width * (1 - m.alignment!.x) / 2, 10); // 점의 중심 = 실제 좌표
        }
      }
      final row = find.ancestor(of: find.text(district), matching: find.byType(Row)).first;
      await tester.tap(find.descendant(of: row, matching: find.byType(Switch)));
      await tester.pump();
      expect(cities.districts, {districtKey(city, district)});
      expect(cities.visited, {city});
      expect(visits.visited, {code});
      expect(find.text(after), findsNWidgets(2));
      cities.setVisitedStatus(city, false);
      await tester.pump();
      expect(find.text(before), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  }

  test('시·군·구: 지역·도시 키가 앱과 맞고, 한 지역 안에서 이름이 겹치지 않는다', () async {
    final keys = {for (final c in list.cities) c.key};
    final raw = json.decode(File('assets/statedex/units.json').readAsStringSync()) as Map<String, dynamic>;
    expect(raw.length, greaterThan(190));
    for (final cc in raw.keys) {
      final info = await StateDexRepository.infoFor(cc);
      expect((raw[cc]['regions'] as Map).keys.toSet().difference(info.keys.toSet()), isEmpty, reason: cc);
      for (final i in info.values) {
        expect(i.units, isEmpty, reason: i.code);
        expect({for (final a in i.areas) a.name}, hasLength(i.areas.length), reason: i.code);
        expect([for (final a in i.areas) ...a.cities, for (final a in i.areas) ?a.within].where((c) => !keys.contains(c)), isEmpty,
            reason: i.code);
      }
      expect((await StateDexRepository.districtsFor(cc)).keys.where((c) => !keys.contains(c)), isEmpty, reason: cc);
    }
    expect((await StateDexRepository.infoFor('KR')).values.expand((i) => i.areas), isEmpty);
    expect((await StateDexRepository.infoFor('US'))['US-CO']!.areas, hasLength(64));
    expect((await StateDexRepository.districtsFor('JP'))['Tokyo'], hasLength(23));
  });

  testWidgets('미국 카운티: 도시에 가면 켜지고, 도시가 없는 곳은 직접 켜고, 모두 보기에서 찾는다', (tester) async {
    tester.view.physicalSize = const Size(1080, 12000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    late AdminRegion region;
    StateInfo? info;
    await tester.runAsync(() async {
      region = (await AdminRegionRepository.regionsFor('US')).firstWhere((r) => r.iso31662 == 'US-CO');
      info = (await StateDexRepository.infoFor('US'))['US-CO'];
    });
    final visits = _Visits()..visited.clear();
    final cities = _Cities(const []);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SubregionProvider>.value(value: visits),
        ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Landmarks()),
        ChangeNotifierProvider<UnescoProvider>(create: (_) => _Unesco()),
        ChangeNotifierProvider<CityProvider>.value(value: cities),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showStateDetailSheet(context,
                country: _Country('United States', 'US', 'USA'), region: region, info: info, regionTotal: 51),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.text('0 / 64'), findsNWidgets(2)); // 위 카드와 목록 머리줄
    expect(find.text('Counties'), findsNWidgets(2)); // Summary card and list heading.
    Finder toggle(String name) => find.descendant(
        of: find.ancestor(of: find.text(name), matching: find.byType(StateAreaRow)).first, matching: find.byType(Switch));

    cities.setVisitedStatus('Longmont', true);
    await tester.pump();
    expect(find.text('1 / 64'), findsNWidgets(2));
    expect(tester.widget<Switch>(toggle('Boulder')).value, isTrue);
    expect(tester.widget<Switch>(toggle('Boulder')).onChanged, isNull); // 도시 스위치로만 끈다

    await tester.tap(find.text('See all (64)'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'hinsd');
    await tester.pump();
    expect(find.byType(StateAreaRow), findsOneWidget);
    await tester.tap(toggle('Hinsdale'));
    await tester.pump();
    expect(visits.areas, {'US-CO/Hinsdale'});
    expect(visits.visited, {'US-CO'});
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('2 / 64'), findsNWidgets(2));
    expect(tester.widget<Switch>(toggle('Hinsdale')).value, isTrue); // 접혀 있어도 간 곳은 보인다
    expect(tester.takeException(), isNull);
  });

  testWidgets('방문 기록에서 구를 고르고 뺄 수 있고, 처음에는 아무것도 골라져 있지 않다', (tester) async {
    final c = list.cities.firstWhere((c) => c.key == 'Seongnam-si');
    final city = City(name: c.key, country: 'South Korea', countryIsoA2: 'KR', continent: 'Asia',
        population: c.population, latitude: c.latitude, longitude: c.longitude);
    final visits = _Visits()..visited.clear();
    await tester.runAsync(() async {
      await AdminRegionRepository.regionsFor('KR');
      await StateDexRepository.districtsFor('KR');
    });
    var range = DateRange(title: 'Trip');
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SubregionProvider>.value(value: visits),
        ChangeNotifierProvider<CountryProvider>.value(value: _Countries()),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, set) => CityDistricts(
              city: city,
              selected: range.districts,
              onToggle: (d, visited) => set(() => range = range.copyWith(
                    districts: visited
                        ? [...range.districts, if (!range.districts.contains(d)) d]
                        : [for (final x in range.districts) if (x != d) x],
                  )),
            ),
          ),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(tester.widgetList<FilterChip>(find.byType(FilterChip)).map((f) => f.selected), [false, false, false]);
    await tester.tap(find.text('Bundang-gu'));
    await tester.pump();
    expect(range.districts, ['Bundang-gu']);
    expect(range.title, 'Trip');
    expect(visits.visited, {'KR-41'});
    expect(DateRange.fromJson(range.toJson()).districts, ['Bundang-gu']); // 저장했다 읽어도 남는다
    await tester.tap(find.text('Bundang-gu'));
    await tester.pump();
    expect(range.districts, isEmpty);
  });
}
