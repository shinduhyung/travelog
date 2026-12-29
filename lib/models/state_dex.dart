// lib/models/state_dex.dart
//
// StateDex: 주/도/현 단위 도감 데이터 (assets/statedex/statedex.json).
// 사실 정보는 Wikidata, 소개 글과 사진은 영어 Wikipedia에서 받아
// tool/statedex/build_asset.py가 만든다. 랜드마크/유네스코는 좌표로 배정됨.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/models/admin_region.dart';

/// 한국 밖의 시·군·구 하나 (assets/statedex/units.json). 센 방법은 lib/utils/state_units.dart.
class StateArea {
  const StateArea(this.name, {this.cities = const [], this.within});

  /// 한 지역 안에서 겹치지 않는 이름. 방문을 저장하는 키이기도 하다.
  final String name;

  /// 이 안에 있는 앱 도시의 키.
  final List<String> cities;

  /// 도시 안의 구이면 그 도시의 키.
  final String? within;

  factory StateArea.fromJson(Object j) => j is List
      ? StateArea(j[0] as String, cities: List<String>.from(j[1] as List), within: j.length > 2 ? j[2] as String : null)
      : StateArea(j as String);
}

class StateInfo {
  final String code;
  final String name;
  final String? wikiName;
  final String type;
  final String? description;
  final String? capital;
  final int? population;
  final int? populationYear;
  final int? populationRank;
  final int? areaKm2;
  final int? areaRank;
  final String? established;
  final String? highestPoint;
  final String? nickname;
  final String? motto;
  final List<String> timezones;
  final List<String> languages;
  /// 앱에 넣어 둔 그림의 종류: 'flag'(깃발), 'emblem'(깃발이 없어 문장), null(둘 다 없음).
  final String? flag;
  final String? summary;
  /// 소개 글이 위키백과가 아니라 직접 조사해 쓴 글인가 (tool/statedex/about.json).
  final bool ownAbout;
  final String? image;
  final String? wikipedia;
  final List<String> landmarks;
  final List<String> unesco;
  /// 직접 고른 대표 랜드마크(없으면 빈 목록).
  final List<String> top;
  /// 이 지역에서 세는 시·군·구 (lib/utils/state_units.dart). 아직 자료가 없는 나라는 빈 목록.
  final List<String> units;
  /// 한국 밖의 시·군·구와 그 이름("Counties"). units와 둘 가운데 하나만 있다.
  final List<StateArea> areas;
  final String areasLabel;

  const StateInfo({
    required this.code,
    required this.name,
    required this.type,
    this.wikiName,
    this.description,
    this.capital,
    this.population,
    this.populationYear,
    this.populationRank,
    this.areaKm2,
    this.areaRank,
    this.established,
    this.highestPoint,
    this.nickname,
    this.motto,
    this.timezones = const [],
    this.languages = const [],
    this.flag,
    this.summary,
    this.ownAbout = false,
    this.image,
    this.wikipedia,
    this.landmarks = const [],
    this.unesco = const [],
    this.top = const [],
    this.units = const [],
    this.areas = const [],
    this.areasLabel = 'Local areas',
  });

  /// 사용자에게 보여 줄 이름. 원본 지도 이름이 현지어(Bayern)면 영어 이름(Bavaria).
  String get displayName => wikiName ?? name;

  String? get flagAsset => flag == null ? null : 'assets/statedex/flags/$code.webp';

  /// "1850-09-09" → 1850
  int? get establishedYear =>
      established == null ? null : int.tryParse(established!.split('-').first);

  /// 시·군·구가 몇 곳인가.
  int get unitCount => units.length + areas.length;

