import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_suggestions.dart';

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

City _city(String name, String country, String iso, double lat, double lon) => City(
  name: name, country: country, countryIsoA2: iso, continent: '', population: 1000, latitude: lat, longitude: lon,
);

Landmark _sight(String name, String iso, double lat, double lon, List<VisitDate> visits) =>
    Landmark(name: name, latitude: lat, longitude: lon, city: '', countriesIsoA3: [iso], attributes: const [],
        global_rank: 0, local_rank: 0, attribute_rank: 0, visitDates: visits);

VisitDate _on(int y, int m, int d, {String? memo}) => VisitDate(year: y, month: m, day: d, memo: memo);

void main() {
  setUpAll(initializeDateFormatting);

  final places = PlaceIndex(
    [
      _city('Paris', 'France', 'FR', 48.86, 2.35),
      _city('Rome', 'Italy', 'IT', 41.9, 12.5),
      _city('Madrid', 'Spain', 'ES', 40.42, -3.7),
      _city('Seoul', 'South Korea', 'KR', 37.57, 126.98),
    ],
    [_Land('France', 'FR', 'FRA'), _Land('Italy', 'IT', 'ITA'), _Land('Spain', 'ES', 'ESP'), _Land('South Korea', 'KR', 'KOR')],
  );
  CityVisitDetail stay(String name, String from, String to) => CityVisitDetail(name: name, arrivalDate: from, departureDate: to);
  final log = TripLogEntry(
    id: 'log', title: 'Spring', content: '', date: DateTime(2026, 6),
    generatedItinerary: 'Day 2\nLouvre',
    summary: AiSummary(cities: [
      CitiesInCountry(countryName: 'France(FR)', cities: [stay('Paris', '2026-05-03', '2026-05-06')]),
      CitiesInCountry(countryName: 'Italy(IT)', cities: [stay('Rome', '2026-05-06', '2026-05-09')]),
    ]),
  );
  VisitSpan visit(String iso, String? city, DateTime a, DateTime b) => VisitSpan(iso: iso, city: city, start: a, end: b);

  test('a trip log covers its days and says where one was', () {
    final book = CalendarBook.build(places: places, logs: [log], home: 'KR');
    expect(book.trips.single.days, 7);
    expect(book.day(DateTime(2026, 5, 4))!.stay!.stop.name, 'Paris');
    expect(book.day(DateTime(2026, 5, 6))!.stay!.stop.name, 'Rome');
    expect(book.day(DateTime(2026, 5, 4))!.items.single.note, contains('Louvre'));
    expect(book.day(DateTime(2026, 5, 10)), isNull);
    final f = book.figures(2026, today: DateTime(2026, 12));
    expect([f.days, f.countries, f.cities.length, f.trips], [7, {'FR': 3, 'IT': 4}, 2, 1]);
  });

  test('visits a log already tells about make no second trip, others do', () {
    final book = CalendarBook.build(places: places, logs: [log], visits: [
      visit('FR', 'Paris', DateTime(2026, 5, 3), DateTime(2026, 5, 6)),
      visit('ES', 'Madrid', DateTime(2026, 9, 3), DateTime(2026, 9, 6)),
    ]);
    expect([for (final t in book.trips) t.found != null], [false, true]);
    expect(book.awayOn(DateTime(2026, 9, 4)), 'ES');
  });

  test('a day at home is no day away', () {
    final book = CalendarBook.build(places: places, home: 'KR', visits: [
      visit('KR', 'Seoul', DateTime(2026, 3, 1), DateTime(2026, 3, 2)),
    ]);
    expect(book.trips, hasLength(1));
    expect(book.figures(2026, today: DateTime(2026, 12)).days, 0);
  });

  test('places ticked off at once are not visits of that day but find their trip', () {
    final louvre = _sight('Louvre', 'FRA', 48.861, 2.336, [_on(2026, 11, 2)]);
    final book = CalendarBook.build(places: places, logs: [log], landmarks: [
      louvre,
      _sight('Prado', 'ESP', 40.41, -3.69, [_on(2026, 11, 2)]),
      _sight('Colosseum', 'ITA', 41.89, 12.49, [_on(2026, 5, 7)]),
      _sight('Trevi', 'ITA', 41.9, 12.483, [_on(2026, 11, 2, memo: 'Back again')]),
    ]);
    expect([for (final i in book.day(DateTime(2026, 11, 2))!.items) i.title], ['Trevi']);
    expect(book.day(DateTime(2026, 5, 7))!.items.single.title, 'Colosseum');
    expect(book.ticked, {20261102: 2});
    expect((book.matches.single.place, book.matches.single.day), (louvre, DateTime(2026, 5, 3)));
  });

  test('a place ticked off before the trip is not moved onto it', () {
    final book = CalendarBook.build(places: places, logs: [log], landmarks: [
      _sight('Louvre', 'FRA', 48.861, 2.336, [_on(2025, 1, 2)]),
      _sight('Prado', 'ESP', 40.41, -3.69, [_on(2025, 1, 2)]),
    ]);
    expect(book.matches, isEmpty);
  });

  test('a day the user vouches for shows all its places, wherever they are', () {
    final sights = [
      for (var i = 0; i < 12; i++) _sight('$i', i.isEven ? 'ESP' : 'JPN', 40, i * 11.0, [_on(2026, 5, 4)]),
    ];
    CalendarBook book(Set<int> trusted) =>
        CalendarBook.build(places: places, logs: [log], landmarks: sights, trusted: trusted, hidden: {CalKind.plan});
    int shown(CalendarBook b) => b.day(DateTime(2026, 5, 4))!.items.where((i) => i.kind == CalKind.landmark).length;
    expect(shown(book({20260504})), 12);
    expect(shown(book({})), lessThan(4));
  });

  test('a place just over the border of the trip belongs to it', () {
    final book = CalendarBook.build(places: places, logs: [log], landmarks: [
      _sight('St. Peter', 'VAT', 41.902, 12.453, [_on(2026, 5, 7)]),
    ]);
    expect(book.day(DateTime(2026, 5, 7))!.items, hasLength(1));
  });

  test('a single place on an ordinary day stays, with or without a home', () {
    for (final home in [null, 'KR']) {
      final book = CalendarBook.build(places: places, home: home, landmarks: [
        _sight('Palace', 'KOR', 37.58, 126.97, [_on(2026, 2, 2)]),
      ]);
      expect(book.day(DateTime(2026, 2, 2))!.items, hasLength(1));
    }
  });

  test('hidden sorts are left out', () {
    final book = CalendarBook.build(places: places, logs: [log], hidden: {CalKind.trip, CalKind.landmark}, landmarks: [
      _sight('Palace', 'KOR', 37.58, 126.97, [_on(2026, 2, 2)]),
    ]);
    expect(book.days, isEmpty);
  });

  test('an airport of a flight is not listed twice', () {
    final book = CalendarBook.build(places: places, flights: [
      FlightLog(flightNumber: 'AF267', date: '2026-05-03', departureIata: 'ICN', arrivalIata: 'CDG', scheduledDepartureTime: '9:05 AM'),
    ], airports: {
      'CDG': [AirportVisitEntry(year: 2026, month: 5, day: 3), AirportVisitEntry(year: 2026)],
      'DOH': [AirportVisitEntry(year: 2026, month: 5, day: 3)],
    });
    final items = book.day(DateTime(2026, 5, 3))!.items;
    expect([for (final i in items) i.title], ['AF267', 'DOH']);
    expect(items.first.time, '09:05');
  });

  test('yearly notes come back, leap days only in leap years; long ones make a ribbon', () {
    const born = CalendarMemoModel(id: 'a', date: '2024-02-29', title: 'Birthday', content: '', yearly: true, countdown: true);
    const week = CalendarMemoModel(id: 'b', date: '2026-07-30', endDate: '2026-08-02', title: 'Camp', content: '');
    final book = CalendarBook.build(places: places, memos: const [born, week], untilYear: 2032);
    expect([for (final d in book.days.values) if (d.items.any((i) => i.source == born)) d.date.year], [2024, 2028, 2032]);
    expect(book.trips.single.days, 4);
    expect(book.next(DateTime(2026, 1, 1))!.day, DateTime(2028, 2, 29));
    expect(book.onThisDay(DateTime(2028, 2, 29)), isEmpty);
  });

  test('broken dates and wrong years do no harm', () {
    final book = CalendarBook.build(places: places, memos: const [
      CalendarMemoModel(id: 'a', date: 'soon', content: 'x'),
      CalendarMemoModel(id: 'b', date: '0026-05-01', content: 'x'),
      CalendarMemoModel(id: 'c', date: '2026-05-01', endDate: '2926-05-01', content: 'x'),
      CalendarMemoModel(id: 'd', date: '2026-06-01', endDate: '2020-05-01', content: 'x'),
    ], landmarks: [_sight('X', 'KOR', 0, 0, [_on(2026, 2, 31), VisitDate(year: 2026)])]);
    expect(book.trips.single.days, 401);
    expect(book.day(DateTime(2026, 6))!.items, hasLength(1));
  });

  test('the grid has whole weeks for every start of the week', () {
    for (var start = 1; start <= 7; start++) {
      for (var m = 1; m <= 12; m++) {
        final grid = monthGrid(DateTime(2026, m), start);
        expect(grid.length % 7, 0);
        expect(grid.first.weekday, start);
        expect(grid.where((d) => d.month == m).length, DateTime(2026, m + 1, 0).day);
        expect({for (final d in grid) dayId(d)}, hasLength(grid.length));
      }
    }
    expect(weekNumber(DateTime(2027, 1, 1)), 53);
    expect(weekNumber(DateTime(2026, 1, 1)), 1);
  });

  test('trips at the same time get their own lines', () {
    CalTrip trip(int a, int b) => CalTrip(id: '$a', title: '', start: DateTime(2026, 5, a), end: DateTime(2026, 5, b));
    final trips = [trip(1, 5), trip(3, 8), trip(6, 7), trip(9, 9)];
    expect(tripLanes(trips).values, [0, 1, 0, 0]);
  });

  test('settings, marks and notes survive saving; unknown values fall back', () {
    final look = CalendarLook(
      skin: 'midnight', accent: 0xFF123456, view: CalView.year, cells: CalCells.flags, shape: CalShape.circle, weekStart: 6,
      cover: false, ribbons: false, flags: false, stickers: false, weekNumbers: true, memories: false,
      hidden: const {CalKind.flight}, tags: const [CalTag('x', 'Mine', '🐶', Color(0xFF010203))],
    );
    expect(CalendarLook.fromJson(look.toJson()).toJson(), look.toJson());
    final odd = CalendarLook.fromJson({'skin': 'later', 'view': 'decade', 'weekStart': 99, 'hidden': ['tides'], 'tags': [3]});
    expect([odd.view, odd.weekStart, odd.hidden, odd.colors.id], [CalView.month, 0, <CalKind>{}, 'clean']);
    const mark = CalMark(sticker: '🎄', color: 5, cover: 'a.jpg');
    expect(CalMark.fromJson(mark.toJson()).toJson(), mark.toJson());

    // A note saved by an older version of the app.
    final old = CalendarMemoModel.fromJson(const {'id': 'a', 'date': '2026-05-01', 'title': null, 'content': 'x', 'imageUrl': 'one.jpg'});
    expect(old.allPhotos, ['one.jpg']);
    final more = old.withPhotos(['one.jpg', 'two.jpg']);
    expect(CalendarMemoModel.fromJson(more.toJson()).allPhotos, ['one.jpg', 'two.jpg']);
    expect(old.withPhotos([]).toJson()['imageUrl'], isNull);
  });

  test('times are read in every form they are saved in', () {
    expect([for (final t in ['09:05', '9:05 pm', '2026-05-03 21:50:00', '12:10 AM', 'late', null, '25:00']) clock(t)],
        ['09:05', '21:05', '21:50', '00:10', null, null, null]);
  });
}
