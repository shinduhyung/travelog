// Helpers around one flight: own notes, when to leave, connections, calendar.
// Everything here is worked out on the phone; no flight data service is asked.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

String flightKey(FlightLog log) =>
    log.id.isNotEmpty ? log.id : '${log.flightNumber}|${log.date}|${log.departureIata}';

/// What the flight log has no field for. Kept on this phone.
class FlightExtra {
  const FlightExtra({
    this.seat = '',
    this.tail = '',
    this.booking = '',
    this.travelMinutes,
    this.checkedBag = true,
    this.done = const {},
  });

  factory FlightExtra.fromJson(Map<String, dynamic> j) => FlightExtra(
    seat: j['seat'] as String? ?? '',
    tail: j['tail'] as String? ?? '',
    booking: j['booking'] as String? ?? '',
    travelMinutes: j['travel'] as int?,
    checkedBag: j['bag'] as bool? ?? true,
    done: {...(j['done'] as List? ?? const []).cast<String>()},
  );

  final String seat, tail, booking;

  /// Minutes from the door to the airport.
  final int? travelMinutes;
  final bool checkedBag;

  /// Ticked checklist rows.
  final Set<String> done;

  FlightExtra copyWith({
    String? seat,
    String? tail,
    String? booking,
    int? travelMinutes,
    bool? checkedBag,
    Set<String>? done,
  }) => FlightExtra(
    seat: seat ?? this.seat,
    tail: tail ?? this.tail,
    booking: booking ?? this.booking,
    travelMinutes: travelMinutes ?? this.travelMinutes,
    checkedBag: checkedBag ?? this.checkedBag,
    done: done ?? this.done,
  );

  Map<String, dynamic> toJson() => {
    if (seat.isNotEmpty) 'seat': seat,
    if (tail.isNotEmpty) 'tail': tail,
    if (booking.isNotEmpty) 'booking': booking,
    if (travelMinutes != null) 'travel': travelMinutes,
    if (!checkedBag) 'bag': false,
    if (done.isNotEmpty) 'done': done.toList(),
  };
}

class FlightExtras extends ChangeNotifier {
  FlightExtras._();
  static final instance = FlightExtras._();
  static const _key = 'flight_plus_extras';

  final _all = <String, FlightExtra>{};
  Future<void>? _loading;

  static const _milesKey = 'flight_plus_miles';

  Future<void> setMiles(bool on) async {
    await load();
    showMiles = on;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(_milesKey, on);
  }

  Future<void> load() => _loading ??= () async {
    final prefs = await SharedPreferences.getInstance();
    showMiles = prefs.getBool(_milesKey) ?? false;
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries) {
          // One malformed record must not hide subsequent flights on save.
          try {
            _all.putIfAbsent(
              e.key,
              () => FlightExtra.fromJson(e.value as Map<String, dynamic>),
            );
          } on TypeError {
            debugPrint('Unreadable flight extra skipped');
          }
        }
      } catch (error) {
        debugPrint('flight extras unreadable: $error');
      }
    }
    notifyListeners();
  }();

  FlightExtra of(FlightLog log) => _all[flightKey(log)] ?? const FlightExtra();

  Future<void> save(FlightLog log, FlightExtra extra) async {
    await load();
    _all[flightKey(log)] = extra;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode({for (final e in _all.entries) e.key: e.value.toJson()}),
    );
  }

  Future<void> remove(FlightLog log) async {
    await load();
    if (_all.remove(flightKey(log)) == null) return;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode({for (final e in _all.entries) e.key: e.value.toJson()}),
    );
  }

  Future<void> reload() {
    reset();
    return load();
  }

  void reset() {
    _all.clear();
    showMiles = false;
    _loading = null;
  }
}

// ------------------------------------------------------------ when to leave

enum LeaveStep {
  leave('Leave for the airport'),
  arrive('Arrive at the airport'),
  bags('Bag drop usually closes'),
  security('Be through security'),
  boarding('Boarding usually starts'),
  gate('Gate usually closes'),
  takeOff('Departure');

  const LeaveStep(this.label);
  final String label;
}

/// Usual airport lead times counted back from departure. These are general
/// habits, not this airline's rules, and the screen says so.
List<({LeaveStep step, DateTime at})> leavePlan(
  LoggedFlight flight,
  FlightExtra extra,
) {
  final leave = flight.timing.actualDeparture;
  if (leave == null || !flight.timing.exact) return const [];
  final abroad = flight.international;
  DateTime before(int minutes) => leave.subtract(Duration(minutes: minutes));
  final early = abroad ? (extra.checkedBag ? 180 : 150) : (extra.checkedBag ? 90 : 75);
  return [
    (step: LeaveStep.leave, at: before(early + (extra.travelMinutes ?? 60))),
    (step: LeaveStep.arrive, at: before(early)),
    if (extra.checkedBag)
      (step: LeaveStep.bags, at: before(abroad ? 60 : 40)),
    (step: LeaveStep.security, at: before(abroad ? 55 : 35)),
    (step: LeaveStep.boarding, at: before(abroad ? 45 : 30)),
    (step: LeaveStep.gate, at: before(abroad ? 15 : 10)),
    (step: LeaveStep.takeOff, at: leave),
  ];
}

