import 'package:flutter/foundation.dart';

import '../../models/trip_log_entry.dart';
import '../../trips/trip_facts.dart';
import '../models/trip_summary.dart';

/// The traveller's trip logs as friends may see them: newest first, without
/// notes or photos.
({List<TripSummary> trips, int count}) summarizeTrips(
  Iterable<Map<String, dynamic>> docs,
) {
  final places = PlaceIndex.last ?? PlaceIndex(const [], const []);
  final entries = <TripLogEntry>[];
  for (final data in docs) {
    try {
      entries.add(TripLogEntry.fromMap(data));
    } catch (e) {
      debugPrint('Unreadable trip log for the profile: $e');
    }
  }
  final all = [for (final e in entries) (e, TripFacts.of(e, places))]
    ..sort((a, b) => (b.$2.start ?? b.$1.date).compareTo(a.$2.start ?? a.$1.date));
  String? day(DateTime? d) => d?.toIso8601String().substring(0, 10);
  return (
    count: all.length,
    trips: [
      for (final (e, facts) in all.take(TripSummary.maxTrips))
        TripSummary(
          title: e.title,
          start: day(facts.start),
          end: day(facts.end),
          flags: facts.flags,
          cities: {for (final s in facts.stops) s.name}.toList(),
          landmarks: {
            for (final l in e.summary?.landmarks ?? const <AiLandmarkLog>[]) l.name,
          }.toList(),
          flights: [
            for (final a in e.summary?.flights ?? const <AirlineLog>[])
              for (final f in a.flights)
                if (f.origin.isNotEmpty && f.destination.isNotEmpty)
                  '${f.origin}-${f.destination}',
          ],
        ),
    ],
  );
}
