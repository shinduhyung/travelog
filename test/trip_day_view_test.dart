@Timeout(Duration(minutes: 2))
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show TileCoordinates, TileLayer, TileProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/trip_log_detail_screen.dart';
import 'package:jidoapp/screens/trip_notes_screen.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_day_view.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_landmarks.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_sight_sheet.dart';
import 'package:jidoapp/trips/trip_timeline.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pictures of the screen are written here, with
/// `--dart-define=SHOTS=some/folder --dart-define=FONTS=.../material_fonts`.
const _shots = String.fromEnvironment('SHOTS'), _fonts = String.fromEnvironment('FONTS');

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  List<List<List<LatLng>>> get polygonsData => const [];
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(TileProvider.transparentImage);
}

City _city(String name, String iso, double lat, double lon) => City(
  name: name, country: iso, countryIsoA2: iso, continent: '', population: 1000, latitude: lat, longitude: lon,
);

Landmark _sight(String name, String city, String iso3, double lat, double lon, int rank) => Landmark(
  name: name, city: city, countriesIsoA3: [iso3], latitude: lat, longitude: lon, attributes: const [], global_rank: rank,
)..localRanks[iso3] = rank;

final _cities = [
  _city('Seoul', 'KR', 37.57, 126.98), _city('Paris', 'FR', 48.86, 2.35),
  _city('Versailles', 'FR', 48.8, 2.13), _city('London', 'GB', 51.5, -.12), _city('Brighton', 'GB', 50.82, -.14),
];
final _landmarks = [
  _sight('Eiffel Tower', 'Paris', 'FRA', 48.858, 2.294, 1), _sight('Louvre Museum', 'Paris', 'FRA', 48.861, 2.336, 2),
  _sight('Palace of Versailles', 'Versailles', 'FRA', 48.805, 2.12, 5), _sight('Big Ben', 'London', 'GBR', 51.5, -.124, 3),
  _sight('Tower Bridge', 'London', 'GBR', 51.505, -.075, 4),
];

