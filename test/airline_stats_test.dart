import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/screens/airline_stats_screen.dart';
import 'package:jidoapp/services/statistics_repository.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
            date: '${DateTime.now().year}-01-02',
            airlineName: name,
          ),
      ],
    );

class _Airlines extends ChangeNotifier implements AirlineProvider {
  @override
  bool get isLoading => false;
  @override
  final List<Airline> airlines = [
    _airline('Korean Air', 'KE', 'KAL', 12),
    _airline('Singapore Airlines', 'SQ', 'SIA', 3),
    _airline('Qatar Airways', 'QR', 'QTR', 0),
    _airline('Emirates', 'EK', 'UAE', 1),
  ];
  @override
  List<FlightLog> get allFlightLogs => [for (final a in airlines) ...a.logs];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _shot(WidgetTester tester, String name) async {
  final folder = Platform.environment['FLIGHT_SHOTS'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final render =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    final text = File('C:/Windows/Fonts/segoeui.ttf');
    if (text.existsSync()) {
      final bytes = ByteData.view(text.readAsBytesSync().buffer);
      await (FontLoader('Roboto')..addFont(Future.value(bytes))).load();
    }
  });

  test('a shared ICAO code counts only for the alliance member', () {
    String? of(String code, String code3) =>
        allianceOf(_airline(code, code, code3, 0));
    expect(of('SQ', 'SIA'), 'Star Alliance');
    expect(of('BM', 'SIA'), isNull);
    expect(of('2H', 'THY'), isNull);
    expect(of('G0', 'GIA'), isNull);
    expect(of('KE', 'KAL'), 'SkyTeam');
  });

  for (final width in [390.0, 320.0]) {
    testWidgets('airline statistics at $width', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => StatisticsRepository.instance.loadLegacyString(
          'assets/top_airlines.json',
        ),
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AirlineProvider>.value(
          value: _Airlines(),
          child: RepaintBoundary(
            key: _boundary,
            child: const MaterialApp(
              debugShowCheckedModeBanner: false,
              home: AirlineStatsScreen(),
            ),
          ),
        ),
      );
      await _settle(tester);
      expect(find.byKey(const ValueKey('rank-1')), findsOneWidget);
      if (width == 390) await _shot(tester, 'al_top');

      await tester.ensureVisible(
        find.byKey(const ValueKey('alliance-skyteam')),
      );
      await _settle(tester);
      if (width == 390) await _shot(tester, 'al_alliance');
      await tester.tap(find.byKey(const ValueKey('alliance-skyteam')));
      await _settle(tester);
      expect(find.text('Korean Air'), findsWidgets);
      if (width == 390) await _shot(tester, 'al_members');
      Navigator.of(tester.element(find.text('SkyTeam').last)).pop();
      await _settle(tester);

      await tester.drag(
        find.byKey(const ValueKey('airline-stats-list')),
        const Offset(0, -2000),
      );
      await _settle(tester);
      if (width == 390) await _shot(tester, 'al_bottom');
      expect(tester.takeException(), isNull);
    });
  }
}
