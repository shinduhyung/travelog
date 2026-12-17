import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/airport_stats_screen.dart';
import 'package:jidoapp/services/statistics_repository.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _boundary = GlobalKey();

class _Airports extends ChangeNotifier implements AirportProvider {
  @override
  bool get isLoading => false;
  @override
  final List<Airport> allAirports = [
    for (final (code, country) in [
      ('SIN', 'SG'),
      ('ICN', 'KR'),
      ('NRT', 'JP'),
      ('DXB', 'AE'),
    ])
      Airport(
        iataCode: code,
        name: '$code International',
        country: country,
        latitude: 0,
        longitude: 0,
      ),
  ];
  @override
  Set<String> get visitedAirports => {'SIN', 'ICN', 'DXB'};
  @override
  List<AirportVisitEntry> getVisitEntries(String iata) => [
    if (visitedAirports.contains(iata))
      for (var i = 0; i < (iata == 'ICN' ? 6 : 2); i++)
        AirportVisitEntry(
          year: DateTime.now().year - i,
          month: 3,
          day: 4,
          isLoungeUsed: true,
          loungeRating: 4,
          loungeDurationInMinutes: 80,
        ),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Country implements Country {
  _Country(this.isoA2);
  @override
  final String isoA2;
  @override
  String? get continent => 'Asia';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  final List<Country> allCountries = [
    for (final code in ['SG', 'KR', 'JP', 'AE']) _Country(code),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Reads files at once: large assets never finish on the fake test clock.
class _Files extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      SynchronousFuture(File(key).readAsStringSync());
  @override
  Future<ByteData> load(String key) => rootBundle.load(key);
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

/// The ranking and the airport list are real files, read off the main loop.
Future<void> _loaded(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    if (find.byKey(const ValueKey('rank-1')).evaluate().isNotEmpty) break;
  }
  await tester.pump(const Duration(milliseconds: 400));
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

  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('airport statistics at ${size.width}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(
        () => StatisticsRepository.instance.loadLegacyString(
          'assets/top_airports.json',
        ),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
            ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
          ],
          child: RepaintBoundary(
            key: _boundary,
            child: DefaultAssetBundle(
              bundle: _Files(),
              child: const MaterialApp(
                debugShowCheckedModeBanner: false,
                home: AirportStatsScreen(),
              ),
            ),
          ),
        ),
      );
      await _loaded(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('rank-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('rank-10')), findsOneWidget);
      expect(find.byKey(const ValueKey('rank-11')), findsOneWidget);
      final wide = size.width == 390;
      if (wide) await _shot(tester, 'stats_top');

      // Flown only: the tiles give way to a plain list of what was visited.
      await tester.tap(find.byKey(const ValueKey('choice-_Flown.flown')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('rank-list')), findsOneWidget);
      expect(tester.takeException(), isNull);

      final page = find.byKey(const ValueKey('airport-stats-list'));
      await tester.drag(page, const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      if (wide) await _shot(tester, 'stats_bottom');

      await tester.tap(find.byKey(const ValueKey('stats-tab-1')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      if (wide) await _shot(tester, 'stats_lounge');
      await tester.drag(
        find.byKey(const ValueKey('lounge-stats-list')),
        const Offset(0, -900),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      if (wide) await _shot(tester, 'stats_lounge_bottom');
    });
  }
}
