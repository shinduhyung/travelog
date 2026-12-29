// 여행을 앱 기록으로 보내기: 서버와 로그인만 가짜이고 기록을 저장하는 Provider는 앱의 것을 그대로 쓴다.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

// ignore_for_file: depend_on_referenced_packages
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart' as fp;
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart' as ap;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/screens/trip_visits_screen.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_suggestions.dart';
import 'package:jidoapp/trips/trip_timeline.dart';
import 'package:jidoapp/trips/trip_visits.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> server = {};

class _Store extends fp.FirebaseFirestorePlatform {
  @override
  fp.FirebaseFirestorePlatform delegateFor({required FirebaseApp app, required String databaseId}) =>
      this;
  @override
  fp.CollectionReferencePlatform collection(String p) => _Col(this, p);
  @override
  fp.DocumentReferencePlatform doc(String p) => _Doc(this, p);
}

class _Col extends fp.CollectionReferencePlatform {
  _Col(super.f, super.p);
  @override
  Map<String, dynamic> get parameters =>
      const {'where': <List<dynamic>>[], 'orderBy': <List<dynamic>>[]};
  @override
  fp.DocumentReferencePlatform doc([String? p]) => _Doc(firestore, '$path/$p');
  @override
  fp.QueryPlatform where(List<List<dynamic>> c) => _Query(firestore, c);
}

class _Query extends fp.QueryPlatform {
  _Query(fp.FirebaseFirestorePlatform f, List<List<dynamic>> c)
      : super(f, {'where': c, 'orderBy': <List>[]});
  @override
  fp.QueryPlatform limit(int n) => this;
  @override
  Future<fp.QuerySnapshotPlatform> get([fp.GetOptions o = const fp.GetOptions()]) async =>
      fp.QuerySnapshotPlatform([await _Doc(firestore, 'users/A').get()], [],
          fp.SnapshotMetadataPlatform(false, false));
}

class _Doc extends fp.DocumentReferencePlatform {
  _Doc(super.f, super.p);
  @override
  Future<fp.DocumentSnapshotPlatform> get([fp.GetOptions o = const fp.GetOptions()]) async {
    return fp.DocumentSnapshotPlatform(firestore, path, {...server},
        fp.PigeonSnapshotMetadata(hasPendingWrites: false, isFromCache: false));
  }
}

class _Mf extends ap.MultiFactorPlatform {
  _Mf(super.a);
}

class _User extends ap.UserPlatform {
  _User(ap.FirebaseAuthPlatform a)
      : super(
            a,
            _Mf(a),
            ap.PigeonUserDetails(
                userInfo: ap.PigeonUserInfo(
                    uid: 'A', email: 'a@x', isAnonymous: false, isEmailVerified: true),
                providerData: []));
}

class _Auth extends ap.FirebaseAuthPlatform {
  @override
  ap.FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;
  @override
  ap.FirebaseAuthPlatform setInitialValues(
          {ap.PigeonUserDetails? currentUser, String? languageCode}) =>
      this;
  @override
  ap.UserPlatform? get currentUser => _User(this);
  @override
  Stream<ap.UserPlatform?> authStateChanges() => Stream.value(currentUser);
  @override
  Stream<ap.UserPlatform?> idTokenChanges() => authStateChanges();
  @override
  Stream<ap.UserPlatform?> userChanges() => authStateChanges();
}

/// 큰 부가 통계는 읽지 않아 시험을 빠르게 한다.
final _root = Directory('assets').existsSync() ? '.' : Platform.environment['APP_ROOT'] ?? '.';
ByteData? _asset(String key) {
  if (key.endsWith('city_stats.json') || key.endsWith('starbucks.json')) return null;
  final file = File('$_root/$key');
  return file.existsSync() ? ByteData.sublistView(file.readAsBytesSync()) : null;
}

Future<void> until(bool Function() done, [String what = '']) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed.inSeconds > 40) fail('너무 오래 걸림 $what');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}


