// Sample flights, airports and a real world outline for the flight deck tests.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

final fakeNow = DateTime.utc(2026, 12, 24, 6);

FlightLog flight(
  String id,
  String number,
  String airline,
  String from,
  String to,
  String date, {
  String? dep,
  String? arr,
  String? duration,
  String? delay,
  String? aircraft,
  String seat = 'Economy',
  bool cancelled = false,
  String? terminal,
  String? gate,
}) => FlightLog(
  id: id,
  flightNumber: number,
  airlineName: airline,
  airlineCode: number.split(' ').first,
  departureIata: from,
  arrivalIata: to,
  date: date,
  scheduledDepartureTime: dep,
  scheduledArrivalTime: arr,
  duration: duration,
  delay: delay,
  aircraft: aircraft,
  seatClass: seat,
  isCanceled: cancelled,
  departureTerminal: terminal,
  departureGate: gate,
);

List<FlightLog> sampleLogs() => [
  // In the air at fakeNow (15:00 in Seoul).
  flight('live', 'KE 901', 'Korean Air', 'ICN', 'CDG', '2026-12-24', dep: '12:05', arr: '18:30', duration: '14h 25m', delay: '20m', aircraft: 'Boeing 777-300ER', seat: 'Business', terminal: '2', gate: '248'),
  flight('next', 'AF 1148', 'Air France', 'CDG', 'BCN', '2026-12-24', dep: '20:10', arr: '21:55', duration: '1h 45m', aircraft: 'Airbus A320', terminal: '2F', gate: 'F24'),
  flight('home', 'OZ 512', 'Asiana Airlines', 'BCN', 'ICN', '2027-01-03', dep: '20:45', arr: '17:20', duration: '12h 35m', aircraft: 'Airbus A350-900'),
  flight('p1', 'KE 017', 'Korean Air', 'ICN', 'LAX', '2026-10-02', dep: '14:30', arr: '09:40', duration: '11h 10m', delay: '1h 25m', aircraft: 'Airbus A380-800', seat: 'First'),
  flight('p2', 'KE 018', 'Korean Air', 'LAX', 'ICN', '2026-10-09', dep: '11:20', arr: '17:00', duration: '13h 40m', aircraft: 'Airbus A380-800'),
  flight('p3', 'QF 88', 'Qantas', 'ICN', 'SYD', '2026-07-11', dep: '19:45', arr: '06:55', duration: '10h 10m', delay: '3h 40m', aircraft: 'Airbus A330-300'),
  flight('p4', 'OZ 602', 'Asiana Airlines', 'SYD', 'ICN', '2026-07-20', dep: '09:10', arr: '18:35', duration: '10h 25m', delay: '30m', aircraft: 'Airbus A350-900', seat: 'Premium Economy'),
  flight('p5', 'KE 1203', 'Korean Air', 'GMP', 'CJU', '2026-05-03', dep: '08:00', arr: '09:10', duration: '1h 10m', aircraft: 'Boeing 737-900'),
  flight('p6', 'KE 1240', 'Korean Air', 'CJU', 'GMP', '2026-05-05', dep: '18:20', arr: '19:30', duration: '1h 10m', delay: '45m', aircraft: 'Boeing 737-900'),
  flight('p7', 'EK 323', 'Emirates', 'ICN', 'DXB', '2025-03-04', dep: '23:55', arr: '04:25', duration: '9h 30m', aircraft: 'Airbus A380-800', seat: 'Business'),
  flight('p8', 'EK 73', 'Emirates', 'DXB', 'CDG', '2025-03-05', dep: '08:20', arr: '12:30', duration: '7h 10m', aircraft: 'Airbus A380-800'),
  flight('p9', 'KE 902', 'Korean Air', 'CDG', 'ICN', '2025-03-15', dep: '21:00', arr: '16:55', duration: '11h 55m', delay: '15m', aircraft: 'Boeing 777-300ER'),
  flight('p10', 'CX 417', 'Cathay Pacific', 'ICN', 'HKG', '2024-11-01', dep: '10:15', arr: '13:10', duration: '3h 55m', aircraft: 'Boeing 777-300'),
  flight('x', 'BA 1', 'British Airways', 'LHR', 'JFK', '2024-06-01', cancelled: true),
  flight('u', 'Unknown', 'Unknown', 'ICN', 'HKG', 'Unknown'),
];