  factory StateInfo.fromJson(String code, Map<String, dynamic> j,
      {List<StateArea> areas = const [], String areasLabel = 'Local areas'}) {
    List<String> strs(String k) =>
        (j[k] as List?)?.map((e) => e.toString()).toList() ?? const [];
    return StateInfo(
      code: code,
      name: j['name'] as String,
      wikiName: j['wikiName'] as String?,
      type: (j['type'] as String?) ?? 'Region',
      description: j['description'] as String?,
      capital: j['capital'] as String?,
      population: (j['population'] as num?)?.toInt(),
      populationYear: (j['populationYear'] as num?)?.toInt(),
      populationRank: (j['populationRank'] as num?)?.toInt(),
      areaKm2: (j['areaKm2'] as num?)?.toInt(),
      areaRank: (j['areaRank'] as num?)?.toInt(),
      established: j['established'] as String?,
      highestPoint: j['highestPoint'] as String?,
      nickname: j['nickname'] as String?,
      motto: j['motto'] as String?,
      timezones: strs('timezones'),
      languages: strs('languages'),
      flag: j['flag'] as String?,
      summary: (j['about'] ?? j['summary']) as String?,
      ownAbout: j['about'] != null,
      image: j['image'] as String?,
      wikipedia: j['wikipedia'] as String?,
      landmarks: strs('landmarks'),
      unesco: strs('unesco'),
      top: strs('top'),
      units: strs('units'),
      areas: areas,
      areasLabel: areasLabel,
    );
  }
}

class _StateDexFile {
  const _StateDexFile(this.info, this.cityFix, this.districts);
  final Map<String, Map<String, StateInfo>> info;
  final Map<String, Map<String, String>> cityFix;
  final Map<String, Map<String, List<String>>> districts;
}

_StateDexFile _parse(List<String> raw) {
  final countries = <String, dynamic>{
    ...json.decode(raw[2]) as Map<String, dynamic>,
    ...json.decode(raw[1]) as Map<String, dynamic>,
    ...(json.decode(raw[0]) as Map<String, dynamic>)['countries'] as Map<String, dynamic>,
  };
  final local = json.decode(raw[3]) as Map<String, dynamic>;
  List<StateArea> areas(String iso2, String region) => [
        for (final u in ((local[iso2] as Map?)?['regions'] as Map?)?[region] as List? ?? const []) StateArea.fromJson(u as Object),
      ];
  return _StateDexFile(
    countries.map((iso2, c) => MapEntry(iso2, {
          for (final e in ((c as Map<String, dynamic>)['regions'] as Map<String, dynamic>).entries)
            e.key: StateInfo.fromJson(e.key, e.value as Map<String, dynamic>,
                areas: areas(iso2, e.key), areasLabel: (local[iso2] as Map?)?['label'] as String? ?? 'Local areas'),
        })),
    countries.map((iso2, c) => MapEntry(iso2, Map<String, String>.from((c as Map)['cityFix'] as Map? ?? const {}))),
    countries.map((iso2, c) => MapEntry(iso2, {
          for (final e in {
            ...(c as Map)['districts'] as Map? ?? const {},
            ...(local[iso2] as Map?)?['districts'] as Map? ?? const {},
          }.entries)
            e.key as String: List<String>.from(e.value as List),
        })),
  );
}

class StateDexRepository {
  StateDexRepository._();

