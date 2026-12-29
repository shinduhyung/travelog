import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/flight_map_settings_provider.dart';
import 'package:jidoapp/screens/flight_hub_screen.dart';
import 'package:jidoapp/screens/flights_menu_screen.dart';
import 'package:jidoapp/screens/flight_log_list_screen.dart';
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:jidoapp/widgets/flight_design/flight_design_prefs.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

FlightLog _log(
  String id,
  String no,
  String date,
  String code,
  String name,
  String from,
  String to, {
  String seat = 'Economy',
  String? delay,
  bool canceled = false,
  double rating = 0,
}) => FlightLog(
  id: id,
  flightNumber: no,
  date: date,
  airlineCode: code,
  airlineName: name,
  departureIata: from,
  arrivalIata: to,
  seatClass: seat,
  delay: delay,
  isCanceled: canceled,
  scheduledDepartureTime: '13:05',
  scheduledArrivalTime: '19:00',
  duration: '13h 55m',
  aircraft: 'Boeing 777-300ER',
  departureTerminal: 'T2',
  departureGate: '252',
  arrivalTerminal: '2E',
  arrivalGate: 'K41',
)..rating = rating;

class _Flights extends ChangeNotifier implements AirlineProvider {
  final logs = [
    _log(
      '0',
      'KE901',
      '2026-11-14',
      'KE',
      'Korean Air',
      'ICN',
      'CDG',
      seat: 'Business',
      rating: 4,
    ),
    _log(
      '1',
      'AF1148',
      '2026-11-14',
      'AF',
      'Air France',
      'CDG',
      'BCN',
      delay: '35m',
    ),
    _log(
      '2',
      'EK323',
      '2026-09-02',
      'EK',
      'Emirates',
      'ICN',
      'DXB',
      seat: 'First',
      rating: 5,
    ),
    _log(
      '3',
      'OZ721',
      '2026-08-03',
      'OZ',
      'Asiana Airlines',
      'ICN',
      'HKG',
      canceled: true,
    ),
  ];
  @override
  bool get isLoading => false;
  @override
  List<FlightLog> get allFlightLogs => logs;
  @override
  List<Airline> get airlines => [
    Airline(
      name: 'Korean Air',
      code: 'KE',
      code3: 'KAL',
      themeColorHex: '#0064A2',
    ),
    Airline(
      name: 'Air France',
      code: 'AF',
      code3: 'AFR',
      themeColorHex: '#00205B',
    ),
    Airline(
      name: 'Emirates',
      code: 'EK',
      code3: 'UAE',
      themeColorHex: '#D41A2D',
    ),
    Airline(
      name: 'Asiana Airlines',
      code: 'OZ',
      code3: 'AAR',
      themeColorHex: '#747373',
    ),
  ];
  @override
  List<Purchase> get purchases => [];
  @override
  List<FlightConnection> get flightConnections => [
    FlightConnection(
      flightLogIds: ['0', '1'],
      connections: [ConnectionInfo(type: 'Transfer', duration: '2h 40m')],
    ),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Airports extends ChangeNotifier implements AirportProvider {
  @override
  bool get isLoading => false;
  @override
  String? get currentHubIata => 'ICN';
  @override
  bool isHub(String code) => code == 'ICN';
  @override
  final List<Airport> allAirports = [
    for (final (code, city, lat, lon) in [
      ('ICN', 'Seoul', 37.46, 126.44),
      ('CDG', 'Paris', 49.0, 2.55),
      ('BCN', 'Barcelona', 41.3, 2.08),
      ('DXB', 'Dubai', 25.25, 55.36),
      ('HKG', 'Hong Kong', 22.3, 113.9),
    ])
      Airport(
        iataCode: code,
        name: '$city International',
        country: code,
        city: city,
        latitude: lat,
        longitude: lon,
      ),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Country implements Country {
  _Country(this.polygonsData);
  @override
  final List<List<List<LatLng>>> polygonsData;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  bool get isLoading => false;
  _Countries() {
    final geo = jsonDecode(File('assets/custom.geo.json').readAsStringSync());
    allCountries = [
      for (final feature in geo['features'])
        _Country([
          for (final polygon
              in feature['geometry']['type'] == 'MultiPolygon'
                  ? feature['geometry']['coordinates']
                  : [feature['geometry']['coordinates']])
            [
              for (final ring in polygon)
                [
                  for (final p in ring)
                    LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()),
                ],
            ],
        ]),
    ];
  }
  @override
  late final List<Country> allCountries;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MapSettings extends ChangeNotifier implements FlightMapSettingsProvider {
  @override
  bool isLogHidden(String id) => false;
  @override
  bool get showHubs => true;
  @override
  bool get useThicknessByFrequency => true;
  @override
  Color get routeColor1 => Colors.purple;
  @override
  Color get routeColor2 => Colors.pink;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Where to drop screenshots; nothing is written when unset.
final _shots = Platform.environment['FLIGHT_SHOTS'];
final _boundary = GlobalKey();

Widget _app(_Flights flights) => MultiProvider(
  providers: [
    ChangeNotifierProvider<AirlineProvider>.value(value: flights),
    ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
    ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
  ],
  child: RepaintBoundary(
    key: _boundary,
    child: const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: FlightLogListScreen(),
    ),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  // Banner logos decode outside the fake clock.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots == null) return;
  await tester.runAsync(() async {
    final render =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    final sdk = Platform.environment['FLUTTER_ROOT'];
    if (sdk == null) return;
    Future<void> font(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final file in files) {
        final bytes = File(
          '$sdk/bin/cache/artifacts/material_fonts/$file',
        ).readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }

    await font('Roboto', [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf',
      'roboto-black.ttf',
    ]);
    await font('MaterialIcons', ['materialicons-regular.otf']);
    // Stand-ins for the ticket and logbook faces, when this machine has them.
    for (final (family, path) in [
      ('Courier', 'C:/Windows/Fonts/courbd.ttf'),
      ('Georgia', 'C:/Windows/Fonts/georgiab.ttf'),
    ]) {
      final file = File(path);
      if (!file.existsSync()) continue;
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
    }
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Every design is under test; the locks have their own test.
    PremiumLock.debugSubscribed = true;
  });
  tearDown(() => PremiumLock.debugSubscribed = null);

  test('without a subscription the first four log designs are open', () async {
    PremiumLock.debugSubscribed = false;
    expect(
      FlightLogStyle.values.where((s) => !FlightDesignPrefs.isLogLocked(s)),
      [
        FlightLogStyle.routeMap,
        FlightLogStyle.boardingPass,
        FlightLogStyle.wallet,
        FlightLogStyle.tracker,
      ],
    );
    await FlightDesignPrefs.setLog(FlightLogStyle.sky);
    expect(FlightDesignPrefs.shownLog, FlightLogStyle.routeMap);
    PremiumLock.debugSubscribed = true;
    expect(FlightDesignPrefs.shownLog, FlightLogStyle.sky);
    await FlightDesignPrefs.setLog(FlightLogStyle.routeMap);
  });

  testWidgets('every design fits a narrow phone, also in delete mode', (
    tester,
  ) async {
    _size(tester, const Size(320, 3000));
    await tester.pumpWidget(_app(_Flights()));
    for (final style in FlightLogStyle.values) {
      await FlightDesignPrefs.setLog(style);
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: style.name);
      // First and Business stay marked in every design.
      if (style != FlightLogStyle.wallet) {
        expect(
          find.byKey(const ValueKey('cabin-first')),
          findsWidgets,
          reason: style.name,
        );
        expect(
          find.byKey(const ValueKey('cabin-business')),
          findsWidgets,
          reason: style.name,
        );
      }
      await tester.tap(find.byKey(const ValueKey('flight-delete-mode')));
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: '${style.name} delete');
      for (final id in ['0', '1', '2', '3']) {
        expect(
          find.byKey(ValueKey('delete-flight-$id')),
          findsOneWidget,
          reason: style.name,
        );
      }
      await tester.tap(find.byKey(const ValueKey('flight-delete-mode')));
      await _settle(tester);
    }
  });

  testWidgets('the design button opens ten previews and keeps the choice', (
    tester,
  ) async {
    _size(tester, const Size(390, 800));
    await FlightDesignPrefs.setLog(FlightLogStyle.boardingPass);
    await tester.pumpWidget(_app(_Flights()));
    for (final style in FlightLogStyle.values) {
      await FlightDesignPrefs.setLog(style);
      await _settle(tester);
      await _shot(tester, '${style.index + 1}_${style.name}');
    }
    await tester.tap(find.byKey(const ValueKey('flight-log-design')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('design-option-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'picker');
    await tester.tap(find.byKey(const ValueKey('design-option-3')));
    await _settle(tester);
    expect(FlightDesignPrefs.log.value, FlightLogStyle.tracker);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('flight_log_style'), 'tracker');
  });

  Widget menuApp() => MultiProvider(
    providers: [
      ChangeNotifierProvider<AirlineProvider>(create: (_) => _Flights()),
      ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
      ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
      ChangeNotifierProvider<FlightMapSettingsProvider>(
        create: (_) => _MapSettings(),
      ),
    ],
    child: RepaintBoundary(
      key: _boundary,
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: FlightsMenuScreen(),
      ),
    ),
  );

  // The map animates for ever, so settle by hand.
  Future<void> turn(WidgetTester tester, [int times = 5]) async {
    for (var i = 0; i < times; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  const buttons = [
    'menu-share',
    'flights-menu-design',
    'menu-hub',
    'hub-flight-logs',
    'hub-add-flight',
    'menu-airports',
    'menu-airlines',
  ];

  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('every Flights design keeps every button at ${size.width}', (
      tester,
    ) async {
      _size(tester, size);
      expect(FlightMenuStyle.values.length, 8);
      await tester.pumpWidget(menuApp());
      for (final style in FlightMenuStyle.values) {
        await FlightDesignPrefs.setMenu(style);
        await turn(tester);
        expect(tester.takeException(), isNull, reason: style.name);
        for (final key in buttons) {
          expect(
            find.byKey(ValueKey(key)),
            findsOneWidget,
            reason: '${style.name} $key',
          );
        }
        if (size.width == 390) {
          await _shot(tester, 'menu_${style.index + 1}_${style.name}');
        }
      }
      await FlightDesignPrefs.setMenu(FlightMenuStyle.nightSheet);
    });
  }

  testWidgets('the palette button lists the designs and keeps the choice', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    expect(FlightDesignPrefs.menu.value, FlightMenuStyle.nightSheet);
    await tester.pumpWidget(menuApp());
    await turn(tester);
    final share = tester.getCenter(find.byKey(const ValueKey('menu-share')));
    final palette = tester.getCenter(
      find.byKey(const ValueKey('flights-menu-design')),
    );
    final add = tester.getCenter(find.byKey(const ValueKey('menu-map')));
    expect(share.dx < palette.dx && palette.dx < add.dx, isTrue);
    await tester.tap(find.byKey(const ValueKey('flights-menu-design')));
    await turn(tester);
    expect(find.byKey(const ValueKey('design-option-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'menu_picker');
    await tester.tap(find.byKey(const ValueKey('design-option-1')));
    await turn(tester);
    expect(FlightDesignPrefs.menu.value, FlightMenuStyle.globe);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('flights_menu_style'), 'globe');
    await tester.tap(find.byKey(const ValueKey('hub-flight-logs')));
    await turn(tester, 8);
    expect(find.byType(FlightLogListScreen), findsOneWidget);
    await FlightDesignPrefs.setMenu(FlightMenuStyle.nightSheet);
  });

  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('Flight Hub shows totals and every screen at ${size.width}', (
      tester,
    ) async {
      _size(tester, size);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AirlineProvider>(create: (_) => _Flights()),
            ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
          ],
          child: RepaintBoundary(
            key: _boundary,
            child: const MaterialApp(
              debugShowCheckedModeBanner: false,
              home: FlightHubScreen(),
            ),
          ),
        ),
      );
      await turn(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('fhub-totals')), findsOneWidget);
      for (final id in ['add', 'logs', 'map', 'connections']) {
        expect(find.byKey(ValueKey('fhub-$id')), findsOneWidget, reason: id);
      }
      if (size.width == 390) await _shot(tester, 'hub');
      for (final id in [
        'overview',
        'aircraft',
        'transfer',
        'frequency',
        'purchase',
        'cabins',
      ]) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey('fhub-$id')),
          120,
          // The distance cards further down also scroll, sideways.
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull, reason: id);
      }
    });
  }
}
