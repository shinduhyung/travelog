import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/widgets/next_adventure_card.dart';

void main() {
  test('plain keyboard spelling matches accented city names', () {
    const cases = {
      'Tekirdağ': 'tekirdag',
      'Muğla': 'mugla',
      'Vũng Tàu': 'vung tau',
      'Hạ Long': 'ha long',
      'Thủ Dầu Một': 'thu dau mot',
      'Ḩattā': 'hatta',
      'İzmir': 'izmir',
      'Zürich': 'zurich',
      'Xi’an': "xi'an",
    };
    cases.forEach((name, plain) => expect(normalizeCitySearch(name), plain));
  });

  test('no city name keeps an accented letter', () {
    final cities = jsonDecode(File('assets/cities15000.json').readAsStringSync()) as List;
    final left = [
      for (final c in cities)
        if (normalizeCitySearch(c['name'] as String).runes.any((r) => r > 127)) c['name'],
    ];
    expect(left, isEmpty);
  });
}
