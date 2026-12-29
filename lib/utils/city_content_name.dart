import 'dart:math';

import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/utils/storage_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

/// 여행 안내·투어·공항·짐 보관·대표 사진 자료는 도시 이름 하나로 찾는다.
/// 앱의 도시 목록과 표기가 다르거나, 같은 이름의 다른 나라 도시가 있는 곳만 여기서 맞춘다.
const _contentNames = {
  'Sevilla|ES': 'Seville',
  'Saint Petersburg|RU': 'St. Petersburg',
  'George Town|MY': 'George Town',
};
const _contentCountry = {'St. Petersburg': 'RU', 'George Town': 'MY'};

final _suffix = RegExp(r'\(\d+\)$');

/// "Toledo(3)" -> "Toledo"
String plainCityName(String name) => name.replaceFirst(_suffix, '');

/// 자료에서 쓰는 이름. 이름만 같은 다른 도시의 자료밖에 없으면 null.
String? cityContentName(City city) {
  final iso = city.countryIsoA2.toUpperCase();
  // 새 도시 목록에서는 뉴델리가 델리에 들어가고, 자료는 New Delhi로 되어 있다.
  if (cityListV2Active && iso == 'IN' && city.name == 'Delhi') return 'New Delhi';
  final known = _contentNames['${plainCityName(city.name)}|$iso'];
  if (known != null) return known;
  final owner = _contentCountry[city.name];
  return owner == null || iso.isEmpty || owner == iso ? city.name : null;
}

/// 다른 나라에 이름(악센트를 뗀 이름 포함)이 같은 도시가 있는 대표 사진과 그 사진의 나라.
const _photoCountry = {
  'amsterdam': 'NL', 'athens': 'GR', 'barcelona': 'ES', 'birmingham': 'GB', 'boston': 'US', 'bristol': 'GB',
  'colombo': 'LK', 'dhaka': 'BD', 'dublin': 'IE', 'florence': 'IT', 'geneva': 'CH', 'george_town': 'MY',
  'granada': 'ES', 'hyderabad': 'IN', 'labuan': 'MY', 'lagos': 'NG', 'lima': 'PE', 'london': 'GB',
  'los_angeles': 'US', 'macau': 'MO', 'madrid': 'ES', 'manchester': 'GB', 'melbourne': 'AU', 'moscow': 'RU',
  'paris': 'FR', 'perth': 'AU', 'rome': 'IT', 'rotterdam': 'NL', 'san_diego': 'US', 'san_francisco': 'US',
  'san_jose': 'US', 'santiago': 'CL', 'santo_domingo': 'DO', 'st_petersburg': 'RU', 'sydney': 'AU',
  'valencia': 'ES', 'vancouver': 'CA', 'vienna': 'AT', 'wellington': 'NZ',
};

/// [name]의 대표 사진 파일 이름. 이름만 같은 다른 나라 도시의 사진이면 null.
String? cityPhotoFileOf(String name, [String? iso]) {
  // 예외: San José (코스타리카) vs San Jose (미국)
  if (name == 'San José' && (iso == null || iso.toUpperCase() == 'CR')) return 'san_jose_cr';
  final country = iso?.toUpperCase() ?? '';
  final file = foldedSnake(_contentNames['${plainCityName(name)}|$country'] ?? name);
  final owner = _photoCountry[file];
  return file.isEmpty || owner != null && country.isNotEmpty && owner != country ? null : file;
}

/// 도시 대표 사진(ranked_cities)의 파일 이름.
String cityPhotoFile(City city) =>
    cityPhotoFileOf(city.name, city.countryIsoA2) ?? foldedSnake('${city.name} ${city.countryIsoA2}');

double cityDistanceKm(double lat1, double lon1, double lat2, double lon2) {
  const rad = pi / 180;
  final h = pow(sin((lat2 - lat1) * rad / 2), 2) +
      cos(lat1 * rad) * cos(lat2 * rad) * pow(sin((lon2 - lon1) * rad / 2), 2);
  return 12742 * asin(sqrt(h.clamp(0, 1)));
}

final Map<String, String> _folded = {};
String _fold(String name) => _folded.putIfAbsent(name, () => foldedSnake(name));

/// 랜드마크의 도시 이름만으로는 동명 도시(스페인·미국 Toledo)를 구분할 수 없으므로
/// 위치까지 보고, 같은 이름의 도시들 가운데 이 도시가 가장 가까울 때만 연결한다.
class CityPlaceMatcher {
  CityPlaceMatcher(this.city, Iterable<City> allCities) {
    final plain = plainCityName(city.name);
    _names = {
      _fold(plain),
      for (final n in CityListV2.current?.formerNames(city.name) ?? const <String>{}) _fold(n),
      if (cityContentName(city) case final n?) _fold(n),
    };
    _rivals = [
      for (final c in allCities)
        if (c.name != city.name && (c.name == plain || c.name.startsWith('$plain('))) c,
    ];
  }

  /// 도시 하나가 넓어도 이 거리보다 멀면 이름만 같은 곳이다.
  static const maxKm = 250.0;

  final City city;
  late final Set<String> _names;
  late final List<City> _rivals;

  bool isNear(double latitude, double longitude) {
    if (city.latitude == 0 && city.longitude == 0) return true;
    final km = cityDistanceKm(city.latitude, city.longitude, latitude, longitude);
    return km <= maxKm &&
        !_rivals.any((c) => cityDistanceKm(c.latitude, c.longitude, latitude, longitude) < km);
  }

  bool matches(String placeCity, double latitude, double longitude) =>
      _names.contains(_fold(placeCity)) && isNear(latitude, longitude);
}
