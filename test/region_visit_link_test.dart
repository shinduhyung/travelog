// 지역의 방문 표시와 방문 기록이 함께 움직이는지, 지우기 전에 묻는지 본다.
// ignore_for_file: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart' as ap;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/widgets/state_dex/confirm_region_removal.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends ap.FirebaseAuthPlatform {
  @override
  ap.FirebaseAuthPlatform delegateFor({required FirebaseApp app, dynamic persistence}) => this;
  @override
  ap.FirebaseAuthPlatform setInitialValues({dynamic currentUser, String? languageCode}) => this;
  @override
  ap.UserPlatform? get currentUser => null;
}

const seoul = AdminRegion(
    name: 'Seoul', iso31662: 'KR-11', countryIsoA2: 'KR', typeLabel: 'City', polygonsData: []);
const busan = AdminRegion(
    name: 'Busan', iso31662: 'KR-26', countryIsoA2: 'KR', typeLabel: 'City', polygonsData: []);

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 150));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
    ap.FirebaseAuthPlatform.instance = _Auth();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('방문을 끄면 그 지역 기록만 지워지고, 다시 열어도 그대로다', () async {
    final p = SubregionProvider();
    await settle();
    await p.addRegionRecord('KOR', seoul);
    await p.saveRegionRecord(seoul, 0, DateRange(title: 'Trip'));
    await p.addRegionRecord('KOR', busan);
    expect(p.isRegionVisited('KOR', seoul), isTrue);
    p.setRegionVisited('KOR', seoul, false);
    await settle();
    expect(p.regionRecords(seoul), isEmpty);
    expect(p.regionRecords(busan), hasLength(1));

    final again = SubregionProvider();
    await settle();
    expect(again.isRegionVisited('KOR', seoul), isFalse);
    expect(again.regionRecords(seoul), isEmpty);
    expect(again.isRegionVisited('KOR', busan), isTrue);
    expect(again.regionRecords(busan), hasLength(1));
  });

  test('여러 지역을 한꺼번에 저장해도 끈 지역의 기록만 지워진다', () async {
    final p = SubregionProvider();
    await settle();
    await p.addRegionRecord('KOR', seoul);
    await p.addRegionRecord('KOR', busan);
    p.setRegionVisits({'KOR': {seoul: false, busan: true}});
    await settle();
    expect(p.regionRecords(seoul), isEmpty);
    expect(p.regionRecords(busan), hasLength(1));
  });

  test('스위치로 방문을 켜면 날짜 모름 기록이 하나 생긴다', () async {
    final p = SubregionProvider();
    // 기록을 다 읽기 전에 켜고 꺼도 어긋나지 않는다.
    p.setRegionVisited('KOR', seoul, true);
    p.setRegionVisited('KOR', busan, true);
    p.setRegionVisited('KOR', busan, false);
    await settle();
    expect(p.regionRecords(seoul).single.isBlank, isTrue);
    expect(p.regionRecords(busan), isEmpty);
    p.setRegionVisited('KOR', seoul, true);
    p.setRegionVisits({'KOR': {busan: true}});
    await settle();
    expect(p.regionRecords(seoul), hasLength(1));
    expect(p.regionRecords(busan), hasLength(1));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('region_visit_records'), allOf(contains('KR-11'), contains('KR-26')));
    await p.removeRegionRecord('KOR', seoul, 0);
    expect(p.isRegionVisited('KOR', seoul), isFalse);
  });

  test('전에 기록 없이 켜 둔 지역에도 기록이 보인다', () async {
    SharedPreferences.setMockInitialValues({'visited_subregions': '{"KOR":["KR-11"]}'});
    final p = SubregionProvider();
    await settle();
    expect(p.regionRecords(seoul).single.isBlank, isTrue);
    expect(p.regionRecords(busan), isEmpty);
    await p.saveRegionRecord(seoul, 0, DateRange(title: 'Trip'));
    await p.addRegionRecord('KOR', seoul);
    expect(p.regionRecords(seoul).map((r) => r.title), ['Trip', '']);
  });

  test('시·군·구를 직접 켜면 지역도 방문이 되고, 다시 열어도 남고, 끄면 지역은 그대로다', () async {
    final p = SubregionProvider();
    // 기록을 다 읽기 전에 켜도 남는다.
    await p.setAreaMarked('KOR', busan, 'Adams', true);
    await p.setAreaMarked('KOR', busan, 'Boulder', true);
    await settle();
    expect(p.isRegionVisited('KOR', busan), isTrue);
    expect(p.isAreaMarked(seoul, 'Adams'), isFalse);
    expect(p.regionRecords(busan).single.isBlank, isFalse); // 지우기 전에 묻는다

    final again = SubregionProvider();
    await settle();
    expect(again.isAreaMarked(busan, 'Adams'), isTrue);
    await again.addRegionRecord('KOR', busan);
    await again.setAreaMarked('KOR', busan, 'Adams', false);
    expect(again.isAreaMarked(busan, 'Adams'), isFalse);
    expect(again.isAreaMarked(busan, 'Boulder'), isTrue);
    expect(again.isRegionVisited('KOR', busan), isTrue);
  });

  test('마지막 기록을 지우면 방문도 꺼진다', () async {
    final p = SubregionProvider();
    await settle();
    await p.addRegionRecord('KOR', seoul);
    await p.addRegionRecord('KOR', seoul);
    await p.removeRegionRecord('KOR', seoul, 0);
    expect(p.isRegionVisited('KOR', seoul), isTrue);
    await p.removeRegionRecord('KOR', seoul, 0);
    expect(p.isRegionVisited('KOR', seoul), isFalse);
  });

  testWidgets('지우기 전에 묻고, 취소하면 거짓을 돌려준다', (tester) async {
    late SubregionProvider p;
    await tester.runAsync(() async {
      p = SubregionProvider();
      await settle();
      await p.addRegionRecord('KOR', seoul);
      await settle();
    });
    late BuildContext context;
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: p,
      child: MaterialApp(home: Builder(builder: (c) {
        context = c;
        return const SizedBox();
      })),
    ));
    for (final (region, button, answer, text) in [
      (seoul, 'Cancel', false, 'remove all 1 visit records for Seoul'),
      (seoul, 'Yes, Remove', true, 'remove all 1 visit records for Seoul'),
      (busan, 'Cancel', false, 'remove all visit records for Busan'),
    ]) {
      final asked = confirmRegionRemoval(context, region, region.name);
      await tester.pumpAndSettle();
      expect(find.textContaining(text), findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(await asked, answer);
    }
    expect(await confirmRegionRemoval(context, busan, 'Busan', onlyWithRecords: true), isTrue);
  });
}
