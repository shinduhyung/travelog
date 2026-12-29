import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_days.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_globe.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_pins.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:jidoapp/trips/trip_shift.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_suggestions.dart';
import 'package:jidoapp/trips/trip_sync.dart';
import 'package:latlong2/latlong.dart';

final _iso = {'France': 'FRA', 'Italy': 'ITA'};

TripLogEntry _log(String id, {DateTime? at, String title = 't', AiSummary? summary}) => TripLogEntry(
  id: id, title: title, content: 'x', date: DateTime(2026), updatedAt: at, summary: summary,
);

VisitSpan _visit(String iso, String? city, DateTime a, DateTime b) => VisitSpan(iso: iso, city: city, start: a, end: b);

class _NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

City _city(String name, String iso, {int people = 1000}) => City(
  name: name, country: iso, countryIsoA2: iso, continent: '', population: people, latitude: 45, longitude: 9,
);

void main() {
  test('moving a trip preserves notes that happen to be dates', () {
    final summary = AiSummary(dayNotes: const [
      TripDayNote(date: '2028-02-28', note: '2027-12-31'),
    ]);
    final moved = shiftSummary(summary, 1).dayNotes.single;
    expect(moved.date, '2028-02-29');
    expect(moved.note, '2027-12-31');
  });

  group('reading the AI answer', () {
    const answer = '''
Countries: France(Arrival:2026-05-03, Duration: 5 days); Italy(Arrival:2026-05-07, Duration: 6 days)
Cities: Paris(FR)(Arrival:2026-05-03 14:00, Departure:2026-05-07 09:00, Duration: 91 hours); Milan(IT)(Arrival:Unknown, Departure:Unknown, Duration: Unknown); Rome(IT)(Arrival:2026-05-09, Departure:2026-05-12, Duration: 72 hours)
Landmarks: Brooklyn Bridge(Unknown); Grand Bazaar(2026-05-04); Port of Kotor(Unknown); Hotel(Unknown); Charles de Gaulle Airport(Unknown)''';

    test('keeps cities without dates and drops invented hours', () async {
      final s = await AiService().parseSummary(answer, _iso, null, keepTimes: false);
      expect([for (final g in s.cities) for (final c in g.cities) c.name], ['Paris', 'Milan', 'Rome']);
      final paris = s.cities.first.cities.first;
      expect(paris.arrivalTime, isNull);
      expect(paris.arrivalDate, '2026-05-03');
      expect(s.cities.last.cities.first.arrivalDate, 'Unknown');
    });

    test('keeps hours the traveller wrote', () async {
      final s = await AiService().parseSummary(answer, _iso, null);
      expect(s.cities.first.cities.first.arrivalTime, '14:00');
    });

    test('keeps sights named after a bridge, bazaar or port', () async {
      final s = await AiService().parseSummary(answer, _iso, null);
      expect(s.landmarks.map((l) => l.name), ['Brooklyn Bridge', 'Grand Bazaar', 'Port of Kotor']);
    });
  });

  group('log', () {
    test('survives saving with every new field', () {
      final e = TripLogEntry(
        id: '1', title: 'a', content: 'b', date: DateTime(2026, 5, 20),
        startDate: DateTime(2026, 5, 3), endDate: DateTime(2026, 5, 12),
        flags: ['FR'], photos: ['p.jpg'],
        stops: {'Paris': const TripStopNote(note: 'n', photos: ['q.jpg'])},
        analysis: TripAnalysis.pending, updatedAt: DateTime.utc(2026, 5, 21), summaryEdited: true,
      );
      final r = TripLogEntry.fromMap(e.toMap());
      expect(r.toMap(), e.toMap());
      expect(r.stops['Paris']!.photos, ['q.jpg']);
    });

    test('an old log saved without a result counts as failed', () {
      Map<String, dynamic> old(AiSummary s) =>
          TripLogEntry(id: '1', title: 'a', content: 'b', date: DateTime(2026), summary: s).toMap()..remove('extra');
      expect(TripLogEntry.fromMap(old(AiSummary())).analysis, TripAnalysis.failed);
      expect(TripLogEntry.fromMap(old(AiSummary(countries: [CountryLog(name: 'France(FRA)')]))).analysis, TripAnalysis.done);
    });
  });

  group('sync', () {
    final t1 = DateTime.utc(2026, 1, 1), t2 = DateTime.utc(2026, 1, 2);
    TripSyncPlan plan(List<TripLogEntry> local, List<TripLogEntry> remote,
            {Set<String> synced = const {}, Set<String> deleted = const {}, Set<String> unreadable = const {}}) =>
        planTripSync(local: local, remote: remote, synced: synced, deleted: deleted, unreadable: unreadable);

    test('the newer edit wins either way', () {
      final p = plan([_log('a', at: t1, title: 'old'), _log('b', at: t2, title: 'new')],
          [_log('a', at: t2, title: 'new'), _log('b', at: t1, title: 'old')]);
      expect(p.entries.map((e) => e.title), ['new', 'new']);
      expect(p.save.single.id, 'a');
      expect(p.upload.single.id, 'b');
    });
    test('a log deleted elsewhere goes; one never sent is sent', () {
      final p = plan([_log('gone'), _log('fresh')], [], synced: {'gone'});
      expect(p.deleteLocal, {'gone'});
      expect(p.upload.single.id, 'fresh');
      expect(p.entries.single.id, 'fresh');
    });
    test('a log deleted offline does not come back', () {
      final p = plan([], [_log('a')], deleted: {'a'});
      expect(p.entries, isEmpty);
      expect(p.deleteRemote, {'a'});
    });
    test('a log the server holds but we cannot read is not deleted', () {
      final p = plan([_log('a')], [], synced: {'a'}, unreadable: {'a'});
      expect(p.entries.single.id, 'a');
      expect(p.deleteLocal, isEmpty);
    });
  });

  group('suggested trips', () {
    final today = DateTime(2026, 12, 23);
    final europe = [
      _visit('FR', null, DateTime(2026, 5, 3), DateTime(2026, 5, 7)),
      _visit('FR', 'Paris', DateTime(2026, 5, 3), DateTime(2026, 5, 7)),
      _visit('IT', 'Rome', DateTime(2026, 5, 9), DateTime(2026, 5, 12)),
    ];
    final japan = _visit('JP', 'Tokyo', DateTime(2025, 2, 1), DateTime(2025, 2, 4));

    test('neighbouring visits form one trip, newest first', () {
      final trips = suggestTrips([japan, ...europe], today: today);
      expect(trips.map((t) => t.countries), [['FR', 'IT'], ['JP']]);
      expect(trips.first.end, DateTime(2026, 5, 12));
    });
    test('future, logged and hidden trips are left out', () {
      final next = _visit('ES', null, DateTime(2027, 1, 5), DateTime(2027, 1, 9));
      final logged = TripFacts(start: DateTime(2026, 5, 4), end: DateTime(2026, 5, 6), flags: ['FR'], stops: [], km: 0);
      final hidden = suggestTrips([japan], today: today).single.key;
      expect(suggestTrips([next, japan, ...europe], today: today, taken: [logged], hidden: {hidden}), isEmpty);
    });
    test('a trip keeps its dates, cities and flights without the AI', () {
      final trip = suggestTrips(europe, today: today).single;
      final e = tripFromVisits(trip, title: 'x', places: PlaceIndex([], []), flights: [
        FlightLog(flightNumber: 'AF1', times: 1, date: '2026-05-02', departureIata: 'ICN', arrivalIata: 'CDG'),
        FlightLog(flightNumber: 'AF2', times: 1, date: '2026-08-02', departureIata: 'ICN', arrivalIata: 'CDG'),
      ]);
      expect(e.fromVisits, isTrue);
      expect(e.startDate, DateTime(2026, 5, 3));
      expect(e.summary!.flights.single.flights.single.flightNumber, 'AF1');
    });
  });

  test('places are found by the names people write', () {
    final m = PlaceMatcher<(String, String)>(
      [('Louvre Abu Dhabi', 'ARE'), ('Louvre Museum', 'FRA'), ('Colosseum', 'ITA'), ('Milan Cathedral', 'ITA'), ('São Paulo Museum of Art', 'BRA')],
      name: (p) => p.$1, countries: (p) => [p.$2],
    );
    expect(m.find('the Louvre', {'FRA'})?.$1, 'Louvre Museum');
    expect(m.find('Louvre', {'ESP'}), isNull);
    expect(m.find('cathedral', {'ITA'}), isNull);
    expect(m.find('Sao Paulo Museum of Art', {})?.$2, 'BRA');
  });

  test('the last day is the departure, not the last arrival', () {
    final s = AiSummary(cities: [
      CitiesInCountry(countryName: 'Italy(IT)', cities: []),
    ]);
    expect(TripFacts.of(_log('a', summary: s), PlaceIndex([], [])).start, isNull);
    final trip = tripFromVisits(
      TripSuggestion(DateTime(2026, 5, 9), DateTime(2026, 5, 12), [_visit('IT', 'Rome', DateTime(2026, 5, 9), DateTime(2026, 5, 12))]),
      title: 'x', places: PlaceIndex([], []),
    );
    final f = TripFacts.of(trip, PlaceIndex([], []));
    expect((f.end, f.days), (DateTime(2026, 5, 12), 4));
  });

  test('a route over the Pacific stays short', () {
    final r = unwrapRoute([const LatLng(35, 140), const LatLng(21, -158), const LatLng(37, -122)]);
    expect(r.map((p) => p.longitude), [140, 202, 238]);
  });

  test('dates do not repeat the year', () async {
    await initializeDateFormatting();
    expect(tripDates(DateTime(2026, 5, 3), DateTime(2026, 5, 12)), 'May 3 – May 12, 2026');
    expect(tripDates(DateTime(2026, 5, 3), null), 'May 3, 2026');
  });

  testWidgets('map and globe draw without a network', (tester) async {
    TripTiles.debugProvider = _NoTiles.new;
    addTearDown(() => TripTiles.debugProvider = null);
    const stops = [
      TripStop(name: 'Tokyo', iso: 'JP', point: LatLng(35.7, 139.7)),
      TripStop(name: 'Honolulu', iso: 'US', point: LatLng(21.3, -157.8)),
    ];
    await tester.pumpWidget(const MaterialApp(
      home: Column(children: [
        SizedBox(height: 260, child: TripMap(stops: stops)),
        TripGlobe(size: 260, spin: false, routes: [[LatLng(35.7, 139.7), LatLng(21.3, -157.8)]]),
      ]),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tokyo'), findsOneWidget);
    expect(find.text('Honolulu'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pictures on the map never cover each other', (tester) async {
    TripTiles.debugProvider = _NoTiles.new;
    addTearDown(() => TripTiles.debugProvider = null);
    // Twenty places close together, more than there is room for.
    final stops = [
      for (var i = 0; i < 20; i++)
        TripStop(name: 'Town $i', iso: 'IT', point: LatLng(43 + (i % 5) * .7, 9 + (i ~/ 5) * .9 + i * .05)),
    ];
    await tester.pumpWidget(MaterialApp(home: TripMap(stops: stops, padding: const EdgeInsets.all(80))));
    await tester.pump(const Duration(seconds: 1));
    final cards = [for (final e in find.byType(PinPicture).evaluate()) tester.getRect(find.byWidget(e.widget))];
    expect(cards.length, greaterThan(5));
    for (var i = 0; i < cards.length; i++) {
      for (var j = i + 1; j < cards.length; j++) {
        expect(cards[i].overlaps(cards[j]), isFalse, reason: '$i and $j');
      }
    }
    expect(tester.takeException(), isNull);
  });

  group('trip builder', () {
    final places = PlaceIndex(
      [_city('Paris', 'FR'), _city('Milan', 'IT'), _city('Rome', 'IT')],
      [_Land('France', 'FR', 'FRA'), _Land('Italy', 'IT', 'ITA')],
    );
    List<PlanStop> stops() => [
      PlanStop(name: 'Paris', iso: 'FR', nights: 4),
      PlanStop(name: 'Milan', iso: 'IT', nights: 2),
      PlanStop(name: 'Paris', iso: 'FR', nights: 1),
    ];

    test('cities and nights make a whole trip', () {
      final trip = planTrip(title: 'x', start: DateTime(2026, 5, 3), stops: stops(), places: places);
      final f = TripFacts.of(trip, places);
      expect(f.stops.map((s) => (s.name, s.iso, s.nights)), [('Paris', 'FR', 4), ('Milan', 'IT', 2), ('Paris', 'FR', 1)]);
      expect((f.start, f.end, f.days), (DateTime(2026, 5, 3), DateTime(2026, 5, 10), 8));
      expect(f.flags, ['FR', 'IT']);
      expect(TripLogEntry.fromMap(trip.toMap()).summary!.cities.length, 3);
      expect(trip.analysis, TripAnalysis.done);
    });

    test('works without dates', () {
      final trip = planTrip(title: 'x', start: null, stops: stops(), places: places);
      final f = TripFacts.of(trip, places);
      expect((f.start, f.days), (null, null));
      expect(f.stops.map((s) => s.name), ['Paris', 'Milan', 'Paris']);
      expect(f.stops.first.arrival, isNull);
    });

    test('opening and saving changes nothing', () {
      final trip = planTrip(title: 'x', start: DateTime(2026, 5, 3), stops: stops(), places: places)
          .copyWith(startDate: () => DateTime(2026, 5, 2), endDate: () => DateTime(2026, 5, 11));
      final f = TripFacts.of(trip, places);
      final again = planTrip(base: trip, title: 'x', start: f.stops.first.arrival, stops: planStops(f), places: places);
      expect((again.startDate, again.endDate), (trip.startDate, trip.endDate));
      expect(TripFacts.of(again, places).stops.map((s) => (s.name, s.arrival)), f.stops.map((s) => (s.name, s.arrival)));
    });

    test('notes, sights and rides stay when the route changes', () {
      final trip = _log('a', summary: AiSummary(
        landmarks: [AiLandmarkLog(name: 'Louvre Museum')],
        trains: [TrainLog(trainCompany: 'SNCF', origin: 'Paris', destination: 'Milan', date: '2026-05-07')],
      )).copyWith(stops: {'Paris': const TripStopNote(note: 'n')});
      final next = planTrip(base: trip, title: 'y', start: null, stops: stops(), places: places);
      expect(next.stops['Paris']!.note, 'n');
      expect(next.summary!.landmarks.single.name, 'Louvre Museum');
      final f = TripFacts.of(next, places);
      expect(legBetween(tripLegs(next.summary), f.stops[0], f.stops[1])?.kind, TripLegKind.train);
      expect(legBetween(tripLegs(next.summary), f.stops[1], f.stops[2]), isNull);
    });

    test('dates, flags and countries that were set by hand survive', () {
      AiSummary undated() => AiSummary(
        countries: [CountryLog(name: 'France(FRA)'), CountryLog(name: 'Italy(ITA)')],
        cities: [CitiesInCountry(countryName: 'France(FR)', cities: [CityVisitDetail(name: 'Paris')])],
      );
      final trip = _log('a', summary: undated()).copyWith(
        startDate: () => DateTime(2026, 5, 1), endDate: () => DateTime(2026, 5, 20), flags: () => ['FR', 'JP'],
      );
      final next = planTrip(base: trip, title: 'x', start: DateTime(2026, 6, 1), places: places,
          stops: [PlanStop(name: 'Paris', iso: 'FR', nights: 3)]);
      expect((next.startDate, next.endDate), (DateTime(2026, 6, 1), DateTime(2026, 6, 20)));
      expect(next.flags, ['FR', 'JP']);
      expect(next.summary!.countries.map((c) => c.name), ['France(FRA)', 'Italy(ITA)']);
    });

    test('cities that share a name keep their own place', () {
      final twins = PlaceIndex([_city('Portland', 'US', people: 9000), _city('Portland(1)', 'US')], []);
      final trip = planTrip(title: 'x', start: null, places: twins,
          stops: [PlanStop(name: 'Portland(1)', iso: 'US')]);
      final stop = TripFacts.of(trip, twins).stops.single;
      expect((stop.name, stop.point != null), ('Portland(1)', true));
      expect(placeName(stop.name), 'Portland');
    });

    test('a trip can be moved with all its days', () {
      final trip = planTrip(title: 'x', start: DateTime(2026, 10, 30), stops: stops(), places: places);
      final moved = shiftSummary(trip.summary!, 31).toMap();
      final want = planTrip(title: 'x', start: DateTime(2026, 11, 30), stops: stops(), places: places);
      expect(moved, want.summary!.toMap());
    });

    test('search knows accents, translations and size', () {
      final all = [_city('San José', 'CR'), _city('Paris', 'US', people: 10), _city('Paris', 'FR', people: 2000000)];
      expect(searchCities(all, 'pari', (s) => s).first.countryIsoA2, 'FR');
      expect(searchCities(all, 'san jose', (s) => s).single.name, 'San José');
      expect(searchCities(all, '파리', (s) => s == 'Paris' ? '파리' : s).length, 2);
      expect(searchCities(all, ' ', (s) => s), isEmpty);
    });
  });

  test('a detail can be added, changed and taken out without touching the rest', () {
    final trip = AiSummary(
      cities: [
        CitiesInCountry(countryName: 'France(FR)', cities: [CityVisitDetail(name: 'Paris', arrivalDate: '2026-05-03', departureDate: '2026-05-07', memo: 'keep')]),
      ],
      flights: [
        AirlineLog(airlineName: 'Air France', flights: [FlightDetail(flightNumber: 'AF267', origin: 'ICN', destination: 'CDG', departureTime: '09:15', sequence: 3)]),
      ],
      startLocation: 'Seoul',
    );
    for (final kind in TripItemKind.values) {
      expect(withTripItems(trip, kind, tripItems(trip, kind)).toMap(), trip.toMap(), reason: kind.key);
      final one = TripItem(kind, {...newTripItem(kind).data, for (final f in ['name', 'iataCode', 'origin', 'destination']) if (newTripItem(kind).data.containsKey(f) || f == 'name') f: 'Rome'});
      final more = withTripItems(trip, kind, putTripItem(tripItems(trip, kind), one));
      expect(tripItems(more, kind).length, tripItems(trip, kind).length + 1, reason: kind.key);
      expect(more.startLocation, 'Seoul');
    }
    final flights = tripItems(trip, TripItemKind.flight);
    final moved = withTripItems(trip, TripItemKind.flight, putTripItem(flights, TripItem(TripItemKind.flight, {...flights.single.data, 'airlineName': 'Korean Air'}), 0));
    expect(moved.flights.single.airlineName, 'Korean Air');
    expect(moved.flights.single.flights.single.departureTime, '09:15');
    expect(moved.cities.single.cities.single.memo, 'keep');
    final next = putTripItem(flights, newTripItem(TripItemKind.flight)).last;
    expect(next.data['sequence'], 4);
  });

  test('lengths are read in every form they were saved in', () {
    expect([for (final t in ['2 hours 5 min', '2h5m', '90 min', '3 hours', '2d 1h', '3 days', 'Unknown', null]) readLength(t)],
        [125, 125, 90, 180, 2940, 4320, null, null]);
    expect(writeLength(2, 5), '2 hours 5 min');
    expect(writeLength(0, 0), null);
  });

  test('an itinerary keeps its days, and the pictures that were picked', () {
    const text = '📅 2026-05-03 (Sun)\n\n🌊 Dinner by the water\n---\n🎨 Louvre museum\n📅 2026-05-04 (Mon)\nbusy streets';
    final days = readDays(text);
    expect([for (final d in days) d.date!.day], [3, 4]);
    expect([for (final a in days.first.activities) '${a.emoji} ${a.text}'], ['🌊 Dinner by the water', '🏛️ Louvre museum']);
    expect(days.last.activities.single.emoji, '📍', reason: 'busy is no bus');
    expect(writeDays(readDays(writeDays(days))), writeDays(days));
    expect(readDays('Just a walk').single.date, null);
    expect(readDays(writeDays(readDays('Just a walk'))).single.activities.single.text, 'Just a walk');
    expect(readDays('\n'), isEmpty);
  });
}
