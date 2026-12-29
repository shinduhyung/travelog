import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 같은 계정을 쓰는 기기 두 대가 서로의 기록을 지우지 않는지 확인한다.
/// 화면(Provider)처럼 기기에 먼저 저장하고 [UserRecords.write]를 부른다.
const country = 'country_visits_v2', wish = 'unesco_wishlisted_sites', airport = 'airport_visit_history';
const regions = 'visited_subregions', memos = 'calendarMemos', marks = 'calendarMarks', look = 'calendarLook';

class Phone {
  Map<String, Object> stored = {'records_owner_uid': 'A', 'records_hydrated': true};
  bool online = true;

  /// 화면이 들고 있는 기록: 필드 → 항목 → 값.
  Map<String, Map<String, int>> screen = {for (final f in World.fields) f: {}};
}

class World {
  static const fields = [country, wish, airport, regions, memos, marks];
  final r = UserRecords.instance;
  Map<String, dynamic> server = {};
  final phones = [Phone(), Phone()];
  Phone get p => phones[at];
  int at = 0;
  int reads = 0, writes = 0;

  World() {
    r.close();
    r.resume();
    r.readOverride = (_) async {
      if (!p.online) throw Exception('offline');
      reads++;
      return {...server};
    };
    r.writeOverride = (_, f) async {
      if (!p.online) throw Exception('offline');
      writes++;
      f.forEach((k, v) => v == null ? server.remove(k) : server[k] = v);
    };
  }

  static Object encode(String f, Map<String, int> items) => switch (f) {
        wish => items.keys.toList(),
        regions => jsonEncode({if (items.isNotEmpty) 'ITA': items.keys.toList()}),
        memos => jsonEncode([
            for (final e in items.entries) {'id': e.key, 'date': '2026-05-01', 'title': null, 'content': '${e.value}'},
          ]),
        marks => jsonEncode({for (final e in items.entries) e.key: {'sticker': '${e.value}'}}),
        airport => jsonEncode({for (final e in items.entries) e.key: [{'year': e.value}]}),
        _ => jsonEncode({for (final e in items.entries) e.key: {'isVisited': true, 'rating': e.value}}),
      };

  static Map<String, int> decode(String f, Object? v) {
    if (v == null) return {};
    if (v is List) return {for (final e in v) '$e': 1};
    final json = jsonDecode(v as String);
    if (json is List) return {for (final e in json) '${e['id']}': int.tryParse(e['content'] as String) ?? 0};
    final m = json as Map;
    return switch (f) {
      regions => {for (final e in m['ITA'] as List? ?? []) '$e': 1},
      marks => {for (final e in m.entries) '${e.key}': int.tryParse('${(e.value as Map)['sticker']}') ?? 0},
      airport => {
          for (final e in m.entries)
            if ((e.value as List).isNotEmpty) '${e.key}': (e.value as List).single['year'] as int,
        },
      _ => {for (final e in m.entries) '${e.key}': (e.value as Map)['rating'] as int},
    };
  }

  Map<String, int> on(String f) => decode(f, server[f]);

  /// 앱을 켠다: 기록을 열고, 화면이 기기 것을 읽은 뒤 서버 것을 받는다.
  Future<void> start([int? phone]) async {
    at = phone ?? at;
    r.close();
    SharedPreferences.setMockInitialValues(p.stored);
    await r.open('A');
    final prefs = await SharedPreferences.getInstance();
    for (final f in fields) {
      p.screen[f] = decode(f, prefs.get(recordFieldByName[f]!.key));
    }
    if (p.online && r.canUseServer('A')) await load();
  }

  Future<void> load() async {
    final doc = {...server};
    reads++;
    await r.hydrate('A', doc);
    final prefs = await SharedPreferences.getInstance();
    for (final f in fields) {
      if (doc[f] == null) continue;
      p.screen[f] = decode(f, doc[f]);
      final key = recordFieldByName[f]!.key;
      doc[f] is List
          ? await prefs.setStringList(key, (doc[f] as List).cast<String>())
          : await prefs.setString(key, doc[f] as String);
    }
    if (doc[look] case final String text) await prefs.setString(look, text);
    await pumpEventQueue();
  }

