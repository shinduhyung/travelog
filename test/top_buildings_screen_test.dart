import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_buildings_screen.dart';
import 'package:jidoapp/widgets/building_elevation.dart';

class _Landmarks extends ChangeNotifier implements LandmarksProvider {
  @override
  final allLandmarks = [
    Landmark(
      name: 'Burj Khalifa',
      city: 'Dubai',
      latitude: 0,
      longitude: 0,
      countriesIsoA3: ['ARE'],
      attributes: ['Tower'],
    ),
  ];

  @override
  final visitedLandmarks = <String>{'Taipei 101'};

  var added = 0;

  @override
  Future<void> addVisitDate(String landmarkName, {DateTime? date}) async {
    added++;
    visitedLandmarks.add(landmarkName);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('glass and windows emerge from a dark outline when lit', (
    tester,
  ) async {
    final key = GlobalKey();
    Widget elevation(bool visited) => MaterialApp(
      home: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 64,
            height: 360,
            child: BuildingElevation(
              index: 0,
              heightRatio: 828 / 900,
              visited: visited,
            ),
          ),
        ),
      ),
    );

    Future<double> brightness() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        try {
          final pixels = (await image.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          ))!;
          var total = 0.0;
          var count = 0;
          for (var y = image.height ~/ 4; y < image.height * .9; y++) {
            for (var x = 0; x < image.width; x++) {
              final offset = (y * image.width + x) * 4;
              if (pixels.getUint8(offset + 3) < 245) continue;
              total +=
                  .2126 * pixels.getUint8(offset) +
                  .7152 * pixels.getUint8(offset + 1) +
                  .0722 * pixels.getUint8(offset + 2);
              count++;
            }
          }
          expect(count, greaterThan(1000));
          return total / count;
        } finally {
          image.dispose();
        }
      }))!;
    }

    await tester.pumpWidget(elevation(false));
    final dark = await brightness();
    await tester.pumpWidget(elevation(true));
    await tester.pumpAndSettle();
    final lit = await brightness();

    expect(dark, lessThan(45));
    expect(lit, greaterThan(dark + 50));
  });

  testWidgets(
    'shows ten proportional buildings and lights a newly recorded visit',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 850);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final landmarks = _Landmarks();
      addTearDown(landmarks.dispose);
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: landmarks,
          child: const MaterialApp(home: TopBuildingsScreen()),
        ),
      );
      expect(find.text('Night Skyline'), findsNothing);
      final models = find.byType(BuildingElevation);
      expect(models, findsNWidgets(10));
      expect(
        tester.widget<BuildingElevation>(models.first).heightRatio,
        828 / 900,
      );
      expect(tester.widget<BuildingElevation>(models.first).visited, isFalse);
      final mark = find.bySemanticsLabel('Add Visit · Burj Khalifa').first;
      await tester.tap(mark);
      await tester.tap(mark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 520));
      expect(landmarks.added, 1);
      expect(tester.widget<BuildingElevation>(models.first).visited, isTrue);
      expect(
        find.descendant(of: models.first, matching: find.byType(ClipRect)),
        findsOneWidget,
      );
      final texture = find.descendant(
        of: models.first,
        matching: find.byType(RawImage),
      );
      final image = tester.widget<RawImage>(texture).image;
      expect(image, isNotNull);
      await tester.pumpAndSettle();
      expect(tester.widget<RawImage>(texture).image, same(image));
      expect(
        find.descendant(of: models.first, matching: find.byType(ClipRect)),
        findsNothing,
      );

      await tester.tap(find.text('11–20'));
      await tester.pumpAndSettle();
      expect(models, findsNWidgets(10));
      expect(tester.widget<BuildingElevation>(models.first).index, 10);
      expect(tester.widget<BuildingElevation>(models.first).visited, isTrue);
      expect(find.text('2 / 20'), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
