import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_stadiums_screen.dart';
import 'package:provider/provider.dart';

class _Stadiums extends ChangeNotifier implements LandmarksProvider {
  @override
  final allLandmarks = [
    Landmark(
      name: 'Wembley Stadium',
      city: 'London',
      latitude: 51.556,
      longitude: -0.2796,
      countriesIsoA3: ['GBR'],
      attributes: ['Stadium'],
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
    testWidgets('stadiums light up when visited at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 790);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final provider = _Stadiums();
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: provider,
          child: const MaterialApp(home: TopStadiumsScreen()),
        ),
      );
      expect(find.byType(CountryFlag), findsWidgets);
      expect(find.bySemanticsLabel('0 / 10 Visited'), findsOneWidget);
      // Every stadium starts unlit.
      expect(find.byType(ColorFiltered), findsWidgets);

      await tester.tap(find.byTooltip('Add Visit · Wembley'));
      await tester.pump();
      expect(provider.visitedLandmarks, {'Wembley Stadium'});
      expect(find.bySemanticsLabel('1 / 10 Visited'), findsOneWidget);
      expect(find.byTooltip('Visited · Wembley'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('La Bombonera'), 250);
      expect(find.text('Buenos Aires'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
