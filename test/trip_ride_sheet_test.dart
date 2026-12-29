import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show TileProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/screens/trip_builder_screen.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_home_sheet.dart';
import 'package:jidoapp/trips/trip_item_editor.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_ride_sheet.dart';
import 'package:jidoapp/trips/trip_transit.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  List<List<List<LatLng>>> get polygonsData => const [];
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

City _city(String name, String iso, double lat, double lon) => City(
  name: name, country: iso, countryIsoA2: iso, continent: '', population: 1000, latitude: lat, longitude: lon,
);
Airport _port(String code, String city, String land, String name, double lat, double lon) =>
    Airport(iataCode: code, city: city, country: land, name: name, latitude: lat, longitude: lon);

final _cityList = [
  _city('Seoul', 'KR', 37.57, 126.98), _city('Busan', 'KR', 35.18, 129.08), _city('Paris', 'FR', 48.86, 2.35),
  _city('Paris', 'US', 33.66, -95.55), _city('Versailles', 'FR', 48.8, 2.13), _city('London', 'GB', 51.5, -.12),
];
final _lands = [
  _Land('South Korea', 'KR', 'KOR'), _Land('France', 'FR', 'FRA'), _Land('United Kingdom', 'GB', 'GBR'), _Land('United States', 'US', 'USA'),
];
final _ports = [
  _port('ICN', 'Seoul', 'KR', 'Incheon International Airport', 37.469, 126.451),
  _port('GMP', 'Seoul', 'KR', 'Gimpo International Airport', 37.558, 126.791),
  _port('SSN', 'Seoul', 'KR', 'Seoul Air Base', 37.446, 127.114),
  _port('PUS', 'Busan', 'KR', 'Gimhae International Airport', 35.18, 128.938),
  _port('LBG', 'Paris', 'FR', 'Paris-Le Bourget Airport', 48.969, 2.441),
  _port('CDG', 'Paris', 'FR', 'Charles de Gaulle International Airport', 49.013, 2.55),
  _port('ORY', 'Paris', 'FR', 'Paris-Orly Airport', 48.725, 2.359),
  _port('PRX', 'Paris', 'US', 'Cox Field', 33.637, -95.451),
  _port('LHR', 'London', 'GB', 'London Heathrow Airport', 51.471, -.462),
  _port('LGW', 'London', 'GB', 'London Gatwick Airport', 51.148, -.19),
];
FlightLog _log(String no, String a, String b, String day, {String? out, String? back, bool cancelled = false}) => FlightLog(
  id: '$no $day', flightNumber: no, departureIata: a, arrivalIata: b, date: day, airlineName: 'Korean Air',
  scheduledDepartureTime: out, scheduledArrivalTime: back, isCanceled: cancelled,
);
final _logs = [
  _log('KE 908', 'LHR', 'ICN', '2026-10-11', out: '19:35', back: '16:20'),
  _log('KE901', 'ICN', 'CDG', '2026-10-03', out: '13:05', back: '18:30'),
  _log('KE99', 'ICN', 'LHR', '2026-10-04', cancelled: true),
  _log('KE1201', 'GMP', 'PUS', '2025-02-01'),
  _log('KE901', 'ICN', 'CDG', '2024-05-02', out: '12:00', back: '17:00'),
];
final _lines = [Airline(name: 'Korean Air', code: 'KE', code3: 'KAL'), Airline(name: 'Air France', code: 'AF', code3: 'AFR')];
final _places = PlaceIndex(_cityList, _lands);

