import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/utils/point_in_polygon.dart';
import 'package:latlong2/latlong.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every country exposed by the app has a region map or explicit outline',
    () async {
      final all = await AdminRegionRepository.loadAll();
      final countries = jsonDecode(
        File('assets/custom.geo.json').readAsStringSync(),
      );
      const excluded = {
        'Indian Ocean Ter.',
        'Siachen Glacier',
        'Antarctica',
        'N. Cyprus',
        'Northern Cyprus',
        'Ashmore and Cartier Is.',
      };
      for (final feature in countries['features']) {
        final p = feature['properties'];
        if (excluded.contains(p['name'])) continue;
        expect(
          all[p['iso_a2']],
          isNotEmpty,
          reason: '${p['name']} (${p['iso_a2']})',
        );
      }
      expect(all.length, 238);
      expect(all['US']!.length, 51);
      expect(all['KI']!.length, 3);
      expect(all['TV']!.length, 8);
      expect(all['NU']!.length, 14);
      expect(all.values.where((r) => r.every((v) => v.isWholeArea)).length, 25);
      expect(
        all.values.expand((r) => r).where((r) => !r.isWholeArea).length,
        3410, // Jervis Bay, Macquarie and Lord Howe are not states: hidden. 2026-12-27: 80 countries redrawn at first-level regions (tool/statedex/new_regions.py, new_regions_v3.py)
      );
    },
  );

  // Crimea (UA-43) and Sevastopol (UA-40) moved from RU to UA on 2026-11-24;
  // every other original key is unchanged. Wrong or misspelled source names
  // were corrected on 2026-12-24 (tool/admin1_overrides/apply.py NAME_FIXES).
  // AE, ES, FR, GB, ID, IT, NL, PH, RU and VN were redrawn on 2026-12-27 (tool/statedex/new_regions*.py).
  test('names and visit keys of untouched original countries remain identical', () async {
    final data = jsonDecode(
      await rootBundle.loadString('assets/admin1_regions.geojson'),
    );
    const legacy = {
      'AR',
      'AT',
      'AU',
      'BR',
      'CA',
      'CH',
      'CN',
      'DE',
      'EG',
      'GR',
      'IN',
      'JP',
      'KR',
      'MX',
      'MY',
      'PT',
      'TH',
      'TR',
      'US',
      'ZA',
    };
    final rows = <List<String>>[];
    for (final f in data['features']) {
      final p = f['properties'];
      if (!legacy.contains(p['iso_a2']) || p['name'] == null || p['name'] == '') {
        continue;
      }
      expect(p['storage_key'], isNull);
      rows.add([
        p['iso_a2'] as String,
        p['name'] as String,
        p['iso_3166_2'] as String? ?? '',
      ]);
    }
    rows.sort((a, b) {
      for (var i = 0; i < 3; i++) {
        final result = a[i].compareTo(b[i]);
        if (result != 0) return result;
      }
      return 0;
    });
    // Two display names changed, with the same ISO visit keys.
    expect(rows.singleWhere((r) => r.last == 'TR-46'), ['TR', 'Kahramanmaraş', 'TR-46']);
    expect(rows.singleWhere((r) => r.last == 'TR-67'), ['TR', 'Zonguldak', 'TR-67']);
    expect(
      sha256.convert(utf8.encode(jsonEncode(rows))).toString(),
      '2783c5ab60a0d1fbc78ff9effd01b7babd651efc14d9f2fb7970b4fe9abdcc84',
    );
  });

  test(
    'new countries have independent keys even when source ISO codes collide',
    () async {
      final all = await AdminRegionRepository.loadAll();
      for (final iso in ['MG', 'BA', 'IE', 'LV', 'KZ', 'AF']) {
        final regions = all[iso]!;
        expect(
          regions.map((r) => r.stableKey).toSet().length,
          regions.length,
          reason: iso,
        );
      }
      final almaty = all['KZ']!.where((r) => r.name.startsWith('Almaty')).toList();
      expect(almaty.length, 2); // the city and the region around it
      expect(almaty[0].stableKey, isNot(almaty[1].stableKey));
    },
  );

  test('all parsed region polygons and camera bounds are usable', () async {
    final all = await AdminRegionRepository.loadAll();
    for (final entry in all.entries) {
      expect(
        AdminRegionRepository.fitBoundsFor(entry.key, entry.value),
        isNotNull,
      );
      for (final region in entry.value) {
        expect(region.polygonsData, isNotEmpty, reason: region.name);
        for (final polygon in region.polygonsData) {
          expect(polygon, isNotEmpty);
          for (final ring in polygon) {
            expect(ring.length, greaterThanOrEqualTo(4), reason: region.name);
            expect(ring.first, ring.last);
          }
        }
      }
    }
    for (final iso in ['NZ', 'FJ', 'KI']) {
      final bounds = AdminRegionRepository.fitBoundsFor(iso, all[iso]!)!;
      expect(bounds.east - bounds.west, lessThan(30), reason: iso);
    }
  });

  test('supplementary maps identify a real village on tap', () async {
    final niue = await AdminRegionRepository.regionsFor('NU');
    final alofi = niue.where(
      (r) => isPointInRegion(const LatLng(-19.055, -169.917), r.polygonsData),
    );
    expect(alofi, hasLength(1));
    expect(alofi.single.name, contains('Alofi'));
  });

  test('whole-area outlines are explicitly marked in the model', () {
    final feature = jsonDecode(
      File('assets/admin1_regions.geojson').readAsStringSync(),
    )['features'].firstWhere((f) => f['properties']['iso_a2'] == 'VA');
    final region = AdminRegion.fromFeature(Map<String, dynamic>.from(feature));
    expect(region.isWholeArea, isTrue);
    expect(region.typeLabel, 'Whole area');
    expect(region.stableKey, 'VA::whole');
  });
  test('Malta uses the 6 statistical districts', () async {
    final malta = await AdminRegionRepository.regionsFor('MT');
    expect(malta.map((r) => r.name).toSet(), {
      'Southern Harbour',
      'Northern Harbour',
      'South Eastern',
      'Western',
      'Northern',
      'Gozo and Comino',
    });
    final valletta = malta.where(
      (r) => isPointInRegion(const LatLng(35.8989, 14.5146), r.polygonsData),
    );
    expect(valletta.single.name, 'Southern Harbour');
    final victoria = malta.where(
      (r) => isPointInRegion(const LatLng(36.0444, 14.2397), r.polygonsData),
    );
    expect(victoria.single.name, 'Gozo and Comino');
  });

  test('Crimea and Sevastopol are Ukrainian regions', () async {
    final all = await AdminRegionRepository.loadAll();
    final ua = all['UA']!.map((r) => r.stableKey).toSet();
    final ru = all['RU']!.map((r) => r.stableKey).toSet();
    expect(ua, containsAll(['UA-43', 'UA-40']));
    expect(ru.intersection({'UA-43', 'UA-40'}), isEmpty);
    expect(all['UA']!.length, 27);
    expect(all['RU']!.length, 83);

    final countries = jsonDecode(File('assets/custom.geo.json').readAsStringSync());
    String? countryAt(LatLng point) {
      for (final f in countries['features']) {
        final g = f['geometry'];
        final polys = g['type'] == 'Polygon' ? [g['coordinates']] : g['coordinates'];
        final parts = <List<List<LatLng>>>[
          for (final poly in polys)
            [
              for (final ring in poly)
                [for (final p in ring) LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble())],
            ],
        ];
        if (isPointInRegion(point, parts)) return f['properties']['iso_a2'] as String;
      }
      return null;
    }

    expect(countryAt(const LatLng(45.0, 34.1)), 'UA'); // central Crimea
    expect(countryAt(const LatLng(55.75, 37.62)), 'RU'); // Moscow
  });

  test('source names that belonged to another region are corrected', () async {
    final all = await AdminRegionRepository.loadAll();
    String nameAt(String iso, LatLng point) =>
        all[iso]!.singleWhere((r) => isPointInRegion(point, r.polygonsData)).name;
    expect(nameAt('GB', const LatLng(53.39, -3.05)), 'North West');
    expect(nameAt('AF', const LatLng(33.72, 66.13)), 'Daykundi');
    expect(nameAt('VN', const LatLng(10.957, 106.843)), 'Đồng Nai');
    expect(all['AE']!.length, 7);
  });

  test('Norway opens on the mainland, not down to Bouvet Island', () async {
    final all = await AdminRegionRepository.loadAll();
    final bounds = AdminRegionRepository.fitBoundsFor('NO', all['NO']!)!;
    expect(bounds.north - bounds.south, lessThan(20));
  });

  test('new maps: every migrated key exists and split regions are cleared', () async {
    final table = jsonDecode(
      File('assets/admin1_key_migration.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final all = await AdminRegionRepository.loadAll();
    final live = {for (final r in all.values.expand((r) => r)) r.stableKey};
    for (final move in table['moves'] as List) {
      final keys = (move['keys'] as Map).cast<String, String>();
      expect(keys.values.where((k) => !live.contains(k)), isEmpty, reason: move['to']);
      expect(keys.keys.toSet().intersection((move['drop'] as List? ?? []).toSet()), isEmpty);
    }
    for (final (iso, n) in [
      ('ES', 19), ('GB', 12), ('NO', 16), ('IE', 26), ('IS', 8), ('HU', 20), ('VN', 34),
      ('ID', 38), ('PH', 18), ('MA', 12), ('LK', 9), ('NP', 7), ('KH', 25), ('IT', 20),
      ('NZ', 17), ('TW', 22), ('DK', 4), ('LA', 18), ('TN', 24), ('MG', 24),
      ('FR', 18), ('SI', 12), ('LV', 5), ('UG', 4), ('MK', 8), ('AZ', 14), ('XK', 7), ('BF', 17), ('BI', 5), ('GN', 10), ('KE', 47), ('DZ', 69), ('GH', 16), ('CD', 26), ('ET', 14), ('PS', 16),
    ]) {
      expect(all[iso]!.map((r) => r.stableKey).toSet(), hasLength(n), reason: iso);
    }
    final visited = <String, Set<String>>{
      'GBR': {'GB-DRY', 'GB-STB'}, // both now Northern Ireland
      'IDN': {'ID-PA', 'Kalimantan Barat'}, // Papua was split in 2022: cleared
      'NPL': {'NP-JA', 'NP-KA'},
    };
    expect(SubregionProvider.migrateVisitedRegionKeys(visited, table), isTrue);
    expect(visited, {
      'GBR': {'GB-NIR'},
      'IDN': {'ID-KB'},
      'NPL': {'NP-P6'},
    });
  });

  test('moves already finished on this device are not repeated', () {
    final table = {
      'moves': [
        {'version': 2, 'from': 'NPL', 'to': 'NPL', 'keys': {'NP-A': 'NP-B'}, 'drop': ['NP-C']},
        {'version': 3, 'from': 'FRA', 'to': 'FRA', 'keys': {'FR-75': 'FR-IDF'}},
      ],
    };
    final visited = {'NPL': {'NP-A', 'NP-C'}, 'FRA': {'FR-75'}};
    expect(SubregionProvider.migrateVisitedRegionKeys(visited, table, done: 2), isTrue);
    expect(visited, {'NPL': {'NP-A', 'NP-C'}, 'FRA': {'FR-IDF'}});
  });

  test('saved region keys migrate to the new regions once', () {
    final table = jsonDecode(
      File('assets/admin1_key_migration.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final visited = <String, Set<String>>{
      'MLT': {'MT-60', 'MT-56', 'MT-45'}, // Valletta, Sliema, Victoria
      'RUS': {'RU-MOW', 'UA-43'},
      'KOR': {'KR-11'},
    };
    expect(SubregionProvider.migrateVisitedRegionKeys(visited, table), isTrue);
    expect(visited['MLT'], {
      'MT::Southern Harbour',
      'MT::Northern Harbour',
      'MT::Gozo and Comino',
    });
    expect(visited['RUS'], {'RU-MOW'});
    expect(visited['UKR'], {'UA-43'});
    expect(visited['KOR'], {'KR-11'});
    expect(SubregionProvider.migrateVisitedRegionKeys(visited, table), isFalse);
  });
}