late CountryProvider countries;
late CityProvider cities;
late LandmarksProvider sights;
late UnescoProvider sites;
late AirlineProvider airlines;
late AirportProvider airports;

final _saved = <String, Object>{
  'country_visits_v2': jsonEncode({
    'France': VisitDetails(isVisited: true, visitCount: 1, rating: 4, visitDateRanges: [
      DateRange(arrival: DateTime(2020, 5, 1), departure: DateTime(2020, 5, 4), memo: 'old France', photos: ['f.jpg']),
    ]).toJson(),
  }),
  'city_visit_details_v3': jsonEncode({
    'Paris': CityVisitDetail(name: 'Paris', rating: 4.5, memo: 'old Paris', photos: ['p.jpg'], visitDateRanges: [
      DateRange(arrival: DateTime(2020, 5, 1), departure: DateTime(2020, 5, 4), memo: 'in the rain'),
    ]).toJson(),
  }),
  cityKeyMigrationField: true,
  'visited_landmarks': ['Eiffel Tower', 'Louvre Museum'],
  'landmark_visit_history': jsonEncode({
    'Eiffel Tower': [VisitDate(year: 2020, month: 5, day: 2, memo: 'first time', photos: ['e.jpg']).toJson()],
    'Louvre Museum': [
      VisitDate(year: 2026, month: 10, day: 4, memo: 'my own words').toJson(),
      VisitDate(year: 2020, month: 5, day: 3).toJson(),
    ],
  }),
  'saved_airlines_data': jsonEncode([
    (Airline(name: 'Korean Air', code: 'KE')
          ..logs.add(FlightLog(
            flightNumber: 'KE 901', date: '2026-10-03', airlineName: 'Korean Air', airlineCode: 'KE',
            departureIata: 'ICN', arrivalIata: 'CDG', memo: 'window seat',
          )))
        .toJson(),
  ]),
  'airport_visit_history': '{"CDG":[{"year":2026,"month":10,"day":3}]}',
};

Future<void> _open() async {
  server = {..._saved, 'lastUpdated': Timestamp.now()};
  SharedPreferences.setMockInitialValues({
    'records_owner_uid': 'A',
    'records_hydrated': true,
    'cached_cities15000_json_v2': File('$_root/assets/cities15000.json').readAsStringSync(),
    for (final e in _saved.entries) recordFieldByName[e.key]!.key: e.value,
  });
  UserDocLoader.instance.invalidate();
  final records = UserRecords.instance..close();
  records.readOverride = (_) async => {...server};
  records.writeOverride = (_, fields) async => fields.forEach((k, v) => v is FieldValue ? null : server[k] = v);
  await records.open('A');
  countries = CountryProvider();
  cities = CityProvider();
  sights = LandmarksProvider();
  sites = UnescoProvider();
  airlines = AirlineProvider();
  airports = AirportProvider();
  await until(() =>
      !countries.isLoading && !cities.isLoading && !sights.isLoading && !sites.isLoading && !airlines.isLoading && !airports.isLoading);
}

Widget _app(Widget child) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: countries),
    ChangeNotifierProvider.value(value: cities),
    ChangeNotifierProvider.value(value: sights),
    ChangeNotifierProvider.value(value: sites),
    ChangeNotifierProvider.value(value: airlines),
    ChangeNotifierProvider.value(value: airports),
  ],
  child: child,
);

Future<List<VisitChoice>> _find(WidgetTester tester, TripLogEntry entry) async {
  late List<VisitChoice> found;
  await tester.pumpWidget(_app(Builder(key: UniqueKey(), builder: (context) {
    found = findVisits(context, entry);
    return const SizedBox();
  })));
  return found;
}

Future<void> _send(WidgetTester tester, Iterable<VisitChoice> some) => tester.runAsync(() async {
  for (final c in some) {
    await c.add();
  }
}).then((_) {});

CitiesInCountry _stay(String land, String city, String from, String to) =>
    CitiesInCountry(countryName: land, cities: [CityVisitDetail(name: city, arrivalDate: from, departureDate: to)]);

