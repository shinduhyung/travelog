import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:jidoapp/trips/trip_shift.dart';
import 'package:jidoapp/trips/trip_timeline.dart';
import 'package:jidoapp/trips/trip_transit.dart';
import 'package:latlong2/latlong.dart';

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

City _city(String name, String iso, double lat, double lon) => City(
  name: name, country: iso, countryIsoA2: iso, continent: '', population: 1000, latitude: lat, longitude: lon,
);

final _places = PlaceIndex(
  [_city('Seoul', 'KR', 37.57, 126.98), _city('Paris', 'FR', 48.86, 2.35), _city('Versailles', 'FR', 48.8, 2.13), _city('London', 'GB', 51.5, -.12)],
  [_Land('South Korea', 'KR', 'KOR'), _Land('France', 'FR', 'FRA'), _Land('United Kingdom', 'GB', 'GBR')],
);

CitiesInCountry _stay(String land, String city, String from, String to) => CitiesInCountry(
  countryName: land, cities: [CityVisitDetail(name: city, arrivalDate: from, departureDate: to)],
);

FlightDetail _flight(String no, String a, String b, String day) =>
    FlightDetail(flightNumber: no, origin: a, destination: b, flightDate: day, sequence: 0);

AiSummary _summary({bool seoul = true}) => AiSummary(
  countries: [
    if (seoul) CountryLog(name: 'South Korea(KOR)', arrivalDate: '2026-10-01', duration: '3 days'),
    CountryLog(name: 'France(FRA)', arrivalDate: '2026-10-03', duration: '5 days'),
  ],
  cities: [
    if (seoul) _stay('South Korea(KR)', 'Seoul', '2026-10-01', '2026-10-03'),
    _stay('France(FR)', 'Paris', '2026-10-03', '2026-10-07'),
    _stay('United Kingdom(GB)', 'London', '2026-10-07', '2026-10-11'),
    if (seoul) _stay('South Korea(KR)', 'Seoul', '2026-10-12', '2026-10-12'),
  ],
  flights: [
    AirlineLog(airlineName: 'Korean Air', flights: [
      _flight('KE901', 'ICN', 'CDG', '2026-10-03'),
      _flight('KE908', 'LHR', 'ICN', '2026-10-11'),
    ]),
  ],
  trains: [
    TrainLog(origin: 'Paris', destination: 'Versailles', date: '2026-10-05', sequence: 1),
    TrainLog(origin: 'Paris', destination: 'London', date: '2026-10-07', sequence: 2),
    TrainLog(origin: 'Versailles', destination: 'Paris', date: '2026-10-05', sequence: 3),
  ],
  landmarks: [
    AiLandmarkLog(name: 'Eiffel Tower', visitDate: '2026-10-04', note: 'at sunset'),
    AiLandmarkLog(name: 'Palace of Versailles', visitDate: '2026-10-05', city: 'Versailles'),
    AiLandmarkLog(name: 'Big Ben', visitDate: '2026-10-07'),
    AiLandmarkLog(name: 'Louvre Museum', visitDate: 'Unknown'),
    AiLandmarkLog(name: 'Somewhere'),
  ],
  dayTrips: const [DayTripLog(city: 'Versailles', iso: 'FR', date: '2026-10-05')],
  dayNotes: const [TripDayNote(date: '2026-10-04', note: 'rain')],
);

TripLogEntry _entry({TripHome? home, AiSummary? summary}) =>
    TripLogEntry(id: '1', title: 't', content: 'x', date: DateTime(2026), home: home, summary: summary ?? _summary());

const _home = TripHome(city: 'Seoul', iso: 'KR', airport: 'ICN');

TripTimeline _line(TripLogEntry e) => TripTimeline.of(
  e, _places,
  cityOf: (a) => const {'ICN': 'Seoul', 'CDG': 'Paris', 'LHR': 'London'}[a],
  sightAt: (l) => l.name == 'Louvre Museum' ? const LatLng(48.861, 2.336) : null,
);

