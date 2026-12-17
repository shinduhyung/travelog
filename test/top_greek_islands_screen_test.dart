import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_greek_islands_screen.dart';
import 'package:provider/provider.dart';

class _Islands extends ChangeNotifier implements LandmarksProvider {
  @override
  final allLandmarks = [
    for (final name in TopGreekIslandsScreen.landmarkNames)
      Landmark(
        name: name,
        city: '',
        latitude: 37,
        longitude: 25,
        countriesIsoA3: ['GRC'],
        attributes: ['Island'],
        overview: 'About $name.',
        highlights: 'A harbour in $name.\nA beach in $name.',
      ),
  ];

  @override
  final visitedLandmarks = <String>{'Crete'};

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
    testWidgets('islands can be chosen and visited at $width wide', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 760);
      addTearDown(tester.view.reset);
      final provider = _Islands();
      addTearDown(provider.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: provider,
          child: const MaterialApp(home: TopGreekIslandsScreen()),
        ),
      );

      expect(find.text('The Greek Islands'), findsOneWidget);
      expect(find.text('1 of 10 visited'), findsOneWidget);
      // A visited island is selected to begin with.
      expect(find.text('About Crete.'), findsOneWidget);

      final labels = [
        for (final name in TopGreekIslandsScreen.landmarkNames)
          tester.getRect(find.byKey(ValueKey('island-$name'))),
      ];
      for (var i = 0; i < labels.length; i++) {
        for (var j = i + 1; j < labels.length; j++) {
          expect(labels[i].overlaps(labels[j]), isFalse);
        }
      }

      for (final name in TopGreekIslandsScreen.landmarkNames) {
        final label = find.byKey(ValueKey('island-$name'));
        await tester.ensureVisible(label);
        await tester.tap(label);
        await tester.pump();
        expect(find.text('About $name.'), findsOneWidget);
      }

      // The last one tapped is Kefalonia.
      final add = find.text('Add Visit');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pump();
      expect(provider.visitedLandmarks, contains('Kefalonia'));
      expect(find.text('2 of 10 visited'), findsOneWidget);
      expect(find.text('Details'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