  /// StateDex가 있는 나라(iso_a2): 지역 지도가 있는 모든 나라. 에셋의 나라 목록과 같아야 한다.
  /// 정보는 statedex.json(14개국), art/info.json(그림이 있는 나라), rest.json(나머지, tool/statedex/build_rest.py).
  static const supportedCountries = <String>{
    'AD', 'AE', 'AF', 'AG', 'AI', 'AL', 'AM', 'AO', 'AR', 'AS', 'AT', 'AU', 'AW', 'AX', 'AZ', 'BA', 'BB', 'BD',
    'BE', 'BF', 'BG', 'BH', 'BI', 'BJ', 'BL', 'BM', 'BN', 'BO', 'BR', 'BS', 'BT', 'BW', 'BY', 'BZ', 'CA', 'CD',
    'CF', 'CG', 'CH', 'CI', 'CK', 'CL', 'CM', 'CN', 'CO', 'CR', 'CU', 'CV', 'CW', 'CY', 'CZ', 'DE', 'DJ', 'DK',
    'DM', 'DO', 'DZ', 'EC', 'EE', 'EG', 'EH', 'ER', 'ES', 'ET', 'FI', 'FJ', 'FK', 'FM', 'FO', 'FR', 'GA', 'GB',
    'GD', 'GE', 'GG', 'GH', 'GI', 'GL', 'GM', 'GN', 'GQ', 'GR', 'GS', 'GT', 'GU', 'GW', 'GY', 'HK', 'HM', 'HN',
    'HR', 'HT', 'HU', 'ID', 'IE', 'IL', 'IM', 'IN', 'IO', 'IQ', 'IR', 'IS', 'IT', 'JE', 'JM', 'JO', 'JP', 'KE',
    'KG', 'KH', 'KI', 'KM', 'KN', 'KP', 'KR', 'KW', 'KY', 'KZ', 'LA', 'LB', 'LC', 'LI', 'LK', 'LR', 'LS', 'LT',
    'LU', 'LV', 'LY', 'MA', 'MC', 'MD', 'ME', 'MF', 'MG', 'MH', 'MK', 'ML', 'MM', 'MN', 'MO', 'MP', 'MR', 'MS',
    'MT', 'MU', 'MV', 'MW', 'MX', 'MY', 'MZ', 'NA', 'NC', 'NE', 'NF', 'NG', 'NI', 'NL', 'NO', 'NP', 'NR', 'NU',
    'NZ', 'OM', 'PA', 'PE', 'PF', 'PG', 'PH', 'PK', 'PL', 'PM', 'PN', 'PR', 'PS', 'PT', 'PW', 'PY', 'QA', 'RO',
    'RS', 'RU', 'RW', 'SA', 'SB', 'SC', 'SD', 'SE', 'SG', 'SH', 'SI', 'SK', 'SL', 'SM', 'SN', 'SO', 'SR', 'SS',
    'ST', 'SV', 'SX', 'SY', 'SZ', 'TC', 'TD', 'TF', 'TG', 'TH', 'TJ', 'TL', 'TM', 'TN', 'TO', 'TR', 'TT', 'TV',
    'TW', 'TZ', 'UA', 'UG', 'US', 'UY', 'UZ', 'VA', 'VC', 'VE', 'VG', 'VI', 'VN', 'VU', 'WF', 'WS', 'XK', 'XX',
    'YE', 'ZA', 'ZM', 'ZW',
  };

  /// 해외 영토·특별 자치체의 도시 ISO 코드 → StateDex/AdminRegion 국가 코드.
  /// 도시 자체의 countryIsoA2·방문 기록 키는 유지한 채 해당 지역의 도감·지도에 연결한다.
  static const regionCountryOfCityIso = <String, String>{
    'GF': 'FR',
    'GP': 'FR',
    'MQ': 'FR',
    'RE': 'FR',
    'YT': 'FR',
    'BQ': 'NL',
  };

  /// false로 바꾸면 CountryDex 칩·지역 카드 입구가 숨는다.
  static const bool enabled = true;

  static bool supports(String countryIsoA2) =>
      enabled && supportedCountries.contains(countryIsoA2.toUpperCase());

  static Future<_StateDexFile>? _future;

  /// 지역 키(AdminRegion.stableKey) → 정보.
  static Future<Map<String, StateInfo>> infoFor(String countryIsoA2) async =>
      (await _load()).info[countryIsoA2.toUpperCase()] ?? const {};

  /// 앱의 단순화한 경계로는 옆 지역에 들어가는 도시 → 실제 지역 코드 ('' = 어느 지역도 아님).
  static Future<Map<String, String>> cityFixFor(String countryIsoA2) async =>
      (await _load()).cityFix[countryIsoA2.toUpperCase()] ?? const {};

  /// 도시 안의 구: 도시 키 → 구 이름들 (성남 → 분당구·수정구·중원구).
  static Future<Map<String, List<String>>> districtsFor(String countryIsoA2) async =>
      (await _load()).districts[countryIsoA2.toUpperCase()] ?? const {};