class _Airports extends ChangeNotifier implements AirportProvider {
  @override
  List<Airport> get allAirports => _ports;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Airlines extends ChangeNotifier implements AirlineProvider {
  _Airlines(this.allFlightLogs);
  @override
  final List<FlightLog> allFlightLogs;
  @override
  List<Airline> get airlines => _lines;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Premium extends ChangeNotifier implements SubscriptionService {
  @override
  bool get isPremium => true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Cities extends ChangeNotifier implements CityProvider {
  @override
  List<City> get allCities => _cityList;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  List<Country> get allCountries => _lands;
  @override
  String? get homeCountryIsoA3 => 'KOR';
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Trips extends ChangeNotifier implements TripLogProvider {
  _Trips(this.entries);
  @override
  final List<TripLogEntry> entries;
  @override
  bool get isLoading => false;
  @override
  TripLogEntry? entryById(String id) => entries.where((e) => e.id == id).firstOrNull;
  void _put(TripLogEntry e) {
    final at = entries.indexWhere((o) => o.id == e.id);
    at < 0 ? entries.add(e) : entries[at] = e;
    notifyListeners();
  }

  @override
  Future<void> updateEntrySummary(String id, AiSummary s, {(String, String)? renamed, List<String>? flags}) async =>
      _put(TripLogEntry.fromMap(entryById(id)!.copyWith(summary: s).toMap()));
  @override
  Future<void> setHome(String id, TripHome? home) async => _put(entryById(id)!.copyWith(home: () => home));
  @override
  Future<void> addEntries(Iterable<TripLogEntry> trips) async => trips.forEach(_put);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

CitiesInCountry _stay(String land, String city, String from, String to) =>
    CitiesInCountry(countryName: land, cities: [CityVisitDetail(name: city, arrivalDate: from, departureDate: to)]);

TripLogEntry _trip({String id = '1', TripHome? home, bool seoul = false, List<AirlineLog> flights = const [], List<TrainLog> trains = const []}) =>
    TripLogEntry(
      id: id, title: 'Paris · London', content: '', date: DateTime(2026), home: home,
      summary: AiSummary(flights: flights, trains: trains, cities: [
        if (seoul) _stay('South Korea(KR)', 'Seoul', '2026-10-01', '2026-10-03'),
        _stay('France(FR)', 'Paris', '2026-10-03', '2026-10-07'),
        _stay('United Kingdom(GB)', 'London', '2026-10-07', '2026-10-11'),
        if (seoul) _stay('South Korea(KR)', 'Seoul', '2026-10-12', '2026-10-12'),
      ]),
    );

const _home = TripHome(city: 'Seoul', iso: 'KR', airport: 'ICN');
AirlineLog _flown(String line, String no, String a, String b, String? day) => AirlineLog(
  airlineName: line,
  flights: [FlightDetail(flightNumber: no, origin: a, destination: b, flightDate: day, sequence: 7)],
);

Widget _app(_Trips trips, Widget home, {List<FlightLog>? logs}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
    ChangeNotifierProvider<AirlineProvider>(create: (_) => _Airlines(logs ?? _logs)),
    ChangeNotifierProvider<SubscriptionService>(create: (_) => _Premium()),
    ChangeNotifierProvider<CityProvider>(create: (_) => _Cities()),
    ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
    ChangeNotifierProvider<TripLogProvider>.value(value: trips),
  ],
  child: RepaintBoundary(
    key: _screen,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _shots == null ? null : ThemeData(fontFamily: 'Shot'),
      home: home,
    ),
  ),
);

final _screen = GlobalKey();

/// A folder to put pictures of the screens in, for looking at them.
final _shots = Platform.environment['TRIP_SHOTS'];

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots == null) return;
  await tester.runAsync(() async {
    final image = await (_screen.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void _phone(WidgetTester tester, [Size size = const Size(390, 844)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Opens a sheet from a page of its own.
Future<void> _open(WidgetTester tester, _Trips trips, void Function(BuildContext) open, {List<FlightLog>? logs}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(_app(
    trips,
    Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => open(c), child: const Text('open')))),
    logs: logs,
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await TripAirports.load();
    TripArt.debugProvider = (_) => MemoryImage(TileProvider.transparentImage);
    if (_shots != null) {
      final root = Platform.environment['FLUTTER_ROOT'];
      for (final (family, files) in [
        ('Shot', ['C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/segoeuib.ttf']),
        ('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']),
      ]) {
        final loader = FontLoader(family);
        for (final f in files) {
          loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
        }
        await loader.load();
      }
    }
  });
  tearDownAll(() => TripArt.debugProvider = null);

  final airports = TripAirports(_ports, _lines, _logs, _cityList);
  final fresh = TripAirports(_ports, _lines, const [], _cityList);
  TripStop at(String name, String iso) {
    final c = _places.city(name, iso)!;
    return TripStop(name: name, iso: iso, point: LatLng(c.latitude, c.longitude));
  }

  List<String> codes(List<Airport> all) => [for (final a in all) a.iataCode];
  List<TripItem> flights(_Trips t) => tripItems(t.entries.first.summary!, TripItemKind.flight);

  test('a city has its main airports, the own ones first', () {
    expect(codes(fresh.near(at('Paris', 'FR'))), ['CDG', 'ORY']);
    expect(codes(fresh.near(at('Paris', 'US'))), ['PRX']);
    expect(codes(fresh.near(at('Seoul', 'KR'))), ['ICN', 'GMP']);
    expect(codes(fresh.near(at('Versailles', 'FR'))), ['CDG', 'ORY']);
    expect(codes(fresh.near(const TripStop(name: 'Busan'))), ['PUS']);
    expect(fresh.near(const TripStop(name: 'Nowhere')), isEmpty);
    expect(fresh.written('Pus'), isNull);
    expect(fresh.written('PUS')!.city, 'Busan');
    // Only a sure one is filled in.
    expect(fresh.sure(at('Paris', 'FR')), isNull);
    expect(airports.sure(at('Paris', 'FR'))!.iataCode, 'CDG');
    expect(fresh.sure(at('Seoul', 'KR'), home: const TripHome(city: 'Seoul', airport: 'GMP'))!.iataCode, 'GMP');
  });

  test('the number tells the airline and nothing else', () {
    expect(airlineOfFlight(_lines, 'ke 901')!.name, 'Korean Air');
    expect(airlineOfFlight(_lines, 'KAL901')!.name, 'Korean Air');
    expect(airlineOfFlight(_lines, '901'), isNull);
    expect(airlineOfFlight(_lines, 'ZZ1'), isNull);
    expect(airports.tidyNumber('ke 901', null, null), 'KE901');
    expect(airports.tidyNumber('901', 'Korean Air', null), 'KE901');
    expect(airports.tidyNumber('ke908', 'Korean Air', DateTime(2026, 10, 11)), 'KE 908');
    expect(airports.tidyNumber('Charter', null, null), 'Charter');
  });

  test('flights on the days of the trip are offered once', () {
    List<String> offered(AiSummary s, {DateTime? date}) =>
        [for (final l in airports.onTrip(s, DateTime(2026, 10, 3), DateTime(2026, 10, 11), date: date)) l.flightNumber];
    expect(offered(AiSummary()), ['KE901', 'KE 908']);
    expect(offered(AiSummary(), date: DateTime(2026, 10, 11)), ['KE 908', 'KE901']);
    expect(offered(AiSummary(flights: [_flown('Korean Air', 'KE908', 'LHR', 'ICN', '2026-10-11')])), ['KE901']);
    expect(offered(AiSummary(flights: [_flown('', '', 'ICN', 'CDG', '2026-10-03')])), ['KE 908']);
    expect(offered(AiSummary(flights: [_flown('', '', 'ICN', 'CDG', null)])), ['KE 908']);
    expect(offered(AiSummary(flights: [_flown('Korean Air', 'KE901', 'ICN', 'CDG', '2026-10-09')])), ['KE901', 'KE 908']);
    expect(airports.onTrip(AiSummary(), null, null), isEmpty);
  });

  test('a ride that moved meanwhile is still the one changed', () {
    final s = _trip(trains: [TrainLog(origin: 'A', destination: 'B', sequence: 1), TrainLog(origin: 'B', destination: 'C', sequence: 2)]).summary!;
    final old = tripItems(s, TripItemKind.train)[1];
    final less = putRide(s, const TripItem(TripItemKind.train, {}), tripItems(s, TripItemKind.train)[0]);
    final changed = putRide(less, TripItem(TripItemKind.train, {...old.data, 'date': '2026-10-05'}), old);
    expect([for (final t in changed.trains) (t.origin, t.date)], [('B', '2026-10-05')]);
    final bus = putRide(s, TripItem(TripItemKind.bus, {...newTripItem(TripItemKind.bus).data, 'origin': 'B', 'destination': 'C'}), old);
    expect((bus.trains.length, bus.buses.single.origin), (1, 'B'));
  });

  test('homes of earlier trips come before airports', () {
    final trips = [
      _trip(id: 'old', home: _home).copyWith(startDate: () => DateTime(2024)),
      _trip(id: 'new', home: const TripHome(city: 'Busan', iso: 'KR', airport: 'PUS', end: false)).copyWith(startDate: () => DateTime(2025)),
    ];
    expect([for (final h in homeIdeas(trips, 'KOR', airports, _places)) (h.city, h.airport, h.end)],
        [('Busan', 'PUS', true), ('Seoul', 'ICN', true)]);
    expect([for (final h in homeIdeas(const [], 'KOR', airports, _places)) (h.city, h.airport)], [('Seoul', 'ICN'), ('Busan', 'PUS')]);
    expect(homeIdeas(const [], null, airports, _places), isEmpty);
    expect(homeIdeas(const [], 'KOR', fresh, _places), isEmpty);
  });

  testWidgets('date and route are filled in and enough to save', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(home: _home)]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', from: 'Seoul', to: 'Paris', date: DateTime(2026, 10, 3)), logs: const []);
    expect(find.text('Oct 3, 2026'), findsOneWidget);
    // Home has its airport; Paris has two, and none is made up.
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Add')).onPressed, isNull);
    expect(find.text('Choose an airport'), findsOneWidget);
    await _shot(tester, 'ride_flight');
    await _tap(tester, find.text('CDG'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Add'));
    final f = flights(trips).single;
    expect([f['origin'], f['destination'], f['flightDate'], f['airlineName'], f['flightNumber'], f['departureTime']],
        ['ICN', 'CDG', '2026-10-03', null, null, null]);
  });

  testWidgets('flights of the log are taken over with one tap', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(home: _home)]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', kind: TripItemKind.flight));
    expect(find.byType(TripFlightTile), findsNWidgets(2));
    await _tap(tester, find.text('Add').first);
    await _tap(tester, find.text('KE901  ICN → CDG'));
    expect(find.text('Added'), findsOneWidget);
    await _shot(tester, 'ride_import');
    final f = flights(trips).single;
    expect([f['flightNumber'], f['airlineName'], f['flightDate'], f['departureTime'], f['arrivalTime']],
        ['KE901', 'Korean Air', '2026-10-03', '13:05', '18:30']);
  });

  testWidgets('any airport can be added and the city stays', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip()]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', kind: TripItemKind.flight, from: 'Paris', to: 'London', date: DateTime(2026, 10, 7)), logs: const []);
    // One that is not among those of the city.
    await _tap(tester, find.text('Other').first);
    await tester.enterText(find.byType(TextField).last, 'LBG');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Paris-Le Bourget Airport'));
    expect(find.text('LBG'), findsNWidgets(2));
    expect(find.text('CDG'), findsOneWidget);
    // One the app does not know at all.
    await _tap(tester, find.text('Other').last);
    await tester.enterText(find.byType(TextField).last, 'xqz');
    await tester.pumpAndSettle();
    await _tap(tester, find.textContaining('XQZ').evaluate().isEmpty ? find.textContaining('xqz').last : find.textContaining('XQZ').last);
    expect(find.text('Choose an airport'), findsNothing);
    await _shot(tester, 'ride_other');
    await _tap(tester, find.text('Train'));
    await _tap(tester, find.text('Flight'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Add'));
    expect([flights(trips).single['origin'], flights(trips).single['destination']], ['LBG', 'XQZ']);
  });

  testWidgets('any flight of the log can be chosen', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip()]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', kind: TripItemKind.flight));
    await _shot(tester, 'ride_buttons');
    await _tap(tester, find.text('Choose from my flights'));
    expect(find.text('ICN → CDG'), findsNWidgets(2));
    await _shot(tester, 'ride_log');
    await tester.enterText(find.byType(TextField).last, 'busan');
    await tester.pumpAndSettle();
    expect(find.text('ICN → CDG'), findsNothing);
    await _tap(tester, find.text('GMP → PUS'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Add'));
    final f = flights(trips).single;
    expect([f['origin'], f['destination'], f['flightNumber'], f['flightDate']], ['GMP', 'PUS', 'KE1201', '2025-02-01']);
  });

  testWidgets('a flight added in the app\'s own form comes back', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip()]), logs = [..._logs];
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', kind: TripItemKind.flight, from: 'Seoul', to: 'London', date: DateTime(2026, 10, 7)), logs: logs);
    await _tap(tester, find.text('Add Flight'));
    final form = tester.widget<AddFlightLogScreen>(find.byType(AddFlightLogScreen));
    expect((form.initialFrom, form.initialTo, form.initialDate), ('ICN', 'LHR', DateTime(2026, 10, 7)));
    await _shot(tester, 'ride_form');
    logs.add(_log('KE907', 'ICN', 'LGW', '2026-10-08', out: '13:00'));
    Navigator.of(tester.element(find.byType(AddFlightLogScreen))).pop();
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(FilledButton, 'Add'));
    final f = flights(trips).single;
    expect([f['destination'], f['flightNumber'], f['flightDate'], f['departureTime']], ['LGW', 'KE907', '2026-10-08', '13:00']);
  });

  testWidgets('a number finds the airline and the own flight', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip()]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', kind: TripItemKind.flight, date: DateTime(2026, 12, 1)));
    await tester.enterText(find.byType(TextField).first, 'ke901');
    await tester.pumpAndSettle();
    expect(find.text('Korean Air'), findsOneWidget);
    await tester.ensureVisible(find.text('Fill in from your flight'));
    await tester.pumpAndSettle();
    await _shot(tester, 'ride_number');
    await _tap(tester, find.text('Fill in from your flight'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Add'));
    final f = flights(trips).single;
    // The day asked for stays.
    expect([f['origin'], f['destination'], f['flightNumber'], f['flightDate']], ['ICN', 'CDG', 'KE901', '2026-12-01']);
  });

  testWidgets('a train between cities, then another kind', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip()]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', from: 'Paris', to: 'London', date: DateTime(2026, 10, 7)));
    await _shot(tester, 'ride_train');
    await _tap(tester, find.text('Flight'));
    await _tap(tester, find.text('LGW'));
    await _tap(tester, find.text('Bus'));
    // The airport chosen before is still there.
    await _tap(tester, find.text('Flight'));
    expect(find.text('LGW'), findsNWidgets(2));
    await _tap(tester, find.text('Bus'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Add'));
    final b = trips.entries.first.summary!.buses.single;
    expect([b.origin, b.destination, b.date], ['Paris', 'London', '2026-10-07']);
    expect(trips.entries.first.summary!.trains, isEmpty);
  });

  testWidgets('a saved ride is changed and deleted', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(flights: [_flown('Korean Air', 'KE901', 'ICN', 'CDG', '2026-10-03'), _flown('Air France', 'AF1', 'Paris', 'LHR', '2026-10-07')])]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', kind: TripItemKind.flight, index: 1));
    // An end saved as a city stays readable, with the airports to choose from.
    expect(find.text('Paris'), findsOneWidget);
    await _tap(tester, find.text('ORY'));
    await _shot(tester, 'ride_edit');
    await _tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect([for (final f in flights(trips)) (f['origin'], f['airlineName'], f.data['sequence'])],
        [('ICN', 'Korean Air', 7), ('ORY', 'Air France', 7)]);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _tap(tester, find.byIcon(Icons.delete_outline_rounded));
    expect([for (final f in flights(trips)) f['flightNumber']], ['KE901']);
  });

  for (final (name, start, end) in [('both', true, true), ('start', true, false), ('end', false, true)]) {
    testWidgets('home: $name', (tester) async {
      _phone(tester);
      final trips = _Trips([_trip(seoul: true)]);
      await _open(tester, trips, (c) => showTripHomeSheet(c, '1'));
      expect(find.text('Seoul'), findsOneWidget);
      expect(trips.entries.single.home, isNull);
      if (!start) await _tap(tester, find.byTooltip('Not set'));
      if (!end) await _tap(tester, find.text('Not set'));
      if (start && end) await _shot(tester, 'home');
      await _tap(tester, find.text('Save'));
      final home = trips.entries.single.home!;
      expect([home.city, home.iso, home.airport, home.start, home.end], ['Seoul', 'KR', 'ICN', start, end]);
      expect([for (final s in TripFacts.of(trips.entries.single, _places).stops) s.name],
          [if (!start) 'Seoul', 'Paris', 'London', if (!end) 'Seoul']);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await _tap(tester, find.byIcon(Icons.delete_outline_rounded));
      expect(trips.entries.single.home, isNull);
    });
  }

  testWidgets('the builder takes home out of the cities and keeps it', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(seoul: true)]);
    Future<void> build() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(trips, const Scaffold(body: Text('back'))));
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute<void>(builder: (_) => TripBuilderScreen(entry: trips.entries.single)));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await build();
    expect(find.text('Seoul'), findsWidgets);
    await tap(find.text('Start'));
    await tap(find.widgetWithText(FilledButton, 'Save').last);
    expect(find.text('Seoul'), findsNothing);
    expect(find.text('Seoul · ICN'), findsNWidgets(2));
    await _shot(tester, 'builder');
    await tap(find.widgetWithText(FilledButton, 'Save'));
    var e = trips.entries.single;
    expect([e.home?.airport, e.home?.start, e.home?.end], ['ICN', true, true]);
    // Only home was set: nothing of the trip is rewritten.
    expect([for (final g in e.summary!.cities) for (final c in g.cities) c.name], ['Seoul', 'Paris', 'London', 'Seoul']);

    await build();
    await tap(find.byTooltip('More nights').first);
    await tap(find.widgetWithText(FilledButton, 'Save'));
    e = trips.entries.single;
    expect(e.home?.city, 'Seoul');
    expect([for (final s in TripFacts.of(e, _places).stops) (s.name, s.arrival?.day)], [('Paris', 3), ('London', 8)]);
    expect(e.startDate, DateTime(2026, 10, 3));
  });

  testWidgets('filling in from the log keeps the day and the order', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(flights: [_flown('', 'KE901', 'ICN', 'CDG', '2026-10-05')])]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', kind: TripItemKind.flight, index: 0));
    await _tap(tester, find.text('Fill in from your flight').first);
    await _tap(tester, find.widgetWithText(FilledButton, 'Save'));
    final f = flights(trips).single;
    expect([f['airlineName'], f['flightDate'], f['departureTime'], f.data['sequence']], ['Korean Air', '2026-10-05', '13:05', 7]);
  });

  testWidgets('home switched on after other changes, and off again', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(seoul: true)]);
    await tester.pumpWidget(_app(trips, TripBuilderScreen(entry: trips.entries.single)));
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await tester.pump(const Duration(seconds: 1));
    await tap(find.byTooltip('More nights').at(1));
    await tap(find.text('Start'));
    await tap(find.widgetWithText(FilledButton, 'Save').last);
    expect(find.text('Oct 3 – Oct 8'), findsOneWidget);
    expect(find.text('Oct 1 – Oct 3'), findsNothing);
    await tap(find.text('Start'));
    await tap(find.byTooltip('Remove').last);
    expect(find.text('Oct 1 – Oct 3'), findsOneWidget);
    expect(find.text('Oct 3 – Oct 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new trip gets its start and end', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app(_Trips([]), const TripBuilderScreen()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Not set'), findsNWidgets(2));
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Seoul · ICN'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the end can be another place', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(home: const TripHome(city: 'Seoul', iso: 'KR', airport: 'ICN',
        back: TripHome(city: 'Busan', iso: 'KR', airport: 'PUS')))]);
    expect([trips.entries.single.home!.from!.city, trips.entries.single.home!.to!.city], ['Seoul', 'Busan']);
    await _open(tester, trips, (c) => showTripHomeSheet(c, '1'));
    // Where it ends, and as an idea for the start.
    expect(find.text('Busan'), findsNWidgets(2));
    await _shot(tester, 'home_two');
    await _tap(tester, find.widgetWithText(FilledButton, 'Save'));
    final back = TripLogEntry.fromMap(trips.entries.single.toMap()).home!.back!;
    expect([back.city, back.airport], ['Busan', 'PUS']);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Same place'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(trips.entries.single.home!.back, isNull);
    // Without an idea of home the end is picked by itself.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Another place'));
    expect(find.text('Search cities'), findsOneWidget);
  });

  testWidgets('the builder tells a visit from a city on the way', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(seoul: true)]);
    await tester.pumpWidget(_app(trips, const Scaffold(body: Text('back'))));
    tester.state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => TripBuilderScreen(entry: trips.entries.single)));
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await settle();
    await tester.tap(find.text('Visited').first);
    await settle();
    expect(find.text('Transit'), findsOneWidget);
    await _shot(tester, 'builder_transit');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle();
    final e = TripLogEntry.fromMap(trips.entries.single.toMap()), f = TripFacts.of(e, _places);
    expect([for (final s in f.stops) s.name], ['Paris', 'London', 'Seoul']);
    expect([for (final s in f.route) (s.name, s.transit)], [('Seoul', true), ('Paris', null), ('London', null), ('Seoul', null)]);
    // The other days stay where they were.
    expect(f.stops.first.arrival, DateTime(2026, 10, 3));
  });

  testWidgets('one tap decides, and it can be undone', (tester) async {
    _phone(tester);
    final trips = _Trips([_trip(seoul: true)]);
    await _open(tester, trips, (c) => showTransitSheet(c, '1', TripFacts.of(trips.entries.single, _places).route.last));
    await _shot(tester, 'transit_sheet');
    await _tap(tester, find.text('Transit'));
    var f = TripFacts.of(trips.entries.single, _places);
    expect([for (final s in f.stops) s.name], ['Seoul', 'Paris', 'London']);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Visited'));
    f = TripFacts.of(trips.entries.single, _places);
    expect(f.stops.length, 4);
    expect(f.route.last.transit, false);
  });

  testWidgets('small screens and large letters fit', (tester) async {
    _phone(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final trips = _Trips([_trip()]);
    await _open(tester, trips, (c) => showTripRideSheet(c, '1', kind: TripItemKind.flight, from: 'Seoul', to: 'Paris', date: DateTime(2026, 10, 3)));
    expect(tester.takeException(), isNull);
    await _open(tester, _Trips([_trip()]), (c) => showTripHomeSheet(c, '1'));
    expect(tester.takeException(), isNull);
  });
}
