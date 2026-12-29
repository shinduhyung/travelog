import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/flight_plus/airport_page.dart';
import 'package:jidoapp/flight_plus/deck_share.dart';
import 'package:jidoapp/flight_plus/departure_board.dart';
import 'package:jidoapp/flight_plus/flight_detail.dart';
import 'package:jidoapp/flight_plus/flight_replay.dart';
import 'package:jidoapp/flight_plus/flight_share.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/import_screen.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_covers.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_screen.dart';
import 'package:jidoapp/flight_plus/passport_shelf.dart';
import 'package:jidoapp/flight_plus/passport_style.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/topic_card.dart';
import 'package:jidoapp/flight_plus/year_story.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flight_plus_fakes.dart';

/// Several things here move for ever, so pump by hand.
Future<void> run(WidgetTester tester, [int milliseconds = 2000]) async {
  for (var t = 0; t < milliseconds; t += 200) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

class _Premium extends ChangeNotifier implements SubscriptionService {
  @override
  bool get isPremium => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlightExtras.instance.reset();
  });

  testWidgets('detail of a flight in the air, one ahead and one flown', (tester) async {
    phone(tester, const Size(390, 2300));
    final logs = sampleLogs();
    await FlightExtras.instance.save(logs[1], const FlightExtra(seat: '12A', booking: 'ABC123', travelMinutes: 40));
    for (final (i, name) in [(0, 'air'), (1, 'next'), (2, 'home'), (3, 'flown')]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(deckApp(FlightDetailScreen(log: logs[i], now: fakeNow)));
      await run(tester, 600);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'detail_$name');
    }
  });

  testWidgets('detail: narrow phone and an unknown flight', (tester) async {
    phone(tester, const Size(320, 2400));
    for (final i in [0, sampleLogs().length - 2, sampleLogs().length - 1]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(deckApp(FlightDetailScreen(log: sampleLogs()[i], now: fakeNow)));
      await run(tester, 600);
      expect(tester.takeException(), isNull, reason: '$i');
    }
  });

  testWidgets('detail: seat is saved, share card opens', (tester) async {
    phone(tester);
    // No network here: FLIGHT_ART names a folder of city paintings.
    final art = Platform.environment['FLIGHT_ART'];
    TripArt.debugProvider = (url) {
      final file = Uri.decodeComponent(url.split('/o/').last.split('?').first).split('/').last;
      return FileImage(File('${art ?? 'none'}/$file'));
    };
    addTearDown(() => TripArt.debugProvider = null);
    await tester.pumpWidget(deckApp(FlightDetailScreen(log: sampleLogs().first, now: fakeNow)));
    await run(tester, 600);
    Future<void> open(String key) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey(key)));
      await run(tester, 800);
    }

    await open('detail-seat');
    await tester.enterText(find.byKey(const ValueKey('extra-0')), '7a');
    await tester.ensureVisible(find.byKey(const ValueKey('extra-save')));
    await tester.tap(find.byKey(const ValueKey('extra-save')));
    await run(tester, 800);
    expect(FlightExtras.instance.of(sampleLogs().first).seat, '7A');
    await open('detail-share');
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(FlightShareCard), findsWidgets);
    expect(tester.takeException(), isNull);
    await shot(tester, 'detail_share');
    for (final look in FlightShareLook.values) {
      await open('share-look-${look.name}');
      expect(tester.takeException(), isNull, reason: look.name);
      await shot(tester, 'detail_share_${look.name}');
    }
  });

  testWidgets('passport opens, pages, adds a flight and years', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      ChangeNotifierProvider<SubscriptionService>(create: (_) => _Premium(), child: deckApp(PassportScreen(now: fakeNow))),
    );
    await run(tester, 400);
    await shot(tester, 'passport_1_cover');
    await tester.tap(find.byKey(const ValueKey('passport-cover')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    await shot(tester, 'passport_2_opening');
    await run(tester, 1400);
    expect(find.byKey(const ValueKey('passport-cover')), findsNothing);
    await shot(tester, 'passport_3_open');
    expect(find.text('Hold to light'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('passport-add')));
    await run(tester, 800);
    expect(find.byType(AddFlightLogScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(AddFlightLogScreen))).pop();
    await run(tester, 800);
    expect(find.byType(AddFlightLogScreen), findsNothing);
    await tester.tap(find.byKey(const ValueKey('passport-year-2026')));
    await run(tester, 400);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await run(tester, 800);
    expect(tester.takeException(), isNull);
    await shot(tester, 'passport_5_next');
  });

  testWidgets('passport cover, paper and picks are chosen and kept', (tester) async {
    phone(tester);
    await tester.pumpWidget(deckApp(PassportScreen(now: fakeNow)));
    await run(tester, 400);
    await tester.runAsync(coverNames);
    await tester.tap(find.byKey(const ValueKey('passport-change-cover')));
    await run(tester, 800);
    await shot(tester, 'pp_picker');
    await tester.enterText(find.byKey(const ValueKey('cover-search')), 'japan');
    await run(tester, 200);
    await tester.tap(find.byKey(const ValueKey('cover-JPN')));
    await run(tester, 800);
    expect(PassportStyle.current.value.cover, 'JPN');
    await shot(tester, 'pp_cover_jpn');
    await tester.tap(find.byKey(const ValueKey('passport-cover')));
    await run(tester, 1800);
    await tester.tap(find.byKey(const ValueKey('passport-design')));
    await run(tester, 600);
    await shot(tester, 'pp_design');
    await tester.tap(find.byKey(const ValueKey('pattern-waves')));
    await tester.tap(find.byKey(const ValueKey('segment-2')));
    await run(tester, 300);
    await tester.tap(find.byKey(const ValueKey('paper-sand')));
    await run(tester, 300);
    await shot(tester, 'pp_design_paper');
    await tester.tapAt(const Offset(195, 60));
    await run(tester, 600);
    await tester.tap(find.byKey(const ValueKey('passport-tab-3')));
    await run(tester, 600);
    await shot(tester, 'pp_airports');
    await tester.tap(find.byKey(const ValueKey('passport-shelf')));
    await run(tester, 600);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('shelf-step-1')));
      await tester.pump();
    }
    await run(tester, 300);
    await shot(tester, 'pp_edit');
    await tester.tap(find.byKey(const ValueKey('shelf-order-mine')));
    await run(tester, 800);
    await tester.tap(find.byKey(const ValueKey('shelf-SYD')));
    await run(tester, 300);
    await shot(tester, 'pp_pick');
    await tester.tap(find.byKey(const ValueKey('shelf-done')));
    await run(tester, 800);
    final rule = PassportStyle.current.value.rule(Shelf.airports);
    expect(rule.order, PickOrder.mine);
    expect(rule.mine, isNotEmpty);
    await tester.tapAt(const Offset(195, 60));
    await run(tester, 600);
    await tester.tap(find.byKey(const ValueKey('passport-all-airports')));
    await run(tester, 800);
    expect(find.byType(ShelfScreen), findsOneWidget);
    await shot(tester, 'pp_all_airports');
    expect(tester.takeException(), isNull);
    PassportStyle.current.value = const PassportStyle();
    await PassportStyle.load();
    expect(PassportStyle.current.value.cover, 'JPN');
    expect(PassportStyle.current.value.pattern, PaperPattern.waves);
    PassportStyle.current.value = const PassportStyle();
    (await SharedPreferences.getInstance()).clear();
  });

  testWidgets('story plays to the end', (tester) async {
    for (final (size, name) in [(const Size(390, 844), 'story'), (const Size(320, 568), 'small'), (const Size(800, 1100), 'tablet')]) {
      phone(tester, size);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(deckApp(YearStoryScreen(year: 2026, now: fakeNow, holder: 'Alex Morgan')));
      for (var i = 0; i < 9; i++) {
        if (name == 'story') {
          await run(tester, 1200);
          await shot(tester, 'story_${i}a');
        }
        await run(tester, 4400);
        expect(tester.takeException(), isNull, reason: '$name page $i');
        await shot(tester, '${name}_$i');
        if (i < 8) await tester.tapAt(Offset(size.width * .7, size.height / 2));
        await tester.pump();
      }
      expect(find.text('Share my 2026'), findsOneWidget);
      await tester.tap(find.text('Share my 2026'));
      await run(tester, 600);
      expect(find.byKey(const ValueKey('share-pdf')), findsOneWidget);
      if (name == 'story') await shot(tester, 'story_share');
    }
  });

  testWidgets('replay flies every flight in order', (tester) async {
    phone(tester);
    final ports = {for (final a in fakeAirports) a.iataCode: a};
    final stats = PassportStats.of(sampleLogs(), ports, now: fakeNow);
    final flights = replayOf(stats);
    expect(flights.first.log.id, 'p10');
    expect(flights.last.log.id, 'p2');
    await tester.pumpWidget(deckApp(FlightReplayScreen(stats: stats)));
    await run(tester, 9800);
    expect(tester.takeException(), isNull);
    await shot(tester, 'replay_1');
    await tester.tap(find.byKey(const ValueKey('replay-play')));
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('replay-play')));
    await run(tester, 9000);
    expect(find.byIcon(Icons.replay_rounded), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    await shot(tester, 'replay_2_end');
    phone(tester, const Size(320, 568));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(deckApp(FlightReplayScreen(stats: stats)));
    await run(tester, 1000);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(deckApp(FlightReplayScreen(stats: PassportStats.of(const [], ports, now: fakeNow))));
    expect(tester.takeException(), isNull);
  });

  testWidgets('departures board', (tester) async {
    phone(tester);
    await tester.pumpWidget(deckApp(DepartureBoardScreen(now: fakeNow)));
    await tester.pump(const Duration(milliseconds: 700));
    await shot(tester, 'board_1_turning');
    await run(tester, 4000);
    expect(tester.takeException(), isNull);
    await shot(tester, 'board_2_upcoming');
    await tester.tap(find.byKey(const ValueKey('board-side')));
    await run(tester, 4000);
    await shot(tester, 'board_3_past');
    expect(tester.takeException(), isNull);
  });

  testWidgets('import adds the ticked flights', (tester) async {
    phone(tester);
    final flights = FakeFlights([...sampleLogs()]);
    await tester.pumpWidget(
      deckApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const FlightImportScreen())),
            child: const Text('go'),
          ),
        ),
        flights: flights,
      ),
    );
    await tester.tap(find.text('go'));
    await run(tester, 800);
    await tester.enterText(
      find.byKey(const ValueKey('import-text')),
      'Date,From,To,Flight,Airline\n2023-01-01,ICN,HKG,CX 417,Cathay Pacific\n2026-10-02,ICN,LAX,KE 17,Korean Air\n03/04/2022,ICN,HKG,CX 1,Cathay Pacific',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('import-read')));
    await run(tester, 400);
    expect(find.text('2 flights found'), findsOneWidget);
    await shot(tester, 'import');
    final before = flights.allFlightLogs.length;
    await tester.tap(find.byKey(const ValueKey('import-save')));
    await run(tester, 800);
    expect(flights.allFlightLogs.length, before + 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('airport, airline, aircraft and route pages', (tester) async {
    phone(tester, const Size(390, 1900));
    for (final (topic, name) in [
      (LogTopic.airport, 'CDG'),
      (LogTopic.airline, 'Korean Air'),
      (LogTopic.aircraft, 'Airbus A380-800'),
      (LogTopic.route, 'CDG ↔ ICN'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(deckApp(LogTopicScreen(topic: topic, name: name, now: fakeNow)));
      await run(tester);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'topic_${topic.name}');
    }
  });

  testWidgets('topic share cards', (tester) async {
    phone(tester);
    for (final (topic, name) in [
      (LogTopic.airport, 'ICN'),
      (LogTopic.airline, 'Korean Air'),
      (LogTopic.aircraft, 'Airbus A380-800'),
      (LogTopic.route, 'ICN ↔ LAX'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(deckApp(LogTopicScreen(topic: topic, name: name, now: fakeNow)));
      await run(tester, 400);
      await tester.tap(find.byKey(const ValueKey('topic-share')));
      await run(tester, 800);
      expect(find.byType(TopicShareCard), findsOneWidget);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'share_${topic.name}');
    }
  });

  testWidgets('every page is shared as pictures and as one PDF', (tester) async {
    phone(tester);
    final style = PassportStyle.current.value;
    await tester.pumpWidget(
      deckApp(Scaffold(body: Builder(builder: (context) => const SizedBox(key: ValueKey('here'))))),
    );
    final context = tester.element(find.byKey(const ValueKey('here')));
    final data = cardDataOf(context, year: null, now: fakeNow, holder: 'Alex Morgan');
    final pages = [
      PassportCover(cover: style.cover, data: data),
      for (final kind in PassportCardKind.values) PassportCard(kind: kind, data: data, style: style),
    ];
    late List<ui.Image> images;
    var done = false;
    final work = picturesOf(context, pages, ratio: 2).then((v) {
      images = v;
      done = true;
    });
    for (var i = 0; i < 40 && !done; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    await work;
    expect(images.length, 8);
    expect(images.every((i) => i.width == 720 && i.height == 1024), isTrue);
    await tester.pump();
    expect(find.byType(PassportCover), findsNothing);
    await tester.runAsync(() async {
      final raw = [
        for (final i in images) (i.width, i.height, (await i.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint8List()),
      ];
      final pdf = pdfOf(raw);
      expect(String.fromCharCodes(pdf.take(8)), '%PDF-1.4');
      final folder = Platform.environment['FLIGHT_SHOTS'];
      if (folder != null) File('$folder/passport.pdf').writeAsBytesSync(pdf);
    });
  });

  testWidgets('new countries of a year leave out home and countries seen before', (tester) async {
    late CardData data;
    await tester.pumpWidget(
      deckApp(
        Builder(
          builder: (context) {
            data = cardDataOf(context, year: 2026, now: fakeNow);
            return const SizedBox();
          },
        ),
      ),
    );
    final ports = {for (final a in fakeAirports) a.iataCode: a};
    final all = PassportStats.of(sampleLogs(), ports, now: fakeNow);
    final (:fresh, :ever) = newCountries(all, data);
    final before = {
      for (final f in all.items)
        if ((f.timing.day?.year ?? 9999) < 2026) f.to?.country,
    };
    for (final s in fresh) {
      expect(before, isNot(contains(s.airport.country)));
      expect(s.airport.country, isNot(data.home?.country));
    }
    expect(fresh, isNotEmpty);
    expect(ever, greaterThanOrEqualTo(fresh.length));
  });
}
