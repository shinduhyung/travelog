import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/statistics_dataset.dart';
import 'package:jidoapp/screens/new_cities_screen.dart';
import 'package:jidoapp/utils/city_content_name.dart';

City _city(String name, String iso, double lat, double lon) => City(
      name: name,
      country: iso,
      countryIsoA2: iso,
      continent: '',
      population: 1,
      latitude: lat,
      longitude: lon,
    );

List<String> _names(String id) => StatisticsDataset.fromJson(
      jsonDecode(File('assets/$id.json').readAsStringSync()) as Map<String, dynamic>,
    ).table().records.map((r) => '${r.dimensions['name']}').toList();

void main() {
  test('같은 이름의 다른 나라 도시에는 안내 자료를 연결하지 않는다', () {
    expect(cityContentName(_city('Sevilla', 'ES', 37.4, -6)), 'Seville');
    expect(cityContentName(_city('Saint Petersburg', 'RU', 59.9, 30.3)), 'St. Petersburg');
    expect(cityContentName(_city('St. Petersburg', 'US', 27.8, -82.7)), isNull);
    expect(cityContentName(_city('George Town(1)', 'MY', 5.4, 100.3)), 'George Town');
    expect(cityContentName(_city('George Town', 'KY', 19.3, -81.4)), isNull);
    expect(cityContentName(_city('Tokyo', 'JP', 35.7, 139.7)), 'Tokyo');
    expect(cityPhotoFile(_city('St. Petersburg', 'US', 27.8, -82.7)), isNot('st_petersburg'));
  });

  test('랜드마크는 이름이 같은 도시 가운데 가까운 곳에만 붙는다', () {
    final us = _city('Toledo', 'US', 41.66, -83.56), es = _city('Toledo(3)', 'ES', 39.86, -4.03);
    final all = [us, es];
    expect(CityPlaceMatcher(es, all).matches('Toledo', 39.857, -4.024), isTrue);
    expect(CityPlaceMatcher(us, all).matches('Toledo', 39.857, -4.024), isFalse);
    final bogota = _city('Bogotá', 'CO', 4.6, -74.08);
    expect(CityPlaceMatcher(bogota, [bogota]).matches('Bogota', 4.6, -74.07), isTrue);
  });

  test('번호가 붙은 동명 도시도 새 도시 목록에 나온다', () {
    final jasper = _city('Jasper(1)', 'CA', 52.9, -118.1);
    expect(NewCities.match([('Jasper', 'CA')], [jasper, _city('Jasper', 'US', 33.8, -87.3)]), [jasper]);
  });

  test('스포츠·올림픽 도시 목록', () {
    expect(_names('mls_cities'), containsAll(['Austin', 'Vancouver', 'Salt Lake City']));
    expect(_names('mls_cities'), isNot(contains('Baltimore')));
    expect(_names('nhl_cities'), isNot(contains('Phoenix')));
    expect(_names('summer_olympics_cities'), contains('Beijing'));
  });

  test('희귀도 자료의 나라 이름이 소셜 나라 목록과 같다', () {
    final names = {
      for (final v in (jsonDecode(File('assets/social/geo.json').readAsStringSync()) as Map).values) (v as Map)['n']
    };
    final rarity = (jsonDecode(File('assets/country_rarity.json').readAsStringSync()) as Map)['r'] as Map;
    expect(rarity.keys.where((k) => !names.contains(k)), isEmpty);
  });
}
