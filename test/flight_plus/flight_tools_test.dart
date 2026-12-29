import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/flight_plus/flight_row.dart';
import 'package:jidoapp/flight_plus/flight_import.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/distance_cards.dart';
import 'package:jidoapp/flight_plus/overflight.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flight_plus_fakes.dart';

final _ports = {for (final a in fakeAirports) a.iataCode: a};
LoggedFlight f(FlightLog l) => LoggedFlight(l, _ports);

FlightImporter importer() => FlightImporter(
  airports: fakeAirports,
  airlines: [
    Airline(name: 'Korean Air', code: 'KE', code3: 'KAL'),
    Airline(name: 'Air France', code: 'AF', code3: 'AFR'),
  ],
);

void main() {
  test('invalid CSV rows cannot combine into a flight through mail parsing', () {
    final i = importer();
    expect(i.read('Flight,Date,From,To\nKE901,2026-01-01,ICN,\n,,,CDG', []), isEmpty);
    expect(i.skipped, 2);
  });

  test('unnumbered flights from the same airport can have different destinations', () {
    final i = importer();
    final first = i.read('Date,From,To\n2026-01-01,ICN,CDG', []).single.log;
    final next = i.read('\nDate;From;To\n2026-01-01;ICN;LAX\n2026-01-01;ICN;CDG', [first]);
    expect(next.map((f) => f.duplicate), [false, true]);
  });

  test('laps and the way to the Moon', () {
    expect(lapsOf(0), (done: 0, share: 0.0, left: 40075));
    expect(lapsOf(36818).left, 3257);
    expect(lapsOf(40075), (done: 1, share: 0.0, left: 40075));
    expect(lapsOf(95325).done, 2);
    expect(lapsOf(95325).left, 24900);
    expect(moonLeg(36818).left, 347582);
    expect(moonLeg(384399).back, isFalse);
    expect(moonLeg(384400), (back: true, share: 0.0, left: 384400));
    expect(moonLeg(500000).left, 268800);
    expect(moonLeg(384400 * 2 + 1).back, isFalse);
  });

  test('terminal names', () {
    expect([for (final t in ['2', 'T2', 't 2E', 'Terminal 1', 'Main', 'T', null]) terminalName(t)],
        ['2', '2', '2E', '1', 'MAIN', 'T', '']);
  });

  test('jet lag takes the shorter way round', () {
    expect(jetLagDays(const Duration(hours: -16)), 8);
    expect(jetLagDays(const Duration(hours: -8)), 6);
    expect(jetLagDays(const Duration(hours: 8)), 8);
    expect(jetLagDays(const Duration(hours: 17)), 5);
  });

  test('history counts only flights before this one', () {
    final logs = sampleLogs();
    final past = FlightHistory.of(f(logs[3]), logs, _ports, fakeNow);
    // KE 1203, 1240 and 902 came before KE 017; KE 018 came after.
    expect(past.airline.flights, 3);
    expect(past.route.flights, 0);
    expect(FlightHistory.of(f(logs[0]), logs, _ports, fakeNow).airline.flights, 5);
  });

  test('memory of an earlier year, also across New Year', () {
    final ports = {for (final a in fakeAirports) a.iataCode: a};
    LoggedFlight on(String date) => LoggedFlight(flight(date, 'KE 1', 'Korean Air', 'ICN', 'HKG', date), ports);
    final past = [on('2026-12-23'), on('2024-12-26'), on('2023-12-24'), on('2022-01-01')];
    final hit = memoryOf(past, DateTime(2026, 12, 24))!;
    expect((hit.flight.log.date, hit.years), ('2023-12-24', 3));
    final newYear = memoryOf(past.sublist(3), DateTime(2026, 12, 30))!;
    expect(newYear.years, 5);
    expect(memoryOf([on('2026-12-23')], DateTime(2026, 12, 24)), isNull);
  });

  test('leave plan counts back from departure', () {
    final plan = leavePlan(f(sampleLogs().first), const FlightExtra(travelMinutes: 70));
    // 12:05 Seoul with a 20 minute delay is 03:25 UTC.
    expect(plan.last.at, DateTime.utc(2026, 12, 24, 3, 25));
    expect(plan.first.at, DateTime.utc(2026, 12, 23, 23, 15));
    for (var i = 1; i < plan.length; i++) {
      expect(plan[i].at.isBefore(plan[i - 1].at), isFalse);
    }
    expect(leavePlan(f(flight('a', 'KE 1', 'K', 'ICN', 'CDG', '2026-12-24')), const FlightExtra()), isEmpty);
  });

  test('Paris connection into Schengen', () {
    final logs = sampleLogs();
    final c = Connection.between(f(logs[0]), f(logs[1]))!;
    expect(c.layover, const Duration(minutes: 80));
    expect(c.steps, contains(ConnectionStep.passport));
    expect(c.steps, contains(ConnectionStep.bags)); // different airlines
    expect(c.verdict, ConnectionVerdict.tight);
    expect(Connection.between(f(logs[1]), f(logs[0])), isNull);
    expect(Connection.between(f(logs[1]), f(logs[2])), isNull); // ten days
  });

  test('airside transit needs no passport control, the US always does', () {
    final a = flight('a', 'EK 323', 'Emirates', 'ICN', 'DXB', '2026-03-04', dep: '23:55', arr: '04:25');
    final b = flight('b', 'EK 73', 'Emirates', 'DXB', 'CDG', '2026-03-05', dep: '08:20', arr: '12:30');
    final airside = Connection.between(f(a), f(b))!;
    expect(airside.entersCountry, isFalse);
    expect(airside.verdict, ConnectionVerdict.relaxed);
    final c = flight('c', 'KE 17', 'Korean Air', 'ICN', 'LAX', '2026-03-04', dep: '14:30', arr: '09:40');
    final d = flight('d', 'KE 18', 'Korean Air', 'LAX', 'SYD', '2026-03-04', dep: '12:30', arr: '21:00');
    expect(Connection.between(f(c), f(d))!.entersCountry, isTrue);
  });

  test('calendar file', () {
    final ics = icsOf([f(sampleLogs().first)], (_) => const FlightExtra(seat: '7A'), now: fakeNow);
    expect(ics, contains('DTSTART:20261224T030500Z'));
    expect(ics, contains('DTEND:20261224T173000Z'));
    expect(ics, contains('TRIGGER:-PT1440M'));
    expect(ics, contains('Seat 7A'));
    for (final line in ics.split('\r\n')) {
      expect(line.runes.length, lessThanOrEqualTo(75));
    }
  });

  test('countries below a route', () {
    final world = FakeCountries().allCountries;
    expect(countryAt(world, 48.8, 2.3)?.isoA2, 'FR');
    expect(countryAt(world, 30, -40), isNull);
    final under = overflights(_ports['ICN']!, _ports['CDG']!, world).map((o) => o.country.isoA2).toList();
    expect(under, containsAll(['CN', 'RU', 'FR']));
    expect(under.last, 'FR');
  });

  test('a damaged entry does not erase later seats on the next save', () async {
    final logs = sampleLogs();
    SharedPreferences.setMockInitialValues({
      'flight_plus_extras': '{"broken":{"travel":"bad"},"${flightKey(logs.first)}":{"seat":"7A"}}',
    });
    final extras = FlightExtras.instance..reset();
    await extras.save(logs.last, const FlightExtra(seat: '3A'));
    extras.reset();
    await extras.load();
    expect(extras.of(logs.first).seat, '7A');
    expect(extras.of(logs.last).seat, '3A');
  });

  test('extras are kept', () async {
    SharedPreferences.setMockInitialValues({});
    FlightExtras.instance.reset();
    final log = sampleLogs().first;
    await FlightExtras.instance.save(log, const FlightExtra(seat: '12A', travelMinutes: 40));
    FlightExtras.instance.reset();
    await FlightExtras.instance.load();
    expect(FlightExtras.instance.of(log).seat, '12A');
    expect(FlightExtras.instance.of(log).travelMinutes, 40);
  });

  test('Flighty export', () {
    const csv = 'Date,Airline,Flight,From,To,Dep Terminal,Dep Gate,Arr Terminal,Arr Gate,Canceled,Diverted To,Gate Departure (Scheduled),Gate Departure (Actual),Gate Arrival (Scheduled),Aircraft Type Name,Tail Number,PNR,Seat,Cabin Class,Notes\n'
        '2026-10-02,KAL,17,ICN,LAX,2,248,B,133,false,,2026-10-02T14:30,2026-10-02T15:10,2026-10-02T09:40,Airbus A380-800,HL7611,ABC123,3a,FIRST,"Nice, long"\n'
        '2026-13-02,KAL,17,ICN,LAX\n';
    final i = importer();
    final got = i.read(csv, sampleLogs());
    expect(got, hasLength(1));
    expect(i.skipped, 1);
    final log = got.single.log;
    expect(log.flightNumber, 'KE 17');
    expect(log.airlineName, 'Korean Air');
    expect(log.scheduledDepartureTime, '14:30');
    expect(log.scheduledArrivalTime, '09:40');
    expect(log.delay, '40m');
    expect(log.seatClass, 'First');
    expect(log.memo, 'Nice, long');
    expect(got.single.extra.seat, '3A');
    expect(got.single.extra.tail, 'HL7611');
    expect(got.single.duplicate, isTrue); // same day and route as p1
  });

  test('flightradar24 export', () {
    const csv = '"Date","Flight number","From","To","Dep time","Arr time","Duration","Airline","Aircraft","Registration","Seat number","Flight class"\n'
        '"2023-05-01","AF267","Seoul / Incheon (ICN/RKSI)","Paris / Charles de Gaulle (CDG/LFPG)","09:20:00","17:00:00","14:40:00","Air France (AF/AFR)","Boeing 777-300ER (B77W)","F-GZNA","30K","1"\n';
    final log = importer().read(csv, const []).single.log;
    expect(log.flightNumber, 'AF 267');
    expect(log.departureIata, 'ICN');
    expect(log.arrivalIata, 'CDG');
    expect(log.aircraft, 'Boeing 777-300ER');
    expect(log.duration, '14h 40m');
    expect(log.seatClass, 'Economy');
  });

  test('booking mail with two flights', () {
    const mail = 'Booking reference: QX7RTP\n\nThu 24 Dec 2026\nKE901  Seoul ICN 12:05  Paris CDG 6:30 PM\nBusiness  Seat 7A\n\n'
        'Sun, January 3, 2027\nKE 902 Paris (CDG) 21:00 - Seoul (ICN) 16:55 +1\n';
    final got = importer().read(mail, const []);
    expect(got.map((g) => g.log.date), ['2026-12-24', '2027-01-03']);
    expect(got.first.log.scheduledArrivalTime, '18:30');
    expect(got.first.log.seatClass, 'Business');
    expect(got.first.extra.seat, '7A');
    expect(got.last.extra.booking, 'QX7RTP');
  });

  test('booking mail with dates below the flights', () {
    const mail = 'KE 901\nICN to CDG\n24 Dec 2026 12:05\n\nKE 902\nCDG to ICN\n3 Jan 2027 21:00\n';
    final got = importer().read(mail, const []);
    expect(got.map((g) => g.log.date), ['2026-12-24', '2027-01-03']);
  });

  test('boarding pass day 366 stays in a leap year and keeps the suffix', () {
    const code = 'M1LEE/AHN             EABC123 ICNCDGKE 0901A366J007A0025 100';
    final log = importer().read(code, const []).single.log;
    expect(log.flightNumber, 'KE 901A');
    expect(log.date, endsWith('-12-31'));
    expect(DateTime.utc(DateTime.parse(log.date).year, 2, 29).day, 29);
  });

  test('boarding pass code', () {
    const code = 'M1LEE/AHN             EABC123 ICNCDGKE 0901 358J007A0025 100';
    final got = importer().read(code, const []).single;
    expect(got.log.flightNumber, 'KE 901');
    expect(got.log.date.substring(5), anyOf('12-24', '12-23'));
    expect(got.extra.seat, '7A');
    expect(got.extra.booking, 'ABC123');
    expect(got.log.seatClass, 'Business');
  });

  test('ambiguous dates are not guessed', () {
    expect(readDate('03/04/2026'), isNull);
    expect(readDate('24/12/2026'), '2026-12-24');
    expect(readDate('12/24/2026'), '2026-12-24');
    expect(readDate('2026년 1월 3일'), '2027-01-03'.replaceFirst('2027', '2026'));
    expect(readDate('31 Feb 2026'), isNull);
  });

  test('own CSV reads back', () {
    final logs = sampleLogs().where((l) => l.date != 'Unknown').toList();
    final back = importer().read(csvOf(logs, (_) => const FlightExtra(seat: '1A')), const []);
    expect(back, hasLength(logs.length));
    expect(back[3].log.delay, '1h 25m');
    expect(back[3].extra.seat, '1A');
    expect(importer().read('hello there', const []), isEmpty);
    expect(importer().read('', const []), isEmpty);
  });
}
