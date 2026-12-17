import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_mosques_screen.dart';
import 'package:provider/provider.dart';

class _Mosques extends ChangeNotifier implements LandmarksProvider {
  @override
  final allLandmarks = [
    Landmark(
      name: 'Masjid al-Haram',
      city: 'Mecca',
      latitude: 21.42,
      longitude: 39.83,
      countriesIsoA3: ['SAU'],
      attributes: ['Islamic'],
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

double _side(Offset a, Offset b, Offset p) =>
    (b.dx - a.dx) * (p.dy - a.dy) - (b.dy - a.dy) * (p.dx - a.dx);

bool _cross(Offset a, Offset b, Offset c, Offset d) =>
    _side(a, b, c) * _side(a, b, d) < 0 && _side(c, d, a) * _side(c, d, b) < 0;

double _distance(Offset p, Offset a, Offset b) {
  final line = b - a;
  final along =
      ((p - a).dx * line.dx + (p - a).dy * line.dy) / line.distanceSquared;
  return (p - (a + line * along.clamp(0.0, 1.0))).distance;
}

void main() {
  test('every plate keeps its notes apart and its leaders clear', () {
    expect(TopMosquesScreen.landmarkNames.toSet(), hasLength(20));
    for (final width in [320.0, 360.0, 390.0, 430.0, 560.0]) {
      for (var index = 0; index < 20; index++) {
        final layout = MosquePlateLayout.of(index, width, TextScaler.noScaling);
        final where = 'plate $index at $width';
        final callouts = layout.callouts;
        expect(callouts.length, inInclusiveRange(3, 4), reason: where);
        for (final a in callouts) {
          expect(
            layout.art.inflate(.5).contains(a.anchor),
            isTrue,
            reason: '$where ${a.title}',
          );
          expect(
            (Offset.zero & layout.size).contains(a.box.topLeft),
            isTrue,
            reason: '$where ${a.title}',
          );
          expect(a.box.right, lessThanOrEqualTo(width), reason: where);
          for (final b in callouts) {
            if (identical(a, b)) continue;
            final pair = '$where: ${a.title} / ${b.title}';
            expect(a.box.overlaps(b.box), isFalse, reason: pair);
            expect(
              _cross(a.start, a.anchor, b.start, b.anchor),
              isFalse,
              reason: pair,
            );
            expect(
              _distance(b.anchor, a.start, a.anchor),
              greaterThan(7),
              reason: pair,
            );
          }
        }
      }
    }
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('records a visit and reaches all plates at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 790);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final provider = _Mosques();
      addTearDown(provider.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: provider,
          child: const MaterialApp(home: TopMosquesScreen()),
        ),
      );
      String art() =>
          (tester.widget<Image>(find.byKey(const ValueKey('art0'))).image
                  as AssetImage)
              .assetName;
      expect(art(), 'assets/top_mosques/l00.webp');
      expect(find.text('0 of 20 visited'), findsOneWidget);

      await tester.tap(find.text('Add Visit'));
      await tester.pumpAndSettle();
      expect(provider.visitedLandmarks, {'Masjid al-Haram'});
      expect(find.text('1 of 20 visited'), findsOneWidget);
      expect(find.text('Add Visit'), findsNothing);
      expect(art(), 'assets/top_mosques/c00.webp');

      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Blue Mosque'), findsOneWidget);

      for (var index = 2; index < 20; index++) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey('thumb$index')),
          80,
          scrollable: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.right &&
                widget.controller is! PageController,
          ),
        );
        await tester.ensureVisible(find.byKey(ValueKey('thumb$index')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('thumb$index')));
        await tester.pumpAndSettle();
        expect(find.byKey(ValueKey('art$index')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
