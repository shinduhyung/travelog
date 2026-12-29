// The flight tools inside the Flights tab, Flight Hub and Flight Logs.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/flight_plus/departure_board.dart';
import 'package:jidoapp/flight_plus/distance_cards.dart';
import 'package:jidoapp/flight_plus/flight_calendar.dart';
import 'package:jidoapp/flight_plus/flight_detail.dart';
import 'package:jidoapp/flight_plus/flight_row.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/import_screen.dart';
import 'package:jidoapp/flight_plus/next_flight_card.dart';
import 'package:jidoapp/flight_plus/passport_screen.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/screens/flight_hub_screen.dart';
import 'package:jidoapp/screens/flight_log_list_screen.dart';
import 'package:jidoapp/screens/flights_menu_screen.dart';
import 'package:jidoapp/widgets/flight_design/flight_design_prefs.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flight_plus_fakes.dart';

Future<void> run(WidgetTester tester, [int milliseconds = 800]) async {
  for (var t = 0; t < milliseconds; t += 200) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

final ports = {for (final a in fakeAirports) a.iataCode: a};

Widget large(Widget child, double scale) => Builder(
  builder: (c) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
    child: child,
  ),
);

/// Flights ahead of the real clock, which the Flights tab uses.
List<FlightLog> ahead() {
  final day = DateTime.now().add(const Duration(days: 2)).toIso8601String().substring(0, 10);
  return [
    ...sampleLogs().where((l) => l.id.startsWith('p')),
    flight('soon', 'KE 901', 'Korean Air', 'ICN', 'CDG', day, dep: '12:05', arr: '18:30', duration: '14h 25m', terminal: '2', gate: '248'),
  ];
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlightExtras.instance.reset();
  });

  test('the next flight skips cancelled ones and may be none', () {
    expect(nextFlightOf(sampleLogs(), ports, fakeNow)!.log.id, 'live');
    expect(nextFlightOf(sampleLogs().where((l) => l.id.startsWith('p')), ports, fakeNow), isNull);
    final off = flight('c', 'KE 1', 'Korean Air', 'ICN', 'CDG', '2026-12-26', dep: '10:00', cancelled: true);
    expect(nextFlightOf([off], ports, fakeNow), isNull);
  });

  testWidgets('ticket: every design, in the air, ahead and without times', (tester) async {
    final flights = FakeFlights();
    final bare = flight('b', 'KE 5', 'Unknown Air', 'ICN', 'XXX', '2027-02-01');
    for (final (width, scale) in [(362.0, 1.0), (284.0, 1.8)]) {
      phone(tester, Size(width + 40, 1900));
      for (final (name, log) in [('air', flights.allFlightLogs[0]), ('next', flights.allFlightLogs[1]), ('bare', bare)]) {
        final f = LoggedFlight(log, ports);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          deckApp(
            large(
              Scaffold(
                backgroundColor: const Color(0xFF55606F),
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final style in FlightMenuStyle.values)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                          child: NextFlightCard(
                            style: style,
                            flight: f,
                            view: FlightView.of(log, flights.airlines, ports),
                            now: fakeNow,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              scale,
            ),
          ),
        );
        await run(tester, 200);
        expect(tester.takeException(), isNull, reason: '$name $width');
        await shot(tester, 'ticket_${name}_${width.round()}');
      }
    }
  });

  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('menu: ticket in every design at ${size.width}', (tester) async {
      phone(tester, size);
      await tester.pumpWidget(deckApp(const FlightsMenuScreen(), flights: FakeFlights(ahead())));
      await run(tester);
      for (final style in FlightMenuStyle.values) {
        await FlightDesignPrefs.setMenu(style);
        await run(tester);
        expect(tester.takeException(), isNull, reason: style.name);
        for (final key in [
          'next-flight', 'menu-share', 'menu-map', 'menu-hub', 'hub-flight-logs', 'hub-add-flight', 'menu-airports', 'menu-airlines', //
        ]) {
          expect(find.byKey(ValueKey(key)), findsOneWidget, reason: '${style.name} $key');
        }
        // The ticket must not swallow the buttons on the map above it.
        expect(find.byKey(const ValueKey('flights-menu-design')).hitTestable(), findsOneWidget, reason: style.name);
        if (size.width == 390) await shot(tester, 'merge_menu_${style.index + 1}_${style.name}');
      }
      await FlightDesignPrefs.setMenu(FlightMenuStyle.nightSheet);
      await run(tester);
      await tester.tap(find.byKey(const ValueKey('next-flight')));
      await run(tester);
      expect(find.byType(FlightDetailScreen), findsOneWidget);
    });
  }

  testWidgets('menu: no ticket without a flight ahead', (tester) async {
    phone(tester);
    await tester.pumpWidget(deckApp(const FlightsMenuScreen(), flights: FakeFlights(ahead()..removeLast())));
    await run(tester);
    expect(find.byType(NextFlightCard), findsNothing);
    await shot(tester, 'merge_menu_none');
  });

  testWidgets('hub: passport, Earth and Moon, calendar', (tester) async {
    phone(tester);
    await tester.pumpWidget(deckApp(FlightHubScreen(now: fakeNow)));
    await run(tester);
    expect(tester.takeException(), isNull);
    await shot(tester, 'merge_hub_1');
    final height = tester.getSize(find.byType(DistanceCards)).height;
    await tester.tap(find.byKey(const ValueKey('distance-moon')));
    await run(tester);
    expect(find.byType(MoonCard), findsOneWidget);
    expect(find.text('laps'), findsNothing);
    expect(tester.getSize(find.byType(DistanceCards)).height, height);
    expect((await SharedPreferences.getInstance()).getString('flight_distance_card'), 'moon');
    await shot(tester, 'merge_hub_2_moon');
    await tester.scrollUntilVisible(find.byType(FlightCalendarCard), 200, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await run(tester);
    expect(find.byKey(const ValueKey('calendar-day-24')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('calendar-back')));
    await run(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('calendar-day-2')));
    await tester.tap(find.byKey(const ValueKey('calendar-day-2')));
    await run(tester);
    await shot(tester, 'merge_hub_3_calendar');
    final row = find.descendant(of: find.byType(FlightCalendarCard), matching: find.byType(FlightRow));
    expect(row, findsOneWidget);
    await tester.ensureVisible(row);
    await run(tester, 200);
    await tester.tap(row);
    await run(tester);
    expect(find.byType(FlightDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    // The choice is kept for the next visit.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(deckApp(FlightHubScreen(now: fakeNow)));
    await run(tester);
    expect(find.byType(MoonCard), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fhub-passport')));
    await run(tester);
    expect(find.byType(PassportScreen), findsOneWidget);
  });

  testWidgets('hub: small phone with large text, and an empty log', (tester) async {
    phone(tester, const Size(320, 3200));
    await tester.pumpWidget(deckApp(large(FlightHubScreen(now: fakeNow), 1.6)));
    await run(tester);
    expect(tester.takeException(), isNull);
    await shot(tester, 'merge_hub_small');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(deckApp(FlightHubScreen(now: fakeNow), flights: FakeFlights([])));
    await run(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(DistanceCards), findsNothing);
  });

  testWidgets('distance cards at every stage', (tester) async {
    phone(tester, const Size(780, 1400));
    final world = FakeCountries().allCountries;
    await tester.pumpWidget(
      deckApp(
        Material(
          child: Column(
            children: [
              for (final km in [0, 9200, 36818, 95325, 261000, 500000])
                Row(
                  children: [
                    SizedBox(width: 362, height: 214, child: EarthLapCard(km: km, homeLongitude: 126.4, world: world)),
                    SizedBox(width: 362, height: 214, child: MoonCard(km: km, world: world)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    await run(tester, 200);
    expect(tester.takeException(), isNull);
    expect(find.text('Back from the Moon'), findsOneWidget);
    await shot(tester, 'merge_distance');
  });

  testWidgets('logs: search, detail, tools', (tester) async {
    phone(tester);
    await tester.pumpWidget(deckApp(const FlightLogListScreen()));
    await run(tester);
    expect(tester.takeException(), isNull);
    await shot(tester, 'merge_logs_1');
    await tester.enterText(find.byKey(const ValueKey('flight-search')), 'sydney 2026');
    await run(tester);
    expect(find.byKey(const ValueKey('flight-item-p3')), findsOneWidget);
    expect(find.byKey(const ValueKey('flight-item-p1')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('flight-search')), 'nowhere');
    await run(tester);
    expect(find.text('No flights found'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('flight-search')), '');
    await run(tester);
    Future<void> more(String id) async {
      await tester.tap(find.byKey(const ValueKey('flight-more')));
      await run(tester);
      if (id == 'unit') await shot(tester, 'merge_logs_2_more');
      await tester.tap(find.byKey(ValueKey('flight-more-$id')));
      await run(tester);
      expect(tester.takeException(), isNull, reason: id);
    }

    await more('unit');
    expect(showMiles, isTrue);
    await FlightExtras.instance.setMiles(false);
    await more('board');
    expect(find.byType(DepartureBoardScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(DepartureBoardScreen))).pop();
    await run(tester);
    await more('import');
    expect(find.byType(FlightImportScreen), findsOneWidget);
    await shot(tester, 'merge_import');
    Navigator.of(tester.element(find.byType(FlightImportScreen))).pop();
    await run(tester);
    await tester.tap(find.byKey(const ValueKey('flight-view-toggle')));
    await run(tester);
    await tester.tap(find.byKey(const ValueKey('compact-flight-home')));
    await run(tester);
    expect(find.byType(FlightDetailScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('detail-edit')), findsOneWidget);
  });

  testWidgets('logs: dark design on a small phone, and an empty log', (tester) async {
    phone(tester, const Size(320, 640));
    await FlightDesignPrefs.setLog(FlightLogStyle.wallet);
    await tester.pumpWidget(deckApp(large(const FlightLogListScreen(), 1.6)));
    await run(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(deckApp(const FlightLogListScreen(), flights: FakeFlights([])));
    await run(tester);
    expect(find.byKey(const ValueKey('flight-import-empty')), findsOneWidget);
    await FlightDesignPrefs.setLog(FlightLogStyle.routeMap);
  });

  test('calendar weeks and months', () {
    // 1 October 2026 is a Thursday, 1 November 2026 a Sunday.
    expect(leadingBlanks(2026, 10, 0), 4);
    expect(leadingBlanks(2026, 10, 1), 3);
    expect(leadingBlanks(2026, 11, 0), 0);
    expect(leadingBlanks(2026, 11, 1), 6);
    final months = flightMonths([for (final l in sampleLogs()) LoggedFlight(l, ports)]);
    expect(months.first, 2024 * 12 + 5);
    expect(months.last, 2027 * 12);
  });
}
