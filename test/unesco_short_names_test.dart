import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/unesco_model.dart';

void main() {
  final sites = (json.decode(File('assets/unesco_landmarks.json').readAsStringSync()) as List)
      .map((e) => UnescoSite.fromJson(e as Map<String, dynamic>))
      .toList();

  test('short names are display only, short and unambiguous', () {
    expect(sites.where((s) => s.shortName != null), isNotEmpty);
    for (final site in sites) {
      expect(site.displayName.trim(), isNotEmpty);
      expect(site.displayName.length, lessThanOrEqualTo(30), reason: site.name);
    }
    expect(sites.map((s) => s.displayName).toSet().length, sites.length);
    final kulangsu = sites.singleWhere((s) => s.name.startsWith('Kulangsu'));
    expect(kulangsu.displayName, 'Kulangsu');
  });
}
