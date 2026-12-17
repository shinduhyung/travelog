import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/screens/airlines_list_screen.dart';
import 'package:provider/provider.dart';

final _boundary = GlobalKey();

Airline _airline(String name, String code, String code3, int flights) =>
    Airline(
      name: name,
      code: code,
      code3: code3,
      themeColorHex: '#0064A4',
      airlineType: 'FSC',
      logs: [
        if (flights > 0)
          FlightLog(
            flightNumber: '1',
            times: flights,
            date: '2026-01-02',
            airlineName: name,
          ),
      ],
    );

class _Airlines extends ChangeNotifier implements AirlineProvider {
  @override
  bool get isLoading => false;
  @override
  final List<Airline> airlines = [
    _airline('Qatar Airways', 'QR', 'QTR', 0),
    _airline('Korean Air', 'KE', 'KAL', 12),
    _airline('Singapore Airlines', 'SQ', 'SIA', 3),
    _airline('Emirates', 'EK', 'UAE', 1),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
}

void main() {
  setUpAll(() async {
    final folder = Platform.environment['FLIGHT_SHOTS'];
    if (folder == null) return;
    for (final (family, file) in [
      ('Roboto', 'C:/Windows/Fonts/segoeui.ttf'),
      ('MaterialIcons', ''),
    ]) {
      if (file.isEmpty) continue;
      final loader = FontLoader(family)
        ..addFont(
          Future.value(ByteData.view(File(file).readAsBytesSync().buffer)),
        );
      await loader.load();
    }
  });

  for (final width in [390.0, 320.0]) {
    testWidgets('airline list filters and sorts at $width', (tester) async {
      tester.view.physicalSize = Size(width, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ChangeNotifierProvider<AirlineProvider>.value(
          value: _Airlines(),
          child: RepaintBoundary(
            key: _boundary,
            child: const MaterialApp(home: AirlinesListScreen()),
          ),
        ),
      );
      await _settle(tester);

      double top(String code3) =>
          tester.getTopLeft(find.byKey(ValueKey('airline-$code3'))).dy;
      expect(top('KAL'), lessThan(top('SIA')));
      expect(top('SIA'), lessThan(top('UAE')));
      expect(tester.takeException(), isNull);

      final folder = Platform.environment['FLIGHT_SHOTS'];
      if (folder != null) {
        await tester.runAsync(() async {
          final render =
              _boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await render.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$folder/airline_list_${width.toInt()}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      await tester.tap(find.byKey(const ValueKey('sort-alphabetical')));
      await tester.pump();
      expect(top('UAE'), lessThan(top('KAL')));

      await tester.ensureVisible(find.byKey(const ValueKey('flown-only')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('flown-only')));
      await tester.pump();
      expect(find.byKey(const ValueKey('airline-QTR')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('alliance-skyteam')));
      await tester.pump();
      expect(find.byKey(const ValueKey('airline-KAL')), findsOneWidget);
      expect(find.byKey(const ValueKey('airline-SIA')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
