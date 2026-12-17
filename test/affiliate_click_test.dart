import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/services/affiliate_click.dart';

void main() {
  tearDown(() => AffiliateClick.debugSink = null);

  test('matches partner domains and nothing that only looks like one', () {
    String? p(String u) => AffiliateClick.partnerOf(Uri.parse(u));
    expect(p('https://airalo.pxf.io/c/1/2/3?u=x'), 'airalo');
    expect(p('https://omio.sjv.io/c/1/2/3'), 'omio');
    expect(p('https://www.getyourguide.com/paris-l16/?partner_id=X'), 'getyourguide');
    expect(p('https://www.trip.com/flights/'), 'trip_com');
    expect(p('https://www.hotels.com/affiliate?landingPage=x'), 'hotels_com');
    expect(p('https://www.vrbo.com/affiliate'), 'vrbo');
    expect(p('https://go.bounce.com/X'), 'bounce');
    expect(p('https://www.helsingintuomiokirkko.fi/'), isNull);
    expect(p('https://notomio.com/'), isNull);
    expect(p('https://www.google.com/maps?q=trip.com'), isNull);
    expect(p('mailto:a@trip.com'), isNull);
  });

  test('records city, partner and screen, and no identifier', () async {
    final seen = <Map<String, Object>>[];
    AffiliateClick.debugSink = seen.add;
    AffiliateClick.log(Uri.parse('https://go.bounce.com/X'), city: 'Paris', source: 'city_report');
    AffiliateClick.log(Uri.parse('https://example.com/'), city: 'Paris', source: 'city_report');
    await Future<void>.delayed(Duration.zero);
    expect(seen, hasLength(1));
    expect(seen.single.keys.toSet(), {'city', 'partner', 'source', 'platform', 'day'});
    expect(seen.single['city'], 'Paris');
    expect(seen.single['partner'], 'bounce');
  });

  test('a failing recorder never reaches the caller', () async {
    AffiliateClick.debugSink = (_) => throw StateError('offline');
    AffiliateClick.log(Uri.parse('https://www.trip.com/'), city: 'Seoul', source: 'city_report');
    await Future<void>.delayed(Duration.zero);
  });

  test('the day is the Korean calendar day', () {
    expect(AffiliateClick.dayOf(DateTime.utc(2026, 12, 14, 14, 59)), '2026-12-14');
    expect(AffiliateClick.dayOf(DateTime.utc(2026, 12, 14, 15)), '2026-12-15');
  });

  test('firestore.rules accepts every partner and field the app sends', () {
    final rules = File('firestore.rules').readAsStringSync();
    final block = rules.substring(rules.indexOf('match /affiliate_clicks/'));
    for (final v in ['airalo', 'omio', 'getyourguide', 'trip_com', 'hotels_com', 'vrbo', 'bounce',
        'city', 'partner', 'source', 'platform', 'day', 'createdAt']) {
      expect(block, contains("'$v'"));
    }
  });
}
