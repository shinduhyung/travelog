// A very long log must stay quick. Numbers are printed, limits are generous.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/screens/flight_hub_screen.dart';
import 'package:jidoapp/screens/flight_log_list_screen.dart';
import 'package:jidoapp/flight_plus/flight_detail.dart';
import 'package:jidoapp/flight_plus/flight_replay.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/passport_screen.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flight_plus_fakes.dart';

void main() {
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlightExtras.instance.reset();
  });

  testWidgets('a thousand flights', (tester) async {
    phone(tester);
    final codes = [for (final a in fakeAirports) a.iataCode];
    final logs = <FlightLog>[
      for (var i = 0; i < 1000; i++)
        flight(
          'n$i', 'KE ${100 + i % 400}', ['Korean Air', 'Emirates', 'Qantas'][i % 3],
          codes[i % 11], codes[(i * 7 + 3) % 11],
          DateTime.utc(2010, 1, 1 + i * 6).toIso8601String().substring(0, 10),
          dep: '10:00', arr: '18:00', aircraft: ['Airbus A320', 'Boeing 737-900'][i % 2],
          delay: i % 4 == 0 ? '30m' : null,
        ),
    ];
    final provider = FakeFlights(logs);
    final watch = Stopwatch();
    Future<int> time(String name, Future<void> Function() job) async {
      watch
        ..reset()
        ..start();
      await job();
      watch.stop();
      debugPrint('SPEED $name ${watch.elapsedMilliseconds} ms');
      expect(tester.takeException(), isNull, reason: name);
      return watch.elapsedMilliseconds;
    }

    await time('warm up', () => tester.pumpWidget(deckApp(FlightHubScreen(now: fakeNow), flights: provider)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final frame = await time('hub rebuild', () async {
      provider.notifyListeners();
      await tester.pump();
    });
    await tester.pumpWidget(const SizedBox());
    await time('logs', () => tester.pumpWidget(deckApp(const FlightLogListScreen(), flights: provider)));
    await time('search', () => tester.enterText(find.byKey(const ValueKey('flight-search')), 'sydney').then((_) => tester.pump()));
    await tester.pumpWidget(const SizedBox());
    await time('detail', () => tester.pumpWidget(deckApp(FlightDetailScreen(log: logs[900], now: fakeNow), flights: provider)));
    await time('detail tick', () async {
      provider.notifyListeners();
      await tester.pump();
    });
    await tester.pumpWidget(const SizedBox());
    await time('passport', () => tester.pumpWidget(deckApp(PassportScreen(now: fakeNow), flights: provider)));
    await tester.pumpWidget(const SizedBox());
    final stats = PassportStats.of(logs, {for (final a in fakeAirports) a.iataCode: a}, now: fakeNow);
    await tester.pumpWidget(deckApp(FlightReplayScreen(stats: stats)));
    final replay = await time('replay 10 frames', () async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 3));
      }
    });
    expect(frame, lessThan(1500));
    expect(replay, lessThan(2500));
  });
}
