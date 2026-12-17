import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/unesco_renames.dart';

void main() {
  final sites = (jsonDecode(
    File('assets/unesco_landmarks.json').readAsStringSync(),
  ) as List).cast<Map<String, dynamic>>();
  final names = sites.map((s) => s['name'] as String).toSet();

  test('every renamed site leads to a site in the asset', () {
    for (final entry in unescoRenames.entries) {
      expect(names, contains(entry.value));
      expect(names, isNot(contains(entry.key)));
    }
  });

  test('asset and social lookup list the same sites', () {
    final social = jsonDecode(
      File('assets/social/unesco.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(names.length, sites.length);
    expect(social.keys.toSet(), names);
  });

  test('records under old names move to the new ones', () {
    expect(
      canonicalUnescoKeys<List<int>>(
        {
          "K'gari (Fraser Island)": [1],
          "K'gari": [2],
          'Persepolis': [3],
        },
        merge: (current, old) => [...current, ...old],
      ),
      {
        "K'gari": [2, 1],
        'Persepolis': [3],
      },
    );
    expect(
      canonicalUnescoName('Monastery of Horezu'),
      'Hurezi Monastery',
    );
  });
}
