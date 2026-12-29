import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/services/affiliate_click.dart';
import 'package:jidoapp/widgets/affiliate_seen.dart';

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
    expect(seen.single.keys.toSet(), {'city', 'partner', 'source', 'link', 'platform', 'day'});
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

  test('firestore.rules accepts every partner, screen and field the app sends', () {
    final rules = File('firestore.rules').readAsStringSync().replaceAll('\r\n', '\n');
    void check(String collection, List<String> fields, Map<String, List<String>> values) {
      final from = rules.indexOf('match /$collection/');
      final block = rules.substring(from, rules.indexOf('\n    }', from));
      for (final f in fields) {
        expect(block, contains("'$f'"), reason: collection);
      }
      for (final e in values.entries) {
        final shape = RegExp("data\\.${e.key}\\.matches\\('([^']+)'\\)").firstMatch(block)!.group(1)!;
        for (final v in e.value) {
          expect(v, matches(RegExp(shape)), reason: '$collection.${e.key}');
        }
      }
    }

    const screens = ['city_report', 'city_travel_modal'];
    check('affiliate_clicks', ['city', 'partner', 'source', 'link', 'platform', 'day', 'createdAt'], {
      'partner': ['airalo', 'omio', 'getyourguide', 'trip_com', 'hotels_com', 'vrbo', 'bounce'],
      'source': screens,
    });
    check('affiliate_views', ['city', 'source', 'links', 'platform', 'day', 'createdAt'], {'source': screens});
  });

  test('a link has the same short name when seen and when tapped', () {
    String? k(String u) => AffiliateClick.linkKey(Uri.parse(u));
    expect(k('https://www.getyourguide.com/athens-l91/acropolis-tour-t181448/?partner_id=X&mkt_cmp=true'), 'getyourguide|t181448');
    expect(k('https://airalo.pxf.io/c/1/2/3?u=https%3A%2F%2Fwww.airalo.com%2Fgreece-esim%2Fplan-5gb%3Fcurrency%3DUSD'), 'airalo|plan-5gb');
    expect(k('https://www.hotels.com/affiliate?landingPage=https%3A%2F%2Fwww.hotels.com%2FHotel-Search%3Fdestination%3DGrand%2520Hyatt%2520Athens&camref=1'), 'hotels_com|Grand Hyatt Athens');
    expect(k('https://www.trip.com/flights/showfarefirst?dcity=sel'), 'trip_com|flights');
    expect(k('https://go.bounce.com/X'), 'bounce|storage');
    expect(k('https://en.wikivoyage.org/wiki/Athens'), isNull);
  });

  testWidgets('a visit counts each link once, after a second on screen', (tester) async {
    final sent = <Map<String, Object>>[];
    AffiliateViews.debugSink = sent.add;
    addTearDown(() => AffiliateViews.debugSink = null);
    const gyg = 'https://www.getyourguide.com/athens-l91/a-t1/?x=1';
    await tester.pumpWidget(MaterialApp(
      home: AffiliateSeenScope(
        city: 'Athens',
        source: 'test',
        child: ListView(children: const [
          AffiliateSeen(url: gyg, child: SizedBox(height: 100)),
          AffiliateSeen(url: gyg, child: SizedBox(height: 100)),
          SizedBox(height: 550),
          AffiliateSeen(url: 'https://go.bounce.com/X', child: SizedBox(height: 100)),
        ]),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 900));
    expect(sent, isEmpty);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(sent.single['links'], ['getyourguide|t1']); // Bounce is below the screen.
    expect(sent.single.keys.toSet(), {'city', 'source', 'links', 'platform', 'day'});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pumpWidget(const SizedBox());
    expect(sent, hasLength(2));
    expect(sent.last['links'], ['bounce|storage']);
  });
}
