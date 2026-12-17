import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/widgets/themed_map_view.dart';

/// 모든 테마의 에셋이 있고, 실제로 그려지는지 확인한다.
/// MAP_THEME_SHOTS=<폴더> 를 주면 화면을 PNG로 남긴다.
void main() {
  testWidgets('map still appears when the parent rebuilds while it is drawing', (tester) async {
    await tester.runAsync(() async {
      // 실제 화면처럼 빌드할 때마다 새 Set을 넘긴다.
      Widget build() => MaterialApp(home: ThemedMapView(theme: MapTheme.modern.first, visited: {'KOR', 'JPN'}));
      for (var i = 0; i < 900 && !(tester.any(find.byType(ThemedMapView)) && tester.state<ThemedMapViewState>(find.byType(ThemedMapView)).isReady); i++) {
        await tester.pumpWidget(build());
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(tester.state<ThemedMapViewState>(find.byType(ThemedMapView)).isReady, isTrue);
    });
  });

  for (final theme in [...MapTheme.modern, ...MapTheme.historic]) {
    testWidgets('map theme ${theme.id} renders', (tester) async {
      tester.view.physicalSize = const Size(1080, 2000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      Set<String>? countries;
      String? tapped = 'none';
      await tester.runAsync(() async {
        await tester.pumpWidget(
          RepaintBoundary(
            child: MaterialApp(
              home: ThemedMapView(
                theme: theme,
                visited: const {'KOR', 'JPN', 'USA', 'FRA', 'ITA', 'ESP', 'GBR', 'THA', 'VNM', 'AUS', 'TUR', 'EGY', 'IND', 'CHN', 'ZAF', 'ARG', 'MEX'},
                onCountriesLoaded: (codes) => countries = codes,
                onTapCountry: (iso) => tapped = iso,
              ),
            ),
          ),
        );
        for (var i = 0; i < 400 && countries == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
        await tester.pump();
        expect(countries, isNotNull);
        expect(countries, contains('ESP'));
        expect(tester.state<ThemedMapViewState>(find.byType(ThemedMapView)).isReady, isTrue);
        final folder = Platform.environment['MAP_THEME_SHOTS'];
        if (folder != null) {
          final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$folder/${theme.id}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        }
      });
      await tester.tapAt(tester.getCenter(find.byType(ThemedMapView)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tapped, isNot('none'));
      expect(tester.takeException(), isNull);
    });
  }
}
