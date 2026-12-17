import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_night_views_screen.dart';
import 'package:provider/provider.dart';

class _NightViews extends ChangeNotifier implements LandmarksProvider {
  @override
  final allLandmarks = [
    Landmark(
      name: 'Eiffel Tower',
      city: 'Paris',
      latitude: 48.8584,
      longitude: 2.2945,
      countriesIsoA3: ['FRA'],
      attributes: [],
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
  for (final width in const [320.0, 390.0]) {
    testWidgets('night views light up when visited at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 790);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final provider = _NightViews();
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: provider,
          child: const MaterialApp(home: TopNightViewsScreen()),
        ),
      );
      expect(find.byType(CountryFlag), findsNWidgets(10));
      expect(find.bySemanticsLabel('0 / 10 Visited'), findsOneWidget);

      final add = find.byTooltip('Add Visit · Eiffel Tower');
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(provider.visitedLandmarks, {'Eiffel Tower'});
      expect(find.byTooltip('Visited · Eiffel Tower'), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, 2000),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('1 / 10 Visited'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