  /// 저장하고 [settle]이면 서버까지 닿기를 기다린다.
  Future<void> save(String f, {bool settle = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final v = encode(f, p.screen[f]!);
    final key = recordFieldByName[f]!.key;
    v is List<String> ? await prefs.setStringList(key, v) : await prefs.setString(key, v as String);
    r.write('A', {f: v});
    if (settle) await pumpEventQueue();
  }

  /// 앱이 그대로 꺼진다.
  Future<void> stop() async {
    final prefs = await SharedPreferences.getInstance();
    p.stored = {for (final k in prefs.getKeys()) k: prefs.get(k)!};
    r.close();
    await pumpEventQueue();
  }

  /// 옆 기기로 옮긴다. 이 기기는 켜 둔 채라 다시 돌아와도 옛 화면 그대로다.
  Future<void> switchTo(int phone) async {
    await stop();
    at = phone;
    SharedPreferences.setMockInitialValues(p.stored);
    final online = p.online;
    p.online = false; // 화면이 서버 것을 새로 받지 않는다
    await r.open('A');
    p.online = online;
    if (online) await sync();
  }

  Future<void> sync() async {
    if (r.needsRetry) {
      if (await r.retry()) {
        final prefs = await SharedPreferences.getInstance();
        for (final f in fields) {
          p.screen[f] = decode(f, prefs.get(recordFieldByName[f]!.key));
        }
      }
    } else {
      await r.flush('A');
    }
    await pumpEventQueue();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<World> both(Map<String, int> items) async {
    final w = World();
    w.server = {for (final f in World.fields) f: World.encode(f, items)};
    await w.start(0);
    await w.stop();
    await w.start(1);
    await w.switchTo(0);
    return w;
  }

  for (final f in World.fields) {
    test('$f: 옛 화면을 켜 둔 기기가 저장해도 다른 기기가 더한 것이 남는다', () async {
      final w = await both({'a': 1});
      w.p.screen[f]!['b'] = 1;
      await w.save(f);
      await w.switchTo(1);
      expect(w.p.screen[f]!.keys, ['a']);
      w.p.screen[f]!['c'] = 1;
      await w.save(f);
      expect(w.on(f).keys.toSet(), {'a', 'b', 'c'});
      // 이어서 또 저장해도, 방금 합쳐진 것을 지운 것으로 여기지 않는다.
      w.p.screen[f]!['d'] = 1;
      await w.save(f);
      expect(w.on(f).keys.toSet(), {'a', 'b', 'c', 'd'});
    });

    test('$f: 한 기기에서 지운 것은 다른 기기가 저장해도 되살아나지 않는다', () async {
      final w = await both({'a': 1, 'b': 1});
      w.p.screen[f]!.remove('a');
      await w.save(f);
      expect(w.on(f).keys, ['b']);
      await w.switchTo(1);
      w.p.screen[f]!['c'] = 1;
      await w.save(f);
      expect(w.on(f).keys.toSet(), {'b', 'c'});
      await w.stop();
      await w.start(0);
      expect(w.p.screen[f]!.keys.toSet(), {'b', 'c'});
    });
  }

  test('다른 기기가 고친 기록에서 항목을 지워도 빈 항목이 남지 않는다', () async {
    final w = await both({'a': 1, 'b': 1});
    w.p.screen[country]!['c'] = 1;
    await w.save(country);
    await w.switchTo(1);
    w.p.screen[country]!.remove('a');
    await w.save(country);
    expect((jsonDecode(w.server[country] as String) as Map).keys.toSet(), {'b', 'c'});
  });

  test('같은 항목을 양쪽이 고치면 나중에 저장한 값, 지운 것과 고친 것이면 고친 값', () async {
    final w = await both({'a': 1, 'b': 1});
    w.p.screen[country]!
      ..['a'] = 2
      ..['b'] = 2;
    await w.save(country);
    await w.switchTo(1);
    w.p.screen[country]!
      ..['a'] = 3
      ..remove('b');
    await w.save(country);
    expect(w.on(country), {'a': 3, 'b': 2});
  });

  test('같은 공항에 양쪽이 더한 방문은 둘 다, 한쪽이 고친 방문은 고친 것만 남는다', () {
    String at(List<int> years) => jsonEncode({'ICN': [for (final y in years) {'year': y}]});
    List years(List<int> base, List<int> server, List<int> mine) => [
          for (final e in (jsonDecode(mergeForSave(airport, at(base), at(server), at(mine)) as String) as Map)['ICN'] as List)
            e['year'],
        ];
    expect(years([1], [1, 2], [1, 3]), [1, 2, 3]);
    expect(years([1], [1, 2], [9]), [9, 2]);
    expect(years([1, 2], [1, 2, 3], [2, 4]), [4, 2, 3]);
    expect(years([1, 2], [2], [1, 5]), [5]);
    expect(years([1], [1, 2], [1, 1]), [1, 2, 1]);
  });

  test('오프라인에서 한 저장은 다시 켜도 남고, 연결되면 다른 기기 것과 합쳐진다', () async {
    final w = await both({'a': 1, 'b': 1});
    w.p.online = false;
    w.p.screen[country]!
      ..['c'] = 1
      ..remove('b');
    await w.save(country);
    expect(w.r.canUseServer('A'), isFalse);
    await w.switchTo(1);
    w.p.screen[country]!['d'] = 1;
    await w.save(country);
    await w.stop();
    await w.start(0);
    expect(w.p.screen[country]!.keys.toSet(), {'a', 'c'});
    // 못 맞춘 채 하나 더.
    w.p.screen[country]!['e'] = 1;
    await w.save(country);
    await w.stop();
    w.p.online = true;
    await w.start(0);
    expect(w.on(country).keys.toSet(), {'a', 'c', 'd', 'e'});
    expect(w.p.screen[country]!.keys.toSet(), {'a', 'c', 'd', 'e'});
    expect(w.r.canUseServer('A'), isTrue);
  });

  test('저장하자마자 꺼지거나 로그아웃해도 다음에 올라간다', () async {
    final w = await both({'a': 1});
    w.p.online = false;
    w.p.screen[country]!['b'] = 1;
    await w.save(country, settle: false);
    await w.stop();
    w.p.online = true;
    await w.start(0);
    expect(w.on(country).keys.toSet(), {'a', 'b'});
    w.p.online = false;
    w.p.screen[country]!['c'] = 1;
    await w.save(country);
    await w.r.openGuest();
    w.p.online = true;
    await w.r.open('A');
    expect(w.on(country).keys.toSet(), {'a', 'b', 'c'});
  });

  test('업데이트 직후 첫 저장도 다른 기기 기록을 지우지 않는다', () async {
    final w = World();
    w.p.stored = {'visit_details_v2': World.encode(country, {'a': 1})};
    w.server = {country: World.encode(country, {'a': 1, 'b': 1})};
    w.p.online = false;
    await w.start(0);
    w.p.online = true;
    w.p.screen[country]!['c'] = 1;
    await w.save(country);
    expect(w.on(country).keys.toSet(), {'a', 'b', 'c'});
  });

  test('다른 화면만 서버 기록을 새로 받았을 때, 옛 화면의 저장이 못 본 기록을 지우지 않는다', () async {
    final w = await both({'a': 1});
    w.server[country] = World.encode(country, {'a': 1, 'b': 1});
    w.server[wish] = ['a', 'b'];
    await w.r.hydrate('A', {...w.server});
    // 위시리스트 화면만 받아 간다.
    await (await SharedPreferences.getInstance())
        .setStringList('wishlisted_unesco_sites', ['a', 'b']);
    w.p.screen[wish] = {'a': 1, 'b': 1};
    await pumpEventQueue();
    w.p.screen[country]!['c'] = 1;
    await w.save(country);
    expect(w.on(country).keys.toSet(), {'a', 'b', 'c'});
    w.p.screen[wish]!.remove('b');
    await w.save(wish);
    expect(w.on(wish).keys, ['a']);
  });

  group('새 기기에서 처음 내려받은 기록', () {
    // 서버를 못 읽은 채 시작해 기기가 비어 있고, 나중에 다른 화면이 문서를 읽는다.
    Future<World> empty() async {
      final w = World();
      w.p.stored = {'records_owner_uid': 'A'};
      w.server = {
        for (final f in World.fields) f: World.encode(f, {'a': 1, 'b': 1}),
        'userPassports': '[{"passportNumber":"X"}]',
      };
      w.p.online = false;
      await w.start(0);
      w.p.online = true;
      return w;
    }

    test('화면이 받아 간 뒤 지운 것은 서버에서도 지워진다', () async {
      final w = await empty();
      await w.load();
      for (final f in World.fields) {
        w.p.screen[f]!.remove('a');
        await w.save(f);
        expect(w.on(f).keys, ['b'], reason: f);
      }
    });

    test('화면이 받아 가지 않은 기록은 저장해도 절대 지우지 않는다', () async {
      final w = await empty();
      final p = await SharedPreferences.getInstance();
      for (var i = 0; i < 3; i++) {
        await w.r.hydrate('A', {...w.server}); // 다른 화면이 여러 번 읽는다
        await pumpEventQueue();
      }
      for (final f in World.fields) {
        w.p.screen[f] = {'c': 1};
        await w.save(f);
        w.p.screen[f] = {'c': 1, 'd': 1};
        await w.save(f);
        w.p.screen[f] = {'d': 1};
        await w.save(f);
        expect(w.on(f).keys.toSet(), {'a', 'b', 'd'}, reason: f);
      }
      await p.setString('userPassports', '[]');
      w.r.write('A', {'userPassports': '[]'});
      await pumpEventQueue();
      expect(w.server['userPassports'], contains('X'));
    });

    test('열지 않은 화면의 기록은 다음 실행 때 채워져 오프라인에서도 보인다', () async {
      final w = await empty();
      await w.r.hydrate('A', {...w.server});
      await pumpEventQueue();
      // 화면을 늦게 열어도, 받아 간 뒤 지운 것은 지워진다.
      await w.load();
      w.p.screen[memos]!.remove('a');
      await w.save(memos);
      expect(w.on(memos).keys, ['b']);

      final v = await empty();
      await v.r.hydrate('A', {...v.server});
      await pumpEventQueue();
      await v.stop();
      v.p.online = false;
      await v.start(0);
      for (final f in World.fields) {
        expect(v.p.screen[f]!.keys, ['a', 'b'], reason: f);
      }
      expect(v.p.stored.containsKey('records_left_v1'), isTrue);
      expect((await SharedPreferences.getInstance()).containsKey('records_left_v1'), isFalse);
    });

    test('받아 가기 전에 저장한 화면도 못 본 기록을 지우지 않는다', () async {
      final w = await empty();
      await w.r.hydrate('A', {...w.server});
      w.p.screen[country] = {'c': 1};
      await w.save(country);
      expect(w.on(country).keys.toSet(), {'a', 'b', 'c'});
    });
  });

  test('보내는 도중 또 고친 것도 이어서 올라간다', () async {
    final w = await both({'a': 1});
    final write = w.r.writeOverride!;
    var first = true;
    w.r.writeOverride = (uid, f) async {
      await write(uid, f);
      if (!first) return;
      first = false;
      w.server[country] = World.encode(country, {...w.on(country), 'other': 1});
      w.p.screen[country]!
        ..remove('b')
        ..['c'] = 1;
      await w.save(country, settle: false);
    };
    w.p.screen[country]!['b'] = 1;
    await w.save(country);
    expect(w.on(country).keys.toSet(), {'a', 'c', 'other'});
    expect(w.r.canUseServer('A'), isTrue);
  });

  test('한 기기에서 나라의 지역을 모두 지워도 다른 기기가 더한 지역만 남는다', () {
    String it(List<String> v) => jsonEncode({if (v.isNotEmpty) 'ITA': v});
    expect(mergeForSave(regions, it(['a', 'c']), it(['c', 'e']), it([])), it(['e']));
    expect(mergeForSave(regions, it(['a', 'c']), it([]), it(['c', 'e'])), it(['e']));
    expect(mergeForSave(regions, it(['a']), it(['a']), it([])), it([]));
  });

  group('달력', () {
    Future<void> put(World w, String f, Object v) async {
      await (await SharedPreferences.getInstance()).setString(f, jsonEncode(v));
      w.r.write('A', {f: jsonEncode(v)});
      await pumpEventQueue();
    }

    Object? onServer(World w, String f) => jsonDecode(w.server[f] as String);
    const tag = {'id': 'plan', 'name': 'Plan'};
    const start = {'skin': 'clean', 'accent': null, 'cover': true, 'weekStart': 0, 'hidden': <String>[], 'tags': [tag]};

    Future<World> twoPhones() async {
      final w = World();
      w.server = {
        look: jsonEncode({...start, 'accent': 7}),
        memos: jsonEncode([{'id': 'm', 'date': '2026-05-01', 'title': 't', 'content': 'c'}]),
        marks: '{"2026-05-01":{"sticker":"s"}}',
      };
      for (final i in [1, 0]) {
        await w.start(i);
        if (i == 1) await w.stop();
      }
      return w;
    }

    test('모양은 설정마다 따로 합쳐진다', () async {
      final w = await twoPhones();
      // 화면은 설정을 한 번에 하나씩 바꿔 저장한다. 테마만 색을 함께 되돌린다.
      Future<void> change(List<Map<String, Object?>> steps) async {
        var now = <String, Object?>{...start, 'accent': 7};
        for (final s in steps) {
          await put(w, look, now = {...now, ...s});
        }
      }

      await change([
        {'skin': 'ocean', 'accent': null},
        {'hidden': ['memo']},
        {'tags': [tag, {'id': 'x', 'name': 'X'}]},
      ]);
      await w.switchTo(1);
      await change([{'cover': false}, {'tags': [tag, {'id': 'y', 'name': 'Y'}]}]);
      expect(onServer(w, look), {
        ...start, 'skin': 'ocean', 'cover': false, 'hidden': ['memo'],
        'tags': [tag, {'id': 'x', 'name': 'X'}, {'id': 'y', 'name': 'Y'}],
      });
    });

    test('같은 메모와 날짜에서 서로 다른 칸을 고치면 둘 다 남는다', () async {
      final w = await twoPhones();
      await put(w, memos, [{'id': 'm', 'date': '2026-05-01', 'title': 'T2', 'content': 'c'}]);
      await put(w, marks, {'2026-05-01': {'sticker': 's', 'color': 5}});
      await w.switchTo(1);
      await put(w, memos, [{'id': 'm', 'date': '2026-05-01', 'title': 't', 'content': 'C2'}]);
      await put(w, marks, {'2026-05-01': {'sticker': 's2'}});
      expect(onServer(w, memos), [{'id': 'm', 'date': '2026-05-01', 'title': 'T2', 'content': 'C2'}]);
      expect(onServer(w, marks), {'2026-05-01': {'sticker': 's2', 'color': 5}});
    });

    test('달력이 너무 커서 거절돼도 다른 기록은 저장되고 달력은 기기에 남는다', () async {
      final w = await twoPhones();
      w.r.writeOverride = (_, f) async {
        if (f.containsKey(memos)) throw FirebaseException(plugin: 'x', code: 'invalid-argument');
        w.server.addAll(f.cast());
      };
      final prefs = await SharedPreferences.getInstance();
      const big = '[{"id":"big"}]';
      await prefs.setString(memos, big);
      w.r.write('A', {memos: big});
      w.p.screen[wish] = {'z': 1};
      await w.save(wish);
      expect(w.on(wish).keys, ['z']);
      expect(w.server[memos], isNot(contains('big')));
      expect(w.r.hasUnsentSave('A'), isTrue);
      expect(prefs.getString(memos), big);
    });

    test('기기마다 다른 사진 폴더는 메모를 고친 것으로 보지 않는다', () {
      List photo(String path, String title) => [{'id': 'm', 'title': title, 'imageUrl': path}];
      final out = mergeForSave(memos, jsonEncode(photo('/old/memo_images/1.jpg', 't')),
          jsonEncode(photo('/other/memo_images/2.jpg', 't')), jsonEncode(photo('/new/memo_images/1.jpg', 'T')));
      expect(jsonDecode(out as String), photo('/other/memo_images/2.jpg', 'T'));
    });
  });

  group('설정과 숨긴 비행', () {
    const hidden = 'hidden_log_ids', hubs = 'route_show_hubs', color = 'route_color_1', color2 = 'route_color_2';
    const thick = 'route_thickness_by_freq', iso = 'selectedPassportIso';
    const first = {hidden: <String>[], hubs: true, thick: true, color: 0xFFF06292, color2: 0xFFCE93D8};

    // 비행 지도 화면은 하나만 바꿔도 모두 저장한다.
    Future<void> save(World w, Map<String, Object> change) async {
      final p = await SharedPreferences.getInstance();
      final all = {for (final e in first.entries) e.key: p.get(e.key) ?? e.value, ...change};
      for (final e in all.entries) {
        switch (e.value) {
          case final bool v: await p.setBool(e.key, v);
          case final int v: await p.setInt(e.key, v);
          case final String v: await p.setString(e.key, v);
          case final List v: await p.setStringList(e.key, v.cast<String>());
        }
      }
      w.r.write('A', all);
      await pumpEventQueue();
    }

    World same(Map<String, Object> values) {
      final w = World()..server = {...values, 'visited_landmarks': ['x']};
      for (final p in w.phones) {
        p.stored.addAll({...values, 'visited_landmarks': ['x']});
      }
      return w;
    }

    test('숨긴 비행은 하나씩 합치고, 다시 보이게 한 것은 되살아나지 않는다', () async {
      final w = same({...first, hidden: ['a', 'b']});
      await w.start(0);
      await save(w, {hidden: ['a', 'b', 'c']});
      await w.switchTo(1);
      await save(w, {hidden: ['b']});
      expect(w.server[hidden], ['b', 'c']);
      await save(w, {hidden: <String>[]});
      expect(w.server[hidden], ['c']);
      await w.switchTo(0);
      await save(w, {hidden: ['a', 'b', 'c', 'd']});
      expect(w.server[hidden], ['c', 'd']);
    });

    test('이 기기에서 바꾸지 않은 설정은 다른 기기가 고른 값을 되돌리지 않는다', () async {
      final w = same(first);
      await w.start(0);
      await save(w, {color: 1});
      await w.switchTo(1);
      await save(w, {hubs: false});
      expect([w.server[color], w.server[hubs]], [1, false]);
      await save(w, {color: 2});
      expect(w.server[color], 2);
    });

    for (final guest in [false, true]) {
      test('서버를 못 읽은 채 고른 설정만 나중에 서버 값을 이긴다 (로그인 전 기록 $guest)', () async {
        final w = World()..p.stored = {'records_owner_uid': guest ? '' : 'A', if (guest) 'records_guest_sure_v1': true};
        w.server = {...first, color: 7, color2: 8, hidden: ['a'], iso: 'KOR',
          look: jsonEncode({...jsonDecode(jsonEncode(const CalendarLook().toJson())), 'flags': false})};
        w.p.online = false;
        await w.start(0);
        await save(w, {hubs: false, color2: 9, hidden: ['z'], iso: 'USA',
          look: jsonEncode(const CalendarLook(weekStart: 1).toJson())});
        expect(w.server[iso], 'KOR');
        await w.stop();
        w.p.online = true;
        await w.start(0);
        expect([for (final f in [color, color2, hubs, thick, iso]) w.server[f]], [7, 9, false, true, 'USA']);
        expect(w.server[hidden], ['a', 'z']);
        final now = jsonDecode(w.server[look] as String) as Map;
        expect([now['weekStart'], now['flags']], [1, false]);
        final p = await SharedPreferences.getInstance();
        expect([p.get(color), p.get(color2), p.get(iso)], [7, 9, 'USA']);
      });
    }
  });

  test('이어지는 저장은 묶어서 보낸다', () async {
    final w = await both({'a': 1});
    final reads = w.reads;
    for (var i = 0; i < 20; i++) {
      w.p.screen[country]!['x$i'] = 1;
      await w.save(country, settle: false);
    }
    await pumpEventQueue();
    expect(w.on(country), hasLength(21));
    expect(w.reads - reads, lessThan(20));
  });

  test('무작위 순서: 더하기·고치기·지우기·오프라인·강제 종료', () async {
    const runs = int.fromEnvironment('RUNS', defaultValue: 150);
    const seed = int.fromEnvironment('SEED');
    for (var n = seed; n < seed + runs; n++) {
      final rnd = Random(n);
      final w = await both({'a': 1, 'b': 1, 'c': 1});
      // 기대값: 항목마다 서버에 닿은 순서대로 적용한다.
      final want = {for (final f in World.fields) f: {'a': 1, 'b': 1, 'c': 1}};
      // 기기마다 아직 서버에 안 닿은 변경: '필드/항목' → (고치기 전에 보던 값, 지금 값)
      final unsent = [<String, (int?, int?)>{}, <String, (int?, int?)>{}];
      final log = <String>[];
      var value = 1;
      void reached() {
        unsent[w.at].forEach((k, change) {
          final [f, item] = k.split('/');
          final (before, after) = change;
          if (before == after) return;
          if (after != null) {
            want[f]![item] = after;
          } else if (want[f]![item] == before) {
            want[f]!.remove(item);
          }
        });
        unsent[w.at].clear();
      }

      void check() {
        for (final f in World.fields) {
          final on = w.on(f);
          expect(on, want[f], reason: 'seed $n $f\n${log.join('\n')}');
        }
      }

      for (var step = 0; step < 25; step++) {
        final x = rnd.nextInt(100);
        if (x < 60) {
          final f = World.fields[rnd.nextInt(World.fields.length)];
          final item = 'abcdef'[rnd.nextInt(6)];
          final now = w.p.screen[f]!;
          final before = now[item];
          if (before != null && rnd.nextBool()) {
            now.remove(item);
          } else {
            now[item] = const [country, memos, marks].contains(f) ? ++value : 1;
          }
          log.add('${w.at} $f $item $before -> ${now[item]}');
          final first = unsent[w.at]['$f/$item'];
          unsent[w.at]['$f/$item'] = (first == null ? before : first.$1, now[item]);
          final crash = rnd.nextInt(8) == 0;
          await w.save(f, settle: !crash);
          if (crash) {
            log.add('${w.at} crash');
            await w.stop();
            // 멈춘 순간 이미 서버에 닿았을 수도 있다. 두 번 반영해도 같아야 한다.
            await w.start();
          }
          if (w.p.online) reached();
        } else if (x < 75) {
          log.add('switch ${1 - w.at}');
          await w.switchTo(1 - w.at);
          if (w.p.online) reached();
        } else if (x < 88) {
          w.p.online = !w.p.online;
          log.add('${w.at} online ${w.p.online}');
          if (w.p.online) {
            await w.sync();
            reached();
          }
        } else {
          log.add('${w.at} restart');
          await w.stop();
          await w.start();
          if (w.p.online) reached();
        }
        check();
      }
      for (final i in [0, 1, 0, 1]) {
        await w.stop();
        w.phones[i].online = true;
        await w.start(i);
        reached();
        check();
        for (final f in World.fields) {
          expect(w.p.screen[f], want[f], reason: 'screen seed $n $f\n${log.join('\n')}');
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
