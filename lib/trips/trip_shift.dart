import 'package:jidoapp/models/trip_log_entry.dart';

final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _itineraryHeader = RegExp(
  r'^(\s*📅\s*|.{0,20}?)(\d{4}-\d{2}-\d{2})(?:(\s*\()([^)]+)(\))(.*))?$',
);
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// The same trip [days] later, or earlier when negative.
AiSummary shiftSummary(AiSummary summary, int days) {
  const dates = {'date', 'arrivalDate', 'departureDate', 'visitDate', 'flightDate'};
  Object? move(Object? v, [String? field]) {
    if (v is Map) return <String, dynamic>{for (final e in v.entries) '${e.key}': move(e.value, '${e.key}')};
    if (v is List) return [for (final x in v) move(x)];
    if (dates.contains(field) && v is String && _date.hasMatch(v)) {
      final d = DateTime.tryParse(v);
      if (d == null) return v;
      return DateTime.utc(d.year, d.month, d.day + days).toIso8601String().substring(0, 10);
    }
    return v;
  }

  return AiSummary.fromMap(move(summary.toMap())! as Map<String, dynamic>);
}

/// Shifts `📅 YYYY-MM-DD` day headers in a saved itinerary by [days].
String shiftItinerary(String itinerary, int days) {
  if (days == 0 || itinerary.isEmpty) return itinerary;
  return [
    for (final line in itinerary.split('\n'))
      () {
        final trimmed = line.trimLeft();
        final isEmojiHeader = trimmed.startsWith('📅');
        final m = _itineraryHeader.firstMatch(line);
        if (m == null) return line;
        final hasParen = m.group(3) != null;
        if (!isEmojiHeader && !hasParen) return line;
        final parsed = DateTime.tryParse(m.group(2)!);
        if (parsed == null) return line;
        final moved = DateTime.utc(parsed.year, parsed.month, parsed.day + days);
        final nextDate = moved.toIso8601String().substring(0, 10);
        if (!hasParen) {
          return '${m.group(1)}$nextDate';
        }
        final oldDay = m.group(4)!;
        final nextDay = _weekdays.contains(oldDay) ? _weekdays[moved.weekday - 1] : oldDay;
        return '${m.group(1)}$nextDate${m.group(3)}$nextDay${m.group(5)}${m.group(6) ?? ''}';
      }(),
  ].join('\n');
}
