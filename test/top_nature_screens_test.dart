import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_lakes_screen.dart';
import 'package:jidoapp/screens/top_falls_screen.dart';
import 'package:jidoapp/screens/top_mountains_screen.dart';
import 'package:jidoapp/screens/top_museums_screen.dart';
import 'package:jidoapp/screens/top_statues_screen.dart';
import 'package:jidoapp/screens/top_public_squares_screen.dart';
import 'package:jidoapp/screens/top_rivers_screen.dart';
import 'package:provider/provider.dart';

final _boundary = GlobalKey();

class _Landmarks extends ChangeNotifier implements LandmarksProvider {
  _Landmarks(this.visitedLandmarks);
  @override
  final Set<String> visitedLandmarks;
  @override
  List<Landmark> get allLandmarks => const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _show(
  WidgetTester tester,
  Widget screen,
  Set<String> visited,
  Size size,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider<LandmarksProvider>.value(
      value: _Landmarks(visited),
      child: RepaintBoundary(
        key: _boundary,
        child: MaterialApp(home: screen),
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
}

/// Writes a picture of the screen when NATURE_SHOTS names a folder.
Future<void> _shot(WidgetTester tester, String name) async {
  final folder = Platform.environment['NATURE_SHOTS'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final render =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    if (Platform.environment['NATURE_SHOTS'] == null) return;
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.view(
          File('C:/Windows/Fonts/segoeui.ttf').readAsBytesSync().buffer)));
    await loader.load();
  });

  for (final width in [390.0, 320.0]) {
    testWidgets('lakes are drawn and tappable at $width', (tester) async {
      await _show(tester, const TopLakesScreen(),
          {'Lake Superior', 'Lake Baikal'}, Size(width, 844));
      expect(find.text('2 / 20'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _shot(tester, 'lakes_${width.toInt()}');

      await tester.tap(find.text('1 Caspian Sea'));
      await tester.pump();
      expect(find.text('Caspian Sea details not found in database'),
          findsOneWidget);
    });
  }

  testWidgets('every lake fits on the canvas', (tester) async {
    await _show(tester, const TopLakesScreen(), {}, const Size(390, 1500));
    expect(tester.takeException(), isNull);
    await _shot(tester, 'lakes_full');
  });

  for (final width in [390.0, 320.0]) {
    testWidgets('rivers are listed and tappable at $width', (tester) async {
      await _show(tester, const TopRiversScreen(),
          {'Yangtze River', 'Mekong River'}, Size(width, 844));
      expect(find.text('2 / 16'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _shot(tester, 'rivers_${width.toInt()}');

      await tester.tap(find.text('Nile'));
      await tester.pump();
      expect(find.text('Nile River details not found in database'),
          findsOneWidget);
      expect(find.byKey(const ValueKey('visit-Nile River')), findsOneWidget);

      // A checked circle opens the landmark instead of removing the visit.
      ScaffoldMessenger.of(tester.element(find.text('Nile')))
          .removeCurrentSnackBar();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('visit-Yangtze River')));
      await tester.pump();
      expect(find.text('Yangtze River details not found in database'),
          findsOneWidget);
      expect(find.text('2 / 16'), findsOneWidget);
    });

    testWidgets('mountains are printed and tappable at $width',
        (tester) async {
      await _show(tester, const TopMountainsScreen(),
          {'Mount Everest', 'Cho Oyu'}, Size(width, 844));
      expect(find.text('2 / 10 summited'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _shot(tester, 'mountains_${width.toInt()}');

      // The highest mountain is at the top.
      expect(tester.getTopLeft(find.text('1 Mount Everest')).dy,
          lessThan(tester.getTopLeft(find.text('10 Annapurna')).dy));
      await tester.tap(find.text('1 Mount Everest'));
      await tester.pump();
      expect(find.text('Mount Everest details not found in database'),
          findsOneWidget);
    });
  }

  for (final width in [390.0, 320.0]) {
    testWidgets('squares and falls show their titles at $width',
        (tester) async {
      await _show(tester, const TopPublicSquaresScreen(),
          {'Red Square', 'Times Square'}, Size(width, 844));
      expect(find.text('2 / 10'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _shot(tester, 'squares_${width.toInt()}');

      await _show(tester, const TopFallsScreen(), {}, Size(width, 844));
      expect(find.text('Highest Waterfalls'), findsOneWidget);
      expect(find.text('0 / 10'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _shot(tester, 'falls_${width.toInt()}');
    });
  }

  testWidgets('statues and museums draw without errors', (tester) async {
    await _show(tester, const TopStatuesScreen(), {'Statue of Unity'},
        const Size(390, 1500));
    expect(tester.takeException(), isNull);
    await _shot(tester, 'statues_390');

    await _show(tester, const TopMuseumsScreen(), {'Louvre Museum'},
        const Size(390, 844));
    expect(tester.takeException(), isNull);
    await _shot(tester, 'museums_390');
  });

  testWidgets('a checked fall pours down the dry cliff', (tester) async {
    await _show(tester, const TopFallsScreen(), {}, const Size(390, 844));
    expect(tester.hasRunningAnimations, isFalse);
    await _shot(tester, 'falls_dry');

    await _show(tester, const TopFallsScreen(),
        {'Angel Falls', 'Tugela Falls', 'Vinnufossen', 'Browne Falls'},
        const Size(390, 844));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 900));
    await _shot(tester, 'falls_pouring');
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
    await _shot(tester, 'falls_flowing');
  });
}