// ------------------------------------------------------------ connections

const _schengen = {
  'AT', 'BE', 'BG', 'HR', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', 'HU',
  'IS', 'IT', 'LV', 'LI', 'LT', 'LU', 'MT', 'NL', 'NO', 'PL', 'PT', 'RO',
  'SK', 'SI', 'ES', 'SE', 'CH',
};

String _zone(String country) => _schengen.contains(country) ? 'SCH' : country;

enum ConnectionStep {
  deplane('Leave the plane', 12),
  passport('Passport control', 35),
  bags('Collect and re-check bags', 35),
  terminal('Change terminal', 25),
  security('Security check', 20),
  walk('Walk to the gate', 12);

  const ConnectionStep(this.label, this.minutes);
  final String label;

  /// A typical time at a large airport.
  final int minutes;
}

enum ConnectionVerdict { missed, tight, fair, relaxed }

class Connection {
  Connection._(this.arriving, this.leaving, this.steps, this.available);
  final LoggedFlight arriving, leaving;
  final List<ConnectionStep> steps;

  /// From landing to the gate closing.
  final Duration available;

  int get needed => steps.fold(0, (n, s) => n + s.minutes);
  int get spare => available.inMinutes - needed;
  Duration get layover => leaving.timing.actualDeparture!.difference(
    arriving.timing.actualArrival!,
  );

  /// The traveller enters the country in between, so entry rules apply.
  bool get entersCountry => steps.contains(ConnectionStep.passport);

  ConnectionVerdict get verdict => available.inMinutes <= 20
      ? ConnectionVerdict.missed
      : spare < 0
      ? ConnectionVerdict.tight
      : spare < 45
      ? ConnectionVerdict.fair
      : ConnectionVerdict.relaxed;

  /// The change between two flights, or null when they do not connect.
  static Connection? between(LoggedFlight a, LoggedFlight b) {
    final airport = a.to;
    if (airport == null ||
        b.from?.iataCode != airport.iataCode ||
        !a.timing.exact ||
        !b.timing.exact ||
        a.log.isCanceled ||
        b.log.isCanceled) {
      return null;
    }
    final gap = b.timing.actualDeparture!.difference(a.timing.actualArrival!);
    if (gap.isNegative || gap > const Duration(hours: 24)) return null;
    final here = _zone(airport.country);
    final from = _zone(a.from?.country ?? airport.country);
    final to = _zone(b.to?.country ?? airport.country);
    final crossesIn = from != here;
    final crossesOut = to != here;
    // The United States and Canada have no airside transit from abroad.
    final alwaysEnter = airport.country == 'US' ||
        (airport.country == 'CA' && !crossesOut);
    final enters = crossesIn && (!crossesOut || alwaysEnter);
    final sameAirline = a.log.airlineName == b.log.airlineName;
    final terminals = (terminalName(a.log.arrivalTerminal), terminalName(b.log.departureTerminal));
    final changes = terminals.$1.isNotEmpty &&
        terminals.$2.isNotEmpty &&
        terminals.$1 != terminals.$2;
    return Connection._(
      a,
      b,
      [
        ConnectionStep.deplane,
        if (enters || (!crossesIn && crossesOut)) ConnectionStep.passport,
        if ((enters && (alwaysEnter || airport.country == 'CN')) || !sameAirline)
          ConnectionStep.bags,
        if (changes) ConnectionStep.terminal,
        if (crossesIn || changes || !sameAirline) ConnectionStep.security,
        ConnectionStep.walk,
      ],
      gap - const Duration(minutes: 15),
    );
  }
}

// ------------------------------------------------------------ calendar file

String _icsTime(DateTime moment) {
  String two(int n) => n.toString().padLeft(2, '0');
  final u = moment.toUtc();
  return '${u.year}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}00Z';
}