void main() {
  test('home starts and ends the trip without being a stop', () {
    final with_ = TripFacts.of(_entry(home: _home), _places), without = TripFacts.of(_entry(), _places);
    expect([for (final s in with_.stops) s.name], ['Paris', 'London']);
    expect(with_.flags, ['FR', 'GB']);
    expect(with_.start, DateTime(2026, 10, 3));
    expect(with_.end, DateTime(2026, 10, 11));
    expect([for (final s in without.stops) s.name], ['Seoul', 'Paris', 'London', 'Seoul']);
    final oneWay = TripFacts.of(_entry(home: const TripHome(city: 'Seoul', iso: 'KR', end: false)), _places);
    expect([for (final s in oneWay.stops) s.name], ['Paris', 'London', 'Seoul']);
  });

  for (final seoul in [true, false]) {
    test('every thing has its place, Seoul ${seoul ? 'written' : 'left out'}', () {
      final t = _line(_entry(home: _home, summary: _summary(seoul: seoul)));
      expect([for (final s in t.stays) s.stop.name], ['Paris', 'London']);
      final [paris, london] = t.stays;
      expect([for (final d in paris.days) d.date.day], [3, 4, 5, 6]);
      expect([for (final d in london.days) d.date.day], [7, 8, 9, 10, 11]);
      expect([for (final l in paris.arrivedBy) l.from], ['ICN']);
      expect([for (final l in london.arrivedBy) l.from], ['Paris']);
      expect([for (final l in t.leaving) l.to], ['ICN']);
      expect(t.leaving.single.index, 1);
      expect(paris.days[1].sights.single.log.note, 'at sunset');
      expect(paris.days[1].note!.note, 'rain');
      final out = paris.days[2].outings.single;
      expect([out.out.single.to, out.back.single.to], ['Versailles', 'Paris']);
      expect(out.back.single.index, 2);
      expect(out.sights.single.log.name, 'Palace of Versailles');
      expect(london.days.first.sights.single.log.name, 'Big Ben');
      expect(paris.sights.single.log.name, 'Louvre Museum');
      expect(t.looseSights.single.log.name, 'Somewhere');
      expect(t.looseLegs, isEmpty);
    });
  }

  test('without home the flights still join the stops', () {
    final t = _line(_entry());
    expect([for (final s in t.stays) s.arrivedBy.length], [0, 1, 1, 1]);
    expect(t.leaving, isEmpty);
  });

  // Daegu – Incheon – Paris – Incheon – Busan.
  AiSummary viaSeoul({bool? transit, bool dates = true, List<AiLandmarkLog> sights = const []}) {
    CitiesInCountry stay(String land, String city, String from, String to, {bool? transit}) => CitiesInCountry(countryName: land, cities: [
      CityVisitDetail(name: city, arrivalDate: dates ? from : 'Unknown', departureDate: dates ? to : 'Unknown', transit: transit),
    ]);
    FlightDetail fly(String a, String b, String day) =>
        FlightDetail(flightNumber: '$a$b', origin: a, destination: b, flightDate: dates ? day : null, sequence: 0);
    return AiSummary(
      countries: [CountryLog(name: 'South Korea(KOR)'), CountryLog(name: 'France(FRA)')],
      cities: [
        stay('South Korea(KR)', 'Seoul', '2026-10-03', '2026-10-03', transit: transit),
        stay('France(FR)', 'Paris', '2026-10-03', '2026-10-07'),
        stay('South Korea(KR)', 'Seoul', '2026-10-08', '2026-10-08', transit: transit),
      ],
      flights: [AirlineLog(airlineName: 'X', flights: [
        fly('TAE', 'ICN', '2026-10-03'), fly('ICN', 'CDG', '2026-10-03'), fly('CDG', 'ICN', '2026-10-07'), fly('ICN', 'PUS', '2026-10-08'),
      ])],
      landmarks: sights,
    );
  }

  const daegu = TripHome(city: 'Daegu', iso: 'KR', airport: 'TAE', back: TripHome(city: 'Busan', iso: 'KR', airport: 'PUS'));

  for (final dates in [true, false]) {
    test('a city on the way is kept but not visited, ${dates ? 'with' : 'without'} dates', () {
      final e = TripLogEntry.fromMap(_entry(home: daegu, summary: viaSeoul(transit: true, dates: dates)).toMap());
      final f = TripFacts.of(e, _places), t = _line(e);
      expect([for (final s in f.stops) s.name], ['Paris']);
      expect(f.flags, ['FR']);
      expect([for (final s in f.route) s.name], ['Seoul', 'Paris', 'Seoul']);
      Object step(Object o) => o is TripStop ? o.name : '${(o as TripLeg).from}-${o.to}';
      expect([for (final o in t.stays.single.way) step(o)], ['TAE-ICN', 'Seoul', 'ICN-CDG']);
      expect([for (final o in t.leavingWay) step(o)], ['CDG-ICN', 'Seoul', 'ICN-PUS']);
      expect(t.looseLegs, isEmpty);
      if (dates) expect([f.start, f.end], [DateTime(2026, 10, 3), DateTime(2026, 10, 8)]);
      // Changing the plan keeps it, and does not bring the country back.
      final built = planTrip(base: e, title: 't', start: f.start, stops: planStops(f), places: _places);
      expect([for (final c in built.summary!.countries) c.name], ['France(FRA)']);
      expect([for (final s in TripFacts.of(built, _places).route) s.transit], [true, null, true]);
      // Reading the notes again keeps the answer.
      final again = viaSeoul(dates: dates).keepingNotesOf(e.summary);
      expect([for (final g in again.cities) g.cities.single.transit], [true, null, true]);
      expect(changesItinerary(viaSeoul(dates: dates), e.summary!), isFalse);
    });
  }

  test('a likely change of planes is asked about, a seen city is not', () {
    bool near(String code, TripStop s) => code == 'ICN' && s.name == 'Seoul';
    List<String> ideas(AiSummary s, {String? home = 'KR', Set<String> known = const {}, bool port = true}) {
      final e = _entry(summary: s);
      return [for (final t in transitIdeas(e, TripFacts.of(e, _places), homeIso: home, known: known, near: port ? near : null)) '${t.name} ${t.arrival?.day}'];
    }

    expect(ideas(viaSeoul()), ['Seoul 3', 'Seoul 8']);
    // By the flights alone, wherever home is.
    expect(ideas(viaSeoul(), home: null), ['Seoul 3', 'Seoul 8']);
    expect(ideas(viaSeoul(), home: null, port: false), isEmpty);
    expect(ideas(viaSeoul(), home: null, port: false, known: {'seoul'}), ['Seoul 3', 'Seoul 8']);
    expect(ideas(viaSeoul(sights: [AiLandmarkLog(name: 'Palace', city: 'Seoul', visitDate: '2026-10-08')])), ['Seoul 3']);
    expect(ideas(viaSeoul(transit: true)), isEmpty);
    expect(ideas(viaSeoul(transit: false)), isEmpty);
    // Two nights are a visit; the day of coming home is asked about.
    expect(ideas(_summary()), ['Seoul 12']);
    expect(ideas(_summary(), home: null), isEmpty);
  });

  test('a trip of nothing but cities on the way still went there', () {
    final s = AiSummary(cities: [CitiesInCountry(countryName: 'France(FR)', cities: [CityVisitDetail(name: 'Paris', transit: true)])]);
    final f = TripFacts.of(_entry(summary: s), _places);
    expect([[for (final x in f.stops) x.name], f.flags], [['Paris'], ['FR']]);
  });

  test('a trip without dates or cities does not break', () {
    final t = _line(_entry(summary: AiSummary(
      cities: [CitiesInCountry(countryName: 'France(FR)', cities: [CityVisitDetail(name: 'Paris')])],
      landmarks: [AiLandmarkLog(name: 'Eiffel Tower', city: 'Paris')],
      flights: [AirlineLog(airlineName: 'X', flights: [FlightDetail(flightNumber: '1', origin: 'ICN', destination: 'CDG', sequence: 0)])],
    )));
    expect(t.stays.single.days, isEmpty);
    expect(t.stays.single.sights, hasLength(1));
    expect(t.stays.single.arrivedBy, hasLength(1));
    expect(_line(TripLogEntry(id: '1', title: '', content: '', date: DateTime(2026))).stays, isEmpty);
  });

  test('all of it is saved, moved, edited and read again', () {
    final e = TripLogEntry.fromMap(_entry(home: _home).toMap());
    expect([e.home!.city, e.home!.airport, e.home!.start], ['Seoul', 'ICN', true]);
    expect(e.summary!.landmarks.first.note, 'at sunset');
    expect(e.summary!.dayTrips.single.iso, 'FR');

    final later = shiftSummary(e.summary!, 2);
    expect([later.dayTrips.single.date, later.dayNotes.single.date], ['2026-10-07', '2026-10-06']);

    final items = withTripItems(e.summary!, TripItemKind.train, const []);
    expect([items.trains.length, items.dayTrips.length, items.landmarks.first.note], [0, 1, 'at sunset']);

    final facts = TripFacts.of(e, _places);
    final built = planTrip(base: e, title: 't', start: facts.start, stops: planStops(facts), places: _places);
    expect([built.home?.city, built.summary!.dayTrips.length, built.summary!.dayNotes.length], ['Seoul', 1, 1]);

    final again = AiSummary(landmarks: [AiLandmarkLog(name: 'Eiffel Tower')]).keepingNotesOf(e.summary);
    expect([again.landmarks.single.note, again.dayTrips.length, again.dayNotes.length], ['at sunset', 1, 1]);
  });
}
