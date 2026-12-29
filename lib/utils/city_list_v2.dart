import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_provider.dart' show CityCopyWith;
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/trip_places.dart';

/// 새 도시 목록 스위치. 모든 빌드에서 켜져 있다. `--dart-define=CITY_LIST_V2=false`면
/// 앱은 예전과 똑같이 움직인다.
const cityListV2Enabled = bool.fromEnvironment('CITY_LIST_V2', defaultValue: true);

/// 도시 이름(key)은 방문 기록의 저장 키다. 예전 앱은 실행할 때마다 인구순으로 "Name(1)"을
/// 매겼지만, 새 목록은 키를 파일에 고정해 두고 화면에만 [cityLabel]을 쓴다.
class CityListV2 {
  CityListV2(this.cities, this.moved, this.retired, [this._was = const {}]);

  factory CityListV2.parse(String raw) {
    final j = json.decode(raw) as Map<String, dynamic>;
    List<CityRow> rows(String name) => [for (final r in j[name] as List) CityRow(r as List)];
    return CityListV2(
      rows('cities'),
      Map<String, String>.from(j['moved'] as Map),
      rows('retired'),
      Map<String, List>.from(j['was'] as Map? ?? const {}),
    );
  }

  final List<CityRow> cities;

  /// 합쳐졌거나 이름이 바뀐 옛 키 -> 지금 키. 옛 키는 새 도시에 다시 쓰지 않으므로 몇 번을
  /// 적용해도 결과가 같다.
  final Map<String, String> moved;

  /// 새 목록에서 뺀 옛 도시. 기록이 있는 사람에게만 보인다.
  final List<CityRow> retired;

  /// 옮긴 옛 키 -> [위도, 경도, 같은 곳이면 1].
  final Map<String, List> _was;

  /// 옮긴 옛 도시가 있던 자리.
  (double, double)? placeOf(String key) => switch (_was[key]) {
        final w? => ((w[0] as num).toDouble(), (w[1] as num).toDouble()),
        null => null,
      };

  /// 한 도시가 두 이름으로 있던 것인가 (Taoyuan City와 Taoyuan).
  bool isSamePlace(String key) => (_was[key]?.length ?? 0) > 2;

  late final Set<String> _retiredKeys = {for (final c in retired) c.key};
  bool isRetired(String key) => _retiredKeys.contains(key);

  late final Set<String> _listedBefore = {for (final c in cities) if (!c.isNew) c.key};

  /// 예전 목록에도 같은 키로 있던 도시인가.
  bool wasListed(String key) => _listedBefore.contains(key);

  /// 지금 키 -> 그 도시로 합쳐진 옛 이름들.
  late final Map<String, Set<String>> _former = () {
    final out = <String, Set<String>>{};
    moved.forEach((from, to) => (out[to] ??= {}).add(plainCityName(from)));
    return out;
  }();
  Set<String> formerNames(String key) => _former[key] ?? const {};

  late final Set<String> _keys = {for (final c in cities) c.key};

  static CityListV2? current;
  static Map<String, String> _labels = const {};
  static Map<String, String> _aliases = const {};
  static Set<String> _shared = const {};

  static void use(CityListV2? list) {
    current = list;
    if (list == null) {
      _labels = const {};
      _aliases = const {};
      _shared = const {};
      return;
    }
    _labels = {
      for (final c in [...list.cities, ...list.retired])
        if (c.label.isNotEmpty) c.key: c.label,
    };
    _aliases = {for (final c in list.cities) if (c.aliases.isNotEmpty) c.key: c.aliases};
    final seen = <String>{};
    _shared = {for (final c in list.cities) if (!seen.add(cityLabel(c.key))) cityLabel(c.key)};
  }

  static Future<CityListV2>? _loading;

