// ignore_for_file: unused_import, unused_element
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/screens/flight_route_map_screen.dart';
import 'package:jidoapp/providers/flight_map_settings_provider.dart';
import 'package:jidoapp/widgets/flight_design/flight_design_prefs.dart';
import 'package:jidoapp/widgets/flight_design/route_styles.dart';
import 'dart:convert';
import 'dart:io';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/screens/seat_class_stats_screen.dart';
import 'package:jidoapp/screens/purchase_stats_screen.dart';
import 'package:jidoapp/screens/flight_frequency_stats_screen.dart';
import 'package:jidoapp/screens/flight_transfer_stats_screen.dart';
import 'package:jidoapp/screens/aircraft_stats_screen.dart';
import 'package:jidoapp/screens/flight_overview_stats_screen.dart';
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
  FlightLog? getFlightLogById(String id) =>
      logs.where((l) => l.id == id).firstOrNull;
  @override
  Future<Map<String, double>> calculateFlightCountStats({
    DateTime? startDate,
    DateTime? endDate,
  }) async => {'total': 47, 'average': .2};
  @override
  Future<Map<String, dynamic>> calculateMostFrequentPeriod({
    required DateFormat format,
  }) async => {'count': 6, 'period': format.format(DateTime(2026, 8, 3))};
  @override
  Future<Map<String, dynamic>> calculateLongestStreakByMonthWithPeriod() async =>
      {'count': 4, 'period': 'Jan 2026 - Apr 2026'};
  @override
  Future<Map<String, dynamic>> calculateLongestStreakByYearWithPeriod() async =>
      {'count': 6, 'period': '2021 - 2026'};
  @override
  Future<Map<String, dynamic>> getFrequencyStats(String pattern) async => {
    'distribution': {'2025': 3, '2026': 5},
    'most_frequent': '2026',
    'count': 5,
  };
  @override
  Future<Map<String, dynamic>> getHourlyFrequencyStats({
    required TimeType timeType,
  }) async => {
    'distribution': {'09': 8, '13': 3, '21': 5},
    'most_frequent': '09',
    'count': 8,
  };
  @override
  Future<Map<String, int>> getDurationDistributionStats() async => {
    '< 2h': 6,
    '2-4h': 14,
    '12h+': 9,
  };
  @override
  Future<Map<String, int>> getDistanceDistributionStats({
    required AirportProvider airportProvider,
  }) async => {'< 1000 km': 4, '1000-3000 km': 9};
  @override
  Future<List<FlightScatterPlotPoint>> getScatterPlotData({
    required AirportProvider airportProvider,
  }) async => [
    for (final (i, log) in logs.indexed)
      FlightScatterPlotPoint(
        flight: log,
        durationMinutes: 100 + i * 200,
        distanceKm: 1000 + i * 2500,
        color: Colors.blue,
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
  Set<String> get visitedAirports => {'ICN', 'CDG', 'DXB'};
  @override
  List<AirportVisitEntry> getVisitEntries(String iata) => [];
  @override
  int getVisitCount(String iata) => 2;
  @override
  double getRating(String iata) => 4;
  @override
  int getLoungeVisitCount(String iata) => 0;
  @override
  double getAverageLoungeRating(String iata) => 0;
  @override
  Future<Map<String, dynamic>> getAirportFrequencyStats(String pattern) async =>
      {
        'distribution': {'Monday': 2},
        'most_frequent': 'Monday',
        'count': 2,
      };
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Country implements Country {
  @override
  String get isoA2 => 'KR';
  @override
  String get isoA3 => 'KOR';
  @override
  String get name => 'South Korea';
  @override
  String? get continent => 'Asia';
  _Country(this.polygonsData);
  @override
  final List<List<List<LatLng>>> polygonsData;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Premium extends ChangeNotifier implements SubscriptionService {
  @override
  bool get isPremium => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Saving extends _Flights {
  FlightLog? saved;
  @override
  void addDetailedFlightLog(String airline, FlightLog log) => saved = log;
  @override
  List<Airline> get airlines => [Airline(name: 'Korean Air', code: 'KE')];
}

class _Visits extends _Airports {
  @override
  void addVisitEntry(String iata, {bool undated = false, int? year, int? month, int? day, bool isLayover = false, bool isStopover = false, bool isTransfer = false}) {}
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


class _Settings extends ChangeNotifier implements FlightMapSettingsProvider {
  @override
  bool get useThicknessByFrequency => true;
  @override
  bool get showHubs => true;
  @override
  Color get routeColor1 => Colors.pink.shade300;
  @override
  Color get routeColor2 => Colors.purple.shade200;
  @override
  bool isLogHidden(String id) => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The real country outlines, so that the maps look as they will.
class _World extends _Countries {
  @override
  late final List<Country> allCountries = [
    for (final f
        in (jsonDecode(File('assets/custom.geo.json').readAsStringSync())
            as Map)['features'] as List)
      _Named(f['properties']['name'] as String, [
        for (final polygon
            in f['geometry']['type'] == 'MultiPolygon'
                ? f['geometry']['coordinates'] as List
                : [f['geometry']['coordinates']])
          [
            for (final ring in polygon as List)
              [
                for (final p in ring as List)
                  LatLng(
                    (p[1] as num).toDouble(),
                    (p[0] as num).toDouble(),
                  ),
              ],
          ],
      ]),
  ];
}

class _Named extends _Country {
  _Named(this.title, super.polygonsData);
  final String title;
  @override
  String get name => title;
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    for (final (family, file) in [
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
    final text = File('C:/Windows/Fonts/segoeui.ttf');
    if (text.existsSync()) {
      final bytes = ByteData.view(text.readAsBytesSync().buffer);
      await (FontLoader('Roboto')..addFont(Future.value(bytes))).load();
    }
  });

  final world = _World();

  Future<void> open(WidgetTester tester, Size size) async {
    _size(tester, size);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AirlineProvider>(create: (_) => _Flights()),
          ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
          ChangeNotifierProvider<CountryProvider>.value(value: world),
          ChangeNotifierProvider<FlightMapSettingsProvider>(
            create: (_) => _Settings(),
          ),
        ],
        child: RepaintBoundary(
          key: _boundary,
          child: const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: FlightRouteMapScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  for (final style in FlightRouteStyle.values) {
    if (style == FlightRouteStyle.street) continue;
    for (final size in const [Size(390, 844), Size(320, 640)]) {
      testWidgets('route map ${style.name} at ${size.width}', (tester) async {
        FlightDesignPrefs.route.value = style;
        await open(tester, size);
        expect(tester.takeException(), isNull);
        if (size.width == 390) await _shot(tester, 'route_${style.name}');
      });
    }
  }

  testWidgets('the palette button changes the map', (tester) async {
    // The second map is for subscribers.
    PremiumLock.debugSubscribed = true;
    addTearDown(() => PremiumLock.debugSubscribed = null);
    FlightDesignPrefs.route.value = FlightRouteStyle.nightSheet;
    await open(tester, const Size(390, 844));
    await tester.tap(find.byKey(const Key('route-design')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await _shot(tester, 'route_picker');
    await tester.tap(find.byKey(const ValueKey('design-option-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(FlightDesignPrefs.route.value, FlightRouteStyle.globeNight);
    expect(tester.takeException(), isNull);
  });
}