TripLogEntry _entry(AiSummary s, {TripHome? home}) =>
    TripLogEntry(id: '1', title: 't', content: 'x', date: DateTime(2026), home: home, summary: s);

const _home = TripHome(city: 'Seoul', iso: 'KR', airport: 'ICN');

FlightDetail _flight(String no, String a, String b, String day, {String? out, String? landing}) =>
    FlightDetail(flightNumber: no, origin: a, destination: b, flightDate: day, departureTime: out, arrivalTime: landing);

final _paris = AiSummary(
  countries: [
    CountryLog(name: 'South Korea(KOR)', arrivalDate: '2026-10-01', duration: '12 days'),
    CountryLog(name: 'France(FRA)', arrivalDate: '2026-10-03', duration: '5 days'),
  ],
  cities: [
    _stay('South Korea(KR)', 'Seoul', '2026-10-01', '2026-10-03'),
    _stay('France(FR)', 'Paris', '2026-10-03', '2026-10-07'),
    _stay('South Korea(KR)', 'Seoul', '2026-10-08', '2026-10-08'),
  ],
  airports: [AirportLog(iataCode: 'ICN', name: 'Incheon', visitDate: '2026-10-03')],
  flights: [
    AirlineLog(airlineName: 'Korean Air', flights: [
      _flight('KE901', 'ICN', 'CDG', '2026-10-03'),
      _flight('KE902', 'CDG', 'ICN', '2026-10-07', out: '21:00', landing: '16:00'),
    ]),
  ],
  landmarks: [
    AiLandmarkLog(name: 'Gyeongbokgung Palace', visitDate: '2026-10-01', city: 'Seoul'),
    AiLandmarkLog(name: 'Eiffel Tower', visitDate: '2026-10-04', note: 'at sunset', photos: ['new.jpg']),
    AiLandmarkLog(name: 'Eiffel Tower', visitDate: '2026-10-06'),
    AiLandmarkLog(name: 'Louvre Museum', visitDate: '2026-10-04', note: 'crowded', photos: ['l.jpg']),
    AiLandmarkLog(name: 'Palace of Versailles', city: 'Versailles', note: 'gardens'),
  ],
  dayTrips: const [DayTripLog(city: 'Versailles', iso: 'FR', date: '2026-10-05')],
);

String _day(DateTime? d) => d == null ? '-' : tripDayKey(d);
List<String> _of(List<VisitChoice> all, VisitKind kind, {bool? done}) =>
    [for (final c in all) if (c.kind == kind && (done == null || (c.clash != null) == done)) '${c.title} ${_day(c.date)}'];

