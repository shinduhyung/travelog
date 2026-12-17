import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every city without picked tours says where its GetYourGuide link goes', () {
    final list = json.decode(File('assets/city_tour_links.json').readAsStringSync()) as List;
    final index = json.decode(File('assets/city_reports/index.json').readAsStringSync()) as Map;
    for (final e in list.where((e) => (e['tours'] as List).isEmpty)) {
      final page = e['gygPage'] as String;
      expect(page, anyOf('', matches(RegExp(r'^/[a-z-]+-l\d+/$'))), reason: e['city'] as String);
      final slug = index[e['city']];
      final html = utf8.decode(GZipCodec().decode(File('assets/city_reports/$slug.html.gz').readAsBytesSync()));
      if (page.isEmpty) {
        expect(html, isNot(contains('h-tours')), reason: e['city'] as String);
        expect(html, isNot(contains('getyourguide')), reason: e['city'] as String);
      } else {
        expect(html, contains('https://www.getyourguide.com$page?partner_id=EMZVISH'), reason: e['city'] as String);
      }
    }
  });

  test('no city report links to Klook', () {
    for (final f in Directory('assets/city_reports').listSync().whereType<File>()) {
      if (!f.path.endsWith('.gz')) continue;
      expect(utf8.decode(GZipCodec().decode(f.readAsBytesSync())).toLowerCase(), isNot(contains('klook')), reason: f.path);
    }
  });
}
