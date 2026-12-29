import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:jidoapp/screens/airline_stats_screen.dart';
import 'package:jidoapp/utils/flight_input.dart';
import 'package:jidoapp/widgets/airport_visit_parts.dart';
import 'package:jidoapp/widgets/flight_design/airline_banner.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';

FlightLog _log(String name, String code, {int times = 1, bool canceled = false}) =>
    FlightLog(
      flightNumber: '1',
      times: times,
      date: 'Unknown',
      airlineName: name,
      airlineCode: code,
      isCanceled: canceled,
    );

void main() {
  final airlines = [
    for (final j
        in json.decode(File('assets/airlines.json').readAsStringSync()) as List)
      Airline.fromJson(j),
  ];

  test('typed prices keep separators and decimals', () {
    expect(parseAmount('1,234'), 1234);
    expect(parseAmount('1,234.56'), 1234.56);
    expect(parseAmount('1.234,56'), 1234.56);
    expect(parseAmount('12,5'), 12.5);
    expect(parseAmount('abc'), isNull);
    expect(parseAmount(amountText(149.9)), 149.9);
    expect(amountText(150), '150');
  });

  test('a flight finds its own airline when the code is shared', () {
    expect(airlineOfLog(_log('Turkish Airlines', 'TK'), airlines)?.name,
        'Turkish Airlines');
    expect(airlineOfLog(_log('Peach Aviation', 'MM'), airlines)?.name,
        'Peach Aviation');
    expect(RankedAirlines(airlines).find('Peach', 'MM')?.name, 'Peach Aviation');
  });

  test('canceled flights are not flown', () {
    final airline = Airline(name: 'A', code: 'AA', logs: [
      _log('A', 'AA', times: 3),
      _log('A', 'AA', canceled: true),
    ]);
    expect(airline.flownTimes, 3);
  });

  test('added airlines have their banner', () {
    for (final name in [
      'Peach Aviation', 'FlyArystan', 'Super Air Jet', 'TransNusa',
      'Jambojet', 'Viva Aerobus', 'Chongqing Airlines',
    ]) {
      final airline = airlines.singleWhere((a) => a.name == name);
      expect(File(airlineBannerPath(airline)).existsSync(), isTrue, reason: name);
    }
  });

  test('airlines sharing a code each get their own banner', () {
    final airlines = (json.decode(
      File('assets/airlines.json').readAsStringSync(),
    ) as List).map((a) => Airline.fromJson(a)).toList();
    final own = <String, Set<String>>{};
    for (final a in airlines) {
      final path = airlineBannerPath(a);
      if (path.contains('__')) {
        expect(File(path).existsSync(), isTrue, reason: '${a.name} $path');
        own.putIfAbsent(path, () => {}).add(a.name);
      }
    }
    expect(own, hasLength(129));
    expect(own.values.every((names) => names.length == 1), isTrue);
  });

  test('a use keeps its memo and photos, and old records still load', () {
    final old = AirportVisitEntry.fromJson({'year': 2026});
    expect(old.memo, isNull);
    expect(old.photos, isEmpty);
    expect(old.toJson().containsKey('memo'), isFalse);
    old
      ..memo = 'Gate moved'
      ..photos = ['a.jpg'];
    final back = AirportVisitEntry.fromJson(
      json.decode(json.encode(old.toJson())),
    );
    expect(back.memo, 'Gate moved');
    expect(back.photos, ['a.jpg']);
  });

  test('the year menu always holds the saved year once', () {
    final now = DateTime.now().year;
    for (final year in [null, now, now + 1, now + 3, 1900]) {
      expect(airportVisitYears(year).where((y) => y == year), hasLength(1));
    }
  });

  testWidgets('lounge minutes keep what is typed', (tester) async {
    int? minutes = 90;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => LoungeDurationFields(
              minutes: minutes,
              onChanged: (m) => setState(() => minutes = m),
            ),
          ),
        ),
      ),
    );
    expect(find.text('1'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '75');
    await tester.pump();
    expect(minutes, 135);
    expect(find.text('75'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.enterText(find.byType(TextFormField).last, '');
    await tester.pump();
    expect(minutes, isNull);
  });
}