  static Future<CityListV2> load() => _loading ??= () async {
        try {
          final raw = await rootBundle.loadString('assets/city_v2/cities_v2.json', cache: false);
          final list = await compute(CityListV2.parse, raw);
          try {
            TripPlaces.use(await rootBundle.loadString('assets/city_v2/trip_places.json', cache: false));
          } catch (e) {
            // 여행지 자료가 없어도 도시 목록은 그대로 쓴다.
            debugPrint('trip_places.json: $e');
          }
          use(list);
          return list;
        } catch (_) {
          _loading = null;
          rethrow;
        }
      }();

  /// 이름이 같은 다른 도시가 있는가.
  static bool isShared(String key) => _shared.contains(cityLabel(key));
}

class CityRow {
  CityRow(List r)
      : key = r[0] as String,
        iso = r[1] as String,
        latitude = (r[2] as num).toDouble(),
        longitude = (r[3] as num).toDouble(),
        population = (r[4] as num).toInt(),
        label = r[5] as String,
        isNew = r[6] == 1,
        aliases = r.length > 7 ? r[7] as String : '';

  final String key, iso, label, aliases;
  final double latitude, longitude;
  final int population;

  /// 예전 목록에 없던 도시.
  final bool isNew;

  Map<String, dynamic> toMapJson() => {
        'name': key,
        'country_code': iso,
        'latitude': latitude,
        'longitude': longitude,
        'population': population,
      };
}

bool get cityListV2Active => CityListV2.current != null;

/// 저장된 도시 키를 지금 키로.
String cityKeyNow(String key) => CityListV2.current?.moved[key] ?? key;

/// 순위표·특집 자료의 도시를 새 목록에 맞춘다. 자료에는 합쳐진 옛 이름(뉴델리, 브루클린 등)이
/// 남아 있어, 그대로 두면 방문 기록과 이어지지 않는다. 합친 도시가 이미 순위에 있으면 하나만 남긴다.
List<City> rankedCitiesNow(List<City> ranked, Map<String, String> countryOfKey) {
  if (!cityListV2Active) return ranked;
  final listed = {for (final c in ranked) c.name};
  final out = <City>[];
  for (final c in ranked) {
    final key = cityKeyNow(c.name);
    if (key == c.name ||
        (c.countryIsoA2.isNotEmpty && countryOfKey[key] != c.countryIsoA2.toUpperCase())) {
      out.add(c);
    } else if (listed.add(key)) {
      out.add(c.copyWith(name: key));
    }
  }
  return out;
}

/// 화면에 보여 줄 도시 이름. 이름이 같은 도시를 구분하는 "(1)"은 저장용이라 떼고 보여 준다. 저장하거나 찾을 때는 쓰지 않는다.
String cityLabel(String key) => CityListV2._labels[key] ?? plainCityName(key);

/// 검색어(소문자)가 도시 이름이나 주요 별칭에 들어 있는가.
bool cityNameContains(String key, String query) =>
    key.toLowerCase().contains(query) ||
    (CityListV2._labels[key]?.toLowerCase().contains(query) ?? false) ||
    cityAliases(key).any((a) => a.toLowerCase().startsWith(query));

/// 주요 별칭 (NYC, Saigon …).
Iterable<String> cityAliases(String key) => cityListV2Active
    ? [...?CityListV2._aliases[key]?.split('|'), ...?TripPlaces.cityAliases[key]?.split('|')]
    : const [];

/// 내용이 같은 방문은 하나로 본다.
String rangeId(DateRange r) => json.encode(r.toJson());

/// 큰 도시에 합쳐지는 기록에 원래 이름을 남긴다. 날짜도 메모도 없는 방문은 그대로 둔다.
/// 이름을 붙이면 뉴욕 방문 횟수가 구 개수만큼 늘어나기 때문이다.
CityVisitDetail cityPart(CityVisitDetail d, String oldKey) {
  final name = plainCityName(oldKey), blank = rangeId(DateRange());
  final memo = (d.memo ?? '').trim();
  return d.copyWith(
    memo: memo.isEmpty ? null : '$name: $memo',
    visitDateRanges: [
      for (final r in d.visitDateRanges)
        r.title.trim().isEmpty && rangeId(r) != blank ? r.copyWith(title: name) : r,
    ],
  );
}

