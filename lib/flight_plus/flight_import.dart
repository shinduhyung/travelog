// Reads flights out of pasted text: exports of other flight apps, booking
// mails and the code in a boarding pass. Nothing leaves the phone.


import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/providers/airline_provider.dart' show airlinesByCode3;
import 'package:jidoapp/utils/airline_merge.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';

class ImportedFlight {
  ImportedFlight(this.log, this.extra);
  final FlightLog log;
  final FlightExtra extra;

  /// Already in the log, so it starts unticked.
  bool duplicate = false;
}

/// Splits CSV (comma, semicolon or tab) with quotes.
List<List<String>> parseCsv(String text) {
  final body = text.replaceFirst('\uFEFF', '');
  final head = body.split('\n').firstWhere((line) => line.trim().isNotEmpty, orElse: () => '');
  final separator = [',', ';', '\t'].reduce(
    (a, b) => b.allMatches(head).length > a.allMatches(head).length ? b : a,
  );
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  void endCell() {
    row.add(cell.toString().trim());
    cell.clear();
  }

  for (var i = 0; i < body.length; i++) {
    final c = body[i];
    if (quoted) {
      if (c == '"' && i + 1 < body.length && body[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == separator) {
      endCell();
    } else if (c == '\n') {
      endCell();
      if (row.any((v) => v.isNotEmpty)) rows.add(row);
      row = [];
    } else if (c != '\r') {
      cell.write(c);
    }
  }
  endCell();
  if (row.any((v) => v.isNotEmpty)) rows.add(row);
  return rows;
}

const _columns = <String, List<String>>{
  'date': ['date', 'flight date', 'departure date'],
  'number': ['flight', 'flight number', 'flight no', 'flight_number'],
  'airline': ['airline', 'carrier'],
  'from': ['from', 'origin', 'departure airport', 'dep airport', 'departure'],
  'to': ['to', 'destination', 'arrival airport', 'arr airport', 'arrival'],
  'dep': ['gate departure (scheduled)', 'dep time', 'departure time', 'scheduled departure'],
  'arr': ['gate arrival (scheduled)', 'arr time', 'arrival time', 'scheduled arrival'],
  'depActual': ['gate departure (actual)'],
  'arrActual': ['gate arrival (actual)'],
  'duration': ['duration'],
  'delay': ['delay'],
  'aircraft': ['aircraft type name', 'aircraft', 'plane', 'aircraft type'],
  'tail': ['tail number', 'registration'],
  'seat': ['seat', 'seat number'],
  'cabin': ['cabin class', 'flight class', 'class', 'cabin'],
  'booking': ['pnr', 'booking reference'],
  'note': ['notes', 'note'],
  'depTerminal': ['dep terminal'],
  'depGate': ['dep gate'],
  'arrTerminal': ['arr terminal'],
  'arrGate': ['arr gate'],
  'cancelled': ['canceled', 'cancelled'],
};

const _months = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun',
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

String? _isoDay(int year, int month, int day) {
  final d = DateTime.utc(year, month, day);
  if (d.month != month || d.day != day || year < 1950 || year > 2100) {
    return null;
  }
  return d.toIso8601String().substring(0, 10);
}

/// "2026-12-24", "24 Dec 2026", "Dec 24, 2026", "2026.12.24". Forms such as
/// 03/04/2026 are only read when one number cannot be a month.
String? readDate(String text) {
  var m = RegExp(r'\b(\d{4})[-./](\d{1,2})[-./](\d{1,2})(?!\d)').firstMatch(text);
  if (m != null) {
    return _isoDay(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }
  m = RegExp(r'(\d{4})\s*년\s*(\d{1,2})\s*월\s*(\d{1,2})\s*일').firstMatch(text);
  if (m != null) {
    return _isoDay(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }
  final names = _months.join('|');
  m = RegExp('\\b(\\d{1,2})[ -]?($names)[a-z]*[ ,.-]*(\\d{4})', caseSensitive: false).firstMatch(text);
  if (m != null) {
    return _isoDay(int.parse(m[3]!), _months.indexOf(m[2]!.toLowerCase()) + 1, int.parse(m[1]!));
  }
  m = RegExp('\\b($names)[a-z]*\\.? (\\d{1,2})(?:st|nd|rd|th)?,? (\\d{4})', caseSensitive: false).firstMatch(text);
  if (m != null) {
    return _isoDay(int.parse(m[3]!), _months.indexOf(m[1]!.toLowerCase()) + 1, int.parse(m[2]!));
  }
  m = RegExp(r'\b(\d{1,2})[/.](\d{1,2})[/.](\d{4})\b').firstMatch(text);
  if (m != null) {
    final a = int.parse(m[1]!), b = int.parse(m[2]!), y = int.parse(m[3]!);
    if (a > 12) return _isoDay(y, b, a);
    if (b > 12) return _isoDay(y, a, b);
    if (a == b) return _isoDay(y, a, b);
  }
  return null;
}

/// "13:05" or "1:05 PM" anywhere in the text, as HH:mm.
String? readTime(String text) {
  final m = RegExp(r'(?:^|[T\s(])(\d{1,2}):(\d{2})(?::\d{2})?\s*([AaPp][Mm])?').firstMatch(text);
  if (m == null) return null;
  var h = int.parse(m[1]!);
  final half = m[3]?.toLowerCase();
  if (half == 'pm' && h < 12) h += 12;
  if (half == 'am' && h == 12) h = 0;
  if (h > 23 || int.parse(m[2]!) > 59) return null;
  return '${h.toString().padLeft(2, '0')}:${m[2]}';
}

String? _cabin(String text) {
  final t = text.toLowerCase();
  if (t.contains('premium')) return 'Premium Economy';
  if (t.contains('first') || t == 'f' || t == '3') return 'First';
  if (t.contains('business') || t == 'c' || t == 'b' || t == '2') return 'Business';
  if (t.contains('eco') || t == 'y' || t == '1') return 'Economy';
  return null;
}

const _stopWords = {
  'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN',
  'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
  'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  'DEP', 'ARR', 'BAG', 'PAX', 'TAX', 'PNR',
  'GMT', 'UTC', 'EST', 'PST', 'CST', 'MST',
  'THE', 'FOR', 'AND', 'ALL', 'NON',
};

String? _formatDelayMinutes(int minutes) {
  if (minutes <= 0) return null;
  if (minutes < 60) return '${minutes}m';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

String? _normalizeDelay(String? raw) {
  if (raw == null) return null;
  final s = raw.trim();
  if (s.isEmpty) return null;
  final lower = s.toLowerCase();
  if (const {'0', '0m', '00:00', 'false', 'no', 'none', 'on time', 'unknown', 'n/a'}
      .contains(lower)) {
    return null;
  }
  final mins = FlightTotals.minutesOf(s);
  if (mins > 0) return _formatDelayMinutes(mins);
  return null;
}

class FlightImporter {
  FlightImporter({
    required Iterable<Airport> airports,
    required Iterable<Airline> airlines,
  }) : _airports = {for (final a in airports) a.iataCode.toUpperCase()},
       _icaoToIata = {
         for (final a in airports)
           if (a.icaoCode != null && a.icaoCode!.isNotEmpty && a.iataCode.length == 3)
             a.icaoCode!.toUpperCase(): a.iataCode.toUpperCase(),
       },
       _byCode = {
         ...airlinesByCode3(airlines),
         for (final e in airlinesByCode(airlines).entries)
           if (e.key != 'N/A') e.key.toUpperCase(): e.value,
       },
       _byName = {for (final a in airlines) a.name.toLowerCase(): a};

  final Set<String> _airports;
  final Map<String, String> _icaoToIata;
  final Map<String, Airline> _byCode, _byName;
  int _count = 0;

  /// Rows that looked like flights but missed a date or an airport.
  int skipped = 0;

  List<ImportedFlight> read(String text, Iterable<FlightLog> existing) {
    skipped = 0;
    final rows = parseCsv(text);
    // Invalid rows in a recognized table must not be reinterpreted as mail.
    final table = rows.isEmpty ? null : _table(rows);
    final found = table ?? [..._boardingPasses(text), ..._mail(text)];
    String mark(FlightLog l) =>
        '${l.flightNumber.replaceAll(RegExp(r'\s'), '').toUpperCase()}|${l.date}|${l.departureIata}';
    bool numbered(FlightLog l) =>
        l.flightNumber.trim().isNotEmpty && l.flightNumber.trim().toLowerCase() != 'unknown';
    final seen = {for (final l in existing) if (numbered(l)) mark(l)};
    final routes = {
      for (final l in existing) '${l.date}|${l.departureIata}|${l.arrivalIata}',
    };
    final out = <ImportedFlight>[];
    final inside = <String>{};
    for (final f in found) {
      if (!inside.add('${mark(f.log)}|${f.log.arrivalIata}')) continue;
      f.duplicate = (numbered(f.log) && seen.contains(mark(f.log))) ||
          routes.contains(
            '${f.log.date}|${f.log.departureIata}|${f.log.arrivalIata}',
          );
      out.add(f);
    }
    return out;
  }

  String? _iata(String text) {
    final upper = text.trim().toUpperCase();
    if (upper.isEmpty) return null;
    for (final m in RegExp(r'\(\s*([A-Z]{3})(?:[/,\s-][A-Z0-9]{3,4})?\s*\)').allMatches(upper)) {
      if (_airports.contains(m[1])) return m[1];
    }
    if (upper.length == 3 && _airports.contains(upper)) return upper;
    if (upper.length == 4 && _icaoToIata.containsKey(upper)) return _icaoToIata[upper];
    for (final m in RegExp(r'\(\s*([A-Z0-9]{4})\s*\)').allMatches(upper)) {
      if (_icaoToIata.containsKey(m[1])) return _icaoToIata[m[1]];
    }
    for (final m in RegExp(r'\b[A-Z]{3}\b').allMatches(text)) {
      final code = m[0]!;
      if (!_stopWords.contains(code) && _airports.contains(code)) return code;
    }
    for (final m in RegExp(r'\b[A-Z]{3}\b').allMatches(upper)) {
      final code = m[0]!;
      if (!_stopWords.contains(code) && _airports.contains(code)) return code;
    }
    for (final m in RegExp(r'\b[A-Z0-9]{4}\b').allMatches(upper)) {
      if (_icaoToIata.containsKey(m[0])) return _icaoToIata[m[0]];
    }
    return null;
  }

  Airline? _airline(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    // "Korean Air (KE/KAL)"
    final m = RegExp(r'\(([A-Z0-9]{2,3})(?:/([A-Z0-9]{2,3}))?\)').firstMatch(t.toUpperCase());
    final cleanName = t.replaceAll(RegExp(r'\s*\(.*\)$'), '').trim();
    final (mergedName, mergedCode) = currentAirline(cleanName, m?[1] ?? '');
    if (_byName[mergedName.toLowerCase()] case final found?) return found;
    if (mergedCode.isNotEmpty) {
      if (_byCode[mergedCode.toUpperCase()] case final found?) return found;
    }
    final direct = _byCode[t.toUpperCase()] ?? _byName[t.toLowerCase()];
    if (direct != null) return direct;
    if (m != null) {
      final byParen = _byCode[m[1]] ?? (m[2] != null ? _byCode[m[2]] : null);
      if (byParen != null) return byParen;
    }
    return _byName[cleanName.toLowerCase()];
  }

  ImportedFlight _make({
    required String date,
    required String from,
    required String to,
    String number = '',
    Airline? airline,
    String airlineText = '',
    String? dep,
    String? arr,
    String? duration,
    String? delay,
    String? aircraft,
    String? cabin,
    String? note,
    String? depTerminal,
    String? depGate,
    String? arrTerminal,
    String? arrGate,
    bool cancelled = false,
    FlightExtra extra = const FlightExtra(),
  }) {
    String? full(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
    final code = airline == null || airline.code == 'N/A' ? '' : airline.code;
    var flightNo = number.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
    if (RegExp(r'^\d+[A-Z]?$').hasMatch(flightNo) && code.isNotEmpty) {
      flightNo = '$code $flightNo';
    } else {
      flightNo = flightNo.replaceFirstMapped(
        RegExp(r'^([A-Z]{3}|[A-Z][A-Z0-9]|[0-9][A-Z])\s?(\d{1,4}[A-Z]?)$'),
        (m) => '${m[1]!.length == 3 && code.isNotEmpty ? code : m[1]} ${m[2]}',
      );
    }
    return ImportedFlight(
      FlightLog(
        id: 'import_${DateTime.now().microsecondsSinceEpoch}_${_count++}',
        flightNumber: flightNo.isEmpty ? 'Unknown' : flightNo,
        date: date,
        airlineName: airline?.name ?? full(airlineText) ?? 'Unknown',
        airlineCode: code.isEmpty ? null : code,
        departureIata: from,
        arrivalIata: to,
        scheduledDepartureTime: dep,
        scheduledArrivalTime: arr,
        duration: full(duration),
        delay: _normalizeDelay(delay),
        aircraft: full(aircraft),
        seatClass: cabin,
        memo: full(note),
        departureTerminal: full(depTerminal),
        departureGate: full(depGate),
        arrivalTerminal: full(arrTerminal),
        arrivalGate: full(arrGate),
        isCanceled: cancelled,
      ),
      extra,
    );
  }

  List<ImportedFlight>? _table(List<List<String>> rows) {
    final head = [for (final h in rows.first) h.toLowerCase().trim()];
    final at = <String, int>{};
    for (final e in _columns.entries) {
      for (final name in e.value) {
        final i = head.indexOf(name);
        if (i >= 0) {
          at[e.key] = i;
          break;
        }
      }
    }
    if (!at.containsKey('date') || !at.containsKey('from') || !at.containsKey('to')) {
      return null;
    }
    final out = <ImportedFlight>[];
    for (final row in rows.skip(1)) {
      String cell(String key) {
        final i = at[key];
        return i == null || i >= row.length ? '' : row[i];
      }

      final date = readDate(cell('date'));
      final from = _iata(cell('from')), to = _iata(cell('to'));
      if (date == null || from == null || to == null) {
        skipped++;
        continue;
      }
      final late = _late(cell('dep'), cell('depActual')) ??
          _late(cell('arr'), cell('arrActual'));
      final flown = FlightTotals.minutesOf(cell('duration'));
      final hms = RegExp(r'^(\d{1,2}):(\d{2})(:\d{2})?$').firstMatch(cell('duration'));
      out.add(
        _make(
          date: date,
          from: from,
          to: to,
          number: cell('number'),
          airline: _airline(cell('airline')) ??
              _byCode[RegExp(r'^([A-Z]{3}|[A-Z0-9]{2})\s?\d').firstMatch(cell('number').trim().toUpperCase())?[1]],
          airlineText: cell('airline'),
          dep: readTime(' ${cell('dep')}'),
          arr: readTime(' ${cell('arr')}'),
          duration: hms != null
              ? '${int.parse(hms[1]!)}h ${int.parse(hms[2]!)}m'
              : flown > 0
              ? '${flown ~/ 60}h ${flown % 60}m'
              : null,
          delay: late != null
              ? _formatDelayMinutes(late)
              : _normalizeDelay(cell('delay')),
          aircraft: cell('aircraft').replaceAll(RegExp(r'\s*\([A-Z0-9]{3,4}\)$'), ''),
          cabin: _cabin(cell('cabin')),
          note: cell('note'),
          depTerminal: cell('depTerminal'),
          depGate: cell('depGate'),
          arrTerminal: cell('arrTerminal'),
          arrGate: cell('arrGate'),
          cancelled: const {'true', 'yes', '1'}.contains(cell('cancelled').toLowerCase()),
          extra: FlightExtra(
            seat: cell('seat').toUpperCase(),
            tail: cell('tail').toUpperCase(),
            booking: cell('booking').toUpperCase(),
          ),
        ),
      );
    }
    return out;
  }

  int? _late(String planned, String actual) {
    final a = DateTime.tryParse(planned), b = DateTime.tryParse(actual);
    if (a == null || b == null) return null;
    final late = b.difference(a).inMinutes;
    return late < 5 ? 0 : late;
  }

  /// IATA bar coded boarding pass text, one or more legs.
  List<ImportedFlight> _boardingPasses(String text) {
    final out = <ImportedFlight>[];
    final today = DateTime.now();
    for (final m in RegExp(
      r'M[1-4].{20}[E ]([A-Z0-9 ]{7})([A-Z]{3})([A-Z]{3})([A-Z0-9 ]{3})(\d{4}.)(\d{3})([A-Z])(\d{3}[A-Z ])',
    ).allMatches(text)) {
      final from = m[2]!, to = m[3]!;
      if (!_airports.contains(from) || !_airports.contains(to)) continue;
      // Only the day of the year is printed: take the nearest such day.
      final day = int.parse(m[6]!);
      if (day < 1 || day > 366) continue;
      // Day 366 exists only in a leap year. Never roll it into January.
      final radius = day == 366 ? 4 : 1;
      final near = [
        for (var y = today.year - radius; y <= today.year + radius; y++)
          if (DateTime.utc(y, 1, day).year == y) DateTime.utc(y, 1, day),
      ]..sort(
          (a, b) => a.difference(today).abs().compareTo(b.difference(today).abs()),
        );
      final cabin = switch (m[7]) {
        'F' || 'A' || 'P' => 'First',
        'J' || 'C' || 'D' || 'I' || 'Z' => 'Business',
        'W' => 'Premium Economy',
        _ => 'Economy',
      };
      out.add(
        _make(
          date: near.first.toIso8601String().substring(0, 10),
          from: from,
          to: to,
          airline: _byCode[m[4]!.trim()],
          airlineText: m[4]!,
          number: '${m[4]!.trim()} ${int.parse(m[5]!.substring(0, 4))}${m[5]![4].trim()}',
          cabin: cabin,
          extra: FlightExtra(
            seat: m[8]!.replaceFirst(RegExp('^0+'), '').trim(),
            booking: m[1]!.trim(),
          ),
        ),
      );
    }
    return out;
  }

  String? _nearestAbove(String text) {
    for (final line in text.split('\n').reversed) {
      if (readDate(line) case final date?) return date;
    }
    return null;
  }

  bool _isMailFlightMatch(String text, RegExpMatch m) {
    final prefix = m[1]!;
    final space = m[2]!;
    final digits = m[3]!;
    if (!_byCode.containsKey(prefix)) return false;
    if (_stopWords.contains(prefix)) return false;
    if (int.tryParse(digits) == 0) return false;

    final before = text.substring(0, m.start);
    final after = text.substring(m.end);

    // Exclude aircraft, terminal, gate or seat labels immediately preceding.
    if (RegExp(
      r'(?:airbus|boeing|embraer|bombardier|aircraft|equipment|terminal|term\.?|gate|seat|zone|row)\s*[:#-]?\s*$',
      caseSensitive: false,
    ).hasMatch(before)) {
      return false;
    }

    // Exclude standalone aircraft model codes (e.g. A320, A350-900, B737, B777-300ER).
    final token = '$prefix$digits';
    if (space.isEmpty &&
        RegExp(
          r'^(?:A220|A3(?:00|10|18|19|20|21|30|32|33|38|39|40|42|43|45|46|50|59|80|88)|B7(?:07|17|27|37|38|39|47|48|57|67|77|72|73|87|88|89)|E1(?:70|75|90|95))$',
        ).hasMatch(token)) {
      return false;
    }
    if ((prefix == 'A2' || prefix == 'A3' || prefix == 'B7') &&
        RegExp(r'^(?:-\d{3}|neo\b|max\b|xwb\b)', caseSensitive: false).hasMatch(after)) {
      return false;
    }

    // Exclude times/dates following immediately (e.g. ":05", "st", "nd", "rd", "th").
    if (RegExp(r'^(?::\d{2}|(?:st|nd|rd|th)\b)', caseSensitive: false).hasMatch(after)) {
      return false;
    }
    if ((prefix == 'AM' || prefix == 'PM') &&
        RegExp(r'\d{1,2}:\d{2}\s*$').hasMatch(before)) {
      return false;
    }

    // Single-digit flight numbers (e.g. "KE 1", "BA 1", "QF 1", "KE1") must not
    // match alphanumeric gate codes like "F24" ("F2" + "4").
    if (digits.length == 1 && space.isEmpty && !RegExp(r'^[A-Z]{2,3}$').hasMatch(prefix)) {
      return false;
    }
    return true;
  }

  List<String> _mailAirports(String after) {
    final codes = <String>[];
    for (final m in RegExp(
      r'\(\s*([A-Z]{3})(?:[/,\s-][A-Z0-9]{3,4})?\s*\)|([A-Z]{3})\s*(?:->|→)\s*([A-Z]{3})|\b([A-Z]{3})\b',
    ).allMatches(after)) {
      if (m[1] case final paren?) {
        if (_airports.contains(paren)) codes.add(paren);
      } else if (m[2] != null && m[3] != null) {
        if (_airports.contains(m[2])) codes.add(m[2]!);
        if (_airports.contains(m[3])) codes.add(m[3]!);
      } else if (m[4] case final bare?) {
        if (!_stopWords.contains(bare) && _airports.contains(bare)) {
          codes.add(bare);
        }
      }
    }
    return codes;
  }

  /// Booking mails: each flight number with the date, airports and times that
  /// stand closest after it.
  List<ImportedFlight> _mail(String text) {
    final numbers = RegExp(r'\b([A-Z]{3}|[A-Z][A-Z0-9]|[0-9][A-Z])( ?)(\d{1,4})\b')
        .allMatches(text)
        .where((m) => _isMailFlightMatch(text, m))
        .toList();
    final out = <ImportedFlight>[];
    String? lastDate;
    var datesLead = false;
    final booking = RegExp(
      r'(?:booking|reservation|confirmation|PNR|예약)[^\n:]{0,24}[:\s]+([A-Z0-9]{6})\b',
      caseSensitive: false,
    ).firstMatch(text)?[1];
    for (var i = 0; i < numbers.length; i++) {
      final m = numbers[i];
      final start = i == 0 ? 0 : numbers[i - 1].end;
      final end = i + 1 < numbers.length ? numbers[i + 1].start : text.length;
      final after = text.substring(m.end, end);
      final before = text.substring(start, m.start);
      final codes = _mailAirports(after);
      final from = codes.firstOrNull;
      final to = from == null ? null : codes.where((c) => c != from).firstOrNull;
      if (from == null || to == null) {
        skipped++;
        continue;
      }
      // A date on the flight's own line is sure. Otherwise the first flight
      // tells whether this mail puts dates above its flights or below.
      final above = _nearestAbove(before);
      if (i == 0) datesLead = above != null;
      final date = readDate(after.split('\n').first) ??
          (datesLead ? above ?? lastDate : null) ??
          readDate(after) ??
          above ??
          lastDate;
      if (date == null) {
        skipped++;
        continue;
      }
      lastDate = date;
      final times = [
        for (final t in RegExp(r'\b\d{1,2}:\d{2}(?:\s*[AaPp][Mm])?').allMatches(after))
          ?readTime(' ${t[0]}'),
      ];
      final airline = _byCode[m[1]];
      final prefix = (m[1]!.length == 3 && airline != null && airline.code != 'N/A' && airline.code.isNotEmpty)
          ? airline.code
          : m[1]!;
      out.add(
        _make(
          date: date,
          from: from,
          to: to,
          airline: airline,
          number: '$prefix ${m[3]}',
          dep: times.firstOrNull,
          arr: times.length > 1 ? times[1] : null,
          cabin: RegExp(r'premium economy|business|first class', caseSensitive: false).firstMatch(after)?[0] == null
              ? null
              : _cabin(RegExp(r'premium economy|business|first class', caseSensitive: false).firstMatch(after)![0]!),
          extra: FlightExtra(
            seat: RegExp(r'(?:seat|좌석)[^\n0-9]{0,8}(\d{1,2}[A-K])\b', caseSensitive: false).firstMatch(after)?[1] ?? '',
            booking: booking?.toUpperCase() ?? '',
          ),
        ),
      );
    }
    return out;
  }
}

/// Every flight as a CSV that spreadsheets and other flight apps read.
String csvOf(Iterable<FlightLog> logs, FlightExtra Function(FlightLog) extraOf) {
  String cell(String? s) {
    var v = s ?? '';
    // A leading formula sign would run as a formula in a spreadsheet.
    if (RegExp(r'^[=+@]').hasMatch(v)) v = "'$v";
    return v.contains(RegExp('[",\n\r]')) ? '"${v.replaceAll('"', '""')}"' : v;
  }

  final rows = [
    'Date,Flight number,From,To,Dep time,Arr time,Duration,Airline,Aircraft,Registration,Seat number,Flight class,Delay,Canceled,Note',
    for (final l in logs)
      [
        l.date,
        l.flightNumber,
        l.departureIata,
        l.arrivalIata,
        l.scheduledDepartureTime,
        l.scheduledArrivalTime,
        l.duration,
        l.airlineName,
        l.aircraft,
        extraOf(l).tail,
        extraOf(l).seat,
        l.seatClass,
        l.delay,
        l.isCanceled ? 'true' : 'false',
        l.memo,
      ].map(cell).join(','),
  ];
  return '${rows.join('\n')}\n';
}
