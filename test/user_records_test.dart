import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';

String visits(List<String> names) =>
    jsonEncode({for (final n in names) n: {'name': n, 'isVisited': true}});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final records = UserRecords.instance;
  late Map<String, Map<String, dynamic>> server;
  late bool online;

  void setUpDevice(Map<String, Object> prefs) {
    SharedPreferences.setMockInitialValues(prefs);
    server = {};
    online = true;
    records.close();
    records.resume();
    records.readOverride = (uid) async {
      if (!online) throw Exception('offline');
      return {...?server[uid]};
    };
    records.writeOverride = (uid, fields) async =>
        (server[uid] ??= {}).addAll({...fields});
  }

  Future<String?> local(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);

  test('새 계정: 게스트 기록이 서버로 올라가고 기기에도 남는다', () async {
    setUpDevice({'records_owner_uid': '', 'visit_details_v2': visits(['Japan'])});
    await records.open('A');
    expect(server['A']!['country_visits_v2'], visits(['Japan']));
    expect(await local('visit_details_v2'), visits(['Japan']));
    expect(records.canUseServer('A'), isTrue);
  });

  test('기록이 있는 계정: 서버 기록이 이기고 게스트 기록이 덮어쓰지 않는다', () async {
    setUpDevice({'records_owner_uid': '', 'visit_details_v2': visits(['Japan'])});
    server['A'] = {'country_visits_v2': visits(['France', 'Spain'])};
    await records.open('A');
    expect(server['A']!['country_visits_v2'], visits(['France', 'Spain']));
    expect(await local('visit_details_v2'), visits(['France', 'Spain']));
  });

  test('서버를 못 읽으면 아무것도 올리지 않고, 읽히면 그동안의 저장을 더한다', () async {
    setUpDevice({'records_owner_uid': '', 'records_guest_sure_v1': true, 'visit_details_v2': visits(['Japan'])});
    server['A'] = {'country_visits_v2': visits(['France'])};
    online = false;
    await records.open('A');
    expect(records.needsRetry, isTrue);
    // 화면은 기기에 먼저 저장한 뒤 서버로 보낸다.
    await (await SharedPreferences.getInstance()).setString('visit_details_v2', visits(['Japan', 'Italy']));
    records.write('A', {'country_visits_v2': visits(['Japan', 'Italy'])});
    await pumpEventQueue();
    expect(server['A']!['country_visits_v2'], visits(['France']));

    online = true;
    expect(await records.retry(), isTrue);
    final merged = jsonDecode(server['A']!['country_visits_v2'] as String) as Map;
    expect(merged.keys, containsAll(['France', 'Japan', 'Italy']));
    expect(await local('visit_details_v2'), server['A']!['country_visits_v2']);
    expect(records.needsRetry, isFalse);
  });

  test('보류된 저장은 앱을 다시 켜도 남는다', () async {
    setUpDevice({'records_owner_uid': ''});
    online = false;
    await records.open('A');
    await (await SharedPreferences.getInstance()).setStringList('visited_unesco_sites', ['Petra']);
    records.write('A', {'unesco_visited_sites': ['Petra']});
    await pumpEventQueue();
    records.close();
    online = true;
    server['A'] = {'unesco_visited_sites': ['Angkor']};
    await records.open('A');
    expect(server['A']!['unesco_visited_sites'], ['Angkor', 'Petra']);
  });

  test('업데이트 직후 로그인돼 있던 사용자는 기록이 그대로 있고 오프라인 저장도 된다', () async {
    setUpDevice({
      'visit_details_v2': visits(['Japan']),
      'userPassports': '[{"passportNumber":"X"}]',
    });
    online = false;
    await records.open('A');
    expect(await local('visit_details_v2'), visits(['Japan']));
    expect(await local('userPassports'), '[{"passportNumber":"X"}]');
    expect(records.canUseServer('A'), isTrue);
    records.write('A', {'country_visits_v2': visits(['Japan', 'Peru'])});
    // 이 기기에 없던 종류는 서버에 있을지 모르므로 보류한다.
    records.write('A', {'user_visas': ['v']});
    await pumpEventQueue();
    expect(server['A'], isNull);
    online = true;
    expect(await records.flush('A'), isTrue);
    expect(server['A'], {'country_visits_v2': visits(['Japan', 'Peru'])});
  });

  test('hydrate: 기기에 없던 종류를 채우고, 서버에 없는 종류를 스스로 올리지 않는다', () async {
    setUpDevice({
      'records_owner_uid': 'A',
      'visit_details_v2': visits(['Japan']),
      'airport_visit_history': '{"ICN":[{}]}',
      'userPassports': '[{"passportNumber":"X"}]',
    });
    server['A'] = {'country_visits_v2': visits(['Japan']), 'user_visas': ['v']};
    await records.open('A');
    await records.hydrate('A', server['A']!);
    await pumpEventQueue();
    expect(server['A']!.containsKey('airport_visit_history'), isFalse);
    expect(await local('airport_visit_history'), '{"ICN":[{}]}');
    records.write('A', {'airport_visit_history': '{"ICN":[{}],"NRT":[{}]}'});
    await pumpEventQueue();
    expect(server['A']!['airport_visit_history'], contains('ICN'));
    expect(server['A']!.containsKey('userPassports'), isFalse);
    expect(await local('userPassports'), isNotNull);
    // 화면이 받아 가지 않은 종류는 다음에 켤 때 채운다.
    await records.open('A');
    expect((await SharedPreferences.getInstance()).getStringList('user_visas_list'), ['v']);
  });

  group('옛 버전에서 로그인해 기기에만 있는 기록', () {
    final device = <String, Object>{
      'visit_details_v2': visits(['Austria', 'Italy', 'Spain']),
      'city_visit_details_v3': '{"Vienna":{"name":"Vienna"}}',
      'cityKeyMigrationV1': true,
      'visited_landmarks': ['Eiffel Tower'],
      'landmark_visit_history': '{"Eiffel Tower":[{"year":2024}]}',
      'userPassports': '[{"passportNumber":"X"}]',
    };
    Future<Map<String, Object?>> snapshot() async {
      final prefs = await SharedPreferences.getInstance();
      return {for (final k in device.keys) k: prefs.get(k)};
    }

    Future<void> launch() async {
      await records.open('A');
      await records.hydrate('A', {...?server['A']});
      await pumpEventQueue();
    }

    tearDown(() => records.onBackfilled = null);

    test('업데이트 뒤 켜기만 해도 전부 올라가고 기기 기록은 그대로다', () async {
      setUpDevice(device);
      server['A'] = {'uid': 'A', 'homeCountryIsoA3': 'AUT', 'cityKeyMigrationV1': true};
      final before = await snapshot();
      final refreshed = <String>[];
      records.onBackfilled = (uid) async {
        expect(server['A']!['country_visits_v2'], device['visit_details_v2']);
        refreshed.add(uid);
      };
      await launch();
      for (final f in ['city_visit_details_v3', 'visited_landmarks', 'landmark_visit_history']) {
        expect(server['A']![f], device[f]);
      }
      expect(server['A']!['homeCountryIsoA3'], 'AUT');
      expect(server['A']!.containsKey('userPassports'), isFalse);
      expect(await snapshot(), before);
      expect(refreshed, ['A']);
      // 한 번만 한다. 그 뒤 다른 기기에서 지운 것을 되살리지 않는다.
      server['A']!.remove('visited_landmarks');
      await launch();
      expect(server['A']!.containsKey('visited_landmarks'), isFalse);
      expect(refreshed, ['A']);
    });

    test('서버에 이미 있는 기록은 바꾸지 않는다', () async {
      setUpDevice(device);
      server['A'] = {'country_visits_v2': visits(['Japan']), 'visited_landmarks': <String>[]};
      await launch();
      expect(server['A']!['country_visits_v2'], visits(['Japan']));
      expect(server['A']!['visited_landmarks'], isEmpty);
      expect(server['A']!['city_visit_details_v3'], device['city_visit_details_v3']);
    });

    test('로그인한 뒤 비행만 저장한 계정도 나머지가 올라간다', () async {
      setUpDevice(device);
      server['A'] = {'lastUpdated': 1, 'saved_airlines_data': '[]'};
      await launch();
      expect(server['A']!['country_visits_v2'], device['visit_details_v2']);
      expect(server['A']!['visited_landmarks'], device['visited_landmarks']);
    });

    test('올리지 못하면 기기 기록을 그대로 두고 다음에 켤 때 다시 올린다', () async {
      setUpDevice(device);
      final before = await snapshot();
      await records.open('A');
      online = false;
      await records.hydrate('A', {});
      await pumpEventQueue();
      expect(server['A'], isNull);
      expect(await snapshot(), before);
      online = true;
      await launch();
      expect(server['A']!['country_visits_v2'], device['visit_details_v2']);
      expect(await snapshot(), before);
    });

    test('올리는 동안 고친 것이 있으면 고친 값이 남는다', () async {
      setUpDevice(device);
      await records.open('A');
      final more = visits(['Austria', 'Italy', 'Spain', 'France']);
      final opened = records.hydrate('A', {});
      await (await SharedPreferences.getInstance()).setString('visit_details_v2', more);
      records.write('A', {'country_visits_v2': more});
      await opened;
      await records.flush('A');
      await pumpEventQueue();
      expect((jsonDecode(server['A']!['country_visits_v2'] as String) as Map).keys,
          ['Austria', 'Italy', 'Spain', 'France']);
      expect(await local('visit_details_v2'), more);
    });

    test('로그아웃한 채 업데이트해도 다시 로그인하면 올라간다', () async {
      setUpDevice({...device, 'visited_subregions_owner_uid': 'A'});
      await records.openGuest();
      await launch();
      expect(server['A']!['country_visits_v2'], device['visit_details_v2']);
      expect(await local('visit_details_v2'), device['visit_details_v2']);
    });

    test('다른 계정도 쓰던 기기면 스스로 올리지 않고 기기 기록은 둔다', () async {
      setUpDevice({...device, 'country_regions_notice_v1_seen_B': true});
      final before = await snapshot();
      await launch();
      expect(server['A'], isNull);
      expect(await snapshot(), before);
    });
  });

  test('다른 계정으로 바꾸면 이전 계정 기록이 섞이지 않고, 돌아오면 되살아난다', () async {
    setUpDevice({
      'records_owner_uid': 'A',
      'records_hydrated': true,
      'visit_details_v2': visits(['Japan']),
      'userPassports': '[{"passportNumber":"X"}]',
    });
    await records.open('B');
    expect(await local('visit_details_v2'), isNull);
    expect(await local('userPassports'), isNull);
    expect(server['B']?['country_visits_v2'], isNull);
    expect(server['B']?['userPassports'], isNull);
    await records.open('A');
    expect(await local('visit_details_v2'), visits(['Japan']));
    expect(await local('userPassports'), '[{"passportNumber":"X"}]');
  });

  test('서버를 못 읽은 상태의 빈 값은 나중에도 서버 기록을 지우지 않는다', () async {
    setUpDevice({'records_owner_uid': ''});
    server['A'] = {'country_visits_v2': visits(['France'])};
    online = false;
    await records.open('A');
    records.write('A', {'country_visits_v2': '{}'});
    online = true;
    expect(await records.retry(), isTrue);
    expect(server['A']!['country_visits_v2'], visits(['France']));
  });

  test('서버 기록을 읽은 뒤에는 전부 지운 것도 서버에 남는다', () async {
    setUpDevice({'records_owner_uid': ''});
    server['A'] = {'country_visits_v2': visits(['France'])};
    await records.open('A');
    records.write('A', {'country_visits_v2': '{}'});
    await pumpEventQueue();
    expect(server['A']!['country_visits_v2'], '{}');
  });

  test('보류 중이던 기록을 지우면 다시 켜도 되살아나지 않는다', () async {
    setUpDevice({'records_owner_uid': 'A', 'visit_details_v2': visits(['Japan'])});
    server['A'] = {'country_visits_v2': visits(['Japan'])};
    await records.open('A');
    records.write('A', {'unesco_visited_sites': ['Petra']});
    await pumpEventQueue();
    records.write('A', {'unesco_visited_sites': <String>[]});
    await pumpEventQueue();
    records.close();
    await records.open('A');
    expect(server['A']!['unesco_visited_sites'], isNull);
    expect(records.canUseServer('A'), isTrue);
  });

  test('로그아웃 중 더한 기록은 같은 계정으로 돌아오면 서버 기록에 더해진다', () async {
    setUpDevice({
      'records_owner_uid': 'A',
      'records_hydrated': true,
      'visit_details_v2': visits(['Japan', 'Spain']),
      'visited_unesco_sites': ['Petra'],
    });
    server['A'] = {'country_visits_v2': visits(['Japan', 'France']), 'unesco_visited_sites': ['Petra']};
    await records.open('A');
    await records.openGuest();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('visit_details_v2', visits(['Japan', 'Spain', 'Italy']));
    await records.openGuest(); // 로그아웃한 채 앱을 다시 켠 경우
    await records.open('A');
    final merged = jsonDecode(server['A']!['country_visits_v2'] as String) as Map;
    // 다른 기기에서 지운 Spain은 되살리지 않고, 다른 기기에서 더한 France는 지킨다.
    expect(merged.keys.toSet(), {'Japan', 'France', 'Italy'});
    expect(await local('visit_details_v2'), server['A']!['country_visits_v2']);
    expect(server['A']!['unesco_visited_sites'], ['Petra']);
    expect(records.canUseServer('A'), isTrue);
  });

  test('로그아웃 중 더한 기록은 다른 계정에 섞이지 않고 원래 계정으로 돌아간다', () async {
    setUpDevice({
      'records_owner_uid': 'A',
      'records_hydrated': true,
      'visit_details_v2': visits(['Japan']),
    });
    server['A'] = {'country_visits_v2': visits(['Japan'])};
    server['B'] = {'country_visits_v2': visits(['Peru'])};
    await records.open('A');
    await records.openGuest();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('visit_details_v2', visits(['Japan', 'Italy']));
    await records.open('B');
    expect(await local('visit_details_v2'), visits(['Peru']));
    expect(server['B']!['country_visits_v2'], visits(['Peru']));
    await records.openGuest();
    await records.open('A');
    final merged = jsonDecode(server['A']!['country_visits_v2'] as String) as Map;
    expect(merged.keys.toSet(), {'Japan', 'Italy'});
    expect(server['B']!['country_visits_v2'], visits(['Peru']));
  });

  test('화면을 바꿀 수 없는 때에는 맞추기를 미루고 아무것도 바꾸지 않는다', () async {
    setUpDevice({'records_owner_uid': '', 'visit_details_v2': visits(['Japan'])});
    online = false;
    await records.open('A');
    online = true;
    expect(await records.retry(ready: () => false), isFalse);
    expect(server['A'], isNull);
    expect(records.needsRetry, isTrue);
    expect(await records.retry(ready: () => true), isTrue);
    expect(server['A']!['country_visits_v2'], visits(['Japan']));
  });

  group('동명 도시 이름 이전 표시', () {
    Future<bool?> done() async =>
        (await SharedPreferences.getInstance()).getBool(cityKeyMigrationField);

    test('새 기기에서 서버에 표시가 없는 계정으로 로그인해도 기기 표시가 남는다', () async {
      setUpDevice({});
      server['A'] = {'city_visit_details_v3': visits(['George Town(1)'])};
      await records.openGuest();
      expect(await done(), isTrue);
      await records.open('A');
      expect(await done(), isTrue);
      expect(await local('city_visit_details_v3'), visits(['George Town(1)']));
    });

    test('재설치 뒤 이미 로그인돼 있어도 표시한다', () async {
      setUpDevice({});
      await records.open('A');
      expect(await done(), isTrue);
    });

    test('표시 없는 옛 도시 기록이 있는 기기는 이전 대상으로 남는다', () async {
      setUpDevice({'city_visit_details_v3': visits(['Valencia(1)'])});
      await records.open('A');
      expect(await done(), isNull);
    });

    test('계정을 바꾸면 새 계정 기록은 건드리지 않게 표시한다', () async {
      setUpDevice({
        'records_owner_uid': 'A',
        'records_hydrated': true,
        'city_visit_details_v3': visits(['Valencia(1)']),
      });
      server['B'] = {'city_visit_details_v3': visits(['Victoria(6)'])};
      await records.open('B');
      expect(await done(), isTrue);
      await records.open('A');
      expect(await done(), isNull);
    });
  });

  test('로그인 처리 중에 이전 화면이 남긴 저장은 서버로 나가지 않는다', () async {
    setUpDevice({'records_owner_uid': 'A', 'records_hydrated': true});
    await records.open('A');
    records.pause();
    records.write('A', {'country_visits_v2': '{}'});
    records.resume();
    await pumpEventQueue();
    expect(server['A'], isNull);
  });

  test('예전 지역 기록 주인이 다른 계정이면 그 지역만 비우고 서버로 올리지 않는다', () async {
    setUpDevice({
      'visited_subregions_owner_uid': 'B',
      'visited_subregions': '{"USA":["Texas"]}',
      'visit_details_v2': visits(['Japan']),
    });
    await records.open('A');
    expect(await local('visited_subregions'), isNull);
    await records.hydrate('A', {});
    expect(server['A'], isNull);
    expect(await local('visit_details_v2'), visits(['Japan']));
  });

  group('순수 계산', () {
    test('빈 값 판정', () {
      expect(isEmptyRecordValue('x', '{}'), isTrue);
      expect(isEmptyRecordValue('x', <String>[]), isTrue);
      expect(isEmptyRecordValue('x', false), isFalse);
      final bundled = jsonEncode([
        {'name': 'ANA', 'code': 'NH', 'logs': [], 'rating': 0},
      ]);
      expect(isEmptyRecordValue('saved_airlines_data', bundled), isTrue);
      final used = jsonEncode([
        {'name': 'ANA', 'code': 'NH', 'logs': [], 'rating': 0},
        {'name': 'JAL', 'code': 'JL', 'logs': [{'id': '1'}]},
      ]);
      expect(isEmptyRecordValue('saved_airlines_data', used), isFalse);
      expect(jsonDecode(slimAirlinesJson(used)), hasLength(1));
    });

    test('함께 다니는 필드는 한쪽 것만 쓴다', () {
      final plan = planRecords(
        server: {'visited_landmarks': ['Eiffel Tower']},
        device: {'landmark_visit_history': '{"Louvre":[{}]}', 'visited_landmarks': ['Louvre']},
        deviceIsGuest: true,
      );
      expect(plan.local['visited_landmarks'], ['Eiffel Tower', 'Louvre']);
      expect(plan.local['landmark_visit_history'], '{"Louvre":[{}]}');
      expect(plan.upload.keys, ['visited_landmarks', 'landmark_visit_history']);
      final unsure = planRecords(
        server: {'visited_landmarks': ['Eiffel Tower']},
        device: {'landmark_visit_history': '{"Louvre":[{}]}', 'visited_landmarks': ['Louvre']},
        deviceIsGuest: true,
        guestIsSure: false,
      );
      expect(unsure.upload, isEmpty);
      expect(unsure.local['visited_landmarks'], ['Eiffel Tower']);
      expect(unsure.local.containsKey('landmark_visit_history'), isTrue);
      expect(unsure.local['landmark_visit_history'], isNull);
    });

    test('합치기: 항공사 비행 기록은 id로 합치고 서버 값을 지킨다', () {
      final a = jsonEncode([{'name': 'ANA', 'code': 'NH', 'rating': 4, 'logs': [{'id': '1', 'memo': 'a'}]}]);
      final b = jsonEncode([{'name': 'ANA', 'code': 'NH', 'rating': 0, 'logs': [{'id': '1', 'memo': 'b'}, {'id': '2'}]}]);
      final m = jsonDecode(mergeHeldValue('saved_airlines_data', a, b) as String) as List;
      expect(m, hasLength(1));
      expect(m[0]['rating'], 4);
      expect(m[0]['logs'], hasLength(2));
      expect(m[0]['logs'][0]['memo'], 'a');
    });

    test('전체 초기화에서 남길 키', () {
      for (final k in ['is_premium', 'ad_experiment_group_v5', 'app_language', 'records_stash_x', 'game_scores_aside_x']) {
        expect(keepOnFullReset(k), isTrue, reason: k);
      }
      for (final f in recordFields) {
        expect(keepOnFullReset(f.key), isFalse, reason: f.key);
      }
    });
  });
}
