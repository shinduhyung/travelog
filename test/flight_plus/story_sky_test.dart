// The map page of the year story in the years people really have.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/flight_plus/passport_screen.dart';
import 'package:jidoapp/flight_plus/story_art.dart';
import 'package:jidoapp/flight_plus/story_sky.dart' as sky;
import 'package:jidoapp/models/airline_model.dart';

import 'flight_plus_fakes.dart';

void main() {
  setUpAll(loadFonts);

  test('the sky follows the hour, also past midnight', () {
    expect(sky.skyAt(0), sky.skyAt(24));
    expect(sky.skyAt(-3), sky.skyAt(21));
    expect(sky.skyAt(12).computeLuminance(), greaterThan(sky.skyAt(23).computeLuminance() * 3));
  });

  final codes = [for (final a in fakeAirports) a.iataCode];
  final cases = <String, List<FlightLog>>{
    'usual': sampleLogs(),
    'many': [
      for (final (i, a) in codes.indexed)
        for (final (j, b) in codes.indexed)
          if (a != b) flight('$a$b', 'KE 1', 'Korean Air', a, b, '2026-05-03', dep: i.isEven ? '${(i * 5 + j) % 24}:10'.padLeft(5, '0') : null),
    ],
    'untimed': [for (final l in sampleLogs()) flight(l.id, 'KE 1', 'Korean Air', l.departureIata!, l.arrivalIata!, '2026-05-03')],
    'hop': [flight('h', 'KE 1203', 'Korean Air', 'GMP', 'CJU', '2026-05-03', dep: '08:00', arr: '09:10')],
  };
  for (final MapEntry(key: name, value: logs) in cases.entries) {
    testWidgets('map page: $name', (tester) async {
      phone(tester, storySize);
      late StoryPage page;
      late TextStyle base;
      Widget at(double t) => deckApp(
        Material(child: Builder(
          builder: (context) {
            page = sky.mapPage(cardDataOf(context, year: 2026, now: fakeNow));
            base = DefaultTextStyle.of(context).style;
            return ColoredBox(
              color: page.color,
              child: Stack(
                children: [for (final s in [null, t]) Positioned.fill(child: CustomPaint(painter: StoryPainter(page, s, base)))],
              ),
            );
          },
        )),
        flights: FakeFlights(logs),
      );
      for (final t in [0.0, 1.6, 6.5]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(at(t));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$name at $t');
        if (t > 0) await shot(tester, 'sky_${name}_$t');
      }
    });
  }
}
