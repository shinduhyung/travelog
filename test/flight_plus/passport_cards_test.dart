import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_covers.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_screen.dart';
import 'package:jidoapp/flight_plus/passport_shelf.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/passport_style.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';

import 'flight_plus_fakes.dart';

/// A traveller with far more than fits on a page.
final many = [
  for (final (i, (code, city, country, lat, lon)) in const [
    ('NRT', 'Tokyo', 'JP', 35.8, 140.4), ('BKK', 'Bangkok', 'TH', 13.7, 100.7), ('SIN', 'Singapore', 'SG', 1.4, 103.9),
    ('HAN', 'Hanoi', 'VN', 21.2, 105.8), ('MNL', 'Manila', 'PH', 14.5, 121.0), ('DPS', 'Bali', 'ID', -8.7, 115.2),
    ('KUL', 'Kuala Lumpur', 'MY', 2.7, 101.7), ('DEL', 'Delhi', 'IN', 28.6, 77.1), ('IST', 'Istanbul', 'TR', 41.3, 28.7),
    ('FRA', 'Frankfurt', 'DE', 50.0, 8.6), ('AMS', 'Amsterdam', 'NL', 52.3, 4.8), ('MAD', 'Madrid', 'ES', 40.5, -3.6),
    ('FCO', 'Rome', 'IT', 41.8, 12.2), ('ZRH', 'Zurich', 'CH', 47.5, 8.5), ('VIE', 'Vienna', 'AT', 48.1, 16.6),
    ('CAI', 'Cairo', 'EG', 30.1, 31.4), ('AKL', 'Auckland', 'NZ', -37.0, 174.8), ('YVR', 'Vancouver', 'CA', 49.2, -123.2),
    ('GRU', 'Sao Paulo', 'BR', -23.4, -46.5), ('EZE', 'Buenos Aires', 'AR', -34.8, -58.5),
  ].indexed)
    (Airport(iataCode: code, name: city, country: country, city: city, latitude: lat, longitude: lon), 2015 + i % 12, i),
];
const types = ['Boeing 777-300ER', 'Airbus A380-800', 'Airbus A350-900', 'Airbus A321neo', 'Boeing 737-800', 'Boeing 787-9', 'Boeing 747-8', 'ATR 72', 'Embraer 190', 'Airbus A330-300'];

void main() {
  setUpAll(loadFonts);

  final airports = {for (final a in [...fakeAirports, for (final m in many) m.$1]) a.iataCode: a};
  final heavy = <FlightLog>[
    ...sampleLogs(),
    for (final (a, year, i) in many)
      for (var k = 0; k <= i % 4; k++) ...[
        flight('o$i$k', 'KE ${600 + i}', 'Korean Air', 'ICN', a.iataCode, '$year-0${1 + i % 9}-1$k', dep: '1${i % 10}:20', aircraft: types[(i + k) % 10], delay: i.isEven ? '${i * 6 + 5}m' : null),
        flight('b$i$k', 'KE ${601 + i}', 'Korean Air', a.iataCode, 'ICN', '$year-0${1 + i % 9}-2$k', dep: '0${i % 10}:20', aircraft: types[(i + k) % 10]),
      ],
  ];
  CardData data(BuildContext context, {int? year, List<FlightLog>? logs}) {
    PassportStats of(int? y) => PassportStats.of(logs ?? sampleLogs(), airports, year: y, now: fakeNow);
    return passportData(context, of(year), home: airports['ICN'], previous: year == null ? null : of(year - 1), holder: 'Alex Morgan');
  }

  Widget sheet(List<Widget> Function(BuildContext) cards) => deckApp(
    Scaffold(
      backgroundColor: Pp.desk,
      body: Builder(builder: (context) => Wrap(spacing: 10, runSpacing: 10, children: cards(context))),
    ),
  );

  for (final (name, logs, year) in [
    ('all', null, null as int?),
    ('year', null, 2025),
    ('many', heavy, null),
    ('empty', <FlightLog>[], null),
  ]) {
    testWidgets('pages: $name', (tester) async {
      phone(tester, const Size(1480, 1040));
      await tester.pumpWidget(sheet((c) {
        final d = data(c, logs: logs, year: year);
        return [
          for (final kind in PassportCardKind.values) PassportCard(kind: kind, data: d, onAll: () {}),
        ];
      }));
      expect(tester.takeException(), isNull);
      await shot(tester, 'pages_$name');
    });
  }

  testWidgets('every number of picks fits its page', (tester) async {
    phone(tester, const Size(4500, 1600));
    await tester.pumpWidget(sheet((c) {
      final d = data(c, logs: heavy);
      return [
        for (final (kind, shelf) in const [(PassportCardKind.stamps, Shelf.stamps), (PassportCardKind.airports, Shelf.airports), (PassportCardKind.aircraft, Shelf.aircraft)])
          for (var n = 1; n <= 12; n++)
            PassportCard(kind: kind, data: d, onAll: () {}, style: PassportStyle(pattern: PaperPattern.values[n % 8], tint: PaperTint.values[n % 4], rules: {shelf: PickRule(count: n.clamp(1, shelf.most), order: PickOrder.most)})),
      ];
    }));
    expect(tester.takeException(), isNull);
    await shot(tester, 'pages_counts');
  });

  testWidgets('covers draw in every size', (tester) async {
    phone(tester, const Size(1100, 700));
    await tester.pumpWidget(sheet((c) {
      final d = data(c);
      return [
        PassportCover(cover: PassportStyle.travelog, data: d, width: 440, shadow: true),
        for (final code in ['MINE', 'JPN', 'USA', 'FRA', 'XXX']) PassportCover(cover: code, data: d, width: 180),
      ];
    }));
    expect(tester.takeException(), isNull);
    await shot(tester, 'covers');
  });

  for (final shelf in Shelf.values) {
    testWidgets('everything on one screen: ${shelf.name}', (tester) async {
      phone(tester);
      for (var sort = 0; sort < 3; sort++) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(deckApp(Builder(builder: (c) => ShelfScreen(shelf: shelf, data: data(c, logs: heavy)))));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('shelf-sort-$sort')), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        await shot(tester, 'shelf_${shelf.name}_$sort');
      }
    });
  }

  test('aircraft sizes are found by name', () {
    expect(frameOf('Airbus A380-800').length, 72.7);
    expect(frameOf('Boeing 777-300ER').span, 64.8);
    expect(frameOf('Boeing 737 MAX 8').length, 39.5);
    expect(frameOf('Embraer 190').length, isNot(75));
    expect(frameOf('Something new').span, 36);
  });
}
