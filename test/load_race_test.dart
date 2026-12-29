// 기록을 다 읽기 전에 바꾼 것이 나머지 기록을 지우지 않는지, 그리고 바꾼 것도 남는지 본다.
// 서버(Firestore)와 로그인만 가짜이고 Provider와 UserRecords는 앱의 것을 그대로 쓴다.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

// ignore_for_file: depend_on_referenced_packages
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart' as fp;
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart' as ap;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/models/itinerary_entry_model.dart';
import 'package:jidoapp/models/user_visa_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/calendar_provider.dart';
import 'package:jidoapp/providers/badge_provider.dart';
import 'package:jidoapp/models/badge_model.dart';
import 'package:jidoapp/models/economy_data_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/flight_map_settings_provider.dart';
import 'package:jidoapp/providers/itinerary_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/passport_provider.dart';
import 'package:jidoapp/providers/personality_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/providers/visa_provider.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> server = {};
Completer<void> gate = Completer();
bool online = true;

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
    await gate.future;
    if (!online) throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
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

/// 한 종류의 기록: 저장된 값 하나와, 읽는 동안 더하는 것 하나.
class Kind<T extends ChangeNotifier> {
  Kind(this.name, this.create, this.saved, this.listed, this.add, this.reload, this.field);
  final String name;
  final T Function() create;

  /// 서버 필드 → 저장 값. 'old'에 해당하는 기록이 들어 있다.
  final Map<String, Object> saved;
  final bool Function(T) listed;
  final FutureOr<void> Function(T) add;
  final Future<void> Function(T) reload;

  /// 이 필드에 두 기록이 다 있어야 한다: (필드, 원래 기록, 더한 기록).
  final (String, String, String) field;

  T make() => create();
  bool isListed(ChangeNotifier p) => listed(p as T);
  Future<void> doAdd(ChangeNotifier p) async => add(p as T);
  Future<void> doReload(ChangeNotifier p) => reload(p as T);
}

String _blankVisit(String name) => jsonEncode({
      name: {'name': name, 'isVisited': true, 'visitCount': 1, 'visitDateRanges': [DateRange().toJson()]}
    });

FlightLog _flight(String number) => FlightLog(
      flightNumber: number,
      date: '2024-05-01',
      airlineName: 'Korean Air',
      airlineCode: 'KE',
      departureIata: 'ICN',
      arrivalIata: 'NRT',
    );

String _visa(String country) =>
    UserVisaInfo(country: country, visaType: 't', expiryDate: '', note: '').toJson();

CalendarMemoModel _memo(String id, [String content = 'c']) =>
    CalendarMemoModel(id: id, date: '2026-05-03', content: content);

