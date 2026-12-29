import 'dart:convert';

import 'package:jidoapp/models/city_model.dart';

/// 페트라, 마추픽추처럼 도시는 아니지만 Trip Logs에서만 도시처럼 고를 수 있는 여행지.
/// 도시 목록([CityProvider.allCities])에는 넣지 않으므로 방문 도시 수와 통계에 들어가지 않는다.
/// 새 도시 목록 스위치가 켜졌을 때만 읽는다. 자료는 tool/trip_places/build.py가 만든다.
class TripPlace extends City {
  TripPlace({
    required super.name,
    required super.country,
    required super.countryIsoA2,
    required super.latitude,
    required super.longitude,
    required this.file,
    required this.aliases,
    required this.tier,
  }) : super(continent: '', population: 0);

  /// 앱의 나라 목록에 따로 없는 해외 영토.
  static const territories = {
    'BQ': 'Caribbean Netherlands', 'CC': 'Cocos Islands', 'CX': 'Christmas Island', 'GF': 'French Guiana',
    'GP': 'Guadeloupe', 'MQ': 'Martinique', 'RE': 'Réunion', 'SJ': 'Svalbard', 'YT': 'Mayotte',
  };

  /// 그림 파일 이름. 그림을 만들지 않은 곳은 비어 있다.
  final String file;
  final List<String> aliases;

  /// 1이 가장 유명한 곳, 3까지.
  final int tier;

  /// 검색 결과 순서를 정할 때 도시 인구와 견주는 값.
  int get weight => switch (tier) { 1 => 1500000, 2 => 200000, _ => 5000 };

  TripPlace inCountry(String country) => TripPlace(
        name: name,
        country: country,
        countryIsoA2: countryIsoA2,
        latitude: latitude,
        longitude: longitude,
        file: file,
        aliases: aliases,
        tier: tier,
      );
}

abstract final class TripPlaces {
  static List<TripPlace> all = const [];

  /// 여행지 이름으로 검색했을 때 함께 뜰 근처 도시의 별칭 (도시 키 -> 'Petra|...').
  static Map<String, String> cityAliases = const {};
  static Map<String, TripPlace> _byName = const {};

  static String _key(String name, String iso) => '${name.trim().toLowerCase()}|${iso.toUpperCase()}';

  /// 나라까지 맞을 때만 찾는다. 이름만 같은 다른 나라 도시(스페인 Petra)를 여행지로 보지 않는다.
  static TripPlace? find(String name, String? iso) => iso == null ? null : _byName[_key(name, iso)];

  /// 나라를 모를 때 (이동편의 도착지 이름). 같은 이름이 둘이면 더 유명한 곳.
  static TripPlace? named(String name) {
    final n = name.trim().toLowerCase();
    TripPlace? best;
    for (final p in all) {
      if (p.name.toLowerCase() == n && (best == null || p.tier < best.tier)) best = p;
    }
    return best;
  }

  static void use(String? raw) {
    final j = raw == null ? const <String, dynamic>{} : json.decode(raw) as Map<String, dynamic>;
    all = [
      for (final r in j['places'] as List? ?? const [])
        TripPlace(
          name: r[0] as String,
          country: '',
          countryIsoA2: r[1] as String,
          latitude: (r[2] as num).toDouble(),
          longitude: (r[3] as num).toDouble(),
          tier: r[4] as int,
          file: r[5] as String,
          aliases: [for (final a in (r[6] as String).split('|')) if (a.isNotEmpty) a],
        ),
    ];
    _byName = {for (final p in all) _key(p.name, p.countryIsoA2): p};
    cityAliases = Map<String, String>.from(j['aliases'] as Map? ?? const {});
  }
}