String _icsText(String s) => s
    .replaceAll(r'\', r'\\')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll('\n', r'\n');

/// Lines longer than 75 bytes must be folded.
String _fold(String line) {
  final out = StringBuffer();
  var width = 0;
  for (final rune in line.runes) {
    final char = String.fromCharCode(rune);
    final size = utf8.encode(char).length;
    if (width + size > 74) {
      out.write('\r\n ');
      width = 1;
    }
    out.write(char);
    width += size;
  }
  return out.toString();
}

/// Flights as calendar events with reminders to check in and to leave.
String icsOf(
  Iterable<LoggedFlight> flights,
  FlightExtra Function(FlightLog) extraOf, {
  required DateTime now,
}) {
  final lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Travelog//Flights//EN',
    'CALSCALE:GREGORIAN',
  ];
  for (final f in flights) {
    final day = f.timing.day;
    if (day == null) continue;
    final log = f.log;
    final extra = extraOf(log);
    final name = '${log.flightNumber} ${f.route?.replaceAll('-', ' → ') ?? ''}';
    lines.addAll([
      'BEGIN:VEVENT',
      _fold('UID:${_icsText(flightKey(log))}@travelog'),
      'DTSTAMP:${_icsTime(now)}',
      if (f.timing.exact) ...[
        'DTSTART:${_icsTime(f.timing.departure!)}',
        'DTEND:${_icsTime(f.timing.arrival!)}',
      ] else
        'DTSTART;VALUE=DATE:${_icsTime(DateTime.utc(day.year, day.month, day.day)).substring(0, 8)}',
      _fold('SUMMARY:${_icsText('✈ $name'.trim())}'),
      if (f.from != null)
        _fold('LOCATION:${_icsText('${f.from!.name} (${f.from!.iataCode})')}'),
      _fold(
        'DESCRIPTION:${_icsText([
          if (log.airlineName != null) log.airlineName!,
          if (terminalName(log.departureTerminal) case final t when t.isNotEmpty) 'Terminal $t',
          if (log.departureGate?.isNotEmpty ?? false) 'Gate ${log.departureGate}',
          if (extra.seat.isNotEmpty) 'Seat ${extra.seat}',
          if (extra.booking.isNotEmpty) 'Booking ${extra.booking}',
        ].join('\n'))}',
      ),
      if (f.timing.exact) ...[
        ..._alarm(const Duration(hours: 24), 'Check in for $name'),
        if (leavePlan(f, extra).firstOrNull case final first?)
          ..._alarm(
            f.timing.departure!.difference(first.at),
            'Leave for the airport: $name',
          ),
      ],
      'END:VEVENT',
    ]);
  }
  lines.add('END:VCALENDAR');
  return '${lines.join('\r\n')}\r\n';
}

List<String> _alarm(Duration before, String text) => [
  'BEGIN:VALARM',
  'ACTION:DISPLAY',
  _fold('DESCRIPTION:${_icsText(text)}'),
  'TRIGGER:-PT${before.inMinutes < 0 ? 0 : before.inMinutes}M',
  'END:VALARM',
];

// ------------------------------------------------------------ my history

/// Logs say "2", "T2" or "Terminal 2"; all of them become "2".
String terminalName(String? raw) => (raw ?? '')
    .trim()
    .toUpperCase()
    .replaceFirst(RegExp(r'^(TERMINAL\s*|T(?=\s*\d)\s*)'), '');

/// Days to get used to the new clock: about one a day going east, a little
/// faster going west. Past twelve hours the other way round is shorter.
int jetLagDays(Duration shift) {
  var hours = shift.inMinutes / 60;
  if (hours > 12) hours -= 24;
  if (hours < -12) hours += 24;
  return (hours.abs() / (hours < 0 ? 1.5 : 1)).ceil();
}

/// What the log already knows about a flight like this one.
class FlightHistory {
  FlightHistory._(this.airline, this.route, this.aircraft, this.departure, this.destination);
  final PassportStats airline, route, aircraft, departure, destination;

  static FlightHistory of(
    LoggedFlight flight,
    Iterable<FlightLog> logs,
    Map<String, Airport> airports,
    DateTime now,
  ) {
    // "Before" means before this flight, not before today.
    final left = flight.timing.departure;
    final until = left != null && left.isBefore(now) ? left : now;
    PassportStats where(bool Function(FlightLog) test) => PassportStats.of(
      logs.where((l) => flightKey(l) != flightKey(flight.log) && test(l)),
      airports,
      now: until,
    );
    final log = flight.log;
    final ends = {log.departureIata, log.arrivalIata};
    bool touches(FlightLog l, String? code) =>
        code != null && (l.departureIata == code || l.arrivalIata == code);
    return FlightHistory._(
      where((l) => l.airlineName != null && l.airlineName == log.airlineName),
      where(
        (l) =>
            flight.pair != null &&
            ends.contains(l.departureIata) &&
            ends.contains(l.arrivalIata) &&
            l.departureIata != l.arrivalIata,
      ),
      where((l) => l.aircraft != null && l.aircraft == log.aircraft),
      where((l) => touches(l, log.departureIata)),
      where((l) => touches(l, log.arrivalIata)),
    );
  }
}
