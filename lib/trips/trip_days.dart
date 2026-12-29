import 'package:jidoapp/trips/trip_facts.dart';

/// Something done on a day of the trip.
class TripActivity {
  const TripActivity(this.emoji, this.text);

  final String emoji, text;
}

class TripDay {
  const TripDay(this.date, this.weekday, this.activities);

  /// Null for a text without days.
  final DateTime? date;
  final String weekday;
  final List<TripActivity> activities;

  TripDay withActivities(List<TripActivity> all) => TripDay(date, weekday, all);
}

/// The pictures an activity can have.
const tripEmojis = ['🛫', '🛬', '✈️', '🚄', '🚌', '🚗', '🏨', '🍽️', '☕', '🏛️', '🌳', '🛍️', '📍', '🌊', '⛰️', '🎡', '📸'];

final _emoji = RegExp(r'^[\u{1F300}-\u{1F9FF}\u{2600}-\u{26FF}\u{2700}-\u{27BF}]\u{FE0F}?\s*', unicode: true);

String emojiFor(String activity) {
  final t = activity.toLowerCase();
  bool any(List<String> words) => words.any((w) => RegExp('\\b$w').hasMatch(t));
  if (any(['airport', 'flight', 'terminal'])) return '🛫';
  if (any(['arrival', 'arrive', 'landed'])) return '🛬';
  if (any(['train', 'station'])) return '🚄';
  if (any(['bus\\b'])) return '🚌';
  if (any(['hotel', 'check-in', 'check in'])) return '🏨';
  if (any(['coffee', 'cafe', 'café'])) return '☕';
  if (any(['eat\\b', 'ate\\b', 'food', 'breakfast', 'lunch', 'dinner', 'restaurant'])) return '🍽️';
  if (any(['museum', 'gallery'])) return '🏛️';
  if (any(['shopping', 'market'])) return '🛍️';
  return '📍';
}

/// A line keeps the picture it was saved with when it is one of ours; the AI's
/// other ones give way to a fitting one.
TripActivity _activity(String line) {
  final own = _emoji.firstMatch(line);
  final text = own == null ? line : line.substring(own.end).trim();
  final picture = own?.group(0)!.trim().replaceAll('\u{FE0F}', '');
  final kept = tripEmojis.where((e) => e.replaceAll('\u{FE0F}', '') == picture).firstOrNull;
  return TripActivity(kept ?? emojiFor(text), text);
}

/// The days in a saved itinerary, "📅 2026-05-03 (Sun)" over the lines of the
/// day. A text without any is one page; lines before the first day come as a
/// page without a date.
List<TripDay> readDays(String itinerary) {
  final days = <TripDay>[], loose = <TripActivity>[];
  final head = RegExp(r'^.{0,20}?(\d{4}-\d{2}-\d{2})\s*\(([^)]+)\)');
  for (final raw in itinerary.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || line == '---' || line == '📅 Itinerary ()') continue;
    final day = head.firstMatch(line);
    if (day != null) {
      days.add(TripDay(DateTime.parse(day.group(1)!), day.group(2)!, []));
    } else {
      (days.isEmpty ? loose : days.last.activities).add(_activity(line));
    }
  }
  return [if (loose.isNotEmpty) TripDay(null, '', loose), ...days];
}

String writeDays(List<TripDay> days) => [
  for (final d in days) ...[
    if (d.date != null) '📅 ${d.date!.toIso8601String().substring(0, 10)} (${d.weekday})',
    '',
    for (final a in d.activities) '${a.emoji} ${a.text}',
    '',
  ],
].join('\n');

/// Where the traveller was on [day]; on a day of moving on, the new place.
TripStop? stopOn(List<TripStop> stops, DateTime day) {
  TripStop? there;
  for (final s in stops) {
    if (s.arrival == null || daysBetween(s.arrival!, day) < 0) continue;
    if (s.departure != null && daysBetween(day, s.departure!) < 0) continue;
    there = s;
  }
  return there;
}
