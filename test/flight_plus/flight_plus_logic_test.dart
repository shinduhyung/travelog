import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';

Airport port(String c, String country, double lat, double lon) => Airport(
  iataCode: c, name: c, country: country, city: c, latitude: lat, longitude: lon);

final airports = {
  for (final a in [
    port('ICN', 'KR', 37.46, 126.44),
    port('GMP', 'KR', 37.56, 126.79),
    port('CJU', 'KR', 33.51, 126.49),
    port('CDG', 'FR', 49.01, 2.55),
    port('SFO', 'US', 37.62, -122.38),
    port('SYD', 'AU', -33.95, 151.18),
  ])
    a.iataCode: a,
};

FlightLog log(String from, String to, String date,
        {String? dep, String? arr, String? dur, String? delay, int times = 1,
        bool cancelled = false, String? airline, String? aircraft}) =>
    FlightLog(id: '$from$to$date', flightNumber: 'KE1', date: date, times: times,
        departureIata: from, arrivalIata: to, scheduledDepartureTime: dep,
        scheduledArrivalTime: arr, duration: dur, delay: delay,
        isCanceled: cancelled, airlineName: airline, aircraft: aircraft);

void main() {
  test('local times become real moments', () {
    final t = FlightTiming.of(
        log('ICN', 'CDG', '2026-01-10', dep: '13:05', arr: '18:30'), airports);
    expect(t.departure, DateTime.utc(2026, 1, 10, 4, 5));
    expect(t.arrival, DateTime.utc(2026, 1, 10, 17, 30));
    expect(t.dayShift, 0);
    expect(t.zoneShift, const Duration(hours: -8));
  });
  test('summer time counts', () {
    final t = FlightTiming.of(log('ICN', 'CDG', '2026-07-10', dep: '13:05'), airports);
    expect(t.zoneShift, const Duration(hours: -7));
  });
  test('landing earlier than leaving over the date line, and +1', () {
    final east = FlightTiming.of(
        log('ICN', 'SFO', '2026-01-10', dep: '20:00', arr: '13:20'), airports);
    expect(east.duration, const Duration(hours: 10, minutes: 20));
    expect(east.dayShift, 0);
    final west = FlightTiming.of(
        log('SFO', 'ICN', '2026-01-10', dep: '11:30', arr: '17:40'), airports);
    expect(west.dayShift, 1);
    expect(west.duration, const Duration(hours: 13, minutes: 10));
  });
  test('phases', () {
    final t = FlightTiming.of(
        log('GMP', 'CJU', '2026-01-10', dep: '09:00', arr: '10:10', delay: '30m'), airports);
    DateTime at(int h, int m) => DateTime.utc(2026, 1, 10, h - 9, m);
    expect(t.phaseAt(DateTime.utc(2026, 1, 8)), FlightPhase.planned);
    expect(t.phaseAt(at(5, 0)), FlightPhase.today);
    expect(t.phaseAt(at(9, 10)), FlightPhase.boarding);
    expect(t.phaseAt(at(10, 5)), FlightPhase.airborne);
    expect(t.progressAt(at(10, 5)), .5);
    expect(t.phaseAt(at(10, 40)), FlightPhase.landed);
  });
  test('a day without a time stays upcoming until the day is over', () {
    final t = FlightTiming.of(log('GMP', 'CJU', '2026-01-10'), airports);
    expect(t.isUpcoming(DateTime.utc(2026, 1, 10, 14, 59)), isTrue);
    expect(t.isUpcoming(DateTime.utc(2026, 1, 10, 15, 1)), isFalse);
  });
  test('unknown airports and dates do not throw', () {
    final t = FlightTiming.of(log('XXX', 'YYY', 'Unknown', dep: '25:99'), airports);
    expect(t.departure, isNull);
    expect(t.phaseAt(DateTime(2026)), FlightPhase.landed);
    FlightTiming.of(log('XXX', 'YYY', '2026-01-01', dep: '10:00', arr: '11:00'), airports);
  });
  test('stats leave out cancelled and future flights', () {
    final now = DateTime.utc(2026, 6, 1);
    final logs = [
      log('ICN', 'CDG', '2026-01-10', dur: '14h 0m', delay: '1h 30m', airline: 'Korean Air', aircraft: 'Boeing 777-300ER'),
      log('CDG', 'ICN', '2026-01-20', dur: '12h 0m', airline: 'Air France', aircraft: 'Airbus A350-900'),
      log('GMP', 'CJU', '2025-03-01', times: 3, delay: '10m', airline: 'Korean Air'),
      log('ICN', 'SYD', '2026-02-01', cancelled: true),
      log('ICN', 'SYD', '2026-12-01'),
    ];
    final year = PassportStats.of(logs, airports, year: 2026, now: now);
    expect(year.flights, 2);
    expect(year.minutes, 26 * 60);
    expect(year.countries, ['KR', 'FR']);
    expect(year.routes.single.count, 2);
    expect(year.delayedCount, 1);
    expect(year.lostMinutes, 90);
    expect(year.delayShare, .5);
    final all = PassportStats.of(logs, airports, now: now);
    expect(all.flights, 5);
    expect(all.domestic, 3);
    expect(all.delayedCount, 4);
    expect(all.averageDelay, 30);
    expect(all.airlines.first.name, 'Korean Air');
    expect(all.years, [2026, 2025]);
    expect(PassportStats.of(const [], airports, now: now).longest, isNull);
  });
  test('a year becomes available when its first flight lands', () {
    final logs = [log('ICN', 'CDG', '2027-01-01', dep: '13:05', arr: '18:30')];
    expect(PassportStats.of(logs, airports, now: DateTime.utc(2027, 1, 1, 16)).years, isEmpty);
    expect(PassportStats.of(logs, airports, now: DateTime.utc(2027, 1, 1, 18)).years, [2027]);
  });
  test('small formatters', () {
    expect(grouped(61330), '61,330');
    expect(spanText(const Duration(hours: 3, minutes: 5)), '3h 05m');
    expect(spanText(const Duration(days: 2, hours: 4)), '2d 4h');
    expect(shortAircraft('Boeing 777-300ER'), '777-300ER');
    expect(makerOf('A321neo'), 'Airbus');
  });
  test('the sun is up at noon and down at midnight', () {
    expect(sunAltitude(37.5, 127, DateTime.utc(2026, 6, 21, 3, 30)), greaterThan(70));
    expect(sunAltitude(37.5, 127, DateTime.utc(2026, 6, 21, 15, 30)), lessThan(-20));
  });
}
