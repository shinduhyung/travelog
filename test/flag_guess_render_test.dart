import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/games/flag_guess.dart';

void main() {
  testWidgets(
    'all Flag Guess images paint distinct colors offline',
    (tester) async {
      final images = flagGuessTestImages();
      expect(images.length, 571);
      final boundaryKey = GlobalKey();
      final failures = <String>[];
      for (final entry in images.entries) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: RepaintBoundary(
                key: boundaryKey,
                child: KeyedSubtree(
                  key: ValueKey(entry.key),
                  child: entry.value,
                ),
              ),
            ),
          ),
        );
        bool painted = false;
        for (var retry = 0; retry < 40 && !painted; retry++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 8)),
          );
          await tester.pump();
          final boundary =
              boundaryKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          painted =
              await tester.runAsync(() async {
                final image = await boundary.toImage(pixelRatio: .5);
                final pixels = (await image.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                ))!;
                image.dispose();
                final colors = <int>{};
                var opaque = 0;
                for (var i = 0; i < pixels.lengthInBytes; i += 4) {
                  if (pixels.getUint8(i + 3) < 250) continue;
                  opaque++;
                  colors.add(pixels.getUint32(i) & 0xe0e0e000);
                }
                return opaque > 1600 && colors.length >= 2;
              }) ??
              false;
        }
        if (!painted ||
            find.byType(Text).evaluate().isNotEmpty ||
            find
                .byKey(const Key('countryFlags_NotFound_Icon'))
                .evaluate()
                .isNotEmpty ||
            find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
          failures.add(entry.key);
        }
        expect(tester.takeException(), isNull, reason: entry.key);
      }
      expect(failures, isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
