import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/data/airalo_country_pages.dart';

/// Every affiliate link in the bundled city guides must open the thing it names.
void main() {
  final index = (json.decode(File('assets/city_reports/index.json').readAsStringSync()) as Map).cast<String, String>();
  final pages = {
    for (final e in index.entries)
      e.key: utf8.decode(gzip.decode(File('assets/city_reports/${e.value}.html.gz').readAsBytesSync())),
  };
  final bounce = (json.decode(File('assets/bounce_city_pages.json').readAsStringSync()) as Map).cast<String, String>();

  test('Airalo links go to real airalo.com pages, for plans on sale', () {
    final live = json.decode(File('tool/city_travel/airalo/live_packages.json').readAsStringSync()) as Map;
    final onSale = {
      for (final c in live.values)
        for (final p in c['packages'] as List) p['url'] as String,
    };
    final countries = airaloCountryPages.values.toSet();
    final link = RegExp(r'https://airalo\.pxf\.io/[^"&\s<>]+');
    for (final e in pages.entries) {
      final links = link.allMatches(e.value).map((m) => m.group(0)!).toSet();
      for (final l in links) {
        final target = Uri.parse(Uri.parse(l).queryParameters['u']!);
        expect(target.host, 'www.airalo.com', reason: '${e.key}: $l');
        if (target.pathSegments.length > 1) {
          expect(onSale, contains(l), reason: e.key);
        } else {
          expect(countries, contains(target.path.substring(1).replaceAll(RegExp(r'-esim$'), '')), reason: '${e.key}: $l');
        }
      }
      final sold = e.key != 'Moscow' && e.key != 'St. Petersburg';
      expect(links.length, sold ? greaterThan(3) : 0, reason: e.key);
      expect(e.value.contains('h-esim'), sold, reason: e.key);
    }
  });

  test('GetYourGuide tour links open the tour on phones', () {
    final tour = RegExp(r'''getyourguide\.com/[^"'\s<>\\]*-t\d+/[^"'\s<>\\]*''');
    final sources = {...pages, 'city_tour_links.json': File('assets/city_tour_links.json').readAsStringSync()};
    var n = 0;
    for (final e in sources.entries) {
      for (final m in tour.allMatches(e.value)) {
        n++;
        final q = Uri.parse('https://www.${m.group(0)!.replaceAll('&amp;', '&')}').queryParameters;
        expect(q['partner_id'], 'EMZVISH', reason: '${e.key}: ${m.group(0)}');
        expect(q['mkt_cmp'], 'true', reason: '${e.key}: ${m.group(0)}');
      }
      expect(e.value, isNot(contains('getyourguide.com/s/')), reason: e.key);
    }
    expect(n, greaterThan(2000));
  });

  test('Bounce links open the city where Bounce has one', () {
    expect(bounce.length, greaterThan(120));
    expect(bounce.containsKey('San José'), isFalse); // Bounce's san-jose is in California
    for (final e in pages.entries) {
      final slug = bounce[e.key];
      expect(e.value, contains(slug == null ? 'https://go.bounce.com/TRAVELOG999083578969' : 'https://bounce.com/luggage-storage/$slug?ref=TRAVELOG999083578969'), reason: e.key);
      if (slug != null) expect(e.value, isNot(contains('go.bounce.com')), reason: e.key);
    }
  });

  test('city page addresses are on our own site', () {
    final urls = json.decode(File('assets/city_trip_pages.json').readAsStringSync()) as Map;
    for (final e in index.entries) {
      expect(urls[e.key], 'https://travelogapp.uk/city/${e.value}');
    }
    for (final e in pages.entries) {
      expect(e.value, isNot(contains('claude.ai/artifact')), reason: e.key);
    }
  });
}
