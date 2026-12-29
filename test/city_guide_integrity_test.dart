import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_info_model.dart';
import 'package:jidoapp/widgets/city_detail_modal.dart'
    show hasCityGuide, cityGuideContentKey;
import 'package:jidoapp/utils/city_guide_locations.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

void main() {
  final assets =
      jsonDecode(File('assets/city_info.json').readAsStringSync())
          as Map<String, dynamic>;
  final rows =
      jsonDecode(
            File('assets/city_v2/cities_v2.json').readAsStringSync(),
          )['cities']
          as List;
  final lm =
      jsonDecode(File('assets/all_landmarks.json').readAsStringSync()) as List;
  final index = <String, List<dynamic>>{};
  for (final l in lm) {
    (index[l['name']] ??= []).add(l);
  }
  final list = CityListV2.parse(
    File('assets/city_v2/cities_v2.json').readAsStringSync(),
  );
  final iso3 = {
    for (final c in jsonDecode(
      File('assets/countries_light.json').readAsStringSync(),
    ))
      c['iso_a2']: c['iso_a3'],
  };
  final selected = <String, Set<String>>{};
  for (final file in ['statedex', 'rest']) {
    final root = jsonDecode(
      File('assets/statedex/$file.json').readAsStringSync(),
    );
    final countries = (root['countries'] ?? root) as Map;
    for (final iso in countries.keys) {
      final regions = countries[iso]['regions'] as Map;
      for (final r in regions.values) {
        selected
            .putIfAbsent(iso, () => <String>{})
            .addAll(List<String>.from(r['top'] ?? []));
      }
    }
  }
  City city(String name, String iso, [double x = 0, double y = 0]) => City(
    name: name,
    country: '',
    countryIsoA2: iso,
    continent: '',
    population: 1,
    latitude: x,
    longitude: y,
  );
  test(
    'City guides resolve to the right country and stay separate from numbered keys',
    () {
      CityListV2.use(list);
      addTearDown(() => CityListV2.use(null));
      final grouped = <String, List<City>>{};
      for (final r in rows) {
        (grouped[plainCityName(r[0])] ??= []).add(
          city(r[0], r[1], r[2].toDouble(), r[3].toDouble()),
        );
      }
      final unmatchedKeys = cityGuideLocations.keys.toSet();
      var count = 0;
      for (final row in rows) {
        final String n = row[0], iso = row[1];
        final current = city(n, iso, row[2].toDouble(), row[3].toDouble());
        if (!hasCityGuide(current)) continue;
        count++;
        final normalized = n.replaceAll('İ', 'i\u0307').toLowerCase();
        unmatchedKeys.remove(normalized);
        expect(
          hasCityGuide(city(n, 'ZZ', current.latitude, current.longitude)),
          isFalse,
          reason: n,
        );
        expect(hasCityGuide(city('$n(123)', iso)), isFalse, reason: n);
        final guide = CityInfo.fromJson(assets[cityGuideContentKey(current)]);
        expect(guide.costLevel, inInclusiveRange(1, 5), reason: n);
        if (cityGuideLocations.containsKey(normalized)) {
          expect(
            hasCityGuide(city(n, iso, current.latitude + 1, current.longitude)),
            isFalse,
            reason: n,
          );
        }
        expect(guide.geography.length, 3, reason: n);
        expect(guide.history.length, inInclusiveRange(4, 5), reason: n);
        expect(guide.transportation.length, 5, reason: n);
        expect(guide.tips.length, 5, reason: n);
        expect(guide.tags.toSet().length, 6, reason: n);
        final matcher = CityPlaceMatcher(current, grouped[plainCityName(n)]!);
        expect(guide.highlights.toSet().length, guide.highlights.length);
        for (final title in guide.highlights) {
          expect(
            index[title]?.any(
              (l) =>
                  (iso3[iso] == null ||
                      l['countriesIsoA3'].contains(iso3[iso])) &&
                  matcher.matches(
                    l['city'],
                    l['latitude'].toDouble(),
                    l['longitude'].toDouble(),
                  ),
            ),
            isTrue,
            reason: '$n / $title',
          );
          expect(selected[iso], contains(title), reason: n);
        }
      }
      expect(unmatchedKeys, isEmpty);
      expect(count, 110 + cityGuideLocations.length);
    },
  );
}
