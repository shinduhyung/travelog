/// One trip as friends see it in a profile: where it went, never what was
/// written about it.
class TripSummary {
  const TripSummary({
    required this.title,
    this.start,
    this.end,
    this.flags = const [],
    this.cities = const [],
    this.landmarks = const [],
    this.flights = const [],
  });

  final String title;

  /// "2026-10-05".
  final String? start, end;

  /// Two-letter country codes.
  final List<String> flags;
  final List<String> cities;
  final List<String> landmarks;

  /// "ICN-NRT".
  final List<String> flights;

  static const maxTrips = 100;
  static const _maxNames = 60;

  factory TripSummary.fromMap(Map map) {
    List<String> strings(String key) =>
        (map[key] as List?)?.map((e) => e.toString()).toList() ?? const [];
    return TripSummary(
      title: map['n']?.toString() ?? '',
      start: map['s']?.toString(),
      end: map['e']?.toString(),
      flags: strings('c'),
      cities: strings('p'),
      landmarks: strings('l'),
      flights: strings('f'),
    );
  }

  Map<String, dynamic> toMap() => {
    'n': title,
    's': ?start,
    'e': ?end,
    if (flags.isNotEmpty) 'c': flags,
    if (cities.isNotEmpty) 'p': cities.take(_maxNames).toList(),
    if (landmarks.isNotEmpty) 'l': landmarks.take(_maxNames).toList(),
    if (flights.isNotEmpty) 'f': flights.take(_maxNames).toList(),
  };
}
