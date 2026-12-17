import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/data/university_stickers.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_universities_screen.dart';
import 'package:provider/provider.dart';

class _Landmarks extends ChangeNotifier implements LandmarksProvider {
  _Landmarks(this.allLandmarks, this.visitedLandmarks);
  @override
  final List<Landmark> allLandmarks;
  @override
  final Set<String> visitedLandmarks;
  @override
  bool get isLoading => false;
  @override
  String getCountryNames(List<String> codes) => codes.join(', ');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final width in [390.0, 320.0]) {
    testWidgets('universities are stickers at $width', (tester) async {
      final folder = Platform.environment['NATURE_SHOTS'];
      if (folder != null) {
        await (FontLoader('Roboto')
              ..addFont(Future.value(ByteData.view(
                  File('C:/Windows/Fonts/segoeui.ttf')
                      .readAsBytesSync()
                      .buffer))))
            .load();
      }
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final names = universityStickers.keys.toList();
      final list = [
        for (var i = 0; i < 12; i++)
          Landmark.fromJson({
            'name': names[i],
            'countriesIsoA3': ['GBR'],
            'city': 'City',
            'attributes': ['University'],
            'attribute_rank': i + 1,
            'global_rank': i + 1,
            'latitude': 0,
            'longitude': 0,
          })
      ];
      final boundary = GlobalKey();
      await tester.pumpWidget(ChangeNotifierProvider<LandmarksProvider>.value(
        value: _Landmarks(list, {names[0], names[3], names[4]}),
        child: RepaintBoundary(
            key: boundary,
            child: const MaterialApp(home: TopUniversitiesScreen())),
      ));
      await tester.runAsync(() async {
        for (var i = 0; i < 12; i++) {
          await precacheImage(
              AssetImage(
                  'assets/university_stickers/${universityStickers[names[i]]}.webp'),
              tester.element(find.byType(TopUniversitiesScreen)));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text('3 / 12'), findsOneWidget);
      expect(find.byKey(ValueKey('visit-${names[1]}')), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (folder == null) return;
      await tester.runAsync(() async {
        final image = await (boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$folder/universities_${width.toInt()}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
