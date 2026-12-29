// 기본 목록(CITY_LIST_V2=false)과 V2 목록(CITY_LIST_V2=true) 양쪽에서
// Newcastle, 완도, 프랑스령 폴리네시아 섬 도시, 동명 도시, 소말릴란드(XX), 해외 영토(FR/NL)의
// 상세 시트 지도(_StateDetailSheet)와 전체 화면 지도(_StateMapPage) 마커·폴리곤 포함 여부를 검증한다.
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
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/services/statistics_repository.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/point_in_polygon.dart';
import 'package:jidoapp/widgets/state_dex/state_detail_sheet.dart';
import 'package:latlong2/latlong.dart';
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
  Color? get themeColor => Colors.teal;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Visits extends ChangeNotifier implements SubregionProvider {
  @override
  bool isAreaMarked(AdminRegion region, String area) => false;
  @override
  List<DateRange> regionRecords(AdminRegion r) => const [];
  @override
  bool isRegionVisited(String iso3, AdminRegion r) => false;
  @override
  void setRegionVisited(String iso3, AdminRegion r, bool v) {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Cities extends ChangeNotifier implements CityProvider {
  _Cities(this.allCities);
  @override
  final List<City> allCities;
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

Future<List<City>> _loadRuntimeCities() async {
  final citiesJsonStr = await StatisticsRepository.instance.loadLegacyString('assets/cities.json');
  final continentRaw = jsonDecode(File('assets/continent.json').readAsStringSync()) as List;
  final continentMap = <String, String>{
    for (final item in continentRaw.cast<Map<String, dynamic>>())
      (item['iso_a2'] as String? ?? ''): (item['continent'] as String? ?? ''),
  };
  if (cityListV2Enabled) {
    final list = CityListV2.parse(File('assets/city_v2/cities_v2.json').readAsStringSync());
    return buildCitiesV2({
      'rows': list.cities,
      'citiesJson': citiesJsonStr,
      'continentMap': continentMap,
    });
  }
  // Exact default-list merge matching CityProvider._mergeAndProcessCities
  final statsList = (jsonDecode(citiesJsonStr) as List).cast<Map<String, dynamic>>();
  final statsMap = <String, City>{};
  final statsByPlace = <String, City>{};
  for (final item in statsList) {
    final c = City.fromJson(item);
    statsMap[c.name] = c;
    statsByPlace['${c.name}|${c.countryIsoA2}'] = c;
  }
  final baseList = (jsonDecode(File('assets/cities15000.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final item in baseList) {
    groups.putIfAbsent(item['name'] as String, () => []).add(Map<String, dynamic>.from(item));
  }
  const prefDup = {'Valencia': 'ES'};
  final out = <City>[];
  for (final entry in groups.entries) {
    final cityName = entry.key;
    final group = entry.value..sort((a, b) => ((b['population'] as num?)?.toInt() ?? 0).compareTo((a['population'] as num?)?.toInt() ?? 0));
    final stat = statsMap[cityName];
    final pref = prefDup[cityName] ?? stat?.countryIsoA2;
    if (pref != null && pref.isNotEmpty) {
      final idx = group.indexWhere((c) => c['country_code'] == pref);
      if (idx > 0) {
        final top = group[0];
        group[0] = group[idx];
        group[idx] = top;
      } else if (idx < 0 && stat != null && stat.latitude != 0) {
        group.add(group[0]);
        group[0] = {
          'name': cityName,
          'latitude': stat.latitude,
          'longitude': stat.longitude,
          'country_code': stat.countryIsoA2,
          'population': stat.population,
        };
      }
    }
    for (var i = 0; i < group.length; i++) {
      final item = group[i];
      final uName = (group.length > 1 && i > 0) ? '$cityName($i)' : cityName;
      final sd = i == 0 ? statsMap[cityName] : statsByPlace['$cityName|${item['country_code']}'];
      if (sd == null) {
        out.add(City.fromMapJson(item, continentMap).copyWith(name: uName));
      } else {
        out.add(City(
          name: uName,
          country: sd.country,
          countryIsoA2: sd.countryIsoA2,
          continent: sd.continent,
          population: (item['population'] as num?)?.toInt() ?? sd.population,
          latitude: (item['latitude'] as num).toDouble(),
          longitude: (item['longitude'] as num).toDouble(),
        ));
      }
    }
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<City> runtimeCities;
  setUpAll(() async {
    InAppPurchasePlatform.instance = _Store();
    final temp = Directory.systemTemp.createTempSync('state_dex_spot');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temp.path,
    );
    SharedPreferences.setMockInitialValues({'is_premium': true, 'active_product_id': 'travelog_premium_monthly'});
    await SubscriptionService.instance.initialize();
    runtimeCities = await _loadRuntimeCities();
  });

  final cases = <(String, String, String, String, List<String>)>[
    ('Australia', 'AU', 'AUS', 'AU-NSW', ['Newcastle', 'Sydney']),
    if (cityListV2Enabled)
      ('South Korea', 'KR', 'KOR', 'KR-46', ['Wando', 'Mokpo', 'Yeosu'])
    else
      ('South Korea', 'KR', 'KOR', 'KR-46', ['Mokpo', 'Yeosu', 'Suncheon']),
    if (cityListV2Enabled)
      ('French Polynesia', 'PF', 'PYF', 'PF-X04~', ['Rimatara', 'Tubuai', 'Rurutu']),
    if (cityListV2Enabled)
      ('French Polynesia', 'PF', 'PYF', 'PF-X03~', ['Manihi', 'Anaa', 'Arutua', 'Avatoru']),
    ('Japan', 'JP', 'JPN', 'JP-13', [if (!cityListV2Enabled) 'Bunkyo', 'Tokyo']),
    ('Malaysia', 'MY', 'MYS', 'MY-09', ['Padang Besar']),
    ('Malaysia', 'MY', 'MYS', 'MY-10', ['Cyberjaya']),
    ('Malaysia', 'MY', 'MYS', 'MY-16', ['Putrajaya']),
    ('Belize', 'BZ', 'BLZ', 'BZ-BZ', ['San Pedro(7)']),
    if (cityListV2Enabled)
      ('Philippines', 'PH', 'PHL', 'PH-07', ['San Francisco(7)', 'Cordova(2)'])
    else
      ('Philippines', 'PH', 'PHL', 'PH-07', ['Cordova(1)']),
    ('Kenya', 'KE', 'KEN', 'KE-25', ['Moyale']),
    ('Somaliland', 'XX', 'SML', 'XX::whole', ['Borama', 'Burao', 'Baki(1)']),
    ('France', 'FR', 'FRA', 'FR-GP', ['Basse-Terre']),
    if (cityListV2Enabled)
      ('Netherlands', 'NL', 'NLD', 'NL-BQ2', ['The Bottom']),
  ];

  for (final (cName, iso2, iso3, regKey, expectedCities) in cases) {
    testWidgets('[V2=$cityListV2Enabled] $iso2 $regKey 상세 지도 및 전체화면 지도 폴리곤 내 마커 검증 ($expectedCities)', (tester) async {
      tester.view.physicalSize = const Size(1080, 3600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      late List<AdminRegion> regions;
      late AdminRegion region;
      StateInfo? info;
      await tester.runAsync(() async {
        regions = await AdminRegionRepository.regionsFor(iso2);
        region = regions.firstWhere((r) => r.stableKey == regKey);
        info = (await StateDexRepository.infoFor(iso2))[regKey];
      });

      final relevantIsos = {
        iso2,
        for (final e in StateDexRepository.regionCountryOfCityIso.entries)
          if (e.value == iso2) e.key,
      };
      final cities = _Cities([
        for (final c in runtimeCities)
          if (relevantIsos.contains(c.countryIsoA2)) c,
      ]);

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SubregionProvider>(create: (_) => _Visits()),
          ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Landmarks()),
          ChangeNotifierProvider<UnescoProvider>(create: (_) => _Unesco()),
          ChangeNotifierProvider<CityProvider>.value(value: cities),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showStateDetailSheet(
                  ctx,
                  country: _Country(cName, iso2, iso3),
                  region: region,
                  info: info,
                  regionTotal: regions.length,
                ),
                child: const Text('open_sheet'),
              ),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('open_sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump();
        if (find.byType(MarkerLayer).evaluate().isNotEmpty) break;
      }

      // 1) 상세 시트 지도(_StateDetailSheet)의 MarkerLayer 및 PolygonLayer 확인
      expect(find.byType(PolygonLayer), findsOneWidget);
      expect(find.byType(MarkerLayer), findsOneWidget);
      final detailMarkers = tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers;
      expect(detailMarkers, isNotEmpty);

      for (final expKey in expectedCities) {
        final cityObj = cities.allCities.firstWhere((c) => c.name == expKey);
        final pt = LatLng(cityObj.latitude, cityObj.longitude);
        expect(isPointInRegion(pt, region.polygonsData), isTrue, reason: 'Detail map polygon must contain $expKey at $pt');
        expect(
          detailMarkers.any((m) => (m.point.latitude - pt.latitude).abs() < 1e-5 && (m.point.longitude - pt.longitude).abs() < 1e-5),
          isTrue,
          reason: 'Detail map MarkerLayer must include $expKey',
        );
      }
      for (final m in detailMarkers) {
        expect(isPointInRegion(m.point, region.polygonsData), isTrue, reason: 'Every marker in $regKey detail map must lie inside polygon: ${m.point}');
      }

      // 2) 전체화면 지도(_StateMapPage) 열기 및 검증
      await tester.tap(find.byIcon(Icons.open_in_full_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final fullMarkerLayers = tester.widgetList<MarkerLayer>(find.byType(MarkerLayer)).toList();
      expect(fullMarkerLayers.length, greaterThanOrEqualTo(1));
      final fullMarkers = fullMarkerLayers.last.markers;
      expect(fullMarkers.length, detailMarkers.length);
      for (final m in fullMarkers) {
        expect(isPointInRegion(m.point, region.polygonsData), isTrue, reason: 'Every marker in $regKey fullscreen map must lie inside polygon: ${m.point}');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