  static Future<_StateDexFile> _load() => _future ??= Future.wait([
        rootBundle.loadString('assets/statedex/statedex.json'),
        rootBundle.loadString('assets/statedex/art/info.json'),
        rootBundle.loadString('assets/statedex/rest.json'),
        rootBundle.loadString('assets/statedex/units.json'),
      ])
        .then((s) => compute(_parse, s))
        .catchError((Object e) {
          debugPrint('[StateDexRepository] load failed: $e');
          _future = null;
          return const _StateDexFile({}, {}, {});
        });

  /// "State"/"Province"… 중 가장 많은 종류 → "StateDex", "ProvinceDex"…
  static String dexTitle(List<AdminRegion> regions) => 'StateDex';

  static String dominantType(List<AdminRegion> regions) {
    final counts = <String, int>{};
    for (final r in regions) {
      final t = r.typeLabel.isEmpty ? 'Region' : r.typeLabel;
      counts[t] = (counts[t] ?? 0) + 1;
    }
    if (counts.isEmpty) return 'Region';
    final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    // 도와 광역시처럼 종류가 섞여 있으면 한쪽 이름으로 부르지 않는다.
    if (best.value < regions.length * 0.7) return 'Region';
    final top = best.key;
    // "Autonomous Region" → "Region", "Union Territory" → "Territory"
    return top.split(' ').last;
  }

  static String pluralType(String type) {
    if (type.endsWith('y')) return '${type.substring(0, type.length - 1)}ies';
    return '${type}s';
  }
}

/// 한 지역의 외곽 경계. 날짜변경선을 넘는 조각(알류샨 열도)은 서쪽으로 옮긴다.
LatLngBounds? regionBounds(AdminRegion region) {
  double? minLat, maxLat, minLng, maxLng;
  for (final piece in region.polygonsData) {
    if (piece.isEmpty) continue;
    for (final p in piece.first) {
      final lng = _unwrap(region, p.longitude);
      if (minLat == null || p.latitude < minLat) minLat = p.latitude;
      if (maxLat == null || p.latitude > maxLat) maxLat = p.latitude;
      if (minLng == null || lng < minLng) minLng = lng;
      if (maxLng == null || lng > maxLng) maxLng = lng;
    }
  }
  if (minLat == null) return null;
  // 알래스카처럼 경도가 -180을 넘어가면 본토 쪽만 맞춘다.
  if (minLng! < -180) minLng = -180;
  return LatLngBounds(LatLng(minLat, minLng), LatLng(maxLat!, maxLng!));
}

double _unwrap(AdminRegion region, double lng) =>
    (region.countryIsoA2 == 'US' && lng > 0) ? lng - 360 : lng;

/// 실루엣 그리기용: 날짜변경선 보정을 한 외곽 링들.
/// 멀리 떨어진 작은 섬(인천의 백령도, 도쿄의 오가사와라)은 빼서 본체가 작아지지 않게 한다.
List<List<LatLng>> regionOutlines(AdminRegion region) => _outlines[region] ??= () {
  final rings = [
    for (final piece in region.polygonsData)
      if (piece.isNotEmpty && piece.first.length >= 3)
        [for (final p in piece.first) LatLng(p.latitude, _unwrap(region, p.longitude))],
  ];
  if (rings.length < 2) return rings;
  final area = [
    for (final r in rings)
      () {
        var a = 0.0;
        for (var i = 0, j = r.length - 1; i < r.length; j = i++) {
          a += r[j].longitude * r[i].latitude - r[i].longitude * r[j].latitude;
        }
        return a.abs();
      }(),
  ];
  final biggest = area.reduce((a, b) => a > b ? a : b);
  final main = LatLngBounds.fromPoints([
    for (var i = 0; i < rings.length; i++)
      if (area[i] >= biggest * 0.3) ...rings[i],
  ]);
  final dx = (main.east - main.west) * 0.25, dy = (main.north - main.south) * 0.25;
  return [
    for (final r in rings)
      if (r.first.longitude >= main.west - dx &&
          r.first.longitude <= main.east + dx &&
          r.first.latitude >= main.south - dy &&
          r.first.latitude <= main.north + dy)
        r,
  ];
}();
final _outlines = Expando<List<List<LatLng>>>();
