// Everything the passport, the reports and the year review count.

import 'dart:math' as math;

import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';

const earthKm = 40075, moonKm = 384400;

/// Set through FlightExtras.setMiles, which also keeps it.
bool showMiles = false;
String get distanceUnit => showMiles ? 'mi' : 'km';
num inUnit(num km) => showMiles ? km / 1.609344 : km;

/// "9,648 km" or "5,995 mi".
String distanceText(num km) => '${grouped(inUnit(km))} $distanceUnit';

bool _known(String? v) =>
    v != null && v.trim().isNotEmpty && v.trim().toLowerCase() != 'unknown';

/// A flight with its timing, distance and minutes worked out once.
class LoggedFlight {
  LoggedFlight._(this.log, Map<String, Airport> airports)
    : timing = FlightTiming.of(log, airports),
      from = airports[log.departureIata],
      to = airports[log.arrivalIata];

  /// Time zones and distances are slow to work out, so a flight keeps its
  /// answer until one of the fields they come from is edited.
  factory LoggedFlight(FlightLog log, Map<String, Airport> airports) {
    final made = (
      airports[log.departureIata],
      airports[log.arrivalIata],
      '${log.departureIata}|${log.arrivalIata}|${log.date}|${log.scheduledDepartureTime}'
          '|${log.scheduledArrivalTime}|${log.duration}|${log.delay}|${log.isCanceled}',
    );
    final had = _made[log];
    if (had != null && had.$1 == made) return had.$2;
    final flight = LoggedFlight._(log, airports);
    _made[log] = (made, flight);
    return flight;
  }
  static final _made = Expando<((Airport?, Airport?, String), LoggedFlight)>();

  final FlightLog log;
  final FlightTiming timing;
  final Airport? from, to;

  late final double km = from == null || to == null
      ? 0
      : kilometresBetween(from!, to!);

  /// Logged minutes, or an estimate when the log has no duration.
  late final int minutes = () {
    final logged = FlightTotals.minutesOf(log.duration);
    if (logged > 0) return logged;
    if (from == null || to == null) return 0;
    return timing.arrivalEstimated || timing.duration == null
        ? estimatedDuration(km).inMinutes
        : timing.duration!.inMinutes;
  }();
  late final int delayMinutes = FlightTotals.minutesOf(log.delay);

  /// Parsed `(year, month)` even when [log.date] is only `"2025"` or `"2025-03"`.
  late final ({int year, int? month})? partialDate = () {
    if (timing.day case final d?) return (year: d.year, month: d.month);
    final m = RegExp(r'^\s*(\d{4})(?:[-/.](\d{1,2}))?\s*$').firstMatch(log.date);
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    if (y < 1900 || y > 2100) return null;
    final mo = m.group(2) == null ? null : int.parse(m.group(2)!);
    if (mo != null && (mo < 1 || mo > 12)) return null;
    return (year: y, month: mo);
  }();

  int? get year => timing.day?.year ?? partialDate?.year;
  int? get month => timing.day?.month ?? partialDate?.month;

  String? get route => _known(log.departureIata) && _known(log.arrivalIata)
      ? '${log.departureIata}-${log.arrivalIata}'
      : null;

  /// The pair without direction, so there and back count together.
  String? get pair {
    if (route == null) return null;
    final ends = [log.departureIata!, log.arrivalIata!]..sort();
    return ends.join(' ↔ ');
  }

  bool get international =>
      from != null && to != null && from!.country != to!.country;
}

class Tally {
  const Tally(this.name, this.count, this.minutes);
  final String name;
  final int count, minutes;
}

class PassportStats {
  PassportStats._(this.year, this.items);

  /// Null for all time.
  final int? year;
  final List<LoggedFlight> items;

