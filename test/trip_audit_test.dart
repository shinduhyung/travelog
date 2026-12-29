import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/edit_trip_log_screen.dart';
import 'package:jidoapp/screens/trip_map_screen.dart';
import 'package:jidoapp/trips/trip_days.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_pins.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(TileProvider.transparentImage);
}

class _Airports extends ChangeNotifier implements AirportProvider {
  @override
  List<Airport> get allAirports => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Cities extends ChangeNotifier implements CityProvider {
  _Cities(this.allCities);
  @override
  final List<City> allCities;
  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #getCityDetail
      ? allCities.where((c) => c.name == i.positionalArguments.first).firstOrNull
      : super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  List<Country> get allCountries => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

City _city(String name, String iso, {double lat = 45, double lon = 9}) => City(
  name: name, country: iso, countryIsoA2: iso, continent: '', population: 1000, latitude: lat, longitude: lon,
);

void main() {
  setUpAll(initializeDateFormatting);

  final places = PlaceIndex(
    [_city('Paris', 'FR'), _city('Rome', 'IT')],
    [_Land('France', 'FR', 'FRA'), _Land('Italy', 'IT', 'ITA')],
  );
  AiSummary cities(List<CityVisitDetail> all) => AiSummary(cities: [
    for (final c in all) CitiesInCountry(countryName: c.name == 'Rome' ? 'Italy(IT)' : 'France(FR)', cities: [c]),
  ]);

  test('hours of a stay survive a change of nights', () {
    final trip = TripLogEntry(id: 'a', title: 't', content: '', date: DateTime(2026), summary: cities([
      CityVisitDetail(name: 'Paris', arrivalDate: '2026-05-03', arrivalTime: '14:00', departureDate: '2026-05-05'),
      CityVisitDetail(name: 'Rome', arrivalDate: '2026-05-05', departureDate: '2026-05-07', departureTime: '09:30'),
      CityVisitDetail(name: 'Paris', arrivalDate: '2026-05-07', arrivalTime: '20:00', departureDate: '2026-05-08'),
    ]));
    final stops = planStops(TripFacts.of(trip, places))..[1].nights = 4;
    List<CityVisitDetail> saved(List<PlanStop> s) => [
      for (final g in planTrip(base: trip, title: 't', start: DateTime(2026, 5, 3), stops: s, places: places).summary!.cities)
        ...g.cities,
    ];
    final next = saved(stops);
    expect(next.map((c) => (c.name, c.arrivalTime, c.departureTime)),
        [('Paris', '14:00', null), ('Rome', null, '09:30'), ('Paris', '20:00', null)]);
    expect(next.last.arrivalDate, '2026-05-09');
    // The stay that is left keeps its own hours, not those of the one taken out.
    final last = planTrip(base: trip, title: 't', start: DateTime(2026, 5, 7), stops: [stops.last], places: places);
    expect(last.summary!.cities.single.cities.single.arrivalTime, '20:00');
  });

  test('lines before the first day are kept', () {
    final days = readDays('Pack light\n📅 2026-05-03 (Sun)\n🏨 Hotel');
    expect(days.map((d) => d.date), [null, DateTime(2026, 5, 3)]);
    expect(readDays(writeDays(days)).first.activities.single.text, 'Pack light');
    expect(readDays('📅 2026-05-03 (Sun)\n🏨 Hotel').length, 1);
  });

  test('a trip without dates has an itinerary too', () {
    final day = readDays(itineraryFromSummary(cities([CityVisitDetail(name: 'Paris'), CityVisitDetail(name: 'Rome')]))).single;
    expect(day.date, isNull);
    expect(day.activities.map((a) => a.text), ['Paris', 'Rome']);
  });

  test('only cities and flights make an itinerary stale', () {
    final paris = CityVisitDetail(name: 'Paris', arrivalDate: '2026-05-03');
    final before = cities([paris]);
    expect(changesItinerary(before, AiSummary(cities: before.cities, landmarks: [AiLandmarkLog(name: 'Louvre')])), isFalse);
    expect(changesItinerary(before, cities([paris.copyWith(arrivalDate: '2026-05-04')])), isTrue);
  });

  test('flags picked by hand follow the cities', () {
    final paris = cities([CityVisitDetail(name: 'Paris')]), rome = cities([CityVisitDetail(name: 'Rome')]);
    expect(followFlags(['FR', 'JP'], paris, rome, places), ['JP', 'IT']);
    expect(followFlags(null, paris, rome, places), isNull);
  });

  group('an old draft', () {
    final now = {'title': 'New', 'content': 'n', 'start': '2026-06-01', 'end': '2026-06-03', 'photos': ['b', 'c']};
    final base = {'title': 'Old', 'start': '2026-05-01', 'end': '2026-05-03', 'photos': ['a', 'b']};
    test('does not undo what changed elsewhere', () {
      final m = mergeTripDraft({...base, 'content': 'draft', 'edited': true, 'photos': ['a', 'b', 'd'], 'base': base}, now);
      expect(m, {'title': 'New', 'content': 'draft', 'start': '2026-06-01', 'end': '2026-06-03', 'photos': ['b', 'c', 'd']});
    });
    test('keeps what was changed in it', () {
      final m = mergeTripDraft({...base, 'title': 'Mine', 'end': '2026-05-09', 'content': 'x', 'edited': false, 'photos': ['a'], 'base': base}, now);
      expect(m, {'title': 'Mine', 'content': 'n', 'start': '2026-05-01', 'end': '2026-05-09', 'photos': ['c']});
    });
    test('from an older version is taken as it is', () {
      expect(mergeTripDraft({...base, 'content': 'x'}, now)['title'], 'Old');
    });
  });

  test('places over the date line stay together', () {
    List<double> lons(List<double> all) => [for (final p in gatherPoints([for (final l in all) LatLng(0, l)])) p.longitude];
    expect(lons([140, -118]), [140, 242]);
    expect(lons([-118, 140]), [242, 140]);
    expect(lons([127, 2]), [127, 2]);
    expect(lons([5]), [5]);
  });

  group('the full map', () {
    final tokyo = _city('Tokyo', 'JP', lat: 35.7, lon: 139.7), la = _city('Los Angeles', 'US', lat: 34, lon: -118.2);
    Future<void> open(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      TripTiles.debugProvider = _NoTiles.new;
      addTearDown(() => TripTiles.debugProvider = null);
      Map<String, dynamic> stay(City c, String from, String to) =>
          {'city': c, 'duration': '48 hours', 'aiProvidedName': c.name, 'arrivalDate': from, 'departureDate': to};
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
          ChangeNotifierProvider<CityProvider>(create: (_) => _Cities([tokyo, la])),
          ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
        ],
        child: MaterialApp(home: TripMapScreen(
          summary: AiSummary(
            flights: [AirlineLog(airlineName: 'X', flights: [
              FlightDetail(origin: 'Unknown', destination: 'Tokyo', flightDate: '2026-05-01'),
              FlightDetail(flightNumber: 'NH6', origin: 'Tokyo', destination: 'Los Angeles', flightDate: '2026-05-03', duration: '10 hours'),
            ])],
            cars: [CarLog(origin: 'Los Angeles', destination: 'Tokyo')],
          ),
          matchedCitiesWithDetails: [
            stay(tokyo, '2026-05-01', '2026-05-03'),
            stay(la, '2026-05-03', '2026-05-05'),
            stay(tokyo, '2026-05-05', '2026-05-08'),
          ],
        )),
      ));
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }

    TripPins pins(WidgetTester tester) => tester.widget(find.byType(TripPins));

    testWidgets('fits a trip over the Pacific and counts both stays', (tester) async {
      await open(tester);
      expect(tester.takeException(), isNull);
      final camera = MapCamera.of(tester.element(find.byType(TripPins)));
      for (final s in pins(tester).spots) {
        final seen = [
          for (final turn in [-360, 0, 360]) onScreen(camera, LatLng(s.point.latitude, s.point.longitude + turn)),
        ];
        expect(seen.any((o) => o.dx > 0 && o.dx < 360 && o.dy > 0 && o.dy < 800), isTrue, reason: s.name);
      }
      expect(pins(tester).spots.map((s) => (s.name, s.weight)), [('Tokyo', 5), ('Los Angeles', 2)]);
    });

    testWidgets('plays by length, and goes on where it was paused', (tester) async {
      await open(tester);
      double flown() => pins(tester).routes.firstWhere((r) => r.icon == Icons.flight_rounded).progress;
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(flown(), closeTo(.25, .02)); // 10 hours take 20 seconds.
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump(const Duration(seconds: 3));
      expect(flown(), closeTo(.25, .02));
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.tap(find.text('2x'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(flown(), closeTo(.75, .03));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 500));
      final drive = pins(tester).routes.firstWhere((r) => r.icon == Icons.directions_car_rounded).progress;
      expect(drive, inExclusiveRange(0, 1)); // Without a date, but on the move.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('lists every ride once, a car as a car', (tester) async {
      await open(tester);
      await tester.tap(find.byIcon(Icons.route_rounded));
      await tester.pump();
      expect(find.text('Tokyo → Los Angeles'), findsOneWidget);
      expect(find.text('Unknown → Tokyo'), findsOneWidget);
      await tester.ensureVisible(find.text('Tokyo → Los Angeles'));
      await tester.pump();
      await tester.tap(find.text('Tokyo → Los Angeles'));
      await tester.pump();
      expect(pins(tester).routes.where((r) => r.selected).length, 1);
      // The one without a date is the last in the row.
      await tester.drag(find.text('Tokyo → Los Angeles'), const Offset(-600, 0));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Los Angeles → Tokyo'), findsOneWidget);
      expect(find.byIcon(Icons.directions_car), findsOneWidget);
      expect(find.byIcon(Icons.help), findsNothing);
    });
  });
}
