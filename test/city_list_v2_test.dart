// 새 도시 목록(assets/city_v2)으로 바꿀 때 방문 기록이 사라지거나 다른 도시로 가지 않는지 본다.
// 실제 기록 복사본으로 보려면 CITY_RECORDS(기록 jsonl)와 CITY_OLD_KEYS(옛 키 위치)를 환경 변수로 준다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

City custom(String name, double lat, double lon) => City(
    name: name, country: '', countryIsoA2: '', continent: '', population: 0, latitude: lat, longitude: lon);

Map<String, dynamic> visit(String name, {String? arrival, bool home = false, double rating = 0}) => {
      'name': name,
      'isHome': home,
      'rating': rating,
      'visitDateRanges': [
        {'arrival': arrival},
      ],
    };

void main() {
  final list = CityListV2.parse(File('assets/city_v2/cities_v2.json').readAsStringSync());
  setUp(() => CityListV2.use(list));
  tearDown(() => CityListV2.use(null));

  test('키는 하나씩이고, 옛 키는 다른 도시에 다시 쓰이지 않는다', () {
    final keys = {for (final c in list.cities) c.key};
    expect(keys.length, list.cities.length);
    final old = {...list.moved.keys, for (final c in list.retired) c.key};
    expect(old.intersection(keys), isEmpty);
    expect(list.moved.values.where((k) => !keys.contains(k)), isEmpty);
    expect(list.moved.values.where(list.moved.containsKey), isEmpty);
  });

  test('화면 이름에는 번호가 없다', () {
    final number = RegExp(r'\(\d+\)$');
    expect([for (final c in [...list.cities, ...list.retired]) if (number.hasMatch(cityLabel(c.key))) c.key], isEmpty);
    expect(cityLabel('Dallas(1)'), 'Dallas');
  });

  test('주요 별칭으로 찾는다', () {
    expect(cityNameContains('New York City', 'nyc'), isTrue);
    expect(cityNameContains('Ho Chi Minh City', 'saigon'), isTrue);
  });

  test('합쳐진 도시의 기록은 하나로 모이고, 다시 읽어도 그대로다', () {
    final to = list.moved.entries.fold(<String, List<String>>{}, (m, e) => m..putIfAbsent(e.value, () => []).add(e.key));
    final pair = to.entries.firstWhere((e) => e.value.length > 1);
    final a = pair.value[0], b = pair.value[1];
    final once = CityProvider.parseVisitDetails({
      a: visit(a, arrival: '2024-01-02T00:00:00.000', home: true),
      b: visit(b, arrival: '2025-03-04T00:00:00.000', rating: 4),
    });
    expect(once.keys, [pair.key]);
    expect(once[pair.key]!.visitDateRanges.length, 2);
    expect(once[pair.key]!.isHome, isTrue);
    expect(once[pair.key]!.rating, 4);
    final saved = once.map((k, v) => MapEntry(k, v.toJson()));
    final again = CityProvider.parseVisitDetails(json.decode(json.encode(saved)) as Map<String, dynamic>);
    expect(json.encode(again.map((k, v) => MapEntry(k, v.toJson()))), json.encode(saved));
  });

  test('2026-11 키 이전을 안 한 기록은 그 이전이 먼저다', () {
    final raw = {'Victoria(6)': visit('Victoria(6)')};
    expect(CityProvider.parseVisitDetails(raw, beforeKeyMigration: true).keys, ['Victoria(6)']);
    expect(CityProvider.parseVisitDetails(raw).keys, ['Hong Kong']);
  });

  test('직접 넣은 도시는 이름만 같은 새 도시와 섞이지 않는다', () {
    final c = list.cities.firstWhere((c) => c.isNew && !c.key.contains('('));
    final far = custom(c.key, -c.latitude - 20, c.longitude);
    expect(customCityRenames([custom(c.key, c.latitude, c.longitude)], {c.key}), isEmpty);
    final key = customCityRenames([far], {c.key})[c.key]!;
    expect(plainCityName(key), c.key);
    expect({for (final x in list.cities) x.key}.contains(key), isFalse);
    expect(customCityRenames([custom(key, far.latitude, far.longitude)], {key}), isEmpty);
  });

  final records = Platform.environment['CITY_RECORDS'];
  test('실제 기록 전후 비교', () {
    final old = json.decode(File(Platform.environment['CITY_OLD_KEYS']!).readAsStringSync()) as Map<String, dynamic>;
    final now = {for (final c in [...list.cities, ...list.retired]) c.key: c};
    final retired = {for (final c in list.retired) c.key};
    var users = 0, places = 0, same = 0, joined = 0, kept = 0, own = 0, unknown = 0, renamed = 0, fewer = 0;
    final lost = <String>[], country = <String>{}, far = <String, int>{}, bad = <String>[], homes = <String>[];
    for (final line in File(records!).readAsLinesSync()) {
      final u = json.decode(line) as Map<String, dynamic>;
      final raw = (u['v'] as Map<String, dynamic>?) ?? {};
      final customs = [
        for (final c in json.decode(u['custom'] as String? ?? '[]') as List)
          custom(c['name'] as String, (c['latitude'] as num).toDouble(), (c['longitude'] as num).toDouble()),
      ];
      CityListV2.current = null;
      final before = CityProvider.parseVisitDetails(raw);
      CityListV2.current = list;
      final after = CityProvider.parseVisitDetails(raw);
      final renames = customCityRenames(customs, after.keys.toSet());
      renamed += renames.length;
      users++;
      final home = u['home'] as String?;
      if (home != null && before.containsKey(home) && !after.containsKey(cityKeyNow(home))) homes.add(home);
      for (final e in before.entries) {
        places++;
        final key = cityKeyNow(e.key), a = after[key], b = e.value;
        if (a == null) {
          lost.add(e.key);
          continue;
        }
        final had = {for (final r in b.visitDateRanges) json.encode(r.toJson())};
        final has = {for (final r in a.visitDateRanges) json.encode(r.toJson())};
        if (!has.containsAll(had) ||
            (b.hasLived && !a.hasLived) ||
            (b.isHome && !a.isHome) ||
            (b.isWishlisted && !a.isWishlisted) ||
            (b.rating > 0 && a.rating == 0) ||
            ((b.memo ?? '').isNotEmpty && (a.memo ?? '').isEmpty) ||
            !a.photos.toSet().containsAll(b.photos)) {
          bad.add(e.key);
        }
        final from = old[e.key] as List?;
        final c = now[key];
        if (from == null || c == null) {
          customs.any((x) => x.name == e.key) ? own++ : unknown++;
          if (from != null) lost.add(e.key);
          continue;
        }
        if (retired.contains(key)) {
          kept++;
        } else if (key == e.key) {
          same++;
        } else {
          joined++;
        }
        if (from[0] != c.iso) country.add('${e.key} ${from[0]}>${c.iso} $key');
        final km = cityDistanceKm((from[1] as num).toDouble(), (from[2] as num).toDouble(), c.latitude, c.longitude);
        if (km > 40) far['${e.key} > $key ${km.round()}km'] = (far['${e.key} > $key ${km.round()}km'] ?? 0) + 1;
      }
      if (after.length < before.length) fewer++;
    }
    // ignore: avoid_print
    print('사용자 $users, 도시 기록 $places: 그대로 $same, 합침·이름 바뀜 $joined, 빠진 도시라 따로 보관 $kept, '
        '직접 넣은 도시 $own, 옛 목록에도 없던 이름 $unknown\n'
        '사라짐 ${lost.length} $lost\n내용 빠짐 ${bad.length} $bad\n집 끊김 ${homes.length}\n'
        '나라 바뀜 $country\n40km 넘게 이동 ${far.length} $far\n이름 겹쳐 분리한 직접 넣은 도시 $renamed, 도시 수가 줄어드는 사용자 $fewer');
    expect(lost, isEmpty);
    expect(bad, isEmpty);
    expect(homes, isEmpty);
  }, skip: records == null ? 'CITY_RECORDS가 없음' : false);
}