  /// Flights already flown, newest first. Future and cancelled ones are left
  /// out: a passport only holds what happened.
  static PassportStats of(
    Iterable<FlightLog> logs,
    Map<String, Airport> airports, {
    int? year,
    required DateTime now,
  }) {
    final items = <LoggedFlight>[];
    for (final log in logs) {
      if (log.isCanceled) continue;
      final item = LoggedFlight(log, airports);
      final day = item.timing.day;
      final itemYear = day?.year ?? item.year;
      if (year != null && itemYear != year) continue;
      if (day != null) {
        if (item.timing.isUpcoming(now)) continue;
      } else if (item.partialDate case final p?) {
        if (p.year > now.year ||
            (p.year == now.year && p.month != null && p.month! > now.month)) {
          continue;
        }
      }
      items.add(item);
    }
    items.sort((a, b) {
      final x = a.timing.departure, y = b.timing.departure;
      if (x != null && y != null) return y.compareTo(x);
      final ay = a.year, by = b.year;
      if (ay != by) {
        if (ay == null || by == null) return ay == null ? 1 : -1;
        return by.compareTo(ay);
      }
      final am = a.month, bm = b.month;
      if (am != bm) {
        if (am == null || bm == null) return am == null ? 1 : -1;
        return bm.compareTo(am);
      }
      if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
      return 0;
    });
    return PassportStats._(year, items);
  }

  /// Years with at least one flown flight, newest first.
  late final List<int> years = {
    for (final item in items)
      if (item.year case final y?) y,
  }.toList()..sort((a, b) => b.compareTo(a));

  bool get isEmpty => items.isEmpty;

  late final int flights = _sum((f) => 1);
  late final int km = items
      .fold(0.0, (sum, f) => sum + f.km * f.log.times)
      .round();
  late final int minutes = _sum((f) => f.minutes);
  late final int international = _sum((f) => f.international ? 1 : 0);
  int get domestic => _sum(
    (f) => f.from != null && f.to != null && !f.international ? 1 : 0,
  );

  int _sum(int Function(LoggedFlight) of) =>
      items.fold(0, (sum, f) => sum + of(f) * f.log.times);

  double get earthLaps => km / earthKm;
  double get moonShare => km / moonKm;

  List<Tally> _tally(Iterable<String?> Function(LoggedFlight) names) {
    final counts = <String, int>{}, time = <String, int>{};
    for (final f in items) {
      for (final name in names(f)) {
        if (!_known(name)) continue;
        counts[name!] = (counts[name] ?? 0) + f.log.times;
        time[name] = (time[name] ?? 0) + f.minutes * f.log.times;
      }
    }
    return [
      for (final e in counts.entries) Tally(e.key, e.value, time[e.key]!),
    ]..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) return byCount;
      final byTime = b.minutes.compareTo(a.minutes);
      return byTime != 0 ? byTime : a.name.compareTo(b.name);
    });
  }

  late final List<Tally> airports = _tally(
    (f) => [f.log.departureIata, f.log.arrivalIata],
  );
  late final List<Tally> airlines = _tally((f) => [f.log.airlineName]);
  late final List<Tally> aircraft = _tally((f) => [f.log.aircraft]);
  late final List<Tally> routes = _tally((f) => [f.pair]);
  late final List<Tally> makers = _tally((f) => [makerOf(f.log.aircraft)]);

  /// Two-letter countries, in the order they were first reached.
  late final List<String> countries = {
    for (final f in items.reversed) ...[
      if (f.from != null) f.from!.country,
      if (f.to != null) f.to!.country,
    ],
  }.where((c) => c.length == 2).toList();

  late final Map<Cabin, int> cabins = () {
    final counts = {for (final c in Cabin.values) c: 0};
    for (final f in items) {
      final cabin = switch (f.log.seatClass) {
        'First' => Cabin.first,
        'Business' => Cabin.business,
        'Premium Economy' => Cabin.premium,
        _ => Cabin.economy,
      };
      counts[cabin] = counts[cabin]! + f.log.times;
    }
    return counts;
  }();

  LoggedFlight? _extreme(num Function(LoggedFlight) of, {bool least = false}) {
    LoggedFlight? best;
    for (final f in items) {
      final value = of(f);
      if (value <= 0) continue;
      if (best == null || (least ? value < of(best) : value > of(best))) {
        best = f;
      }
    }
    return best;
  }

  late final LoggedFlight? longest = _extreme((f) => f.km);
  late final LoggedFlight? shortest = _extreme((f) => f.km, least: true);

  // ------------------------------------------------------------ delays

  late final List<LoggedFlight> delayed =
      items.where((f) => f.delayMinutes > 0).toList()
        ..sort((a, b) => b.delayMinutes.compareTo(a.delayMinutes));
  late final int delayedCount = delayed.fold(0, (s, f) => s + f.log.times);
  late final int lostMinutes = delayed.fold(
    0,
    (s, f) => s + f.delayMinutes * f.log.times,
  );
  double get delayShare => flights == 0 ? 0 : delayedCount / flights;
  int get averageDelay => delayedCount == 0 ? 0 : lostMinutes ~/ delayedCount;

  /// Airlines by minutes lost, worst first. [Tally.count] is delayed flights.
  late final List<Tally> delayAirlines = () {
    final count = <String, int>{}, lost = <String, int>{};
    for (final f in delayed) {
      final name = f.log.airlineName;
      if (!_known(name)) continue;
      count[name!] = (count[name] ?? 0) + f.log.times;
      lost[name] = (lost[name] ?? 0) + f.delayMinutes * f.log.times;
    }
    return [for (final e in lost.entries) Tally(e.key, count[e.key]!, e.value)]
      ..sort((a, b) => b.minutes.compareTo(a.minutes));
  }();

  // ------------------------------------------------------------ calendar

  late final List<int> months = () {
    final counts = List.filled(12, 0);
    for (final f in items) {
      if (f.month case final m?) counts[m - 1] += f.log.times;
    }
    return counts;
  }();
  late final List<int> weekdays = _bucket(7, (d) => d.weekday - 1);

  List<int> _bucket(int size, int Function(DateTime) of) {
    final counts = List.filled(size, 0);
    for (final f in items) {
      if (f.timing.day case final day?) counts[of(day)] += f.log.times;
    }
    return counts;
  }

  /// Departures by six-hour part of the day; flights without a time are out.
  late final List<int> dayparts = () {
    final counts = List.filled(4, 0);
    for (final f in items) {
      if (!f.timing.exact) continue;
      counts[f.timing.departureLocal!.hour ~/ 6] += f.log.times;
    }
    return counts;
  }();

  int get redEyes => _sum((f) => f.timing.exact && f.timing.dayShift > 0 ? 1 : 0);

  late final int equatorCrossings = _sum(
    (f) => f.from != null &&
            f.to != null &&
            f.from!.latitude * f.to!.latitude < 0
        ? 1
        : 0,
  );

  /// The furthest north and south airports.
  (Airport, Airport)? get reach {
    final all = [
      for (final f in items) ...[?f.from, ?f.to],
    ];
    if (all.isEmpty) return null;
    return (
      all.reduce((a, b) => b.latitude > a.latitude ? b : a),
      all.reduce((a, b) => b.latitude < a.latitude ? b : a),
    );
  }

  /// Economy-equivalent CO2 in kilograms, a rough per-passenger figure.
  late final int co2 = items.fold(0.0, (sum, f) {
    if (f.km <= 0) return sum;
    final perKm = f.km < 1500 ? .15 : (f.km < 4000 ? .11 : .10);
    return sum + f.km * perKm * f.log.times;
  }).round();
}