class FakeFlights extends ChangeNotifier implements AirlineProvider {
  FakeFlights([List<FlightLog>? logs]) : allFlightLogs = logs ?? sampleLogs();
  @override
  final List<FlightLog> allFlightLogs;
  @override
  bool get isLoading => false;
  @override
  late final List<Airline> airlines = [
    for (final name in {for (final l in allFlightLogs) l.airlineName!})
      Airline(
        name: name,
        code: allFlightLogs.firstWhere((l) => l.airlineName == name).airlineCode ?? 'N/A',
        code3: const {'Korean Air': 'KAL', 'Asiana Airlines': 'AAR', 'Air France': 'AFR', 'Emirates': 'UAE', 'Qantas': 'QFA', 'Cathay Pacific': 'CPA'}[name],
        logs: [for (final l in allFlightLogs) if (l.airlineName == name) l],
      ),
  ];
  @override
  List<FlightConnection> get flightConnections => [];
  @override
  List<Purchase> get purchases => [];
  @override
  void addDetailedFlightLog(String airlineName, FlightLog newLog) {
    allFlightLogs.add(newLog);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final fakeAirports = [
  for (final (code, city, country, lat, lon) in [
    ('ICN', 'Seoul', 'KR', 37.46, 126.44),
    ('GMP', 'Seoul', 'KR', 37.56, 126.79),
    ('CJU', 'Jeju', 'KR', 33.51, 126.49),
    ('CDG', 'Paris', 'FR', 49.01, 2.55),
    ('BCN', 'Barcelona', 'ES', 41.3, 2.08),
    ('DXB', 'Dubai', 'AE', 25.25, 55.36),
    ('HKG', 'Hong Kong', 'HK', 22.31, 113.91),
    ('LAX', 'Los Angeles', 'US', 33.94, -118.41),
    ('SYD', 'Sydney', 'AU', -33.95, 151.18),
    ('LHR', 'London', 'GB', 51.47, -0.45),
    ('JFK', 'New York', 'US', 40.64, -73.78),
  ])
    Airport(iataCode: code, name: '$city International', country: country, city: city, latitude: lat, longitude: lon),
];

class FakeAirports extends ChangeNotifier implements AirportProvider {
  @override
  bool get isLoading => false;
  @override
  String? get currentHubIata => 'ICN';
  @override
  bool isHub(String code) => code == 'ICN';
  @override
  List<Airport> get allAirports => fakeAirports;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Country implements Country {
  _Country(this.polygonsData, this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  final List<List<List<LatLng>>> polygonsData;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeCountries extends ChangeNotifier implements CountryProvider {
  static final _all = () {
    final geo = jsonDecode(File('assets/custom.geo.json').readAsStringSync());
    return <Country>[
      for (final feature in geo['features'])
        _Country([
          for (final polygon
              in feature['geometry']['type'] == 'MultiPolygon'
                  ? feature['geometry']['coordinates']
                  : [feature['geometry']['coordinates']])
            [
              for (final ring in polygon)
                [for (final p in ring) LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble())],
            ],
        ], feature['properties']['name'], feature['properties']['iso_a2_eh'], feature['properties']['iso_a3_eh']),
    ];
  }();
  @override
  bool get isLoading => false;
  @override
  List<Country> get allCountries => _all;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final boundary = GlobalKey();

Widget deckApp(Widget home, {FakeFlights? flights}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<AirlineProvider>.value(value: flights ?? FakeFlights()),
    ChangeNotifierProvider<AirportProvider>(create: (_) => FakeAirports()),
    ChangeNotifierProvider<CountryProvider>(create: (_) => FakeCountries()),
  ],
  child: RepaintBoundary(
    key: boundary,
    child: MaterialApp(debugShowCheckedModeBanner: false, home: home),
  ),
);

/// Fonts for readable screenshots; tests pass without them.
Future<void> loadFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT'];
  Future<void> font(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final path in files) {
      final file = File(path);
      if (!file.existsSync()) return;
      loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }

  final base = '$sdk/bin/cache/artifacts/material_fonts';
  await font('Roboto', [for (final w in ['light', 'regular', 'medium', 'bold', 'black']) '$base/roboto-$w.ttf']);
  await font('MaterialIcons', ['$base/materialicons-regular.otf']);
  await font('TravelogCondensed', ['assets/flight_covers/condensed.ttf']);
  await font('Courier', ['C:/Windows/Fonts/courbd.ttf']);
}

void phone(WidgetTester tester, [Size size = const Size(390, 844)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Saves what is on screen when FLIGHT_SHOTS names a folder.
Future<void> shot(WidgetTester tester, String name) async {
  final folder = Platform.environment['FLIGHT_SHOTS'];
  if (folder == null) return;
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element, onError: (_, _) {});
    }
    // Flags decode outside the fake clock.
    await Future<void>.delayed(const Duration(milliseconds: 250));
  });
  await tester.pump();
  await tester.runAsync(() async {
    final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}
