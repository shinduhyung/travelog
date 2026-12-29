import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/flight_plus/stamp_book.dart';
import 'package:jidoapp/flight_plus/stamps_card.dart';
import 'package:jidoapp/models/airport_model.dart';

import 'flight_plus_fakes.dart';

/// Every stamp is printed once: a design with a mistake in it throws. With
/// FLIGHT_SHOTS and STAMPS=XX,YY only those are drawn, larger.
void main() {
  setUpAll(() async {
    await loadFonts();
    for (final (family, file) in [('cjk', 'malgun.ttf'), ('han', 'msyh.ttc'), ('wide', 'arial.ttf'), ('any', 'seguisym.ttf'), ('indic', 'Nirmala.ttc'), ('asia', 'LeelawUI.ttf'), ('ethi', 'ebrima.ttf'), ('mm', 'mmrtext.ttf')]) {
      final f = File('C:/Windows/Fonts/$file');
      if (!f.existsSync()) continue;
      final bytes = f.readAsBytesSync();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  testWidgets('every stamp in the book prints', (tester) async {
    final ports = <String, Airport>{};
    final most = <String, int>{};
    for (final a in jsonDecode(File('assets/airports.json').readAsStringSync()).values as Iterable) {
      final airport = Airport.fromJson(a as Map<String, dynamic>);
      final n = (a['city'] ?? '').toString().length;
      if (!most.containsKey(airport.country) || (n > 0 && n < most[airport.country]!)) {
        most[airport.country] = n;
        ports[airport.country] = airport;
      }
    }
    final names = {
      for (final f in jsonDecode(File('assets/custom.geo.json').readAsStringSync())['features'] as List)
        '${f['properties']['iso_a2_eh'] ?? f['properties']['iso_a2']}': '${f['properties']['name']}',
    };
    final only = Platform.environment['STAMPS']?.split(',');
    final codes = only ?? (stampBook.keys.toList()..sort());
    final columns = only == null ? 10 : 6, w = only == null ? 190.0 : 300.0;
    final size = Size(columns * w, (codes.length / columns).ceil() * w * .84);
    phone(tester, size);
    await tester.pumpWidget(
      deckApp(
        Material(
          color: Colors.white,
          child: Builder(
            builder: (context) {
              final base = DefaultTextStyle.of(context).style.copyWith(
                fontFamilyFallback: ['cjk', 'han', 'wide', 'any', 'indic', 'asia', 'ethi', 'mm'],
              );
              return Wrap(
                children: [
                  for (final c in codes)
                    SizedBox(
                      width: w,
                      height: w * .84,
                      child: Column(
                        children: [
                          Text('$c ${names[c] ?? ''}', maxLines: 1, style: const TextStyle(fontSize: 11, height: 1.2)),
                          Expanded(
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: StampPainter(
                                (
                                  airport: ports[c] ?? Airport.fromJson({'iata': '${c}X', 'name': c, 'country': c, 'city': 'Capital'}),
                                  day: DateTime(2025, 1 + c.codeUnitAt(0) % 12, 1 + c.codeUnitAt(1) % 28),
                                  visits: 1,
                                ),
                                names[c] ?? c,
                                base,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(math.max(1, codes.length), greaterThan(only == null ? 60 : 0));
    await shot(tester, only == null ? 'stamps_all' : 'stamps_some');
  });
}
