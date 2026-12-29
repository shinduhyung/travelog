// StateDex에서 지역마다 세는 단위. 도(道)는 시·군, 서울·부산 같은 광역시는 구·군이다.
// 단위 키: 도시 키(예: "Seongnam-si") 또는 '도시 키/구 이름'(예: "Seoul/Jongno-gu").

import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';

String districtKey(String city, String district) => '$city/$district';

/// 구는 그 도시의 방문 기록에서 골랐을 때 방문으로 본다. 기록을 지우면 구도 함께 빠진다.
bool isStateUnitVisited(String unit, CityProvider cities) {
  final i = unit.indexOf('/');
  return i < 0 ? cities.isVisited(unit) : cities.isDistrictVisited(unit.substring(0, i), unit.substring(i + 1));
}

int visitedStateUnits(Iterable<String> units, CityProvider cities) =>
    units.where((u) => isStateUnitVisited(u, cities)).length;

/// 한국 밖의 시·군·구: 그 안의 앱 도시에 갔으면 간 곳이다. 앱에 도시가 없는 곳은 직접 켠다.
bool isAreaVisitedByCity(StateArea a, CityProvider cities) => a.cities.any(cities.isVisited);

bool isAreaVisited(StateArea a, AdminRegion region, CityProvider cities, SubregionProvider regions) =>
    isAreaVisitedByCity(a, cities) ||
    (a.within != null && cities.isDistrictVisited(a.within!, a.name)) ||
    regions.isAreaMarked(region, a.name);

/// 그 지역에서 간 시·군·구의 수.
int visitedUnitCount(StateInfo info, AdminRegion region, CityProvider cities, SubregionProvider regions) =>
    visitedStateUnits(info.units, cities) + info.areas.where((a) => isAreaVisited(a, region, cities, regions)).length;

/// 직접 켜고 끈다. 도시 안의 구는 도시 기록에, 나머지는 지역 기록에 남는다.
void setAreaVisited(
  StateArea a,
  bool visited, {
  required String countryIsoA3,
  required AdminRegion region,
  required CityProvider cities,
  required SubregionProvider regions,
}) {
  final city = a.within;
  if (city == null) {
    regions.setAreaMarked(countryIsoA3, region, a.name, visited);
  } else {
    setDistrictVisited(city, a.name, visited, countryIsoA3: countryIsoA3, region: region, cities: cities, regions: regions);
  }
}

/// 구를 방문으로 켜면 그 도시와 지역도 방문이 된다. 끌 때는 구만 끈다.
void setDistrictVisited(
  String city,
  String district,
  bool visited, {
  required String countryIsoA3,
  required AdminRegion region,
  required CityProvider cities,
  required SubregionProvider regions,
}) {
  cities.setDistrictVisited(city, district, visited);
  if (visited && !regions.isRegionVisited(countryIsoA3, region)) regions.setRegionVisited(countryIsoA3, region, true);
}