final kinds = <Kind>[
  Kind<CountryProvider>(
      '나라', CountryProvider.new, {'country_visits_v2': _blankVisit('Peru')},
      (p) => p.allCountries.isNotEmpty, (p) => p.setVisitedStatus('Japan', true),
      (p) => p.reloadFromServer(), ('country_visits_v2', 'Peru', 'Japan')),
  Kind<CityProvider>(
      '도시', CityProvider.new, {'city_visit_details_v3': _blankVisit('Lima'), cityKeyMigrationField: true},
      (p) => p.allCities.isNotEmpty, (p) => p.toggleVisitedStatus('Oslo'),
      (p) => p.reloadFromServer(), ('city_visit_details_v3', 'Lima', 'Oslo')),
  Kind<LandmarksProvider>(
      '랜드마크', LandmarksProvider.new,
      {'visited_landmarks': ['Eiffel Tower'], 'wishlisted_landmarks': ['Big Ben'],
       'landmark_visit_history': '{"Eiffel Tower":[{"year":2019}]}'},
      (p) => p.allLandmarks.isNotEmpty, (p) => p.toggleVisitedStatus('Colosseum'),
      (p) => p.reloadFromServer(), ('visited_landmarks', 'Eiffel Tower', 'Colosseum')),
  Kind<AirlineProvider>(
      '비행', AirlineProvider.new,
      {'saved_airlines_data': jsonEncode([
        (Airline(name: 'Korean Air', code: 'KE')..logs.add(_flight('KE901'))).toJson()
      ])},
      (p) => p.airlines.isNotEmpty, (p) => p.addDetailedFlightLog('Korean Air', _flight('KE703')),
      (p) => p.reloadFromServer(), ('saved_airlines_data', 'KE901', 'KE703')),
  Kind<AirportProvider>(
      '공항', AirportProvider.new, {'airport_visit_history': '{"CDG":[{"year":2019}]}'},
      (p) => p.allAirports.isNotEmpty, (p) => p.addVisitEntry('ICN'),
      (p) => p.reloadFromServer(), ('airport_visit_history', 'CDG', 'ICN')),
  Kind<UnescoProvider>(
      '유네스코', UnescoProvider.new,
      {'unesco_visited_sites': ['Petra'], 'unesco_history': '{"Petra":[{"year":2019}]}'},
      (p) => p.allSites.isNotEmpty, (p) => p.toggleVisitedStatus(p.allSites.last.name),
      (p) => p.reloadFromServer(), ('unesco_visited_sites', 'Petra', '*')),
  Kind<SubregionProvider>(
      '지역', SubregionProvider.new, {'visited_subregions': '{"ITA":["IT-21"]}'},
      (p) => true, (p) => p.toggleVisitedStatus('ITA', 'IT-25'),
      (p) => p.reloadFromServer(), ('visited_subregions', 'IT-21', 'IT-25')),
  Kind<VisaProvider>(
      '비자', VisaProvider.new, {'user_visas': [_visa('India')]},
      (p) => true, (p) => p.addVisa(UserVisaInfo.fromJson(_visa('China'))),
      (p) => p.reloadFromServer(), ('user_visas', 'India', 'China')),
  Kind<FlightMapSettingsProvider>(
      '숨긴 비행', FlightMapSettingsProvider.new, {'hidden_log_ids': ['log1']},
      (p) => true, (p) => p.toggleLogVisibility('log2', false),
      (p) => p.reloadFromServer(), ('hidden_log_ids', 'log1', 'log2')),
  Kind<PersonalityProvider>(
      '성향 퀴즈', PersonalityProvider.new,
      {'dna_responses': '{"1":3}', 'dna_is_calculated': false, 'dna_updated_at': 1000},
      (p) => true, (p) => p.answerQuestion(2, 5),
      (p) => p.reloadFromServer(), ('dna_responses', '"1":3', '"2":5')),
  Kind<CalendarProvider>(
      '캘린더 메모', CalendarProvider.new, {'calendarMemos': jsonEncode([_memo('m1').toJson()])},
      (p) => true, (p) => p.saveMemo(_memo('m2')),
      (p) => p.reloadFromServer(), ('calendarMemos', 'm1', 'm2')),
  Kind<CalendarProvider>(
      '캘린더 꾸미기', CalendarProvider.new, {'calendarMarks': '{"2026-05-03":{"sticker":"A"}}'},
      (p) => true, (p) => p.setMark('2026-05-04', const CalMark(sticker: 'B')),
      (p) => p.reloadFromServer(), ('calendarMarks', '2026-05-03', '2026-05-04')),
];

Future<void> until(bool Function() done, [String what = '']) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed.inSeconds > 40) fail('너무 오래 걸림 $what');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// UserRecords는 저장을 잠깐 모았다 보낸다.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 1500));

Future<void> start(Map<String, Object> saved, {bool onDevice = true}) async {
  server = {...saved, 'lastUpdated': Timestamp.now()};
  gate = Completer();
  online = true;
  SharedPreferences.setMockInitialValues({
    'records_owner_uid': 'A',
    if (onDevice) 'records_hydrated': true,
    'cached_cities15000_json_v2': File('$_root/assets/cities15000.json').readAsStringSync(),
    if (onDevice)
      for (final e in saved.entries) recordFieldByName[e.key]!.key: e.value,
  });
  UserDocLoader.instance.invalidate();
  final records = UserRecords.instance..close();
  records.readOverride = (_) async => {...server};
  records.writeOverride = (_, fields) async {
    fields.forEach((k, v) => v is FieldValue ? null : server[k] = v);
  };
  await records.open('A');
}

class GeoKeys {
  static Set<String> load() => (jsonDecode(File('$_root/assets/social/cities.json').readAsStringSync()) as Map).keys.cast<String>().toSet();
}