class _CityStore extends ChangeNotifier implements CityProvider {
  @override
  List<City> get allCities => _cities;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  final List<Country> allCountries = [_Land('South Korea', 'KR', 'KOR'), _Land('France', 'FR', 'FRA'), _Land('United Kingdom', 'GB', 'GBR')];
  @override
  String? get homeCountryIsoA3 => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Sights extends ChangeNotifier implements LandmarksProvider {
  @override
  List<Landmark> get allLandmarks => _landmarks;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Airports extends ChangeNotifier implements AirportProvider {
  @override
  final List<Airport> allAirports = [
    for (final (code, city) in [('ICN', 'Seoul'), ('CDG', 'Paris'), ('LHR', 'London')])
      Airport(iataCode: code, name: code, country: '', city: city, latitude: 0, longitude: 0),
  ];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Saves as slowly as the real one: an edit must not start from an old trip.
class _Logs extends ChangeNotifier implements TripLogProvider {
  _Logs(this.entry);
  TripLogEntry entry;
  AiSummary get summary => entry.summary!;
  @override
  List<TripLogEntry> get entries => [entry];
  @override
  TripLogEntry? entryById(String id) => entry;
  @override
  Future<void> setStopNote(String id, String stop, TripStopNote note) async {
    entry = TripLogEntry.fromMap(entry.copyWith(stops: {...entry.stops, stop: note}..removeWhere((_, n) => n.isEmpty)).toMap());
    notifyListeners();
  }
  @override
  Future<void> setFlags(String id, List<String>? flags) async {
    entry = entry.copyWith(flags: () => flags);
    notifyListeners();
  }
  @override
  Future<void> updateEntrySummary(String id, AiSummary next, {(String, String)? renamed, List<String>? flags}) async {
    final old = entry;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    entry = old.copyWith(summary: next, flags: flags == null ? null : () => flags, summaryEdited: true);
    notifyListeners();
  }
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Routes extends NavigatorObserver {
  int pushed = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushed++;
}

CitiesInCountry _stay(String land, String city, [String? from, String? to]) => CitiesInCountry(
  countryName: land, cities: [CityVisitDetail(name: city, arrivalDate: from ?? 'Unknown', departureDate: to ?? 'Unknown')],
);

AiSummary _trip() => AiSummary(
  cities: [_stay('France(FR)', 'Paris', '2026-10-03', '2026-10-07'), _stay('United Kingdom(GB)', 'London', '2026-10-07', '2026-10-09')],
  flights: [
    AirlineLog(airlineName: 'Korean Air', flights: [
      FlightDetail(flightNumber: 'KE901', origin: 'ICN', destination: 'CDG', flightDate: '2026-10-03'),
      FlightDetail(flightNumber: 'KE908', origin: 'LHR', destination: 'ICN', flightDate: '2026-10-09'),
    ]),
  ],
  trains: [
    TrainLog(origin: 'Paris', destination: 'Versailles', date: '2026-10-05', sequence: 1, trainNumber: 'RER C'),
    TrainLog(origin: 'Paris', destination: 'London', date: '2026-10-07', sequence: 2, trainCompany: 'Eurostar', trainNumber: '9031'),
    TrainLog(origin: 'Versailles', destination: 'Paris', date: '2026-10-05', sequence: 3, trainNumber: 'RER C'),
  ],
  landmarks: [
    AiLandmarkLog(name: 'Eiffel Tower', visitDate: '2026-10-04', city: 'Paris', note: 'Went up at sunset'),
    AiLandmarkLog(name: 'Palace of Versailles', visitDate: '2026-10-05', city: 'Versailles'),
    AiLandmarkLog(name: 'Big Ben', visitDate: '2026-10-07'),
    AiLandmarkLog(name: 'Louvre Museum'),
    AiLandmarkLog(name: 'The little bakery'),
  ],
  dayTrips: const [DayTripLog(city: 'Versailles', iso: 'FR', date: '2026-10-05', base: 'Paris')],
  dayNotes: const [TripDayNote(date: '2026-10-04', note: 'Rain until noon, then clear.')],
);

const _home = TripHome(city: 'Seoul', iso: 'KR', airport: 'ICN');

TripLogEntry _entry(AiSummary? summary, {TripHome? home, List<String>? flags, bool fromVisits = false}) => TripLogEntry(
  id: '1', title: 'Paris and London', content: '', date: DateTime(2026), summary: summary, home: home, flags: flags, fromVisits: fromVisits,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    if (_fonts.isEmpty) return;
    Future<void> load(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(Future.value(ByteData.sublistView(File('$_fonts/$f').readAsBytesSync())));
      }
      await loader.load();
    }
    await load('Roboto', ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf']);
    await load('MaterialIcons', ['materialicons-regular.otf']);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TripTiles.debugProvider = _NoTiles.new;
    TripLandmarks.source = _landmarks;
    TripArt.debugProvider = (url) {
      final name = Uri.decodeFull(url).split('/').last.split('.').first;
      final file = File('outputs/trip_logs_v2/img/$name.jpg');
      return _shots.isNotEmpty && file.existsSync() ? FileImage(file) : MemoryImage(TileProvider.transparentImage);
    };
  });
  tearDown(() {
    TripTiles.debugProvider = null;
    TripArt.debugProvider = null;
    TripLandmarks.source = const [];
    debugPickPhotos = null;
  });

  final shot = GlobalKey();
  Future<_Logs> open(WidgetTester tester, TripLogEntry entry, {bool whole = false, Size size = const Size(390, 5000), _Routes? routes, double text = 1}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final logs = _Logs(entry);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<TripLogProvider>.value(value: logs),
        ChangeNotifierProvider<CityProvider>(create: (_) => _CityStore()),
        ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
        ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Sights()),
        ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
      ],
      child: RepaintBoundary(
        key: shot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Roboto'),
          navigatorObservers: [?routes],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text), disableAnimations: true),
            child: child!,
          ),
          home: whole
              ? TripLogDetailScreen(entryId: entry.id)
              : Scaffold(body: SingleChildScrollView(child: Consumer<TripLogProvider>(builder: (context, logs, _) {
                  final now = logs.entryById('1')!;
                  return TripDayView(entry: now, facts: context.tripFactsOf(now), onStopNote: (_) {}, onPlan: () {});
                }))),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return logs;
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Finder text(String t) => find.textContaining(t, findRichText: true);
  /// The [n]th button that adds [label].
  Finder chip(String label, [int n = 0]) => find.widgetWithText(TextButton, label).at(n);
  Finder pencil(String of) => find.descendant(
    of: find.ancestor(of: find.text(of), matching: find.byType(Row)).at(1), matching: find.byTooltip('Edit'));

  Future<void> save(WidgetTester tester, String name) async {
    if (_shots.isEmpty) return;
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();
    }
    await tester.runAsync(() async {
      final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  test('a day trip moves with its sights and rides, the rest stays', () {
    final s = _trip();
    final outing = TripOuting(0, s.dayTrips.single, null)..sights.add((index: 1, log: s.landmarks[1]));
    final line = TripTimeline.of(_entry(s), PlaceIndex(_cities, _Countries().allCountries));
    final real = line.stays.first.days[2].outings.single;
    final next = s.moveDayTrip(real, '2026-10-06', 'Paris');
    expect(next.dayTrips.single.date, '2026-10-06');
    expect([for (final l in next.landmarks) l.visitDate], ['2026-10-04', '2026-10-06', '2026-10-07', null, null]);
    expect([for (final t in next.trains) t.date], ['2026-10-06', '2026-10-07', '2026-10-06']);
    expect(next.trains[1].trainCompany, 'Eurostar');
    expect(next.flights.single.flights.length, 2);
    expect(s.moveDayTrip(outing, null, null).landmarks[1].visitDate, isNull);
    expect(s.putDayTrip(0, null).landmarks.length, 5);
    expect(s.putDayNote(const TripDayNote(date: '2026-10-04')).dayNotes, isEmpty);
    expect(s.putDayNote(const TripDayNote(date: '2026-10-05', note: 'x')).dayNotes.length, 2);
  });

  testWidgets('home, rides, cities and days come in the order they happened', (tester) async {
    await open(tester, _entry(_trip(), home: _home));
    await tap(tester, text('3 days')); // London
    final order = [
      'ICN → CDG', 'Sat, Oct 3', 'Eiffel Tower', 'Rain until noon', 'Paris → Versailles', 'Palace of Versailles',
      'Versailles → Paris', 'No date', 'Louvre Museum', 'Paris → London', 'Big Ben', 'LHR → ICN', 'Not on a day yet', 'The little bakery',
    ];
    final tops = [for (final t in order) tester.getTopLeft(text(t).first).dy];
    expect(tops, [...tops]..sort());
    final homes = text('Seoul');
    expect(homes, findsNWidgets(2));
    expect(tester.getTopLeft(homes.first).dy, lessThan(tops.first));
    expect(tester.getTopLeft(homes.last).dy, greaterThan(tops[11]));
    expect(find.text('Went up at sunset'), findsOneWidget);
    await save(tester, 'flow');
  });

  test('a diary is cut where its days start', () {
    final parts = tripPassages(
      '🇫🇷 My trip\nTwo cities.\nDay 1: Arrival\n2026-10-03\nLanded early.\nWe said day 2 would be better.\n\n**Day 2** Rain\nMuseum.\n3일차\n2026-10-06 Moving on\nTrain.',
      DateTime(2026, 10, 3),
    );
    expect([for (final p in parts) (p.day, p.title)],
        [(null, ''), (1, 'Day 1: Arrival'), (2, '**Day 2** Rain'), (3, '3일차'), (4, '2026-10-06 Moving on')]);
    expect(parts[1].text, '2026-10-03\nLanded early.\nWe said day 2 would be better.');
    expect(tripPassages('Just words.', null).single, (day: null, title: '', text: 'Just words.'));
    expect(tripPassages('', null), isEmpty);
  });

  for (final (size, scale) in [(const Size(390, 844), 1.0), (const Size(320, 568), 1.6)]) {
    testWidgets('three buttons in a row, and the notes in a place of their own, $scale', (tester) async {
      const diary = 'My trip\nDay 1: Arrival\nLanded early.\nDay 2: Rain\nMuseum.';
      final entry = _entry(_trip()).copyWith(content: '[{"insert":"${diary.replaceAll('\n', r'\n')}\\n"}]');
      expect(entry.plainText.trim(), diary);
      await open(tester, entry, whole: true, size: size, text: scale);
      final tops = {for (final t in ['Play', 'Add', 'Share']) tester.getCenter(find.text(t)).dy.round()};
      expect(tops.length, 1);
      expect(find.textContaining('Landed early'), findsNothing);
      final title = find.text('Day by day'), chip = find.text('Start and end');
      expect((tester.getCenter(title).dy - tester.getCenter(chip).dy).abs(), lessThan(24));
      if (scale == 1) await save(tester, 'detail_new');
      await tap(tester, find.byTooltip('Notes'));
      expect(find.textContaining('Landed early'), findsOneWidget);
      if (scale == 1) await save(tester, 'notes_whole');
      await tap(tester, find.text('By day'));
      expect(find.textContaining('Landed early'), findsOneWidget);
      expect(find.text('My trip'), findsNothing);
      if (scale == 1) {
        expect(find.textContaining('Rain until noon'), findsOneWidget);
        await save(tester, 'notes_days');
      }
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('a place to sleep is added, changed and taken away', (tester) async {
    final logs = await open(tester, _entry(_trip()).copyWith(stops: {'Paris': const TripStopNote(note: 'Lovely')}), size: const Size(390, 2600));
    List<TripLodging> paris() => logs.entry.stops['Paris']?.lodgings ?? const [];
    await tap(tester, find.text('Add a stay').first);
    await save(tester, 'stay_new');
    await tap(tester, find.byIcon(Icons.star_outline_rounded).at(3));
    await tester.enterText(find.byType(TextField), 'Hotel Lutetia');
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(paris(), [const TripLodging(kind: TripLodgingKind.hotel, name: 'Hotel Lutetia', stars: 4)]);
    // The words about the city are still there.
    expect(logs.entry.stops['Paris']!.note, 'Lovely');
    expect(find.text('Hotel Lutetia'), findsOneWidget);
    await tap(tester, find.byTooltip('Add a stay'));
    await tap(tester, find.text('Guesthouse'));
    expect(find.byIcon(Icons.star_outline_rounded), findsNothing);
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(paris().last, const TripLodging(kind: TripLodgingKind.guesthouse));
    await save(tester, 'stay_rows');
    // Another kind has no stars.
    await tap(tester, find.text('Hotel Lutetia'));
    await tap(tester, find.text('Airbnb'));
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(paris().first, const TripLodging(kind: TripLodgingKind.airbnb, name: 'Hotel Lutetia'));
    await tap(tester, find.text('Hotel Lutetia'));
    await tap(tester, find.byTooltip('Remove'));
    expect(paris().single.kind, TripLodgingKind.guesthouse);
  });

  testWidgets('a place to sleep fits small screens and large letters', (tester) async {
    await open(tester, _entry(_trip()), size: const Size(320, 568), text: 1.6);
    await tap(tester, find.text('Add a stay').first);
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Hotel'), findsOneWidget);
  });

  testWidgets('a change of planes is asked about once and then takes little room', (tester) async {
    AiSummary trip() => AiSummary(
      cities: [
        _stay('United Kingdom(GB)', 'London', '2026-10-03', '2026-10-03'),
        _stay('France(FR)', 'Paris', '2026-10-03', '2026-10-07'),
        _stay('United Kingdom(GB)', 'London', '2026-10-07', '2026-10-07'),
      ],
      flights: [
        AirlineLog(airlineName: 'Korean Air', flights: [
          FlightDetail(flightNumber: 'KE907', origin: 'ICN', destination: 'LHR', flightDate: '2026-10-03'),
          FlightDetail(flightNumber: 'BA304', origin: 'LHR', destination: 'CDG', flightDate: '2026-10-03'),
          FlightDetail(flightNumber: 'BA305', origin: 'CDG', destination: 'LHR', flightDate: '2026-10-07'),
          FlightDetail(flightNumber: 'KE908', origin: 'LHR', destination: 'ICN', flightDate: '2026-10-07'),
        ]),
      ],
    );
    final logs = await open(tester, _entry(trip(), home: _home, flags: ['GB', 'FR']));
    expect(find.text('Just transit?'), findsNWidgets(2));
    await save(tester, 'transit_ask');
    await tap(tester, find.text('Yes').first);
    expect(find.text('Just transit?'), findsOneWidget);
    expect(logs.entry.flags, ['GB', 'FR']);
    await tap(tester, find.text('Yes'));
    expect(find.text('Just transit?'), findsNothing);
    expect(logs.entry.flags, ['FR']);
    final tops = [
      for (final t in ['ICN → LHR', 'LHR → CDG', 'Paris', 'CDG → LHR', 'LHR → ICN']) tester.getTopLeft(text(t).first).dy,
    ];
    expect(tops, [...tops]..sort());
    final on = [for (final e in find.textContaining('Transit', findRichText: true).evaluate()) tester.getTopLeft(find.byWidget(e.widget)).dy];
    expect(on.length, 2);
    expect([tops[0], on[0], tops[1], tops[3], on[1], tops[4]], [tops[0], on[0], tops[1], tops[3], on[1], tops[4]]..sort());
    await save(tester, 'transit_flow');
    // A mistake is put right from its row.
    await tap(tester, text('Transit').first);
    await tap(tester, find.text('Visited'));
    expect(find.text('Just transit?'), findsNothing);
    expect(logs.entry.flags, ['FR', 'GB']);
  });

  testWidgets('the whole screen, with the visits near the title', (tester) async {
    await open(tester, _entry(_trip(), home: _home), whole: true, size: const Size(390, 844));
    await save(tester, 'screen');
    expect(tester.getTopLeft(find.text('Add')).dy, lessThan(tester.getTopLeft(find.text('Day by day')).dy));
    // A city tapped on the map opens below.
    expect(find.text('Big Ben'), findsNothing);
    tester.widget<TripMap>(find.byType(TripMap)).onStop!(1);
    await tester.pumpAndSettle();
    expect(find.text('Big Ben'), findsOneWidget);
    await save(tester, 'screen_london');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('old trips, trips without dates, countries alone and empty ones open', (tester) async {
    final old = _trip().toMap()..remove('dayTrips')..remove('dayNotes');
    old['landmarks'] = [{'name': 'Eiffel Tower (Paris)', 'visitDate': 'Unknown'}, {'name': 'Big Ben', 'visitDate': '2026-10-07'}];
    await open(tester, _entry(AiSummary.fromMap(old)), whole: true);
    expect(find.text('Eiffel Tower'), findsOneWidget);
    expect(find.text('Set day'), findsOneWidget);

    await open(tester, _entry(AiSummary(
      cities: [_stay('France(FR)', 'Paris'), _stay('United Kingdom(GB)', 'London')],
      landmarks: [AiLandmarkLog(name: 'Eiffel Tower')],
    )), whole: true);
    expect(find.text('Eiffel Tower'), findsOneWidget);
    expect(chip('Set dates'), findsOneWidget);
    await save(tester, 'no_dates');

    await open(tester, _entry(AiSummary(
      countries: [CountryLog(name: 'France(FRA)', arrivalDate: '2026-10-03', duration: '3 days')],
      landmarks: [AiLandmarkLog(name: 'Louvre Museum')],
    )), whole: true);
    expect(find.text('France'), findsOneWidget);
    expect(find.text('Louvre Museum'), findsOneWidget);
    expect(find.text('Add your cities'), findsOneWidget);
    await save(tester, 'countries');

    await open(tester, _entry(null), whole: true);
    expect(find.text('Add your cities'), findsOneWidget);
    expect(find.text('Day by day'), findsNothing);
  });

  testWidgets('what fits nowhere is still shown', (tester) async {
    await open(tester, _entry(AiSummary(
      cities: [_stay('France(FR)', 'Paris', '2026-10-03', '2026-10-05')],
      trains: [TrainLog(origin: 'Lyon', date: '2026-10-04', trainCompany: 'SNCF')],
      landmarks: [AiLandmarkLog(name: 'Somewhere', visitDate: '2027-01-01')],
      dayTrips: const [DayTripLog(city: 'Brighton', iso: 'GB')],
      dayNotes: const [TripDayNote(date: '2026-12-24', note: 'A late note')],
    )));
    for (final t in ['Lyon → ?', 'SNCF', 'Somewhere', 'Brighton', 'A late note']) {
      expect(text(t), findsWidgets, reason: t);
    }
  });

  testWidgets('a sight is added to its day and city, those of the city first', (tester) async {
    final logs = await open(tester, _entry(_trip()));
    // Friday the 3rd is empty and closed.
    await tap(tester, text('Sat, Oct 3'));
    await tap(tester, chip('Landmark'));
    expect(find.widgetWithText(ListTile, 'Big Ben'), findsNothing);
    await tester.enterText(find.byType(TextField), 'tower');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    final found = [for (final t in tester.widgetList<ListTile>(find.byType(ListTile))) (t.title! as Text).data];
    expect(found, ['Eiffel Tower', 'Tower Bridge', 'tower']);
    await tester.enterText(find.byType(TextField), 'Rue Cler');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tap(tester, find.widgetWithText(ListTile, 'Rue Cler'));
    final added = logs.summary.landmarks.last;
    expect([added.name, added.city, added.visitDate], ['Rue Cler', 'Paris', '2026-10-03']);
    expect(find.text('Rue Cler'), findsOneWidget);
  });

  testWidgets('a day trip is added with sights of its own', (tester) async {
    final logs = await open(tester, _entry(AiSummary(cities: [_stay('France(FR)', 'Paris', '2026-10-03', '2026-10-05')]), flags: ['FR']));
    await tap(tester, chip('Day trip'));
    expect(find.widgetWithText(ListTile, 'Versailles'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'London'), findsNothing, reason: 'too far for the first list');
    await tester.enterText(find.byType(TextField), 'brigh');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tap(tester, find.widgetWithText(ListTile, 'Brighton'));
    final out = logs.summary.dayTrips.single;
    expect([out.city, out.iso, out.date, out.base], ['Brighton', 'GB', '2026-10-03', 'Paris']);
    expect(logs.entry.flags, ['FR', 'GB']);
    expect(chip('Ride there'), findsOneWidget);
    expect(chip('Ride back'), findsOneWidget);
    await tap(tester, chip('Landmark'));
    await tester.enterText(find.byType(TextField), 'Pier');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tap(tester, find.widgetWithText(ListTile, 'Pier'));
    final pier = logs.summary.landmarks.single;
    expect([pier.city, pier.visitDate], ['Brighton', '2026-10-03']);
  });

  testWidgets('a day is set in two taps, also one of a day trip', (tester) async {
    final logs = await open(tester, _entry(_trip()));
    await tap(tester, find.text('Set day').first); // Louvre
    await save(tester, 'days');
    await tap(tester, find.widgetWithText(ListTile, 'Tue, Oct 6'));
    expect([logs.summary.landmarks[3].visitDate, logs.summary.landmarks[3].city], ['2026-10-06', 'Paris']);
    await tap(tester, find.text('Set day'));
    await tap(tester, find.widgetWithText(ListTile, 'Versailles'));
    expect([logs.summary.landmarks[4].visitDate, logs.summary.landmarks[4].city], ['2026-10-05', 'Versailles']);
    expect(find.text('Set day'), findsNothing);
    expect(find.text('Not on a day yet'), findsNothing);
  });

  testWidgets('a sight keeps its note, photos and day, and can go', (tester) async {
    debugPickPhotos = () async => ['/photos/a.jpg'];
    final logs = await open(tester, _entry(_trip()));
    await tap(tester, pencil('Eiffel Tower'));
    await save(tester, 'sight');
    await tap(tester, find.text('Add photos'));
    await tester.enterText(find.byType(TextField), 'Twice');
    await tap(tester, text('Oct 4, 2026'));
    await tap(tester, find.widgetWithText(ListTile, 'Mon, Oct 5').last);
    await tap(tester, find.text('Save'));
    final eiffel = logs.summary.landmarks.first;
    expect([eiffel.name, eiffel.note, eiffel.visitDate, eiffel.city, ...eiffel.photos], ['Eiffel Tower', 'Twice', '2026-10-05', 'Paris', '/photos/a.jpg']);

    // Closed without the button: kept, too.
    await tap(tester, pencil('Palace of Versailles'));
    await tester.enterText(find.byType(TextField), 'Gardens first');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 10));
    expect(logs.summary.landmarks[1].note, 'Gardens first');

    await tap(tester, pencil('Palace of Versailles'));
    await tap(tester, find.byTooltip('Delete'));
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect([for (final l in logs.summary.landmarks) l.name], ['Eiffel Tower', 'Big Ben', 'Louvre Museum', 'The little bakery']);
  });

  testWidgets('a day trip is moved and taken out without losing its sights', (tester) async {
    final logs = await open(tester, _entry(_trip()));
    await tap(tester, pencil('Versailles'));
    await tap(tester, text('Oct 5, 2026'));
    await tap(tester, find.widgetWithText(ListTile, 'Tue, Oct 6'));
    await tester.enterText(find.byType(TextField), 'Take the early train');
    await tap(tester, find.text('Save'));
    final out = logs.summary.dayTrips.single;
    expect([out.date, out.note, out.base], ['2026-10-06', 'Take the early train', 'Paris']);
    expect(logs.summary.landmarks[1].visitDate, '2026-10-06');
    expect(logs.summary.trains.first.date, '2026-10-06');

    await tap(tester, pencil('Versailles'));
    await tap(tester, find.byTooltip('Delete'));
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(logs.summary.dayTrips, isEmpty);
    expect(find.text('Palace of Versailles'), findsOneWidget);
    expect(text('Paris → Versailles'), findsOneWidget);
  });

  testWidgets('a day has a note', (tester) async {
    final logs = await open(tester, _entry(_trip()));
    await tap(tester, text('Tue, Oct 6'));
    await tap(tester, chip('Note', 1));
    await tester.enterText(find.byType(TextField), 'Slow morning');
    await tap(tester, find.text('Save'));
    expect([for (final n in logs.summary.dayNotes) (n.date, n.note)], contains(('2026-10-06', 'Slow morning')));
    expect(find.text('Slow morning'), findsOneWidget);
  });

  testWidgets('edits made at once all stay', (tester) async {
    final logs = await open(tester, _entry(_trip()));
    await tester.runAsync(() => Future.wait([
      for (final name in ['A', 'B', 'C'])
        editTrip(logs, '1', (s) => s.withSights([...s.landmarks, AiLandmarkLog(name: name)])),
    ]));
    expect([for (final l in logs.summary.landmarks.skip(5)) l.name], ['A', 'B', 'C']);
    await tester.pumpAndSettle();
  });

  testWidgets('the name opens the place, the bar opens the days', (tester) async {
    final routes = _Routes();
    await open(tester, _entry(_trip()), routes: routes);
    final before = routes.pushed;
    await tap(tester, text('4 days'));
    expect(find.text('Eiffel Tower'), findsNothing);
    await tap(tester, text('4 days'));
    expect(routes.pushed, before);
    // One the app does not know has its notes only.
    await tap(tester, find.text('The little bakery'));
    expect(find.text('About this place'), findsNothing);
    expect(find.text('Save'), findsOneWidget);
    await tap(tester, find.text('Save'));
    final now = routes.pushed;
    await tester.tap(find.byType(TripThumb).first);
    expect(routes.pushed, now + 1);
  });

  for (final (size, scale) in [(const Size(320, 5000), 1.0), (const Size(320, 7000), 2.0)]) {
    testWidgets('fits a narrow phone with text $scale times as large', (tester) async {
      await open(tester, _entry(_trip(), home: _home), size: size, text: scale);
      await tap(tester, pencil('Eiffel Tower'));
      await save(tester, 'narrow_$scale');
    });
  }
}

extension on BuildContext {
  TripFacts tripFactsOf(TripLogEntry entry) => TripFacts.of(entry, PlaceIndex.of(read<CityProvider>().allCities, read<CountryProvider>().allCountries));
}