class _Land implements Country {
  _Land(this.name, this.isoA2, this.isoA3);
  @override
  final String name, isoA2, isoA3;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

City _city(String name, String iso, double lat, double lon) => City(
  name: name, country: iso, countryIsoA2: iso, continent: '', population: 1000, latitude: lat, longitude: lon,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await initializeDateFormatting();
    await Firebase.initializeApp();
    fp.FirebaseFirestorePlatform.instance = _Store();
    ap.FirebaseAuthPlatform.instance = _Auth();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (m) async => _asset(Uri.decodeFull(utf8.decode(m!.buffer.asUint8List(m.offsetInBytes, m.lengthInBytes)))));
    await _open();
  });

  group('sending', () {
    testWidgets('a trip from home, sent twice', (tester) async {
      final entry = _entry(_paris, home: _home);
      final all = await _find(tester, entry);

      // Home is no visit; its airport and flights are.
      expect(_of(all, VisitKind.country), ['France 2026-10-03']);
      expect(_of(all, VisitKind.city), ['Paris 2026-10-03', 'Versailles 2026-10-05']);
      expect(_of(all, VisitKind.flight, done: false), ['CDG → ICN 2026-10-07']);
      expect(_of(all, VisitKind.flight, done: true), ['ICN → CDG 2026-10-03']);
      expect([for (final c in all) if (c.kind == VisitKind.airport && c.clash == null) '${c.subtitle} ${_day(c.date)}'],
          ['ICN 2026-10-03', 'CDG 2026-10-07', 'ICN 2026-10-08']);
      // Seen before, and again on two days; what is there that day has its own words.
      final eiffel = all.where((c) => c.title == 'Eiffel Tower').toList();
      expect([for (final c in eiffel) (_day(c.date), c.clash != null, c.again)], [('2026-10-04', false, true), ('2026-10-06', false, true)]);
      expect(_of(all, VisitKind.sight), isNot(contains(startsWith('Gyeongbok'))));
      expect(all.where((c) => c.kind == VisitKind.unesco && c.title.contains('Versailles')).single.when, contains('Oct 5'));

      final fresh = [for (final c in all) if (c.clash == null) c];
      await _send(tester, fresh);
      await _send(tester, fresh);
      final again = await _find(tester, entry);
      expect([for (final c in again) if (c.clash == null) c.title], isEmpty);

      final tower = sights.allLandmarks.firstWhere((l) => l.name == 'Eiffel Tower').visitDates;
      expect([for (final v in tower) '${v.year}-${v.month}-${v.day} ${v.memo} ${v.photos}'], [
        '2026-10-6 null []',
        '2026-10-4 at sunset [new.jpg]',
        '2020-5-2 first time [e.jpg]',
      ]);
      // A visit of that day is there: nothing is added or changed unasked.
      final louvre = sights.allLandmarks.firstWhere((l) => l.name == 'Louvre Museum').visitDates;
      expect(louvre, hasLength(2));
      expect([louvre.first.memo, ...louvre.first.photos], ['my own words']);

      final paris = cities.getCityVisitDetail('Paris')!;
      expect([paris.rating, paris.memo, ...paris.photos], [4.5, 'old Paris', 'p.jpg']);
      expect(paris.visitDateRanges, hasLength(2));
      expect(paris.visitDateRanges.first.memo, 'in the rain');
      final versailles = cities.getCityVisitDetail('Versailles')!.visitDateRanges.single;
      expect((_day(versailles.arrival), _day(versailles.departure), versailles.userDefinedDuration), ('2026-10-05', '2026-10-05', 1));
      expect(cities.getCityVisitDetail('Seoul'), isNull);

      final france = countries.getVisitDetails('France')!;
      expect((france.rating, france.visitDateRanges.length, france.visitDateRanges.first.memo), (4, 2, 'old France'));
      expect(countries.visitedCountries, isNot(contains('South Korea')));

      final logs = airlines.allFlightLogs;
      expect(logs, hasLength(2));
      expect(logs.firstWhere((l) => l.date == '2026-10-03').memo, 'window seat');
      expect(airports.getVisitCount('ICN'), 2);
      expect(airports.getVisitCount('CDG'), 2);
    });

    testWidgets('a day trip over the border adds that country for the day', (tester) async {
      final entry = _entry(AiSummary(
        countries: [CountryLog(name: 'Austria(AUT)', arrivalDate: '2026-03-01', duration: '5 days')],
        cities: [_stay('Austria(AT)', 'Vienna', '2026-03-01', '2026-03-05')],
        dayTrips: const [DayTripLog(city: 'Bratislava', iso: 'SK', date: '2026-03-03')],
      ));
      final all = await _find(tester, entry);
      expect(_of(all, VisitKind.country), ['Austria 2026-03-01', 'Slovakia 2026-03-03']);
      await _send(tester, all);
      final there = countries.getVisitDetails('Slovakia')!.visitDateRanges.single;
      expect((_day(there.arrival), _day(there.departure), there.userDefinedDuration), ('2026-03-03', '2026-03-03', 1));
      expect(_day(countries.getVisitDetails('Austria')!.visitDateRanges.single.departure), '2026-03-05');
    });

    testWidgets('home only at the start; other cities of the home country count', (tester) async {
      final all = await _find(tester, _entry(
        AiSummary(
          countries: [CountryLog(name: 'South Korea(KOR)', arrivalDate: '2025-04-01', duration: '8 days')],
          cities: [
            _stay('South Korea(KR)', 'Seoul', '2025-04-01', '2025-04-02'),
            _stay('South Korea(KR)', 'Busan', '2025-04-02', '2025-04-05'),
            _stay('South Korea(KR)', 'Seoul', '2025-04-05', '2025-04-08'),
          ],
        ),
        home: const TripHome(city: 'Seoul', iso: 'KR', end: false),
      ));
      expect(_of(all, VisitKind.city), ['Busan 2025-04-02', 'Seoul 2025-04-05']);
      expect(_of(all, VisitKind.country), ['South Korea 2025-04-02']);
    });

    testWidgets('without days nothing gets the day of today', (tester) async {
      final entry = _entry(AiSummary(
        countries: [CountryLog(name: 'Italy(ITA)')],
        landmarks: [AiLandmarkLog(name: 'Colosseum', note: 'huge')],
      ));
      final all = await _find(tester, entry);
      expect(all.where((c) => c.when != null), isEmpty);
      await _send(tester, all);
      final visit = sights.allLandmarks.firstWhere((l) => l.name == 'Colosseum').visitDates.single;
      expect((visit.year, visit.month, visit.day, visit.memo), (null, null, null, 'huge'));
      expect((await _find(tester, entry)).where((c) => c.clash == null), isEmpty);
    });

    testWidgets('one number over two legs is two flights, a route without one is the same', (tester) async {
      final all = await _find(tester, _entry(AiSummary(flights: [
        AirlineLog(airlineName: 'Singapore Airlines', flights: [
          _flight('SQ26', 'SIN', 'FRA', '2025-06-01'),
          _flight('SQ26', 'FRA', 'JFK', '2025-06-01'),
          _flight('SQ 026', 'SIN', 'FRA', '2025-06-01'),
          _flight('', 'SIN', 'FRA', '2025-06-01'),
        ]),
      ])));
      expect(_of(all, VisitKind.flight), ['SIN → FRA 2025-06-01', 'FRA → JFK 2025-06-01']);
    });

    testWidgets('a flight without a day is sent without one', (tester) async {
      AiSummary flown() => AiSummary(flights: [
        AirlineLog(airlineName: 'Korean Air', flights: [
          FlightDetail(flightNumber: 'KE901', origin: 'ICN', destination: 'CDG'),
          FlightDetail(flightNumber: 'KE902', origin: 'CDG', destination: 'ICN'),
        ]),
      ]);
      List<VisitChoice> only(List<VisitChoice> all) => [for (final c in all) if (c.kind == VisitKind.flight) c];
      final all = await _find(tester, _entry(flown())), first = only(all);
      // The same flight on a known day is another one.
      expect([for (final c in first) (c.title, c.when, c.clash)], [('ICN → CDG', null, null), ('CDG → ICN', null, null)]);
      // As in the app's own form, no airport gets a day that nobody knows.
      expect(all.where((c) => c.kind == VisitKind.airport), isEmpty);
      final before = airlines.allFlightLogs.length;
      await tester.runAsync(() => first.first.add());
      expect(airlines.allFlightLogs.length, before + 1);
      expect(airlines.allFlightLogs.where((l) => l.date == 'Unknown').single.flightNumber, 'KE901');
      expect([for (final c in only(await _find(tester, _entry(flown())))) c.clash], ['', null]);
    });

    testWidgets('only a visit that shares a day starts unticked; picked by hand it is added', (tester) async {
      void had(String country, List<DateRange> visits, {int? count}) => countries.visitDetails[country] =
          VisitDetails(isVisited: true, visitCount: count ?? visits.length, visitDateRanges: [...visits]);
      Future<VisitChoice> trip(String country, [String? from, String? length]) async =>
          (await _find(tester, _entry(AiSummary(countries: [CountryLog(name: country, arrivalDate: from ?? 'Unknown', duration: length ?? 'Unknown')])))).single;
      int count(String country) => countries.getVisitDetails(country)!.visitCount;

      // Once, no one knows when: the dated trip is one more visit.
      had('Portugal', [DateRange()]);
      var c = await trip('Portugal(PRT)', '2024-06-10', '5 days');
      expect((c.clash, c.again), (null, true));
      await _send(tester, [c, c]);
      expect(count('Portugal'), 2);
      expect(countries.getVisitDetails('Portugal')!.visitDateRanges.map((r) => _day(r.arrival)), ['-', '2024-06-10']);
      // Counted once without a visit written down.
      had('Greece', [], count: 1);
      c = await trip('Greece(GRC)', '2024-06-10', '5 days');
      expect(c.clash, isNull);
      await _send(tester, [c]);
      expect(count('Greece'), 2);

      // Same days, one day in common, around it, and the days next to it.
      for (final (from, length, clash) in [
        ('2024-06-10', '5 days', true),
        ('2024-06-14', '9 days', true),
        ('2024-06-01', '10 days', true),
        ('2024-06-01', '30 days', true),
        ('2024-06-12', '1 day', true),
        ('2024-06-15', '3 days', false),
        ('2024-06-01', '9 days', false),
        ('2023-06-10', '5 days', false),
      ]) {
        expect((await trip('Portugal(PRT)', from, length)).clash != null, clash, reason: '$from $length');
      }
      c = await trip('Portugal(PRT)', '2024-06-14', '9 days');
      expect(c.clash, 'Jun 10 – Jun 14, 2024');
      await _send(tester, [c]);
      expect(count('Portugal'), 3);

      // A trip without days: the same as a visit without any, not as a dated one.
      expect((await trip('Portugal(PRT)')).clash, '');
      had('Portugal', [DateRange(arrival: DateTime(2020, 1, 1), departure: DateTime(2020, 1, 3))]);
      expect((await trip('Portugal(PRT)')).clash, isNull);
    });

    testWidgets('sights: a month alone holds its days, a mark alone counts', (tester) async {
      Landmark sight(String name) => sights.allLandmarks.firstWhere((l) => l.name == name);
      Future<VisitChoice> seen(String name, String? day) async => (await _find(tester, _entry(AiSummary(
        countries: [CountryLog(name: 'France(FRA)')],
        landmarks: [AiLandmarkLog(name: name, visitDate: day, note: 'n')],
      )))).firstWhere((c) => c.kind == VisitKind.sight);

      final arc = sight('Arc de Triomphe');
      arc.visitDates..clear()..add(VisitDate(year: 2024, month: 6));
      sights.visitedLandmarks.add(arc.name);
      expect((await seen(arc.name, '2024-06-10')).clash, 'Jun 2024');
      expect((await seen(arc.name, '2024-07-10')).clash, isNull);
      arc.visitDates.clear();
      final c = await seen(arc.name, '2024-06-10');
      expect(c.clash, isNull);
      await _send(tester, [c]);
      expect([for (final v in arc.visitDates) (v.year, v.month, v.day, v.memo)], unorderedEquals([(2024, 6, 10, 'n'), (null, null, null, null)]));
    });

    testWidgets('the screen shows what is there unticked, and it can be ticked', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      countries.visitDetails['Norway'] = VisitDetails(isVisited: true, visitCount: 1, visitDateRanges: [
        DateRange(arrival: DateTime(2024, 3, 1), departure: DateTime(2024, 3, 4)),
      ]);
      await tester.pumpWidget(_app(MaterialApp(home: TripVisitsScreen(entry: _entry(AiSummary(countries: [
        CountryLog(name: 'Norway(NOR)', arrivalDate: '2024-03-04', duration: '2 days'),
        CountryLog(name: 'Sweden(SWE)', arrivalDate: '2024-03-06', duration: '2 days'),
      ]))))));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Already in your visits · Mar 1 – Mar 4, 2024'), findsOneWidget);
      expect(find.text('Add 1 item'), findsOneWidget);
      await tester.tap(find.text('Norway'));
      await tester.pump();
      expect(find.text('Add 2 items'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the screen shows days and sends what is picked', (tester) async {
      // The picture cache asks where to keep its files.
      const paths = MethodChannel('plugins.flutter.io/path_provider');
      final folder = Directory.systemTemp.createTempSync('trip_visits');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(paths, (_) async => folder.path);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final entry = _entry(AiSummary(
        countries: [CountryLog(name: 'Spain(ESP)', arrivalDate: '2026-02-01', duration: '4 days')],
        cities: [_stay('Spain(ES)', 'Madrid', '2026-02-01', '2026-02-04')],
        dayTrips: const [DayTripLog(city: 'Toledo', iso: 'ES', date: '2026-02-03')],
        landmarks: [AiLandmarkLog(name: 'Prado Museum', visitDate: '2026-02-02', note: 'Goya')],
      ));
      // The app numbers cities of one name; the trip has the plain one.
      final toledo = cities.allCities.firstWhere((c) => c.name.startsWith('Toledo(') && c.countryIsoA2 == 'ES').name;
      final key = GlobalKey();
      await tester.pumpWidget(_app(RepaintBoundary(
        key: key,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(fontFamily: 'Roboto'), home: TripVisitsScreen(entry: entry)),
      )));
      await tester.pump(const Duration(seconds: 1));
      // The number only tells them apart inside; it is never shown.
      expect(find.text('Toledo'), findsWidgets);
      expect(find.textContaining(RegExp(r'\(\d+\)')), findsNothing);
      if (Platform.environment['TRIP_SHOTS'] case final folder?) {
        await tester.runAsync(() async {
          final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
          for (final (family, file) in [('Roboto', 'Roboto-Regular.ttf'), ('MaterialIcons', 'MaterialIcons-Regular.otf')]) {
            final data = File('$fonts/$file').readAsBytesSync();
            await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(data)))).load();
          }
        });
        await tester.pump();
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ImageByteFormat.png);
          File('$folder/trip_visits.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      expect(find.text('Feb 1 – Feb 4, 2026'), findsWidgets);
      expect(find.text('Feb 3, 2026'), findsOneWidget);
      await tester.tap(find.text('Deselect All').first);
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      await tester.tap(find.text('Feb 3, 2026'));
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.byType(FilledButton));
        await until(() => cities.isVisited(toledo));
      });
      await tester.pump(const Duration(seconds: 5));
      expect(cities.isVisited('Madrid'), isFalse);
      expect(countries.visitedCountries, isNot(contains('Spain')));
    });
  });

  group('reading the AI answer', () {
    Future<AiSummary> read(String answer) => AiService().parseSummary(answer, const {'France': 'FRA'}, null, keepTimes: false);

    test('day trips and the city of a sight', () async {
      final s = await read('Countries: France(Arrival:2026-10-03, Duration: 5 days)\n'
          'Cities: Paris(FR)(Arrival:2026-10-03, Departure:2026-10-07, Duration: 96 hours); Versailles(FR)(Arrival:2026-10-05, Departure:2026-10-05, Duration: 8 hours)\n'
          'DayTrips: Versailles(FR)(2026-10-05, From:Paris); Giverny(FR)(Unknown, From:Unknown)\n'
          'Landmarks: Palace of Versailles(2026-10-05, City:Versailles); Hagia Sophia (Ayasofya)(Unknown, City:Istanbul(TR)); Louvre(2026-10-04); Orsay(Unknown, City:Unknown)');
      expect([for (final g in s.cities) for (final c in g.cities) c.name], ['Paris']);
      expect([for (final d in s.dayTrips) (d.city, d.iso, d.date, d.base)],
          [('Versailles', 'FR', '2026-10-05', 'Paris'), ('Giverny', 'FR', null, null)]);
      expect([for (final l in s.landmarks) (l.name, l.visitDate, l.city)], [
        ('Palace of Versailles', '2026-10-05', 'Versailles'),
        ('Hagia Sophia (Ayasofya)', null, 'Istanbul'),
        ('Louvre', '2026-10-04', null),
        ('Orsay', null, null),
      ]);
    });

    test('an answer in the old form: a day amid the nights elsewhere is a day trip, one on the way is not', () async {
      final s = await read('Countries: France(Arrival:2026-10-03, Duration: 9 days)\n'
          'Cities: Paris(FR)(Arrival:2026-10-03, Departure:2026-10-07, Duration: N/A); Versailles(FR)(Arrival:2026-10-05, Departure:2026-10-05, Duration: N/A); '
          'Dijon(FR)(Arrival:2026-10-07, Departure:2026-10-07, Duration: N/A); Lyon(FR)(Arrival:2026-10-07, Departure:2026-10-11, Duration: N/A)');
      expect([for (final g in s.cities) for (final c in g.cities) c.name], ['Paris', 'Dijon', 'Lyon']);
      expect([for (final d in s.dayTrips) (d.city, d.iso, d.date, d.base)], [('Versailles', 'FR', '2026-10-05', 'Paris')]);
    });

    test('the only city stays a stop', () async {
      final s = await read('Cities: Versailles(FR)(Arrival:2026-10-05, Departure:2026-10-05, Duration: 8 hours)\nDayTrips: Versailles(FR)(2026-10-05, From:Unknown)');
      expect(s.cities.single.cities.single.name, 'Versailles');
      expect(s.dayTrips, isEmpty);
    });
  });

  test('the plan of the days shows no number of a shared name', () {
    AiSummary at(CityVisitDetail c) => AiSummary(cities: [CitiesInCountry(countryName: 'Spain(ES)', cities: [c])]);
    final dated = itineraryFromSummary(at(CityVisitDetail(name: 'Toledo(1)', arrivalDate: '2026-02-03', departureDate: '2026-02-04')));
    final loose = itineraryFromSummary(at(CityVisitDetail(name: 'Toledo(1)')));
    for (final text in [dated, loose]) {
      expect(text, contains('Toledo'));
      expect(text, isNot(contains('(1)')));
    }
  });

  test('a trip from visits has its day trips and sights on their days', () {
    VisitSpan visit(String city, int from, int to, {String memo = ''}) =>
        VisitSpan(iso: 'FR', city: city, start: DateTime(2026, 10, from), end: DateTime(2026, 10, to), memo: memo);
    final places = PlaceIndex(
      [_city('Paris', 'FR', 48.86, 2.35), _city('Versailles', 'FR', 48.8, 2.13), _city('Dijon', 'FR', 47.3, 5.04), _city('Lyon', 'FR', 45.76, 4.84)],
      [_Land('France', 'FR', 'FRA')],
    );
    final trip = suggestTrips(
      [visit('Paris', 3, 7), visit('Versailles', 5, 5, memo: 'gardens'), visit('Dijon', 7, 7), visit('Lyon', 7, 9)],
      today: DateTime(2026, 12),
    ).single;
    final palace = Landmark.fromJson({'name': 'Palace of Versailles', 'latitude': 48.805, 'longitude': 2.12, 'countriesIsoA3': ['FRA']})
      ..visitDates.addAll([
        VisitDate(year: 2026, month: 10, day: 5, memo: 'mirrors'),
        VisitDate(year: 2020, month: 1, day: 1),
        VisitDate(year: 2026),
      ]);
    final s = tripFromVisits(trip, title: 'x', places: places, sights: [palace]).summary!;
    expect([for (final g in s.cities) for (final c in g.cities) c.name], ['Paris', 'Dijon', 'Lyon']);
    expect([for (final d in s.dayTrips) (d.city, d.iso, d.date, d.base, d.note)], [('Versailles', 'FR', '2026-10-05', 'Paris', 'gardens')]);
    expect([for (final l in s.landmarks) (l.name, l.visitDate, l.city, l.note)],
        [('Palace of Versailles', '2026-10-05', 'Versailles', 'mirrors')]);
  });
}
