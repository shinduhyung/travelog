import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_cathedrals_screen.dart';
import 'package:provider/provider.dart';

class CathedralsFake extends ChangeNotifier implements LandmarksProvider {
  @override
  final allLandmarks = [
    for (final name in TopCathedralsScreen.landmarkNames)
      Landmark(
        name: name,
        city: '',
        latitude: 0,
        longitude: 0,
        countriesIsoA3: ['ITA'],
        attributes: ['Christian'],
      ),
  ];

  @override
  final visitedLandmarks = <String>{};

  @override
  Future<void> addVisitDate(String landmarkName, {DateTime? date}) async {
    visitedLandmarks.add(landmarkName);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('every cathedral is a known landmark with both drawings', () {
    final data = File('assets/all_landmarks.json').readAsStringSync();
    expect(TopCathedralsScreen.landmarkNames.toSet(), hasLength(20));
    for (final name in TopCathedralsScreen.landmarkNames) {
      expect(data.contains('"$name"'), isTrue, reason: name);
    }
    final art = Directory(
      'assets/top_cathedrals',
    ).listSync().where((file) => file.path.endsWith('.webp'));
    expect(art, hasLength(40));
  });

  for (final width in const [320.0, 390.0]) {
    testWidgets('a visit colours the cathedral at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 790);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final provider = CathedralsFake();
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: provider,
          child: const MaterialApp(home: TopCathedralsScreen()),
        ),
      );
      String art() =>
          (tester
                      .widget<Image>(
                        find.descendant(
                          of: find.byKey(const ValueKey('cathedral-cordoba')),
                          matching: find.byType(Image),
                        ),
                      )
                      .image
                  as AssetImage)
              .assetName;

      expect(find.text('0 / 20'), findsOneWidget);
      expect(art(), 'assets/top_cathedrals/cordoba_sketch.webp');

      await tester.tap(find.byKey(const ValueKey('visit-cordoba')));
      await tester.pump();
      expect(provider.visitedLandmarks, {'Mezquita-Cathedral of Córdoba'});
      expect(find.text('1 / 20'), findsOneWidget);
      expect(art(), 'assets/top_cathedrals/cordoba.webp');

      await tester.scrollUntilVisible(
        find.text('Sagrada Família'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
