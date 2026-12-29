@Timeout(Duration(minutes: 2))
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/trips/trip_pace.dart';
import 'package:jidoapp/trips/trip_facts.dart';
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
import 'package:jidoapp/screens/trip_story_screen.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_pins.dart';
import 'package:jidoapp/trips/trip_split.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pictures of the screens are written here, with
/// `--dart-define=SHOTS=some/folder --dart-define=FONTS=.../material_fonts --dart-define=ART=paintings`.
const _shots = String.fromEnvironment('SHOTS'), _fonts = String.fromEnvironment('FONTS'), _art = String.fromEnvironment('ART');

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

class _CityStore extends ChangeNotifier implements CityProvider {
  @override
  final List<City> allCities = [
    _city('Paris', 'FR', 48.86, 2.35), _city('Milan', 'IT', 45.46, 9.19), _city('Rome', 'IT', 41.9, 12.5),
  ];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  final List<Country> allCountries = [_Land('South Korea', 'KR', 'KOR'), _Land('France', 'FR', 'FRA'), _Land('Italy', 'IT', 'ITA')];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Sights extends ChangeNotifier implements LandmarksProvider {
  @override
  List<Landmark> get allLandmarks => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Icn implements Airport {
  _Icn() {
    Airport(iataCode: 'ICN', name: '', country: 'KR', latitude: 0, longitude: 0);
  }
  @override
  String get iataCode => 'ICN';
  @override
  String get city => 'Incheon';
  @override
  double get latitude => 37.46;
  @override
  double get longitude => 126.44;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Airports extends ChangeNotifier implements AirportProvider {
  @override
  List<Airport> get allAirports => [_Icn()];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Logs extends ChangeNotifier implements TripLogProvider {
  _Logs(this.entry);
  TripLogEntry entry;
  @override
  TripLogEntry? entryById(String id) => entry;
  @override
  Future<void> updateEntrySummary(String id, AiSummary next, {(String, String)? renamed, List<String>? flags}) async {
    entry = entry.copyWith(summary: next);
    notifyListeners();
  }
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

CitiesInCountry _stay(String land, String city, [String? from, String? to]) => CitiesInCountry(
  countryName: land, cities: [CityVisitDetail(name: city, arrivalDate: from ?? 'Unknown', departureDate: to ?? 'Unknown')],
);

TripLogEntry _entry({bool dates = true, List<TripDayNote> notes = const []}) => TripLogEntry(
  id: '1',
  title: 'Paris to Rome',
  content: 'May 3 2026 Paris, May 7 Milan, May 9 to 12 Rome. Visited the Louvre and the Colosseum.',
  date: DateTime(2026),
  summary: AiSummary(
    cities: dates
        ? [_stay('France(FR)', 'Paris', '2026-05-03', '2026-05-07'), _stay('Italy(IT)', 'Milan', '2026-05-07', '2026-05-09'), _stay('Italy(IT)', 'Rome', '2026-05-09', '2026-05-12')]
        : [_stay('France(FR)', 'Paris'), _stay('Italy(IT)', 'Rome')],
    landmarks: [AiLandmarkLog(name: 'Colosseum', city: 'Rome', visitDate: dates ? '2026-05-10' : null)],
    dayNotes: notes,
  ),
);

void main() {
  test('a city only set out from is no stop, one stayed in is', () {
    final places = PlaceIndex([..._CityStore().allCities, _city('Seoul', 'KR', 37.57, 126.98)], _Countries().allCountries);
    TripFacts of(CitiesInCountry seoul) => TripFacts.of(
      TripLogEntry(id: '1', title: '', content: '', date: DateTime(2026), summary: AiSummary(
        countries: [CountryLog(name: 'South Korea(KOR)', arrivalDate: '2026-03-16', duration: '1 day')],
        cities: [seoul, _stay('France(FR)', 'Paris', '2026-03-16', '2026-03-22')],
        startLocation: 'Seoul', endLocation: 'Seoul',
      )), places);
    final left = of(_stay('South Korea(KR)', 'Seoul', 'Unknown', '2026-03-16'));
    expect([for (final s in left.mapped) s.name], ['Paris']);
    expect(left.flags, ['FR']);
    final stayed = of(_stay('South Korea(KR)', 'Seoul', '2026-03-13', '2026-03-16'));
    expect([for (final s in stayed.mapped) s.name], ['Seoul', 'Paris']);
    expect(stayed.flags, ['KR', 'FR']);
  });

  test('home and the place it ends at lose their flags, also kept ones', () {
    final summary = AiSummary(cities: [_stay('South Korea(KR)', 'Seoul'), _stay('France(FR)', 'Paris'), _stay('Italy(IT)', 'Rome')]);
    final places = PlaceIndex([..._CityStore().allCities, _city('Seoul', 'KR', 37.57, 126.98)], _Countries().allCountries);
    TripFacts of(TripHome? home, [List<String>? flags]) => TripFacts.of(
      TripLogEntry(id: '1', title: '', content: '', date: DateTime(2026), summary: summary, home: home, flags: flags), places);
    const seoul = TripHome(city: 'Seoul', iso: 'KR'), rome = TripHome(city: 'Seoul', iso: 'KR', back: TripHome(city: 'Rome', iso: 'IT'));
    expect(of(null, ['KR', 'FR', 'IT']).flags, ['KR', 'FR', 'IT']);
    expect(of(seoul).flags, ['FR', 'IT']);
    expect(of(seoul, ['KR', 'FR', 'IT']).flags, ['FR', 'IT']);
    expect(of(rome, ['KR', 'FR', 'IT']).flags, ['FR']);
    // What the map colours.
    expect([for (final s in of(rome).mapped) s.iso], ['FR']);
  });

  testWidgets('the ride starts and ends at home, which is no place on the map', (tester) async {
    TripStop stop(String name, String iso, double lat, double lon, int nights) => TripStop(
      name: name, iso: iso, point: LatLng(lat, lon), arrival: DateTime(2026), departure: DateTime(2026, 1, 1 + nights));
    final home = stop('Seoul', 'KR', 37.57, 126.98, 0);
    final ends = TripEnds(from: home, to: home, fromRide: Icons.flight_rounded, toRide: Icons.flight_rounded);
    final paris = stop('Paris', 'FR', 48.86, 2.35, 4), rome = stop('Rome', 'IT', 41.9, 12.5, 2);
    for (final stops in [[paris, rome], [paris]]) {
      for (final style in [TripMapStyle.countries, TripMapStyle.globeNight]) {
        TripMapStyle.chosen.value = style;
        final pace = TripPace(ends.around(stops), ends.rides(stops, const [Icons.train_rounded]), longest: 24000, back: true);
        await tester.pumpWidget(ChangeNotifierProvider<CountryProvider>(
          create: (_) => _Countries(),
          child: MaterialApp(home: TripMap(key: UniqueKey(), stops: stops, rides: const [Icons.train_rounded], ends: ends, animate: true, interactive: true)),
        ));
        TripPins pins() => tester.widget<TripPins>(find.byType(TripPins));
        final planes = <int>{};
        for (var t = 0; t < pace.total + 2500; t += 100) {
          await tester.pump(const Duration(milliseconds: 100));
          expect([for (final s in pins().spots) s.name], [for (final s in stops) s.name]);
          final moving = pins().routes.indexWhere((r) => r.moving);
          if (moving >= 0 && pins().routes[moving].icon == Icons.flight_rounded) planes.add(moving);
          if (moving < 0) expect(find.byIcon(Icons.flight_rounded), findsNothing);
        }
        // Out and back by plane, and no plane is left behind.
        expect(planes, {0, stops.length});
        expect(find.byIcon(Icons.flight_rounded), findsNothing);
        // With one city the way there is the route; else the trip itself is.
        expect(pins().routes.length, stops.length == 1 ? 2 : 1);
        expect(tester.takeException(), isNull);
      }
    }
    TripMapStyle.chosen.value = TripMapStyle.countries;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('a route rests longer where the stay was longer, and rides at the pace of the ride', () {
    TripStop stop(double lon, int nights) => TripStop(
      name: '$lon', point: LatLng(0, lon), arrival: DateTime(2026), departure: DateTime(2026, 1, 1 + nights));
    final stops = [stop(0, 1), stop(10, 9), stop(20, 1)];
    const plane = Icons.flight_rounded, ferry = Icons.directions_boat_rounded;
    expect(TripPace.restMs(9), TripPace.restMs(1) * 9);
    expect(TripPace.rideMs(1000, ferry), greaterThan(TripPace.rideMs(1000, plane) * 2));
    expect(TripPace.rideMs(9000, plane), greaterThan(TripPace.rideMs(500, plane)));
    // The time it took counts, not the way.
    const train = Icons.train_rounded, bus = Icons.directions_bus_rounded;
    expect(TripPace.rideMs(400, train, 2.25), greaterThan(TripPace.rideMs(860, plane, 1.75)));
    expect(TripPace.rideMs(3000, plane, 6), TripPace.rideMs(2000, plane, 3) * 2);
    expect([hoursOf('1h 45m'), hoursOf('29m'), hoursOf('Duration:8 hours'), hoursOf('2:30'), hoursOf('N/A'), hoursOf(null)],
        [1.75, closeTo(.483, .001), 8, 2.5, null, null]);
    expect([hoursBetween('22:00', '06:00'), hoursBetween('10:15', '10:44'), hoursBetween(null, '10:44')], [8, closeTo(.483, .001), null]);
    // Nobody wrote it down: the ride, the way and the country tell. Seoul to
    // Busan by KTX, Bangkok to Chiang Mai on the old line, by bus.
    expect(TripPace.rideHours(325, train, fast: true), closeTo(2.5, .5));
    expect(TripPace.rideHours(585, train), closeTo(11, 2.5));
    expect(TripPace.rideHours(585, bus), closeTo(11, 1.5));
    expect([TripPace.rideHours(860, plane), TripPace.rideHours(3550, plane), TripPace.rideHours(9600, plane)],
        [closeTo(1.8, .3), closeTo(5, .5), closeTo(12, 1)]);
    // What cannot be is not believed.
    expect(TripPace.rideMs(9000, plane, 1), TripPace.rideMs(9000, plane));
    final pace = TripPace(stops, const [plane, ferry]);
    // Never backwards, and it stands still at the second city for a while.
    var last = -1.0, still = 0;
    for (var i = 0; i <= 1000; i++) {
      final at = pace.way(i / 1000);
      expect(at, greaterThanOrEqualTo(last));
      if (at == 1) still++;
      last = at;
    }
    expect(last, 2);
    expect(still * pace.total / 1000, closeTo(TripPace.restMs(9), 60));
    expect(TripPace([for (var i = 0; i < 40; i++) stop(i.toDouble(), 5)], const []).total, closeTo(36000, 200));
    expect([TripPace(const [], const []).way(1), TripPace([stops.first], const []).way(.5)], [0, 0]);
  });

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
    TripArt.debugProvider = (url) {
      final file = File('$_art/${Uri.decodeFull(url).split('/').last.split('.').first}.jpg');
      return _shots.isNotEmpty && file.existsSync() ? FileImage(file) : MemoryImage(TileProvider.transparentImage);
    };
  });
  tearDown(() {
    TripTiles.debugProvider = null;
    TripArt.debugProvider = null;
  });

  final shot = GlobalKey();
  Future<_Logs> open(WidgetTester tester, Widget screen, TripLogEntry entry, {bool still = true, double text = 1}) async {
    tester.view
      ..physicalSize = const Size(390, 844)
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(top: 40, bottom: 24),
              textScaler: TextScaler.linear(text),
              disableAnimations: still,
            ),
            child: child!,
          ),
          home: screen,
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    return logs;
  }

  Future<void> save(WidgetTester tester, String name) async {
    if (_shots.isEmpty) return;
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 20));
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

  Future<void> next(WidgetTester tester) async {
    await tester.tapAt(const Offset(300, 420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  }

  /// Long enough for the sheet, then the map, then its pictures.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  double sheetTop(WidgetTester tester) => tester.getTopLeft(find.byIcon(Icons.horizontal_split_rounded)).dy;

  testWidgets('a trip whose notes name the airport opens with the flight from it', (tester) async {
    _Icn();
    for (final (from, to, city) in [('ICN', 'ICN', false), ('ICN Incheon Airport', 'Incheon (ICN)', true)]) {
      final entry = _entry().copyWith(
        summary: AiSummary(
          cities: [_stay('France(FR)', 'Paris', '2026-05-03', '2026-05-07'), if (!city) _stay('Italy(IT)', 'Rome', '2026-05-07', '2026-05-12')],
          // The AI may list the country set out from as well.
          countries: [CountryLog(name: 'South Korea(KOR)', arrivalDate: '2026-05-03', duration: '1 day')],
          startLocation: from, endLocation: to,
        ),
      );
      await open(tester, TripStoryScreen(key: UniqueKey(), entryId: '1'), entry, still: false);
      TripPins pins() => tester.widget<TripPins>(find.byType(TripPins).first);
      final names = city ? ['Paris'] : ['Paris', 'Rome'];
      // Before anything else the plane is on its way from the airport.
      expect(pins().routes.first.from.longitude, closeTo(126.44, .01));
      expect(pins().routes.first.icon, Icons.flight_rounded);
      expect(pins().spots.every((s) => !s.shown), isTrue);
      await tester.pump(const Duration(milliseconds: 1300));
      expect(pins().routes.first.moving, isTrue);
      expect(pins().spots.every((s) => !s.shown), isTrue);
      if (!city) await save(tester, 'from_home');
      // The airport is no stop: no pin, no colour, no flag.
      expect([for (final s in pins().spots) s.name], names);
      final map = tester.widget<TripMap>(find.byType(TripMap).first);
      expect({for (final s in map.stops) s.iso}, city ? {'FR'} : {'FR', 'IT'});
      expect(tester.widget<TripFlags>(find.byType(TripFlags).first).flags, isNot(contains('KR')));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  group('the sheet of a trip', () {
    testWidgets('keeps its grip in view and stays where it is dragged', (tester) async {
      await open(tester, const TripLogDetailScreen(entryId: '1'), _entry());
      final start = sheetTop(tester);
      await save(tester, 'both');
      // The text scrolls without moving the sheet.
      await tester.drag(find.text('Day by day'), const Offset(0, -260));
      await settle(tester);
      expect(sheetTop(tester), start);
      expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, greaterThan(100));
      // Deep in the text it can still be made smaller, or larger.
      final grip = Offset(60, start + 10);
      for (final (by, name) in [(200.0, 'low'), (-300.0, 'high')]) {
        final from = sheetTop(tester);
        await tester.dragFrom(Offset(grip.dx, from + 10), Offset(0, by));
        await settle(tester);
        expect(sheetTop(tester) - from, closeTo(by, 22));
        await save(tester, name);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the map alone, the text alone, and both again', (tester) async {
      await open(tester, const TripLogDetailScreen(entryId: '1'), _entry());
      final start = sheetTop(tester);
      await tester.tap(find.byTooltip('Map only'));
      await settle(tester);
      expect(sheetTop(tester), greaterThan(844 - 24 - 62));
      await save(tester, 'map');
      await tester.tap(find.byTooltip('Trip only'));
      await settle(tester);
      expect(sheetTop(tester), lessThan(90));
      expect(find.byTooltip('Map style'), findsNothing);
      expect(find.byTooltip('Back'), findsOneWidget);
      await save(tester, 'trip');
      await tester.tap(find.byTooltip('Map and trip'));
      await settle(tester);
      expect(sheetTop(tester), start);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pulling the text down from its top lowers it', (tester) async {
      await open(tester, const TripLogDetailScreen(entryId: '1'), _entry());
      final start = sheetTop(tester);
      await tester.drag(find.text('Paris to Rome'), const Offset(0, 150));
      await settle(tester);
      expect(sheetTop(tester), greaterThan(start + 90));
    });
  });

  testWidgets('a chosen city is flown to slowly, with its neighbours in view', (tester) async {
    await open(tester, const TripLogDetailScreen(entryId: '1'), _entry(), still: false);
    await tester.pump(const Duration(seconds: 3));
    MapCamera camera() => MapCamera.of(tester.element(find.byType(TripPins)));
    final from = camera();
    tester.widget<TripMap>(find.byType(TripMap)).onStop!(2);
    await tester.pump();
    var last = from.zoom;
    for (var ms = 0; ms < 2100; ms += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      expect((camera().zoom - last).abs(), lessThan(.12), reason: 'no jumps');
      last = camera().zoom;
      if (ms == 400) expect(last, isNot(closeTo(from.zoom + .5, .03)), reason: 'still on its way');
    }
    expect(camera().zoom - from.zoom, closeTo(.5, .03));
    final milan = camera().latLngToScreenPoint(const LatLng(45.46, 9.19));
    expect(milan.x > 0 && milan.y > 0, isTrue);
    await settle(tester);
    await save(tester, 'chosen');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a picture keeps its side while the map moves', (tester) async {
    await open(tester, const TripLogDetailScreen(entryId: '1'), _entry(), still: false);
    // Finish the route and its nightly pin lifts before measuring drag offsets.
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    Map<String, Offset> seats() {
      final camera = MapCamera.of(tester.element(find.byType(TripPins)));
      return {
        for (final e in find.byType(PinPicture).evaluate())
          if ((e.widget as PinPicture).spot case final s)
            s.name: tester.getCenter(find.byWidget(e.widget)) - onScreen(camera, s.point),
      };
    }
    final before = seats();
    expect(before.length, 3);
    final finger = await tester.startGesture(const Offset(330, 150));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(-3, 2));
      await tester.pump(const Duration(milliseconds: 16));
      for (final MapEntry(:key, :value) in seats().entries) {
        expect((value - before[key]!).distance, lessThan(3), reason: key);
      }
    }
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  group('the trip as a story', () {
    testWidgets('a stay shows all of its days', (tester) async {
      await open(tester, const TripStoryScreen(entryId: '1'), _entry());
      for (final label in ['Day 1–4', 'Day 5–6', 'Day 7–10']) {
        await next(tester);
        expect(find.text(label), findsOneWidget);
      }
      await save(tester, 'story_city');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('or a page for each day, with its own photo', (tester) async {
      final own = File('${Directory.systemTemp.path}/trip_story_own.png')..writeAsBytesSync(TileProvider.transparentImage);
      addTearDown(own.deleteSync);
      final logs = await open(tester, const TripStoryScreen(entryId: '1'), _entry());
      await next(tester);
      await next(tester);
      expect(find.text('Milan'), findsOneWidget);
      await tester.tap(find.byTooltip('Days and photos'));
      await tester.pumpAndSettle();
      expect(find.text('Day 1–4'), findsOneWidget, reason: 'the example');
      expect(find.text('Photo of each day'), findsNothing);
      await tester.tap(find.text('One page for each day'));
      await tester.pumpAndSettle();
      await save(tester, 'story_days');
      expect(find.text('Photo of each day'), findsOneWidget);
      await tester.tap(find.text('Day 2'));
      await tester.pumpAndSettle();
      expect(find.text('Add photos'), findsOneWidget);
      Navigator.of(tester.element(find.text('Add photos'))).pop();
      await tester.pumpAndSettle();
      logs.updateEntrySummary('1', AiSummary(
        cities: logs.entry.summary!.cities,
        landmarks: logs.entry.summary!.landmarks,
        dayNotes: [TripDayNote(date: '2026-05-08', note: 'Up on the roof', photos: [own.path])],
      ));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Photo of each day'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      // Still in Milan, on its first day.
      expect(find.text('Milan'), findsWidgets);
      expect(find.text('Day 5'), findsOneWidget);
      await next(tester);
      expect(find.text('Day 6'), findsOneWidget);
      expect(find.text('Up on the roof'), findsOneWidget);
      expect(tester.widgetList<ArtImage>(find.byType(ArtImage)).any((a) => TripArt.isPhoto(a.sources)), isTrue);
      await next(tester);
      await next(tester);
      expect(find.text('Day 8'), findsOneWidget);
      expect(find.text('Colosseum'), findsOneWidget);
      await save(tester, 'story_day');
      expect((await SharedPreferences.getInstance()).getBool('trip_story_by_day'), isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('opens with the choice made before, and without dates', (tester) async {
      SharedPreferences.setMockInitialValues({'trip_story_by_day': true});
      await open(tester, const TripStoryScreen(entryId: '1'), _entry(), text: 1.35);
      await next(tester);
      expect(find.text('Day 1'), findsOneWidget);
      await next(tester);
      expect(find.text('Day 2'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await open(tester, const TripStoryScreen(entryId: '1'), _entry(dates: false));
      await next(tester);
      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.byTooltip('Days and photos'));
      await tester.pumpAndSettle();
      expect(find.text('Photo of each day'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
