import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_cities_screen.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/next_adventure_card.dart';

City _city(String name, String iso, [int population = 1]) => City(
      name: name,
      country: iso,
      countryIsoA2: iso,
      continent: '',
      population: population,
      latitude: 0,
      longitude: 0,
    );

Map _json(String path) => jsonDecode(File(path).readAsStringSync()) as Map;

class _Landmarks extends ChangeNotifier implements LandmarksProvider {
  _Landmarks(this.visitedLandmarks);
  @override
  final Set<String> visitedLandmarks;
  int toggles = 0;
  @override
  void toggleVisitedStatus(String landmarkName) => toggles++;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('주요 도시의 조지타운은 말레이시아 도시다', () {
    final out = TopCitiesScreen.withAppNames(
      [_city('George Town', 'MY'), _city('Paris', 'FR')],
      [_city('George Town', 'KY'), _city('George Town(1)', 'MY'), _city('Paris', 'FR'), _city('Paris(1)', 'US')],
    );
    expect(out.map((c) => c.name), ['George Town(1)', 'Paris']);
  });

  test('모든 여행 가이드가 맞는 나라의 도시로 이어진다', () {
    final cities = <City>[
      for (final c in jsonDecode(File('assets/cities15000.json').readAsStringSync()) as List)
        _city('${c['name']}', '${c['country_code']}', (c['population'] as num?)?.toInt() ?? 0),
      // 앱은 같은 이름의 도시에 번호를 붙인다.
      _city('George Town(1)', 'MY', 158336),
    ];
    final found = citiesByGuideName(cities);
    final guides = _json('assets/city_trip_pages.json').keys;
    expect(guides.where((g) => found[g] == null), isEmpty);
    expect(found['Seville']!.name, 'Sevilla');
    expect(found['St. Petersburg']!.countryIsoA2, 'RU');
    expect(found['George Town']!.countryIsoA2, 'MY');
  });

  test('홈 공항 목록의 코드는 모두 공항 자료에 있다', () {
    final known = {
      for (final a in _json('assets/airports.json').values)
        if ('${a['iata']}'.isNotEmpty) '${a['iata']}',
    };
    final hubs = _json('assets/hub_airport.json');
    for (final e in hubs.entries) {
      final codes = (e.value as List).cast<String>();
      expect(codes, isNotEmpty, reason: '${e.key}');
      expect(codes.toSet().length, codes.length, reason: '${e.key}');
      expect(codes.where((c) => !known.contains(c)), isEmpty, reason: '${e.key}');
    }
    expect(hubs['KHM'], contains('KTI'));
    expect(hubs['SWZ'], isNot(contains('SHO')));
  });

  testWidgets('기록이 있는 랜드마크 방문을 끌 때만 먼저 묻는다', (tester) async {
    Future<void> press(_Landmarks provider, Landmark item) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => toggleLandmarkVisited(context, provider, item),
            child: const Text('toggle'),
          ),
        ),
      ));
      await tester.tap(find.text('toggle'));
      await tester.pumpAndSettle();
    }

    final raw = (jsonDecode(File('assets/all_landmarks.json').readAsStringSync()) as List).first as Map<String, dynamic>;
    final item = Landmark.fromJson(raw);

    final plain = _Landmarks({item.name});
    await press(plain, item);
    expect(find.text('Remove visit?'), findsNothing);
    expect(plain.toggles, 1);

    item.visitDates.add(VisitDate());
    final provider = _Landmarks({item.name});
    await press(provider, item);
    expect(find.text('Remove visit?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(provider.toggles, 0);

    await press(provider, item);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(provider.toggles, 1);
  });
}
