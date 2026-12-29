import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/visa_data_model.dart';
import 'package:jidoapp/providers/passport_provider.dart';
import 'package:jidoapp/screens/passport_visa_detail_screen.dart';
import 'package:jidoapp/widgets/visa_destination.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _json(String name) =>
    json.decode(File('assets/$name').readAsStringSync())
        as Map<String, dynamic>;

final _passports = PassportProvider.buildPassports(
    _json('visa_data.json'), _json('territory_rules.json'));
final _notes = VisaNotes.fromJson(_json('visa_notes.json'));

Map<String, DestinationVisaInfo> _rulesFor(String passport) => {
      for (final info in _passports[passport]!.visaRequirements)
        info.destinationIsoA3: info,
    };

final List<Country> _countries = [
  for (final feature in _json('custom.geo.json')['features'] as List)
    Country.fromJson(
      feature as Map<String, dynamic>,
      area: 0,
      avgTemp: 0,
      avgPrecipitation: 0,
      islandCount: 0,
      coastlineLength: 0,
      lakeCount: 0,
      elevationHighest: 0,
      elevationAverage: 0,
      centroidLat: 0,
      northLat: 0,
      southLat: 0,
      capitalLat: 0,
      countryPopularity: 0,
    ),
];

Future<void> _open(WidgetTester tester, String passport, String name) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 820);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: PassportVisaDetailScreen(
      passportName: name,
      allCountries: _countries,
      visaInfoMap: _rulesFor(passport),
      selectedPassportIso: passport,
    ),
  ));
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
  await tester.pump();
}

/// Writes a screenshot when VISA_SHOTS names a folder.
Future<void> _shot(WidgetTester tester, String name) async {
  final folder = Platform.environment['VISA_SHOTS'];
  if (folder == null) return;
  await expectLater(find.byType(MaterialApp),
      matchesGoldenFile(Uri.file('$folder/$name.png', windows: true)));
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final fonts = Platform.environment['VISA_FONTS'];
    if (fonts == null) return;
    for (final (family, file) in const [
      ('Roboto', 'Roboto-Regular.ttf'),
      ('MaterialIcons', 'MaterialIcons-Regular.otf'),
    ]) {
      final bytes = File('$fonts/$file').readAsBytesSync();
      await (FontLoader(family)
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
  });

  test('every passport has a readable rule for every country on the map', () {
    final mapCodes = {
      for (final country in _countries)
        if (country.isoA3 != '-99') country.isoA3,
    };
    for (final passport in _passports.keys) {
      final rules = _rulesFor(passport);
      for (final code in mapCodes) {
        if (code == passport) continue;
        expect(rules[code], isNotNull, reason: '$passport → $code');
        expect(rules[code]!.status, isNot(VisaStatus.unknown),
            reason: '$passport → $code');
      }
    }
  });

  test('current rules are in the data', () {
    String rule(String passport, String destination) =>
        _rulesFor(passport)[destination]!.rawStatus;
    expect(rule('KOR', 'FRA'), 'free:90');
    expect(rule('KOR', 'CHN'), 'free:30');
    expect(rule('KOR', 'GBR'), 'eta:180');
    expect(rule('KOR', 'USA'), 'eta:90');
    expect(rule('KOR', 'CYM'), 'req');
    expect(rule('USA', 'CHN'), 'req');
    expect(rule('USA', 'BRA'), startsWith('evisa'));
    expect(rule('GBR', 'IRL'), 'free:0');
    expect(rule('RUS', 'POL'), 'no');
    expect(rule('IND', 'THA'), 'free:30');
  });

  test('scores and ranks follow the rules', () {
    final korea = _passports['KOR']!, afghanistan = _passports['AFG']!;
    expect(korea.visaFreeCountries, greaterThan(180));
    expect(korea.powerRank, lessThan(10));
    expect(afghanistan.powerRank, greaterThan(korea.powerRank));
    expect(_passports['GUM']!.visaFreeCountries,
        _passports['USA']!.visaFreeCountries);
    expect(_passports['KOS'], isNotNull);
  });

  test('notes appear only for the passports they concern', () {
    expect(_notes.forTrip('MNE', 'TUR', VisaStatus.required), hasLength(1));
    expect(_notes.forTrip('MNE', 'IND', VisaStatus.required), isEmpty);
    expect(_notes.forTrip('FRA', 'KOR', VisaStatus.visaFree), hasLength(1));
    expect(_notes.forTrip('FRA', 'DEU', VisaStatus.visaFree), isEmpty);
  });

  test('a territory passport gets the notes of its issuing country', () {
    expect(PassportProvider.issuerOf('GUM'), 'USA');
    expect(PassportProvider.issuerOf('KOR'), 'KOR');
  });

  test('a tap finds enclaves and small islands', () {
    final destinations = [
      for (final country in _countries)
        VisaDestination(country, null, isHome: false),
    ];
    String? at(double lat, double lng) =>
        visaDestinationAt(destinations, LatLng(lat, lng), 2)?.country.isoA3;
    expect(at(36.5, 128), 'KOR');
    expect(at(-29.5, 28.2), 'LSO');
    expect(at(-20.6, 57), 'MUS');
    expect(at(0, -140), isNull);
  });

  testWidgets('filters, search, map card and list work together',
      (tester) async {
    await _open(tester, 'KOR', 'South Korea');
    expect(tester.takeException(), isNull);
    expect(find.text('Rules checked: 2026-12-24'), findsOneWidget);
    await _shot(tester, '1_map');

    // Tap the map itself.
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    // Zooming out stops where the world still fills the view.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField), 'japan');
    await tester.pump();
    await tester.tap(find.widgetWithText(ListTile, 'Japan'));
    await tester.pump();
    final card = find.byKey(const ValueKey('visa-map-card'));
    expect(find.descendant(of: card, matching: find.text('Japan')),
        findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('90 days')),
        findsOneWidget);
    await _shot(tester, '2_card');

    await tester.tap(find.byKey(const ValueKey('visa-filter-req')));
    await tester.pump();
    expect(card, findsNothing);
    await _shot(tester, '3_filter');

    await tester.tap(find.byIcon(Icons.list_alt_rounded));
    await tester.pump();
    expect(find.text('Algeria'), findsOneWidget);
    expect(find.text('South Africa'), findsNothing);
    await _shot(tester, '4_list');

    await tester.tap(find.text('Algeria'));
    await tester.pumpAndSettle();
    expect(find.text('Apply to an embassy or visa center before travel.'),
        findsOneWidget);
    await _shot(tester, '5_sheet');
    expect(tester.takeException(), isNull);
  });
}