/// 두 곳으로 나뉘어 있던 같은 도시의 기록을 하나로. 어느 쪽 기록도 버리지 않는다.
CityVisitDetail mergeCityVisits(CityVisitDetail a, CityVisitDetail b) {
  double score(double x, double y) => x != 0 ? x : y;
  String text(String x, String y, String none) => x != none ? x : y;
  final ranges = <String, DateRange>{
    for (final r in [...a.visitDateRanges, ...b.visitDateRanges]) rangeId(r): r,
  };
  final memos = <String>[];
  for (final m in [a.memo ?? '', b.memo ?? '']) {
    // 다른 기기가 옛 기록을 다시 올려도 같은 메모가 두 번 붙지 않는다.
    if (m.trim().isNotEmpty && !memos.any((x) => x.contains(m))) memos.add(m);
  }
  return a.copyWith(
    arrivalDate: text(a.arrivalDate, b.arrivalDate, 'Unknown'),
    arrivalTime: a.arrivalTime ?? b.arrivalTime,
    departureDate: text(a.departureDate, b.departureDate, 'Unknown'),
    departureTime: a.departureTime ?? b.departureTime,
    duration: text(a.duration, b.duration, 'N/A'),
    hasLived: a.hasLived || b.hasLived,
    isHome: a.isHome || b.isHome,
    isWishlisted: a.isWishlisted || b.isWishlisted,
    visitDateRanges: ranges.values.toList(),
    memo: memos.isEmpty ? null : memos.join('\n'),
    photos: {...a.photos, ...b.photos}.toList(),
    rating: score(a.rating, b.rating),
    affordability: score(a.affordability, b.affordability),
    safety: score(a.safety, b.safety),
    foodQuality: score(a.foodQuality, b.foodQuality),
    transport: score(a.transport, b.transport),
    englishProficiency: score(a.englishProficiency, b.englishProficiency),
    cleanliness: score(a.cleanliness, b.cleanliness),
    attractionDensity: score(a.attractionDensity, b.attractionDensity),
    vibrancy: score(a.vibrancy, b.vibrancy),
    accessibility: score(a.accessibility, b.accessibility),
  );
}

/// 사용자가 직접 넣은 도시와 이름이 같은 새 도시가 생겼는데 다른 곳이면, 사용자의 도시에
/// 새 번호를 준다. 결과는 바꿀 키 -> 새 키.
Map<String, String> customCityRenames(Iterable<City> custom, Set<String> recordKeys) {
  final list = CityListV2.current;
  if (list == null || custom.isEmpty) return const {};
  final names = {for (final c in custom) c.name};
  final byKey = {for (final c in list.cities) if (names.contains(c.key)) c.key: c};
  if (byKey.isEmpty) return const {};
  final used = {for (final c in custom) c.name, ...recordKeys};
  final out = <String, String>{};
  for (final c in custom) {
    final same = byKey[c.name];
    if (same == null || !same.isNew || out.containsKey(c.name)) continue;
    if (cityDistanceKm(c.latitude, c.longitude, same.latitude, same.longitude) <= 50) continue;
    final key = freeCityKey(c.name, used);
    used.add(key);
    out[c.name] = key;
  }
  return out;
}

/// 목록에도 기록에도 쓰인 적 없는 "이름(번호)".
String freeCityKey(String name, Set<String> used) {
  final list = CityListV2.current;
  final plain = plainCityName(name);
  bool taken(String key) =>
      used.contains(key) ||
      (list != null &&
          (list.moved.containsKey(key) || list.isRetired(key) || list._keys.contains(key)));
  var i = 1;
  while (taken('$plain($i)')) {
    i++;
  }
  return '$plain($i)';
}