Future<String> onPhone(String field) async =>
    '${(await SharedPreferences.getInstance()).get(recordFieldByName[field]!.key)}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
    fp.FirebaseFirestorePlatform.instance = _Store();
    ap.FirebaseAuthPlatform.instance = _Auth();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (m) async =>
            _asset(Uri.decodeFull(utf8.decode(m!.buffer.asUint8List(m.offsetInBytes, m.lengthInBytes)))));
  });

  for (final kind in kinds) {
    final (field, old, added) = kind.field;
    Future<void> expectBoth(ChangeNotifier p) async {
      final want = added == '*' ? (p as UnescoProvider).allSites.last.name : added;
      await until(() => '${server[field]}'.contains(want), '${kind.name} 서버 저장');
      expect('${server[field]}', allOf(contains(old), contains(want)), reason: '서버');
      expect(await onPhone(field), allOf(contains(old), contains(want)), reason: '기기');
      if (p is CityProvider) expect(p.visitedCities, containsAll(['Lima', 'Oslo']));
      if (p is CountryProvider) expect(p.visitedCountries, containsAll(['Peru', 'Japan']));
      if (p is VisaProvider) expect(p.visas, hasLength(2));
    }

    group(kind.name, () {
      test('서버를 기다리는 동안 더해도 둘 다 남고, 그 전에는 저장하지 않는다', () async {
        await start(kind.saved);
        final p = kind.make();
        await until(() => kind.isListed(p), kind.name);
        await settle();
        await kind.doAdd(p);
        await settle();
        expect(server[field], kind.saved[field]);
        gate.complete();
        await settle();
        await expectBoth(p);
      });

      test('새 기기: 기기에 기록이 없어도 서버 기록이 남는다', () async {
        await start(kind.saved, onDevice: false);
        final p = kind.make();
        await until(() => kind.isListed(p), kind.name);
        await kind.doAdd(p);
        gate.complete();
        await settle();
        await expectBoth(p);
      });

      test('서버를 못 읽어도 기기 기록 위에 얹는다', () async {
        await start(kind.saved);
        online = false;
        final p = kind.make();
        await until(() => kind.isListed(p), kind.name);
        await kind.doAdd(p);
        gate.complete();
        await expectBoth(p);
      });

      test('읽는 동안 Provider가 새로 만들어져도 이어받는다', () async {
        await start(kind.saved);
        final before = kind.make();
        await until(() => kind.isListed(before), kind.name);
        await kind.doAdd(before);
        final p = kind.make();
        before.dispose();
        await until(() => kind.isListed(p), kind.name);
        await settle();
        gate.complete();
        await settle();
        await expectBoth(p);
      });

      test('reloadFromServer로 다시 읽는 동안 더해도 둘 다 남는다', () async {
        await start(kind.saved);
        gate.complete();
        final p = kind.make();
        await until(() => kind.isListed(p), kind.name);
        await settle();
        await settle();
        gate = Completer();
        UserDocLoader.instance.invalidate();
        final reload = kind.doReload(p);
        await settle();
        await kind.doAdd(p);
        gate.complete();
        await reload;
        await settle();
        await expectBoth(p);
      });
    });
  }

  group('도시 세부', () {
    Future<CityProvider> open(Map<String, Object> cities) async {
      await start({'city_visit_details_v3': jsonEncode(cities), cityKeyMigrationField: true});
      final p = CityProvider();
      await until(() => p.allCities.isNotEmpty);
      return p;
    }

    Map<String, Object?> visits(int n) => {
          'name': 'Lima',
          'rating': 4.5,
          'visitDateRanges': [
            for (var i = 0; i < n; i++) DateRange(arrival: DateTime(2020 + i)).toJson()
          ]
        };

    Future<void> finish(CityProvider p) async {
      gate.complete();
      await until(() => !p.isLoading);
      await settle();
    }

    test('이미 방문한 도시를 다시 체크해도 해제되거나 방문이 늘지 않는다', () async {
      final p = await open({'Lima': visits(3)});
      p.toggleVisitedStatus('Lima');
      await finish(p);
      expect(p.visitDetails['Lima']!.visitDateRanges, hasLength(3));
      expect(p.visitDetails['Lima']!.rating, 4.5);
    });

    test('체크했다 바로 풀어도 원래 기록은 그대로다', () async {
      final p = await open({'Lima': visits(3)});
      p.toggleVisitedStatus('Lima');
      p.toggleVisitedStatus('Lima');
      await finish(p);
      expect(p.visitDetails['Lima']!.visitDateRanges, hasLength(3));
    });

    test('날짜를 넣은 방문·별점·집은 원래 기록 위에 얹힌다', () async {
      final p = await open({'Lima': visits(1)});
      unawaited(p.addVisitWithDetails('Lima', arrival: DateTime(2024)));
      p.setCityRating('Oslo', 3);
      p.setCityHomeStatus('Seoul', true);
      await finish(p);
      expect(p.visitDetails['Lima']!.visitDateRanges, hasLength(2));
      expect(p.visitDetails['Oslo']!.rating, 3);
      expect(p.visitDetails['Seoul']!.isHome, isTrue);
      expect(server['homeCityName'], 'Seoul');
    });

    test('구는 방문 기록에 저장되고, 기록을 지웠다 다시 더해도 저절로 켜지지 않는다', () async {
      final p = await open({'Lima': visits(1)});
      gate.complete();
      await until(() => !p.isLoading);
      await settle();
      p.setDistrictVisited('Lima', 'Miraflores', true);
      await settle();
      expect(p.isDistrictVisited('Lima', 'Miraflores'), isTrue);
      expect(p.getCityVisitDetail('Lima')!.visitDateRanges.length, 1);
      p.addCityDateRange('Lima');
      await settle();
      expect(p.getCityVisitDetail('Lima')!.visitDateRanges.last.districts, isEmpty);
      p.removeCityDateRange('Lima', 0);
      await settle();
      expect(p.isDistrictVisited('Lima', 'Miraflores'), isFalse);
      p.setDistrictVisited('Lima', 'Barranco', true);
      p.setDistrictVisited('Lima', 'Barranco', false);
      await settle();
      expect(p.isDistrictVisited('Lima', 'Barranco'), isFalse);
      expect(p.isVisited('Lima'), isTrue);
    });
  });

  // flutter test --dart-define=CITY_LIST_V2=true 로 돌려야 한다.
  group('새 도시 목록', () {
    Future<CityProvider> open(Map<String, Object> saved) async {
      await start(saved);
      gate.complete();
      final p = CityProvider();
      await until(() => !p.isLoading);
      await settle();
      return p;
    }

    Map<String, dynamic> records() => jsonDecode(server['city_visit_details_v3'] as String) as Map<String, dynamic>;
    Map<String, dynamic> one(String n) => (jsonDecode(_blankVisit(n)) as Map<String, dynamic>)[n];

    test('합쳐진 도시·빠진 도시·집·직접 넣은 도시가 모두 제자리에 있다', () async {
      final list = await CityListV2.load();
      final gone = list.retired.first.key;
      final fresh = list.cities.firstWhere((c) => c.isNew && !c.key.contains('('));
      final p = await open({
        'city_visit_details_v3': jsonEncode({
          for (final k in ['Shinagawa', 'Dallas(1)', gone, fresh.key]) k: one(k),
        }),
        'homeCityName': 'Shinagawa',
        'saved_custom_cities': jsonEncode([
          {'name': fresh.key, 'country_iso': 'FR', 'continent': 'Europe', 'population': 1,
           'latitude': -fresh.latitude - 20, 'longitude': fresh.longitude},
        ]),
        cityKeyMigrationField: true,
      });
      expect(p.homeCityName, 'Tokyo');
      expect(p.isVisited('Tokyo'), isTrue);
      expect(p.getCityDetail('Dallas(1)')!.name, 'Dallas(1)');
      expect(p.getCityDetail(gone)!.name, gone);
      expect(p.isVisited(fresh.key), isFalse);
      final own = p.visitedCities.singleWhere((k) => k.startsWith('${fresh.key}('));
      expect(p.getCityDetail(own)!.latitude, closeTo(-fresh.latitude - 20, .01));
      expect(p.getCityDetail(fresh.key)!.latitude, closeTo(fresh.latitude, .01));
      expect(p.allCities.map((c) => c.name).toSet().length, p.allCities.length);
      // 저장한 뒤 다시 열어도 같다.
      p.setVisitedStatus('Oslo', true);
      await settle();
      await settle();
      expect(records().keys, containsAll(['Tokyo', 'Dallas(1)', gone, own, 'Oslo']));
      expect(records().keys, isNot(contains('Shinagawa')));
      final before = {...p.visitedCities};
      final again = await open({
        for (final k in ['city_visit_details_v3', 'homeCityName', 'saved_custom_cities', cityKeyMigrationField])
          if (server[k] case final Object v) k: v,
      });
      expect(again.visitedCities, before);
    });

    test('합쳐진 곳을 따로 두면 원본·집·도시 수가 돌아오고, 다시 열어도 그대로다', () async {
      Map<String, Object> saved() => {
        for (final k in ['city_visit_details_v3', 'homeCityName', 'saved_custom_cities', cityKeyMigrationField, 'city_changes_v2'])
          if (server[k] case final Object v) k: v,
      };
      var p = await open({
        'city_visit_details_v3': jsonEncode({
          'New York City': one('New York City'),
          'Brooklyn': {...one('Brooklyn'), 'memo': 'Pizza', 'photos': ['b.jpg'], 'isHome': true, 'hasLived': true},
          'Manhattan': one('Manhattan'),
        }),
        'homeCityName': 'Brooklyn',
        cityKeyMigrationField: true,
      });
      expect(p.homeCityName, 'New York City');
      expect(p.totalVisitedCount, 1);
      expect(p.cityChanges!.before, 3);
      await p.markCityChangesSeen();
      await p.setCitiesSeparate(['Brooklyn'], true);
      await settle();
      await settle();
      final key = p.cityChanges!.moves['Brooklyn']!.separate!;
      void check(CityProvider p) {
        expect(p.cityChanges!.seen, isTrue);
        expect(p.visitedCities, {'New York City', key});
        expect(p.homeCityName, key);
        expect(p.visitDetails[key]!.memo, 'Pizza');
        expect(p.visitDetails[key]!.photos, ['b.jpg']);
        expect(p.visitDetails['New York City']!.photos, isEmpty);
        expect(p.visitDetails['New York City']!.hasLived, isFalse);
        expect(p.getCityDetail(key)!.latitude, closeTo(40.65, .1));
        expect(p.getCityDetail(key)!.countryIsoA2, 'US');
      }

      check(p);
      p = await open(saved());
      check(p);
      await p.setCitiesSeparate(['Brooklyn'], false);
      await settle();
      await settle();
      p = await open(saved());
      expect(p.visitedCities, {'New York City'});
      expect(p.homeCityName, 'New York City');
      expect(p.visitDetails['New York City']!.memo, 'Brooklyn: Pizza');
      expect(p.visitDetails['New York City']!.photos, ['b.jpg']);
    });

    test('처음 쓰는 사람에게는 나중에 체크한 도시를 바뀐 것으로 보이지 않는다', () async {
      var p = await open({cityKeyMigrationField: true});
      expect(p.cityChanges, isNull);
      p.setVisitedStatus('Sevilla', true);
      await settle();
      await settle();
      p = await open({
        for (final k in ['city_visit_details_v3', cityKeyMigrationField, 'city_changes_v2'])
          if (server[k] case final Object v) k: v,
      });
      expect(p.isVisited('Sevilla'), isTrue);
      expect(p.cityChanges, isNull);
    });

    test('도시가 합쳐져도 이미 딴 배지는 취소되지 않고, 바뀐 이름으로도 딴다', () async {
      final p = await open({
        'city_visit_details_v3': jsonEncode({for (final k in ['Shinagawa', 'Suginami', 'Panamá']) k: one(k)}),
        cityKeyMigrationField: true,
      });
      expect(p.visitedCities.toSet(), {'Tokyo', 'Panama City'});
      final badges = BadgeProvider();
      await settle();
      await settle();
      Achievement of(String id) => badges.achievements.firstWhere((a) => a.id == id);
      of('cities_50').isUnlocked = true;
      final countries = CountryProvider();
      await until(() => !countries.isLoading, '나라');
      final economy = EconomyData.fromJson({'name': 'Panama', 'iso_a3': 'PAN'});
      badges.updateBadges(countries, [economy], cityProvider: p);
      expect(of('cities_50').isUnlocked, isTrue);
      expect(of('cities_100').isUnlocked, isFalse);
      expect(of('pa_panama').conditionsMet, isTrue);
    });

    test('순위표와 특집의 도시가 모두 새 목록과 이어진다', () async {
      final p = await open({cityKeyMigrationField: true});
      await until(() => !p.isStatsLoading, '부가 통계');
      final list = CityListV2.current!;
      final country = {for (final c in list.cities) c.key: c.iso};
      final lists = {
        '하계올림픽': p.summerOlympicsCities, '동계올림픽': p.winterOlympicsCities, 'NHL': p.nhlCities,
        'NBA': p.nbaCities, 'MLB': p.mlbCities, 'NFL': p.nflCities, 'MLS': p.mlsCities,
        '최대 도시': p.largestCities, '지하철': p.transportationCities, '백만장자': p.millionaireCities,
        '역': p.stationCities, '오래된 도시': p.oldestCities, '학생': p.studentCities, '치안': p.safetyCities,
        '살기 좋은': p.liveabilityCities, 'CCTV': p.surveillanceCities, '마천루': p.skyscraperCities,
        '대기오염': p.pollutionCities, '살인율': p.homicideCities, '교통체증': p.trafficCities,
        '할리우드': p.hollywoodCities, 'GaWC': p.gawcCities,
      };
      final old = GeoKeys.load();
      final broken = <String>[];
      lists.forEach((name, cities) {
        // ignore: avoid_print
        print('$name ${cities.length}');
        expect(cities.map((c) => '${c.name}|${c.countryIsoA2}').toSet().length, lessThanOrEqualTo(cities.length));
        for (final c in cities) {
          if (list.moved.containsKey(c.name) && country[list.moved[c.name]] == c.countryIsoA2.toUpperCase()) {
            broken.add('$name: ${c.name} 옛 이름 그대로');
          }
          if (!country.containsKey(c.name)) broken.add('$name: ${c.name}|${c.countryIsoA2} 없음${old.contains(c.name) ? ' (예전엔 있었음)' : ''}');
        }
      });
      // ignore: avoid_print
      print('이어지지 않음 $broken');
      expect(broken.where((b) => !b.endsWith('없음')), isEmpty);
      expect(p.gawcCities.map((c) => c.name), contains('Delhi'));
    });

    test('2026-11 키 이전을 안 한 기록은 세이셸·맨섬으로 간다', () async {
      final p = await open({
        'city_visit_details_v3': jsonEncode({for (final k in ['Victoria(6)', 'Douglas(1)']) k: one(k)}),
        'homeCityName': 'Victoria(6)',
      });
      expect(p.visitedCities, {'Victoria', 'Douglas'});
      expect(p.homeCityName, 'Victoria');
      expect(p.getCityDetail('Victoria')!.countryIsoA2, 'SC');
    });
  }, skip: cityListV2Enabled ? false : '새 목록이 꺼져 있음');

  test('나라: 기기 기록이 보이는 동안의 해제·수정도 적용된다', () async {
    await start({
      'country_visits_v2': jsonEncode({
        for (final n in ['Peru', 'Chile', 'Japan'])
          ...jsonDecode(_blankVisit(n)) as Map<String, dynamic>
      })
    });
    final p = CountryProvider();
    await until(() => p.visitedCountries.length == 3);
    p.setVisitedStatus('Chile', false);
    p.setCountryRating('Peru', 4);
    gate.complete();
    await until(() => !p.isLoading);
    await settle();
    expect(p.visitedCountries, {'Peru', 'Japan'});
    expect(p.visitDetails['Peru']!.rating, 4);
    expect(jsonDecode(server['country_visits_v2'] as String), isNot(contains('Chile')));
  });

  test('공항: 읽는 동안 고른 허브 하나만 남는다', () async {
    await start({'airport_hubs': '{"CDG":true}', 'airport_visit_history': '{"CDG":[{"year":2019}]}'},
        onDevice: false);
    final p = AirportProvider();
    await until(() => p.allAirports.isNotEmpty);
    p.updateHubStatus('ICN', true);
    gate.complete();
    await until(() => !p.isLoading);
    await settle();
    expect(p.currentHubIata, 'ICN');
  });

  test('일정: 읽는 동안 지운 일정만 빠진다', () async {
    ItineraryEntry entry(int id) => ItineraryEntry(
        id: id, title: 't$id', content: '', generatedItinerary: '', date: DateTime.utc(2024), dailyPlans: const []);
    await start({
      'saved_itineraries': jsonEncode([entry(1).toJson(), entry(2).toJson()])
    });
    final p = ItineraryProvider(AiService());
    await until(() => p.entries.length == 2);
    await p.deleteEntry(1);
    gate.complete();
    await until(() => !p.isLoading);
    await settle();
    expect(p.entries.map((e) => e.id), [2]);
    expect(server['saved_itineraries'], isNot(contains('"t1"')));
  });

  group('비행 지도 설정', () {
    test('읽는 동안 다시 보이게 한 비행만 빠지고, 방금 고른 색이 이긴다', () async {
      await start({'hidden_log_ids': ['log1', 'log2'], 'route_color_1': 0xFF111111, 'route_show_hubs': false});
      final p = FlightMapSettingsProvider();
      await until(() => p.hiddenLogIds.length == 2);
      p.toggleLogVisibility('log1', true);
      p.setRouteColor1(const Color(0xFF222222));
      gate.complete();
      await settle();
      await settle();
      expect(p.hiddenLogIds, {'log2'});
      expect(p.showHubs, isFalse);
      expect(server['hidden_log_ids'], ['log2']);
      expect(server['route_color_1'], 0xFF222222);
      expect(server['route_show_hubs'], isFalse);
    });

    test('새 기기: 읽는 동안 초기화하면 서버 설정도 기본값이 된다', () async {
      await start({'hidden_log_ids': ['log1'], 'route_show_hubs': false}, onDevice: false);
      final p = FlightMapSettingsProvider();
      unawaited(p.resetSettings());
      await settle();
      p.toggleLogVisibility('log9', false);
      gate.complete();
      await settle();
      await settle();
      expect(p.hiddenLogIds, {'log9'});
      expect(p.showHubs, isTrue);
      expect(await onPhone('hidden_log_ids'), '[log9]');
      expect(server['route_show_hubs'], isTrue);
    });

    test('새 기기: 서버를 못 읽은 채 바꾼 설정만 나중에 서버 값을 이긴다', () async {
      await start({'route_color_1': 0xFF111111, 'route_color_2': 0xFF333333, 'hidden_log_ids': ['log1']},
          onDevice: false);
      online = false;
      gate.complete();
      final p = FlightMapSettingsProvider();
      await settle();
      p.setRouteColor2(const Color(0xFF222222));
      await settle();
      expect(server['route_color_2'], 0xFF333333);
      expect(await UserRecords.instance.retry(), isTrue);
      expect(server['route_color_1'], 0xFF111111);
      expect(server['route_color_2'], 0xFF222222);
      expect(server['hidden_log_ids'], ['log1']);
    });
  });

  group('성향 퀴즈 세부', () {
    const done = {
      'dna_responses': '{"1":3,"2":6}',
      'dna_final_scores': '{"solo_social":70.0}',
      'dna_is_calculated': true,
      'dna_updated_at': 1000,
    };

    test('읽는 동안 답 하나를 바꿔도 결과와 다른 답은 그대로다', () async {
      await start(done, onDevice: false);
      final p = PersonalityProvider();
      p.answerQuestion(1, 7);
      gate.complete();
      await settle();
      await settle();
      expect(p.responses, {1: 7, 2: 6});
      expect(p.isCalculated, isTrue);
      expect(p.finalScores, {'solo_social': 70.0});
      expect(jsonDecode(server['dna_responses'] as String), {'1': 7, '2': 6});
    });

    for (final onDevice in [true, false]) {
      test('읽는 동안 다시 시작하면 옛 답이 되살아나지 않는다 (기기 기록 $onDevice)', () async {
        await start(done, onDevice: onDevice);
        final p = PersonalityProvider();
        await settle();
        unawaited(p.resetQuiz());
        p.answerQuestion(2, 1);
        gate.complete();
        await settle();
        await settle();
        expect(p.responses, {2: 1});
        expect(p.isCalculated, isFalse);
        expect(await onPhone('dna_responses'), '{"2":1}');
      });
    }

    for (final onDevice in [true, false]) {
      test('읽는 동안 지우고 Provider가 새로 만들어져도 빈 채로 저장된다 (기기 기록 $onDevice)', () async {
        await start(done, onDevice: onDevice);
        final before = PersonalityProvider();
        await settle();
        unawaited(before.resetQuiz());
        await settle();
        final p = PersonalityProvider();
        before.dispose();
        await settle();
        gate.complete();
        await settle();
        await settle();
        expect(p.responses, isEmpty);
        expect(p.isCalculated, isFalse);
        expect(server['dna_responses'], anyOf(isNull, '{}'));
      });
    }

    test('기기 답이 더 최신이면 그 답을 쓰고 서버에도 올린다', () async {
      await start(done);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('dna_responses', '{"1":5}');
      await prefs.setInt('dna_updated_at', 2000);
      gate.complete();
      final p = PersonalityProvider();
      await settle();
      await settle();
      expect(p.responses, {1: 5});
      expect(jsonDecode(server['dna_responses'] as String), {'1': 5});
    });
  });

  group('캘린더 세부', () {
    for (final edit in [false, true]) {
    test('읽는 동안 지운 메모와 뗀 꾸미기만 빠진다 (다른 메모도 고침 $edit)', () async {
      await start({
        'calendarMemos': jsonEncode([for (final id in ['m1', 'm2', 'm3']) _memo(id).toJson()]),
        'calendarMarks': '{"2026-05-03":{"sticker":"A"},"2026-05-04":{"color":5}}',
      });
      final p = CalendarProvider();
      await until(() => p.memos.length == 3);
      unawaited(p.deleteMemo('m1'));
      if (edit) unawaited(p.saveMemo(_memo('m2', 'new')));
      unawaited(p.setMark('2026-05-03', null));
      gate.complete();
      await settle();
      await settle();
      expect({for (final m in p.memos) m.id: m.content}, {'m2': edit ? 'new' : 'c', 'm3': 'c'});
      expect(p.marks.keys, ['2026-05-04']);
      expect(await onPhone('calendarMemos'), isNot(contains('m1')));
      expect(server['calendarMemos'], allOf(contains(edit ? 'new' : 'm2'), contains('m3')));
      expect(server['calendarMemos'], isNot(contains('m1')));
      expect(jsonDecode(server['calendarMarks'] as String).keys, ['2026-05-04']);
    });
    }

    test('새 기기: 읽는 동안 바꾼 모양 하나만 서버 모양 위에 얹힌다', () async {
      await start({
        'calendarLook': jsonEncode(const CalendarLook(accent: 7, flags: false).toJson()),
        'calendarMemos': jsonEncode([_memo('m1').toJson()]),
      }, onDevice: false);
      final p = CalendarProvider();
      unawaited(p.setLook(const CalendarLook(weekStart: 1)));
      gate.complete();
      await settle();
      await settle();
      expect((p.look.weekStart, p.look.accent, p.look.flags), (1, 7, false));
      expect(p.memos, hasLength(1));
      expect(jsonDecode(server['calendarLook'] as String), p.look.toJson());
      expect(await onPhone('calendarMemos'), contains('m1'));
      expect(await onPhone('calendarLook'), server['calendarLook']);
    });
  });

  group('여권 선택', () {
    for (final pick in ['USA', 'KOR']) {
      for (final reload in [false, true]) {
        test('읽는 동안 고른 $pick 여권이 이긴다 (다시 읽기 $reload)', () async {
          await start({'selectedPassportIso': 'JPN'}, onDevice: reload);
          if (reload) gate.complete();
          final p = PassportProvider();
          Future<void>? again;
          if (reload) {
            await until(() => !p.isLoading);
            expect(p.selectedPassportIso, 'JPN');
            gate = Completer();
            UserDocLoader.instance.invalidate();
            again = p.reloadFromServer();
          } else {
            await until(() => p.passportDataMap.isNotEmpty);
          }
          await Future<void>.delayed(const Duration(milliseconds: 100));
          p.setSelectedPassport(pick);
          gate.complete();
          await again;
          await until(() => !p.isLoading);
          await settle();
          expect(p.selectedPassportIso, pick);
          expect(await onPhone('selectedPassportIso'), pick);
          expect(server['selectedPassportIso'], pick);
        });
      }
    }
  });
}