/// Names in [now] that [before] did not have.
List<String> newNames(List<Tally> now, List<Tally> before) {
  final seen = {for (final t in before) t.name};
  return [
    for (final t in now)
      if (!seen.contains(t.name)) t.name,
  ];
}

String? makerOf(String? aircraft) {
  if (!_known(aircraft)) return null;
  final name = aircraft!.trim();
  final lower = name.toLowerCase();
  if (lower.contains('airbus') || RegExp(r'^a[23]\d\d').hasMatch(lower)) {
    return 'Airbus';
  }
  if (lower.contains('boeing') || RegExp(r'^b?7[0-9]7').hasMatch(lower)) {
    return 'Boeing';
  }
  if (lower.contains('embraer') || RegExp(r'^e(rj)?1[79]').hasMatch(lower)) {
    return 'Embraer';
  }
  if (lower.contains('bombardier') || lower.startsWith('crj')) {
    return 'Bombardier';
  }
  if (lower.startsWith('atr')) return 'ATR';
  return name.split(' ').first;
}

/// "Boeing 777-300ER" -> "777-300ER"; the maker is told elsewhere.
String shortAircraft(String name) {
  final short = name
      .replaceFirst(
        RegExp(
          r'^(airbus|boeing|embraer|bombardier|mcdonnell douglas|sukhoi)\s+',
          caseSensitive: false,
        ),
        '',
      )
      .trim();
  return short.isEmpty ? name : short;
}

/// 61330 -> "61,330".
String grouped(num value) => value.round().toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]},',
);

int percent(int part, int whole) =>
    whole == 0 ? 0 : math.min(100, (part * 100 / whole).round());
