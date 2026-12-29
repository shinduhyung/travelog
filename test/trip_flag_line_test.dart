import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_flag_line.dart';

const _flags = ['FR', 'BE', 'NL', 'DE', 'CZ', 'AT', 'SK', 'HU', 'SI', 'HR', 'IT'];
const _dates = 'May 2 – Jun 11, 2025';

Future<void> _pump(WidgetTester tester, List<String> flags, {double width = 340, double scale = 1, bool still = false}) =>
    tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale), disableAnimations: still),
        child: Scaffold(
          backgroundColor: Colors.white,
          body: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              child: ColoredBox(
                color: Colors.white,
                child: SizedBox(width: width, child: TripFlagLine(flags: flags, dates: _dates)),
              ),
            ),
          ),
        ),
      ),
    ));

Future<void> _shot(WidgetTester tester, String name) async {
  final dir = Platform.environment['TRIP_SHOTS'];
  if (dir == null) return;
  final box = tester.renderObject<RenderRepaintBoundary>(
      find.ancestor(of: find.byType(TripFlagLine), matching: find.byType(RepaintBoundary)).first);
  await tester.runAsync(() async {
    final png = await (await box.toImage(pixelRatio: 3)).toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('+6 opens every flag in place of the dates and closes again', (tester) async {
    await _pump(tester, _flags);
    expect(find.byType(TripFlag), findsNWidgets(5));
    expect(find.text(_dates), findsOneWidget);
    await _shot(tester, 'flags_closed');

    await tester.tap(find.text('+6'));
    await tester.pumpAndSettle();
    expect(find.byType(TripFlag), findsNWidgets(11));
    expect(find.text(_dates), findsNothing);
    await _shot(tester, 'flags_open');

    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(TripFlag), findsNWidgets(5));
    expect(find.text(_dates), findsOneWidget);
  });

  testWidgets('few countries: nothing to open', (tester) async {
    await _pump(tester, _flags.take(5).toList());
    expect(find.byType(InkWell), findsNothing);
    await _pump(tester, const []);
    expect(find.text(_dates), findsOneWidget);
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    await _pump(tester, _flags, width: 280, scale: 2);
    await tester.tap(find.text('+6'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('works with animations switched off', (tester) async {
    await _pump(tester, _flags, still: true);
    await tester.tap(find.text('+6'));
    await tester.pump();
    expect(find.byType(TripFlag), findsNWidgets(11));
    expect(tester.takeException(), isNull);
  });
}
