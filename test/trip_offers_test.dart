import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/services/affiliate_click.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_offers.dart';
import 'package:jidoapp/trips/trip_offers_view.dart';
import 'package:provider/provider.dart';

City _city(String name, String country, String iso) => City(
  name: name, country: country, countryIsoA2: iso, continent: '', population: 1, latitude: 1, longitude: 1,
);

final _paris = _city('Paris', 'France', 'FR'), _lyon = _city('Lyon', 'France', 'FR'), _rome = _city('Rome', 'Italy', 'IT');
final _nowhere = _city('Smallville', 'France', 'FR');

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Cities extends ChangeNotifier implements CityProvider {
  @override
  late final List<City> allCities = [_paris, _lyon, _rome, _nowhere];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  late final List<Country> allCountries = [_Land('France', 'FR', 'FRA'), _Land('Italy', 'IT', 'ITA'), _Land('South Korea', 'KR', 'KOR')];
  @override
  String? get homeCountryIsoA3 => 'KOR';
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

TripStop _stop(String name, String iso, [DateTime? a, DateTime? b]) => TripStop(name: name, iso: iso, arrival: a, departure: b);

DateTime _d(int month, int day) => DateTime(2027, month, day);

Object? _json(String path) => json.decode(File(path).readAsStringSync());

final _pages = OfferPages(
  tours: OfferPages.tourPages(_json('assets/city_tour_links.json') as List),
  bags: (_json('assets/bounce_city_pages.json') as Map).cast<String, String>(),
  guides: {...(_json('assets/city_reports/index.json') as Map).keys.cast<String>()},
);

void main() {
  setUpAll(initializeDateFormatting);

  const guide = TripOfferKind.guide, stay = TripOfferKind.stay, tours = TripOfferKind.tours;
  const esim = TripOfferKind.esim, bags = TripOfferKind.bags;

  final paris = _stop('Paris', 'FR', _d(2, 10), _d(2, 14));
  List<TripOffer> offers(DateTime day, {TripStop? stop, List<TripStop>? stops, City? city, DateTime? today, String? home, DateTime? start, DateTime? end}) =>
      tripOffers(
        stop: stop ?? paris, stops: stops ?? [stop ?? paris], start: start ?? _d(2, 10), end: end ?? _d(2, 14),
        day: day, today: today ?? day, city: city ?? _paris, pages: _pages, home: home,
      );
  List<TripOfferKind> kinds(List<TripOffer> o) => [for (final x in o) x.kind];

  group('what is shown when', () {
    test('weeks ahead: the plan, then the eSIM', () => expect(kinds(offers(_d(1, 10))), [guide, stay, tours, esim]));
    test('the last week: the eSIM first', () => expect(kinds(offers(_d(2, 5))), [esim, tours, guide, stay]));
    test('arriving: eSIM and bags', () => expect(kinds(offers(_d(2, 10))), [esim, bags, tours, guide, stay]));
    test('in the city: things to do', () => expect(kinds(offers(_d(2, 12))), [tours, guide]));
    test('leaving: bags', () => expect(kinds(offers(_d(2, 14))), [bags, guide]));
    test('over: nothing', () {
      expect(offers(_d(2, 15)), isEmpty);
      expect(offers(_d(2, 10), today: _d(2, 12)), isEmpty); // a past day of a trip under way
    });
    test('a trip without dates: nothing', () => expect(
      tripOffers(stop: _stop('Paris', 'FR'), stops: [_stop('Paris', 'FR')], start: null, end: null,
          day: _d(1, 1), today: _d(1, 1), city: _paris, pages: _pages),
      isEmpty,
    ));
    test('a lone stop without dates takes those of the trip', () {
      final o = offers(_d(1, 10), stop: _stop('Paris', 'FR'));
      expect('${o.firstWhere((x) => x.kind == stay).uri}', contains('2027-02-10'));
    });
    test('a day trip needs no bed', () =>
        expect(kinds(offers(_d(1, 10), stop: _stop('Paris', 'FR', _d(2, 10), _d(2, 10)))), isNot(contains(stay))));
  });

  group('hidden without a page', () {
    test('no eSIM at home', () => expect(kinds(offers(_d(2, 5), home: 'FR')), isNot(contains(esim))));
    test('one eSIM per country', () {
      final lyon = _stop('Lyon', 'FR', _d(2, 14), _d(2, 16));
      expect(kinds(offers(_d(2, 12), stop: lyon, stops: [paris, lyon], city: _lyon, end: _d(2, 16))), isNot(contains(esim)));
      final rome = _stop('Rome', 'IT', _d(2, 14), _d(2, 16));
      expect(kinds(offers(_d(2, 12), stop: rome, stops: [paris, rome], city: _rome, end: _d(2, 16))).first, esim);
    });
    test('a small town has only a stay and the eSIM', () =>
        expect(kinds(offers(_d(1, 10), stop: _stop('Smallville', 'FR', _d(2, 10), _d(2, 14)), city: _nowhere)), [stay, esim]));
    test('a place that is only a country has the eSIM', () {
      final o = tripOffers(stop: _stop('France', 'FR'), stops: [_stop('France', 'FR')], start: _d(2, 10), end: _d(2, 14),
          day: _d(1, 1), today: _d(1, 1), city: null, pages: _pages);
      expect(kinds(o), [esim]);
    });
    test('Russia: neither stays nor eSIM', () {
      final o = offers(_d(1, 10), stop: _stop('Moscow', 'RU', _d(2, 10), _d(2, 14)), city: _city('Moscow', 'Russia', 'RU'));
      expect(kinds(o), [guide]);
    });
  });

  group('links', () {
    test('Hotels.com gets the city, its country and the dates', () {
      final u = stayUri(_city('Portland(1)', 'United States', 'US'), from: _d(2, 9), to: _d(2, 14));
      final page = Uri.parse(u.queryParameters['landingPage']!);
      expect(page.queryParameters, {'destination': 'Portland, United States', 'startDate': '2027-02-09', 'endDate': '2027-02-14'});
    });
    test('GetYourGuide pages belong to the city itself', () {
      expect(_pages.tours['Paris'], '/paris-l16/');
      expect(_pages.tours['Tokyo'], '/tokyo-l193/');
      expect(_pages.tours['Katowice'], '/katowice-l89846/');
      expect(_pages.tours['Bengaluru'], '/bangalore-l313/');
      // Their picked tours start elsewhere (Lahore's in Amritsar, India).
      for (final c in ['Lahore', 'Taiyuan', 'Budva', 'Moscow']) {
        expect(_pages.tours.containsKey(c), isFalse, reason: c);
      }
      expect(_pages.tours.length, greaterThan(180));
      expect('${toursUri('/paris-l16/')}', isNot(contains('/s/')));
    });
    test('every partner is one the click log knows', () {
      for (final o in offers(_d(2, 10))) {
        if (o.uri != null) expect(AffiliateClick.partnerOf(o.uri!), isNotNull, reason: '${o.uri}');
      }
    });
    test('the accounts are those of the travel sheet', () {
      final sheet = File('lib/widgets/city_travel_modal.dart').readAsStringSync();
      final own = File('lib/trips/trip_offers.dart').readAsStringSync();
      for (final id in ['https://airalo.pxf.io/c/7592796/1268485/15608', '1011l6uqXc', '1011l66481', 'TRAVELOG999083578969', 'EMZVISH']) {
        expect(sheet, contains(id));
        expect(own, contains(id));
      }
    });
    test('firestore.rules accepts the new screens', () {
      final rules = File('firestore.rules').readAsStringSync();
      for (final part in ['clicks', 'views']) {
        final block = rules.substring(rules.indexOf('match /affiliate_$part/'));
        final names = RegExp(r"source\.matches\('([^']+)'\)").firstMatch(block)![1]!;
        for (final s in [tripOfferSource, calendarOfferSource]) {
          expect(s, matches(names));
        }
      }
    });
  });

  group('screens', () {
    setUp(() => OfferPages.loaded = _pages);
    tearDown(() {
      debugOpenOffer = null;
      AffiliateClick.debugSink = null;
    });

    Future<void> show(WidgetTester tester, Widget child, {double text = 1}) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<CityProvider>(create: (_) => _Cities()),
          ChangeNotifierProvider<CountryProvider>(create: (_) => _Countries()),
        ],
        child: MaterialApp(
          builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: c!),
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ));
      await tester.pump();
    }

    final rome = _stop('Rome', 'IT', _d(2, 14), _d(2, 17));
    final facts = TripFacts(start: _d(2, 10), end: _d(2, 17), flags: const ['FR', 'IT'], stops: [paris, rome], km: 0);

    testWidgets('trip page: the chosen city is opened and logged', (tester) async {
      final opened = <Uri>[], seen = <Map<String, Object>>[];
      debugOpenOffer = (u) async => (opened..add(u)).isNotEmpty;
      AffiliateClick.debugSink = seen.add;
      await show(tester, TripOffersSection(facts: facts, today: _d(1, 10)));
      expect(find.text('Before you go'), findsOneWidget);
      await tester.tap(find.text('Rome'));
      await tester.pump();
      await tester.tap(find.text('Travel eSIM'));
      await tester.pump();
      expect(opened.single.queryParameters['u'], 'https://www.airalo.com/italy-esim');
      expect((seen.single['city'], seen.single['source'], seen.single['partner']), ('Rome', 'trip_detail', 'airalo'));
    });

    testWidgets('a link that does not open is not counted', (tester) async {
      final seen = <Map<String, Object>>[];
      debugOpenOffer = (_) async => throw PlatformException(code: 'no browser');
      AffiliateClick.debugSink = seen.add;
      await show(tester, TripOffersSection(facts: facts, today: _d(1, 10)));
      await tester.tap(find.text('Places to stay'));
      await tester.pump();
      expect(find.text('Could not open the link.'), findsOneWidget);
      expect(seen, isEmpty);
    });

    testWidgets('links on screen for a second are counted for their city', (tester) async {
      final sent = <Map<String, Object>>[];
      AffiliateViews.debugSink = sent.add;
      addTearDown(() => AffiliateViews.debugSink = null);
      await show(tester, TripOffersSection(facts: facts, today: _d(1, 10)));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      await tester.tap(find.text('Rome'));
      await tester.pump();
      expect((sent.single['city'], sent.single['source']), ('Paris', 'trip_detail'));
      expect(sent.single['links'], hasLength(3));
    });

    testWidgets('trip page: nothing once the trip is over', (tester) async {
      await show(tester, TripOffersSection(facts: facts, today: _d(2, 18)));
      expect(find.byType(ListTile), findsNothing);
      expect(find.text('Before you go'), findsNothing);
    });

    testWidgets('large text fits', (tester) async {
      await show(tester, TripOffersSection(facts: facts, today: _d(2, 10)), text: 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('calendar: at most three, bags of the city being left', (tester) async {
      final seen = <Map<String, Object>>[];
      debugOpenOffer = (_) async => true;
      AffiliateClick.debugSink = seen.add;
      final trip = CalTrip(id: 't', title: 't', start: _d(2, 10), end: _d(2, 17), stops: [paris, rome]);
      final moving = CalDay(_d(2, 14))..stay = CalStay(trip, rome, 0, 4);
      Widget on(CalDay d, DateTime today) => CalendarOffers(trip: trip, day: d, skin: const CalendarLook().colors, today: today);
      await show(tester, on(moving, _d(2, 1)));
      expect(find.byType(ActionChip), findsNWidgets(3));
      await tester.tap(find.text('Luggage storage'));
      await tester.pump();
      expect((seen.single['city'], seen.single['source']), ('Paris', 'calendar_day'));
      await show(tester, on(moving, _d(2, 15)));
      expect(find.byType(ActionChip), findsNothing);
    });
  });
}
