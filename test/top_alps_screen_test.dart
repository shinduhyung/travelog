import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_alps_screen.dart';
import 'package:provider/provider.dart';

class _Alps extends ChangeNotifier implements LandmarksProvider {
  @override
  final allLandmarks = [
    for (final name in TopAlpsScreen.landmarkNames)
      Landmark(
        name: name,
        city: '',
        latitude: 46,
        longitude: 8,
        countriesIsoA3: ['CHE'],
        attributes: ['Mountain'],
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
  for (final width in [320.0, 390.0]) {
    testWidgets('Alps panorama counts visits at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final landmarks = _Alps();
      addTearDown(landmarks.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: landmarks,
          child: const MaterialApp(home: TopAlpsScreen()),
        ),
      );
      expect(TopAlpsScreen.landmarkNames, hasLength(10));
      expect(find.textContaining('0 of 10 visited'), findsOneWidget);

      for (final name in TopAlpsScreen.landmarkNames) {
        final button = find.byTooltip('Add Visit · $name');
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Visited · $name'), findsOneWidget);
      }
      expect(find.textContaining('10 of 10 visited'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
