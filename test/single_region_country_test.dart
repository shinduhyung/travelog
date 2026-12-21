import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/country_region_dropdown.dart';
import 'package:jidoapp/widgets/country_regions_section.dart';
import 'package:jidoapp/widgets/visited_world_map_layer.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _UnavailableStore extends InAppPurchasePlatform {
  @override
  Stream<List<PurchaseDetails>> get purchaseStream => const Stream.empty();
  @override
  Future<bool> isAvailable() async => false;
}

class _Visits extends ChangeNotifier implements SubregionProvider {
  final Set<String> keys = {};
  @override
  bool isRegionVisited(String iso, AdminRegion region) =>
      keys.contains('$iso:${region.stableKey}');
  @override
  int visitedRegionCount(String iso, Iterable<AdminRegion> regions) =>
      regions.where((r) => isRegionVisited(iso, r)).length;
  @override
  void setRegionVisited(String iso, AdminRegion region, bool visited) {
    final key = '$iso:${region.stableKey}';
    visited ? keys.add(key) : keys.remove(key);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Faroe implements Country {
  @override
  final String name = 'Faroe Islands';
  @override
  final String isoA2 = 'FO';
  @override
  final String isoA3 = 'FRO';
  @override
  final String continent = 'Europe';
  @override
  final List<List<List<LatLng>>> polygonsData = const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Countries with a single region (Faroe Islands, Monaco, Guam ...) must be
/// selectable and colored whole, or the world can never be fully colored.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final originalStore = InAppPurchasePlatform.instance;

  setUp(() async {
    InAppPurchasePlatform.instance = _UnavailableStore();
    SharedPreferences.setMockInitialValues({
      'is_premium': true,
      'active_product_id': 'travelog_premium_monthly',
    });
    await SubscriptionService.instance.initialize();
  });
  tearDown(() async {
    SharedPreferences.setMockInitialValues({'is_premium': false});
    await SubscriptionService.instance.initialize();
    InAppPurchasePlatform.instance = originalStore;
  });

  Future<void> pump(WidgetTester tester, _Visits visits, Widget child) async {
    await tester.runAsync(AdminRegionRepository.loadAll);
    await tester.pumpWidget(
      ChangeNotifierProvider<SubregionProvider>.value(
        value: visits,
        child: MaterialApp(home: Scaffold(body: child)),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('tapping the country map selects the whole country', (t) async {
    final visits = _Visits();
    await pump(
      t,
      visits,
      SingleChildScrollView(
        child: CountryRegionsSection(
          country: _Faroe(),
          themeColor: Colors.teal,
          header: const Text('Regions'),
        ),
      ),
    );
    expect(find.text('/ 1 regions visited'), findsOneWidget);
    await t.tap(find.byType(FlutterMap));
    await t.pumpAndSettle(const Duration(milliseconds: 400));
    expect(visits.keys, {'FRO:FO::whole'});
    expect(find.text('100%'), findsOneWidget);
    await t.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('the region list offers the country by its full name', (t) async {
    AdminRegion? changed;
    await pump(
      t,
      _Visits(),
      CountryRegionDropdown(
        countryIsoA2: 'FO',
        color: Colors.teal,
        isVisited: (_) => false,
        onChanged: (r, _) => changed = r,
      ),
    );
    await t.tap(find.widgetWithText(CheckboxListTile, 'Faroe Islands'));
    expect(changed!.stableKey, 'FO::whole');
  });

  testWidgets('the world region map colors the whole country', (t) async {
    final visits = _Visits()..keys.add('FRO:FO::whole');
    await pump(
      t,
      visits,
      FlutterMap(
        options: const MapOptions(
          initialCenter: LatLng(62, -7),
          initialZoom: 6,
        ),
        children: [
          VisitedWorldMapLayer(
            countries: [_Faroe()],
            visitedCountries: const {},
            continentColors: const {'Europe': Colors.blue},
            showRegions: true,
          ),
        ],
      ),
    );
    final polygons = t.widget<PolygonLayer>(find.byType(PolygonLayer)).polygons;
    expect(polygons, isNotEmpty);
    expect(polygons.every((p) => p.color == Colors.blue), isTrue);
  });
}
