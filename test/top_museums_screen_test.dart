import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_museums_screen.dart';
import 'package:provider/provider.dart';

class _Museums extends ChangeNotifier implements LandmarksProvider {
  @override
  final allLandmarks = [
    Landmark(
      name: 'Louvre Museum',
      city: 'Paris',
      latitude: 48.86,
      longitude: 2.34,
      countriesIsoA3: ['FRA'],
      attributes: ['Museum'],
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
  testWidgets(
    'alternates the museum images and adds a visit through the provider',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 820);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final provider = _Museums();
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: provider,
          child: const MaterialApp(home: TopMuseumsScreen()),
        ),
      );

      Finder artwork(String name) => find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/top_museum_walk/$name.webp',
      );

      expect(
        tester.getCenter(artwork('01')).dx,
        lessThan(tester.getCenter(find.text('Louvre Museum')).dx),
      );
      expect(
        tester.getCenter(artwork('02')).dx,
        greaterThan(
          tester.getCenter(find.text('Metropolitan Museum of Art')).dx,
        ),
      );
      expect(find.text('0 / 20'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, '+ Add Visit').first);
      await tester.pump();
      expect(provider.visitedLandmarks, {'Louvre Museum'});
      expect(find.text('1 / 20'), findsOneWidget);
      expect(find.widgetWithText(TextButton, '✓ Visited'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
