import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/calendar/calendar_editor.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/calendar/calendar_month.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/itinerary_entry_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/calendar_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/itinerary_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/screens/calendar_screen.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:provider/provider.dart';

class _Cities extends ChangeNotifier implements CityProvider {
  @override
  List<City> get allCities => const [];
  @override
  Map<String, CityVisitDetail> get visitDetails => const {};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  List<Country> get allCountries => const [];
  @override
  Map<String, VisitDetails> get visitDetails => const {};
  @override
  String? get homeCountryIsoA3 => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Airports extends ChangeNotifier implements AirportProvider {
  @override
  List<Airport> get allAirports => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Airlines extends ChangeNotifier implements AirlineProvider {
  @override
  List<FlightLog> get allFlightLogs => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Sights extends ChangeNotifier implements LandmarksProvider {
  @override
  List<Landmark> get allLandmarks => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Sites extends ChangeNotifier implements UnescoProvider {
  @override
  List<UnescoSite> get allSites => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Plans extends ChangeNotifier implements ItineraryProvider {
  @override
  List<ItineraryEntry> get entries => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Logs extends ChangeNotifier implements TripLogProvider {
  @override
  late final List<TripLogEntry> entries = [
    TripLogEntry(
      id: 'a', title: 'Spring trip', content: '', date: DateTime(2001),
      startDate: DateTime(_now.year, _now.month, _now.day), generatedItinerary: 'Day 1\nWalk',
    ),
  ];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Calendar extends ChangeNotifier implements CalendarProvider {
  @override
  List<CalendarMemoModel> memos = [const CalendarMemoModel(id: 'm', date: '2005-02-03', title: 'Old one', content: 'long ago')];
  @override
  CalendarLook look = const CalendarLook();
  @override
  Map<String, CalMark> marks = {};
  @override
  String newId() => 'new${memos.length}';
  @override
  Future<void> setLook(CalendarLook l) async {
    look = l;
    notifyListeners();
  }

  @override
  Future<void> setMark(String key, CalMark? mark) async {
    marks = {...marks}..remove(key);
    if (mark != null && !mark.isEmpty) marks[key] = mark;
    notifyListeners();
  }

  @override
  Future<void> saveMemo(CalendarMemoModel memo) async {
    memos = [for (final m in memos) if (m.id != memo.id) m, memo];
    notifyListeners();
  }

  @override
  Future<void> deleteMemo(String id) async {
    memos = [for (final m in memos) if (m.id != id) m];
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _now = DateTime.now();

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    TripArt.debugProvider = (_) => const AssetImage('missing');
  });

  Future<_Calendar> open(WidgetTester tester, {Size size = const Size(400, 880), double text = 1, CalendarLook? look}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calendar = _Calendar();
    if (look != null) calendar.look = look;
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<CityProvider>(create: (_) => _Cities()),
        ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
        ChangeNotifierProvider<AirportProvider>(create: (_) => _Airports()),
        ChangeNotifierProvider<AirlineProvider>(create: (_) => _Airlines()),
        ChangeNotifierProvider<LandmarksProvider>(create: (_) => _Sights()),
        ChangeNotifierProvider<UnescoProvider>(create: (_) => _Sites()),
        ChangeNotifierProvider<ItineraryProvider>(create: (_) => _Plans()),
        ChangeNotifierProvider<TripLogProvider>(create: (_) => _Logs()),
        ChangeNotifierProvider<CalendarProvider>.value(value: calendar),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: const CalendarScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    return calendar;
  }

  Finder scroll() => find.byType(Scrollable).first;

  testWidgets('Day 1 is the first day of the trip', (tester) async {
    await open(tester);
    expect(find.text('Spring trip'), findsWidgets);
    await tester.scrollUntilVisible(find.textContaining('Walk'), 200, scrollable: scroll());
    expect(find.textContaining('Walk'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the picker reaches the years of old notes', (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.expand_more_rounded));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(4000, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2005'));
    await tester.pump();
    await tester.tap(find.text('February').last);
    await tester.pumpAndSettle();
    expect(find.text('February'), findsWidgets);
    expect(tester.widget<MonthGrid>(find.byType(MonthGrid)).size.month, DateTime(2005, 2));
    await tester.tap(find.text('3').first);
    await tester.pumpAndSettle();
    expect(find.text('Old one'), findsOneWidget);
    // Back to today in one tap.
    await tester.drag(scroll(), const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Today'));
    await tester.pumpAndSettle();
    expect(tester.widget<MonthGrid>(find.byType(MonthGrid)).size.month, DateTime(_now.year, _now.month));
    expect(tester.takeException(), isNull);
  });

  testWidgets('swiping turns the month', (tester) async {
    await open(tester);
    await tester.fling(find.byType(MonthGrid), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(tester.widget<MonthGrid>(find.byType(MonthGrid)).size.month, DateTime(_now.year, _now.month + 1));
  });

  testWidgets('a note is written, changed and deleted', (tester) async {
    final calendar = await open(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Note or event'));
    await tester.pumpAndSettle();
    // Nothing written yet: it stays open and says why.
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.byType(CalendarEditor), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Dinner');
    await tester.tap(find.textContaining('Food'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final note = calendar.memos.last;
    expect((note.title, note.tag, note.imageUrl), ('Dinner', 'food', null));
    await tester.scrollUntilVisible(find.text('Dinner'), 200, scrollable: scroll());
    await tester.ensureVisible(find.text('Dinner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dinner'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(calendar.memos.map((m) => m.id), ['m']);
    expect(find.byType(CalendarScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving with something written asks first', (tester) async {
    final calendar = await open(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Note or event'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Half');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarEditor), findsNothing);
    expect(calendar.memos, hasLength(1));
  });

  testWidgets('stickers and settings change the calendar at once', (tester) async {
    final calendar = await open(tester);
    await tester.longPress(find.text('15').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('🧳'));
    await tester.pumpAndSettle();
    expect(calendar.marks.values.single.sticker, '🧳');
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.text('🧳'), findsWidgets);
    await tester.tap(find.byIcon(Icons.palette_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Sand'));
    await tester.pumpAndSettle();
    expect(calendar.look.skin, 'sand');
    expect(tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor, const Color(0xFFFBF6EC));
  });

  for (final view in CalView.values) {
    for (final cells in CalCells.values) {
      testWidgets('${view.name}, ${cells.name}: small phone with large text fits', (tester) async {
        await open(tester, size: const Size(320, 568), text: 2,
            look: CalendarLook(view: view, cells: cells, weekNumbers: true, cover: cells != CalCells.simple));
        expect(tester.takeException(), isNull);
        await tester.drag(scroll(), const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('sheets fit a small phone with large text', (tester) async {
    await open(tester, size: const Size(320, 568), text: 2);
    for (final icon in [Icons.palette_outlined, Icons.expand_more_rounded, Icons.add_rounded]) {
      await tester.tap(find.byIcon(icon).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$icon');
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -300), warnIfMissed: false);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull, reason: '$icon');
      Navigator.of(tester.element(find.byType(Scrollable).last)).pop();
      await tester.pumpAndSettle();
    }
  });
}
