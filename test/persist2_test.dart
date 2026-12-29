import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 로그아웃·계정 전환·초기화 뒤에 기록이 사라지거나 남의 계정에 섞이지 않는지 확인한다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final r = UserRecords.instance;
  late Map<String, Map<String, dynamic>> server;
  var online = true;

  void dev(Map<String, Object> p) {
    SharedPreferences.setMockInitialValues(p);
    server = {};
    online = true;
    r.close();
    r.resume();
    r.readOverride = (u) async {
      if (!online) throw Exception('off');
      return {...?server[u]};
    };
    r.writeOverride = (u, f) async => (server[u] ??= {}).addAll({...f});
  }

  String country(Map<String, VisitDetails> m) =>
      jsonEncode(m.map((k, v) => MapEntry(k, v.toJson())));
  String city(Map<String, CityVisitDetail> m) =>
      jsonEncode(m.map((k, v) => MapEntry(k, v.toJson())));
  String seen(List<String> isos) =>
      country({for (final i in isos) i: VisitDetails(isVisited: true)});
  Map dec(Object? s) => jsonDecode(s as String) as Map;
  Set keys(Object? s) => dec(s).keys.toSet();
  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  Map<String, Object> ownedByA(Map<String, Object> more) =>
      {'records_owner_uid': 'A', 'records_hydrated': true, ...more};

  VisitDetails trip(int lastDay, double rating) => VisitDetails(
        isVisited: true,
        visitCount: 1,
        rating: rating,
        visitDateRanges: [
          DateRange(arrival: DateTime(2026, 1, 1), departure: DateTime(2026, 1, lastDay)),
        ],
      );

  test('로그아웃 중 고친 날짜와 평점이 그대로 남고 방문이 두 건이 되지 않는다', () async {
    final a = country({'JPN': trip(5, 3)});
    dev(ownedByA({'visit_details_v2': a}));
    server['A'] = {'country_visits_v2': a};
    await r.open('A');
    await r.openGuest();
    await (await prefs()).setString('visit_details_v2', country({'JPN': trip(10, 5)}));
    await r.open('A');
    final j = dec(server['A']!['country_visits_v2'])['JPN'];
    expect(j['visitDateRanges'], hasLength(1));
    expect(j['visitDateRanges'][0]['departure'], startsWith('2026-01-10'));
    expect(j['visitCount'], 1);
    expect(j['rating'], 5);
    expect((await prefs()).getString('visit_details_v2'), server['A']!['country_visits_v2']);
  });

  test('옛 저장 형식이어도 다른 나라를 더할 때 방문이 겹치지 않는다', () async {
    final old = jsonEncode({
      'JPN': {
        'isVisited': true,
        'visitCount': 1,
        'visitDateRanges': [
          {'title': '', 'memo': 'm', 'isLayover': false, 'arrival': '2025-01-01T00:00:00.000', 'departure': '2025-01-05T00:00:00.000', 'photos': []},
        ],
      },
    });
    for (final other in [false, true]) {
      dev(ownedByA({'visit_details_v2': old}));
      final onServer = dec(old);
      if (other) onServer['FRA'] = {'isVisited': true}; // 다른 기기에서 더한 나라
      server['A'] = {'country_visits_v2': jsonEncode(onServer)};
      await r.open('A');
      await r.openGuest();
      final m = dec(old).map((k, v) =>
          MapEntry(k as String, VisitDetails.fromJson(Map<String, dynamic>.from(v as Map))));
      m['ITA'] = VisitDetails(isVisited: true);
      await (await prefs()).setString('visit_details_v2', country(m));
      await r.open('A');
      final s = dec(server['A']!['country_visits_v2']);
      expect(s.keys.toSet(), {'JPN', 'ITA', if (other) 'FRA'});
      expect(s['JPN']['visitDateRanges'], hasLength(1));
      expect(s['JPN']['visitCount'], 1);
    }
  });

  test('로그아웃 중 도시 수정·추가·삭제가 모두 남는다', () async {
    CityVisitDetail tokyo(double rating, String memo) => CityVisitDetail(
        name: 'Tokyo', rating: rating, memo: memo, visitDateRanges: [DateRange()]);
    final a = city({'Tokyo': tokyo(2, 'old'), 'Paris': CityVisitDetail(name: 'Paris', hasLived: true)});
    dev(ownedByA({'city_visit_details_v3': a, 'city_visit_details_synced_at': 1000}));
    server['A'] = {'city_visit_details_v3': a};
    await r.open('A');
    await r.openGuest();
    await (await prefs()).setString('city_visit_details_v3',
        city({'Tokyo': tokyo(5, 'new memo'), 'Rome': CityVisitDetail(name: 'Rome', hasLived: true)}));
    await r.open('A');
    final s = dec(server['A']!['city_visit_details_v3']);
    expect(s.keys.toSet(), {'Tokyo', 'Rome'});
    expect(s['Tokyo']['rating'], 5);
    expect(s['Tokyo']['memo'], 'new memo');
    expect((await prefs()).getString('city_visit_details_v3'), server['A']!['city_visit_details_v3']);
  });

  test('로그아웃 중 고친 것은 서버를 못 읽어도, 앱을 다시 켜도 남아 나중에 올라간다', () async {
    dev(ownedByA({'visit_details_v2': seen(['JPN', 'KOR'])}));
    server['A'] = {'country_visits_v2': seen(['JPN', 'KOR'])};
    await r.open('A');
    await r.openGuest();
    await (await prefs()).setString('visit_details_v2', seen(['JPN', 'ITA']));
    online = false;
    await r.open('A');
    expect(r.needsRetry, isTrue);
    r.close();
    await r.open('A');
    // 기다리는 동안 하나 더 고친다 (화면은 기기에 먼저 저장한다).
    await (await prefs()).setString('visit_details_v2', seen(['JPN', 'ITA', 'PER']));
    r.write('A', {'country_visits_v2': seen(['JPN', 'ITA', 'PER'])});
    await pumpEventQueue();
    expect(keys(server['A']!['country_visits_v2']), {'JPN', 'KOR'});
    online = true;
    expect(await r.retry(), isTrue);
    expect(keys(server['A']!['country_visits_v2']), {'JPN', 'ITA', 'PER'});
    expect(r.canUseServer('A'), isTrue);
  });

  test('로그아웃 전에 보류된 저장과 로그아웃 중 수정이 함께 남는다', () async {
    dev(ownedByA({'visit_details_v2': seen(['JPN', 'KOR'])}));
    await (await prefs()).setString('records_held_v1',
        jsonEncode({'uid': 'A', 'fields': {'country_visits_v2': seen(['JPN', 'KOR'])}}));
    server['A'] = {'country_visits_v2': seen(['JPN'])};
    await r.openGuest();
    await (await prefs()).setString('visit_details_v2', seen(['JPN', 'KOR', 'ITA']));
    await r.open('A');
    expect(keys(server['A']!['country_visits_v2']), {'JPN', 'KOR', 'ITA'});
    expect(r.canUseServer('A'), isTrue);
  });

  test('비행 기록 좌석 수정이 남는다', () async {
    String air(String seat) => jsonEncode([
          {'name': 'KE', 'code': 'KE', 'logs': [{'id': '1', 'seatClass': seat}]},
        ]);
    dev(ownedByA({'saved_airlines_data': air('Economy')}));
    server['A'] = {'saved_airlines_data': air('Economy')};
    await r.open('A');
    await r.openGuest();
    await (await prefs()).setString('saved_airlines_data', air('Business'));
    await r.open('A');
    expect(server['A']!['saved_airlines_data'], air('Business'));
  });

  test('보내는 사이 고친 것은 덮이지 않는다', () async {
    dev(ownedByA({'visit_details_v2': seen(['JPN'])}));
    server['A'] = {'country_visits_v2': seen(['JPN', 'FRA'])};
    await r.openGuest();
    await (await prefs()).setString('visit_details_v2', seen(['JPN', 'ITA']));
    online = false;
    await r.open('A');
    online = true;
    final gate = Completer<void>();
    r.writeOverride = (u, f) async {
      await gate.future;
      (server[u] ??= {}).addAll({...f});
    };
    final first = r.retry();
    await pumpEventQueue();
    await (await prefs()).setString('visit_details_v2', seen(['JPN', 'ITA', 'PER']));
    gate.complete();
    expect(await first, isFalse);
    expect(await r.retry(), isTrue);
    expect(keys(server['A']!['country_visits_v2']), {'JPN', 'FRA', 'ITA', 'PER'});
  });

  test('보내는 사이 다른 화면을 열면 기기 쪽을 바꾸지 않고 미룬다', () async {
    dev({'records_owner_uid': '', 'records_guest_sure_v1': true, 'visit_details_v2': seen(['ITA'])});
    server['A'] = {'country_visits_v2': seen(['JPN'])};
    online = false;
    await r.open('A');
    online = true;
    var calls = 0;
    expect(await r.retry(ready: () => calls++ == 0), isFalse);
    expect(keys((await prefs()).getString('visit_details_v2')), {'ITA'});
    expect(await r.retry(ready: () => true), isTrue);
    expect(keys((await prefs()).getString('visit_details_v2')), {'JPN', 'ITA'});
    expect(keys(server['A']!['country_visits_v2']), {'JPN', 'ITA'});
  });

  test('다른 기기에서 전체 초기화한 기록을 업데이트 첫 실행이 되살리지 않는다', () async {
    dev({'visit_details_v2': seen(['JPN']), 'includeTerritories': true});
    // 옛 버전의 초기화는 기록만 지우고 마지막 저장 시각은 남긴다. 거주 국가는 다시 올라간다.
    server['A'] = {'email': 'x', 'lastUpdated': 1, 'homeCountryIsoA3': 'KOR', 'cityKeyMigrationV1': true};
    await r.open('A');
    await r.hydrate('A', {...server['A']!});
    await pumpEventQueue();
    expect(server['A']!.keys, ['email', 'lastUpdated', 'homeCountryIsoA3', 'cityKeyMigrationV1']);
    expect(keys((await prefs()).getString('visit_details_v2')), {'JPN'});
  });

  test('예전에 A가 로그아웃해 둔 기기에서 B가 가입해도 A 기록이 올라가지 않는다', () async {
    for (final trace in <Map<String, Object>>[
      {'visited_subregions_owner_uid': 'A'},
      {'country_regions_notice_v1_seen_A': true},
      {'discover_legacy_owner': 'A'},
    ]) {
      dev({'visit_details_v2': seen(['JPN']), 'calendarMemos': '[{"id":"1","content":"A"}]', ...trace});
      await r.openGuest();
      await r.open('B');
      expect(serverHasRecords(server['B'] ?? {}), isFalse);
      expect((await prefs()).getString('visit_details_v2'), isNull);
      // A로 돌아오면 기기 기록이 되살아난다.
      await r.openGuest();
      await r.open('A');
      expect(keys((await prefs()).getString('visit_details_v2')), {'JPN'});
    }
  });

  test('흔적이 여러 계정이면 누구에게도 올리지 않고 기기에 보관한다', () async {
    dev({
      'visit_details_v2': seen(['JPN']),
      'country_regions_notice_v1_seen_A': true,
      'country_regions_notice_v1_seen_C': true,
    });
    await r.openGuest();
    await r.open('B');
    expect(serverHasRecords(server['B'] ?? {}), isFalse);
    final p = await prefs();
    expect(p.getKeys().any((k) => k.startsWith('records_stash_') && '${p.get(k)}'.contains('JPN')), isTrue);
  });

  test('로그인한 적 없는 기기의 기록은 처음 가입할 때 반드시 올라간다', () async {
    dev({'visit_details_v2': seen(['JPN']), 'visited_landmarks': ['Louvre']});
    await r.openGuest();
    await r.open('B');
    expect(keys(server['B']!['country_visits_v2']), {'JPN'});
    expect(server['B']!['visited_landmarks'], ['Louvre']);
  });

  test('처음 가입할 때 오프라인이어도 그 전 기록과 그 뒤 기록이 모두 올라간다', () async {
    dev({'visit_details_v2': seen(['JPN'])});
    await r.openGuest();
    online = false;
    await r.open('B');
    await (await prefs()).setString('visit_details_v2', seen(['JPN', 'ITA']));
    r.write('B', {'country_visits_v2': seen(['JPN', 'ITA'])});
    await pumpEventQueue();
    online = true;
    expect(await r.retry(), isTrue);
    expect(keys(server['B']!['country_visits_v2']), {'JPN', 'ITA'});
  });

  test('새 설치에서 로그인 전에 쌓은 기록은 기존 계정에 더해지고 보관본도 남는다', () async {
    dev({});
    await r.openGuest();
    final p = await prefs();
    await p.setString('visit_details_v2', country({'ITA': VisitDetails(isVisited: true), 'JPN': trip(3, 1)}));
    server['A'] = {'country_visits_v2': country({'JPN': trip(5, 4)})};
    await r.open('A');
    final s = dec(server['A']!['country_visits_v2']);
    expect(s.keys.toSet(), {'JPN', 'ITA'});
    expect(s['JPN']['visitDateRanges'], hasLength(1));
    expect(s['JPN']['rating'], 4);
    expect(p.getKeys().where((k) => k.startsWith('records_stash_guest_')), hasLength(1));
  });

  test('주인 모를 옛 기록은 기존 계정에 섞지 않고 보관본을 남긴다', () async {
    dev({'visit_details_v2': seen(['ITA']), 'visited_landmarks': ['Louvre']});
    await r.openGuest();
    server['A'] = {'country_visits_v2': seen(['JPN'])};
    await r.open('A');
    final p = await prefs();
    expect(keys(server['A']!['country_visits_v2']), {'JPN'});
    expect(server['A']!.containsKey('visited_landmarks'), isFalse);
    // 원본처럼 서버에 없는 종류는 기기에 그대로 보인다.
    expect(p.getStringList('visited_landmarks'), ['Louvre']);
    final copy = p.getKeys().singleWhere((k) => k.startsWith('records_stash_guest_'));
    expect(p.getString(copy), contains('ITA'));
  });

  group('보관해 둔 계정 기록', () {
    Future<void> visit(List<String> isos) async {
      await (await prefs()).setString('visit_details_v2', seen(isos));
      r.write('A', {'country_visits_v2': seen(isos)});
      await pumpEventQueue();
    }

    test('서버를 못 읽은 두 계정을 오간 뒤에도 되살아나 서버에 올라간다', () async {
      dev({});
      await r.openGuest();
      online = false;
      await r.open('A');
      await visit(['ITA']);
      await r.openGuest();
      await r.open('B');
      expect((await prefs()).getString('visit_details_v2'), isNull);
      await r.openGuest();
      online = true;
      await r.open('A');
      expect(keys(server['A']!['country_visits_v2']), {'ITA'});
      expect(keys((await prefs()).getString('visit_details_v2')), {'ITA'});
      expect(server['B'], isNull);
      expect((await prefs()).containsKey('records_stash_A'), isFalse);
    });

    test('로그아웃 상태에서 초기화하고 새로 쌓은 기록과 합쳐진다', () async {
      dev(ownedByA({'visit_details_v2': seen(['JPN']), 'calendarMarks': '{"2026-05-03":{"sticker":"a"}}'}));
      server['A'] = {'country_visits_v2': seen(['JPN'])};
      server['B'] = {'country_visits_v2': seen(['PER'])};
      await r.open('A');
      await r.openGuest();
      final p = await prefs();
      await p.setString('visit_details_v2', seen(['JPN', 'ITA']));
      await r.open('B');
      await r.openGuest();
      for (final k in p.getKeys().toList()) {
        if (!keepOnFullReset(k)) await p.remove(k);
      }
      await r.markCleared(null);
      await p.setString('visit_details_v2', seen(['KOR']));
      await p.setString('calendarMarks', '{"2026-05":{"color":1}}');
      await r.open('A');
      expect(keys(server['A']!['country_visits_v2']), {'JPN', 'ITA', 'KOR'});
      expect(keys(server['A']!['calendarMarks']), {'2026-05-03', '2026-05'});
      expect(keys(server['B']!['country_visits_v2']), {'PER'});
    });

    test('서버 저장이 확인될 때까지 지우지 않는다', () async {
      dev({});
      await r.openGuest();
      online = false;
      await r.open('A');
      await visit(['ITA']);
      await r.openGuest();
      await r.open('B');
      await r.openGuest();
      await r.open('A');
      final p = await prefs();
      expect(keys(p.getString('visit_details_v2')), {'ITA'});
      expect(p.containsKey('records_stash_A'), isTrue);
      // 다시 B로 갔다 와도 그대로다.
      await r.openGuest();
      await r.open('B');
      expect(p.getString('visit_details_v2'), isNull);
      await r.openGuest();
      online = true;
      await r.open('A');
      expect(keys(server['A']!['country_visits_v2']), {'ITA'});
      expect(p.containsKey('records_stash_A'), isFalse);
    });

    test('치우거나 되돌리는 도중에 꺼져도 이어서 끝낸다', () async {
      for (final move in ['stash:A', 'restore:A']) {
        dev({
          'records_owner_uid': 'A',
          'records_move_v1': move,
          'records_stash_A': jsonEncode({
            'visit_details_v2': seen(['JPN', 'ITA']),
            'visited_landmarks': ['Louvre'],
            'records_hydrated': true,
            'records_signed_out_v1': jsonEncode({
              'uid': 'A',
              'fields': {'country_visits_v2': seen(['JPN']), 'visited_landmarks': ['Louvre']},
            }),
          }),
          // 나라는 이미 지워졌고 랜드마크만 남은 순간.
          'visited_landmarks': ['Louvre'],
        });
        server['A'] = {'country_visits_v2': seen(['JPN']), 'visited_landmarks': ['Louvre']};
        await r.openGuest();
        await r.open('A');
        expect(keys(server['A']!['country_visits_v2']), {'JPN', 'ITA'}, reason: move);
        expect(server['A']!['visited_landmarks'], ['Louvre'], reason: move);
      }
    });
  });

  test('서버를 못 읽을 때 넣은 방문을 로그아웃 뒤 고쳐도 한 건이다', () async {
    const first = '{"ICN":[{"year":2025}]}', edited = '{"ICN":[{"year":2026}]}';
    for (final owned in [true, false]) {
      dev(owned ? ownedByA({'visit_details_v2': seen(['JPN'])}) : {});
      if (owned) await (await prefs()).setBool('records_hydrated', false);
      if (!owned) await r.openGuest();
      online = false;
      await r.open('A');
      final p = await prefs();
      await p.setString('airport_visit_history', first);
      r.write('A', {'airport_visit_history': first});
      await pumpEventQueue();
      await r.openGuest();
      await p.setString('airport_visit_history', edited);
      online = true;
      await r.open('A');
      expect(dec(server['A']!['airport_visit_history']), dec(edited), reason: 'owned $owned');
      expect(dec(p.getString('airport_visit_history')), dec(edited), reason: 'owned $owned');
    }
  });

  test('로그인 전에 고른 지역·세부 장소는 같은 나라가 이미 있어도 더해진다', () {
    for (final f in ['visited_subregions', 'unesco_sub_locations']) {
      expect(dec(addMissingRecords(f, '{"ITA":["a","b"]}', '{"ITA":["b","c"],"JPN":["d"]}')),
          {'ITA': ['a', 'b', 'c'], 'JPN': ['d']});
    }
  });

  group('3자 비교', () {
    Object? merge(Object? b, Object? s, Object? d, {bool newer = false}) =>
        mergeSinceBaseline('x', b, s, d, preferDevice: newer);

    test('둘 다 바뀌면 서버가 이기고 기기에서 더한 것은 남는다', () {
      final m = dec(merge('{"a":1,"b":1}', '{"a":2,"b":1}', '{"a":3,"b":1,"c":1}'));
      expect(m, {'a': 2, 'b': 1, 'c': 1});
      expect(dec(merge('{"a":1}', '{"a":2}', '{"a":3}', newer: true)), {'a': 3});
    });
    test('문자 목록: 양쪽의 추가와 삭제', () {
      expect(merge(['a', 'b'], ['a', 'b', 's'], ['a', 'd', 'e']), ['a', 's', 'd', 'e']);
      expect(merge(<String>[], null, ['a']), ['a']);
    });
    test('id가 있는 목록에서 지운 것은 되살아나지 않는다', () {
      final m = jsonDecode(merge('[{"id":"1"},{"id":"2"}]', '[{"id":"1"},{"id":"2"},{"id":"3"}]', '[{"id":"2"}]') as String);
      expect([for (final e in m as List) e['id']], ['2', '3']);
    });
  });
}
