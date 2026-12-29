import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/social/models/social_profile.dart';
import 'package:jidoapp/social/services/trip_summaries.dart';
import 'package:jidoapp/trips/trip_companions.dart';

TripLogEntry trip() => TripLogEntry(
  id: 'a1',
  title: 'Kyoto days',
  content: 'my private memo',
  date: DateTime(2026, 4, 1),
  startDate: DateTime(2026, 4, 2),
  endDate: DateTime(2026, 4, 5),
  photos: const ['/phone/1.jpg'],
  summary: AiSummary(
    landmarks: [AiLandmarkLog(name: 'Kinkaku-ji', note: 'gold', photos: const ['/phone/2.jpg'])],
    flights: [
      AirlineLog(flights: [FlightDetail(origin: 'ICN', destination: 'KIX')]),
    ],
  ),
);

void main() {
  test('a companion gets the same trip without the photo files', () {
    final record = sharedRecord(trip());
    expect(jsonEncode(record), isNot(contains('/phone/')));
    final copy = entryFromInvite(TripInvite(id: 'x', from: 'u1', fromName: 'A', title: 'Kyoto days', trip: record));
    expect(copy.id, 'shared_u1_a1');
    expect(copy.title, 'Kyoto days');
    expect(copy.content, 'my private memo');
    expect(copy.startDate, DateTime(2026, 4, 2));
    expect(copy.summary!.landmarks.single.name, 'Kinkaku-ji');
    expect(copy.summary!.flights.single.flights.single.destination, 'KIX');
  });

  test('friends see where a trip went, never what was written', () {
    final logs = summarizeTrips([trip().toMap()]);
    expect(logs.count, 1);
    final shown = logs.trips.single.toMap();
    expect(shown['l'], ['Kinkaku-ji']);
    expect(shown['f'], ['ICN-KIX']);
    expect(shown['s'], '2026-04-02');
    expect(jsonEncode(shown), isNot(contains('memo')));
    expect(jsonEncode(shown), isNot(contains('gold')));
  });

  test('turning trips off clears them', () {
    final hidden = SocialProfile.hiddenFields(const PrivacySettings(trips: false));
    expect(hidden['trips'], isEmpty);
    expect(hidden['tripCount'], 0);
  });
}
