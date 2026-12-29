import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/calendar/calendar_month.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/services/photo_backup.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_landmarks.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:flutter_map/flutter_map.dart' show TileCoordinates, TileLayer, TileProvider;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';

class _Url extends AssetImage {
  const _Url(super.assetName);
}

class _NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}

String _what(ImageProvider i) => i is FileImage
    ? 'photo'
    : Uri.decodeFull((i as _Url).assetName).split('/o/').last.split('?').first;

void main() {
  setUp(() => TripArt.debugProvider = _Url.new);
  tearDown(() => TripArt.debugProvider = null);

  test('the painting of a city is not shown for its namesakes abroad', () {
    expect(cityPhotoFileOf('Los Angeles', 'US'), 'los_angeles');
    expect(cityPhotoFileOf('Los Ángeles', 'CL'), isNull);
    expect(cityPhotoFileOf('London', 'CA'), isNull);
    expect(cityPhotoFileOf('London'), 'london');
    expect(cityPhotoFileOf('Hyderabad', 'PK'), isNull);
    expect(cityPhotoFileOf('Hyderābād', 'IN'), 'hyderabad');
    expect(cityPhotoFileOf('Dhāka', 'IN'), isNull);
    expect(cityPhotoFileOf('San José', 'CR'), 'san_jose_cr');
    expect(cityPhotoFileOf('San Jose', 'US'), 'san_jose');
    expect(cityPhotoFileOf('Sevilla', 'ES'), 'seville');
    expect(cityPhotoFileOf('Kyoto', 'JP'), 'kyoto');
  });

  test('pins start with the painting, stops with the photo', () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final photo = File('${dir.path}/a.jpg')..writeAsBytesSync([1]);
    final note = TripStopNote(photos: [photo.path]);
    const paris = TripStop(name: 'Paris', iso: 'FR', point: LatLng(48.86, 2.35));
    expect(TripArt.pin(paris, note).map(_what), ['thumb_ranked_cities/paris.jpg.jpg', 'photo']);
    expect(TripArt.stop(paris, note: note).map(_what), ['photo', 'ranked_cities/paris.jpg.jpg']);
    final own = File('${dir.path}/b.jpg')..writeAsBytesSync([1]);
    final chosen = TripStopNote.fromMap(TripStopNote(photos: [photo.path], cover: own.path).toMap());
    for (final all in [TripArt.pin(paris, chosen), TripArt.stop(paris, note: chosen)]) {
      expect((all.first as FileImage).file.path, own.path);
    }
    expect(const TripStopNote(cover: 'x').isEmpty, isFalse);
    expect(TripStopNote.fromMap(const {'cover': '/gone.jpg'}).cover, '/gone.jpg');
    expect(TripArt.pin(paris, const TripStopNote(cover: '/gone.jpg')).map(_what).first, 'thumb_ranked_cities/paris.jpg.jpg');
    const texas = TripStop(name: 'Paris', iso: 'US', point: LatLng(33.66, -95.55));
    expect(TripArt.pin(texas, note).map(_what), ['photo']);
  });

  test('the calendar shows the same landmark picture as the trip logs', () {
    final louvre = Landmark.fromJson({
      'name': 'Louvre Museum', 'city': 'Paris', 'countriesIsoA3': ['FRA'], 'latitude': 48.861, 'longitude': 2.336,
    });
    expect(placeArt(louvre).map(_what).first, 'new_countrydex/fra_louvre_museum.webp');
    expect(placeArt(louvre, thumb: true).map(_what).first, 'thumb_new_countrydex/fra_louvre_museum.webp');
    expect(placeArt(louvre, thumb: true).map(_what).where((s) => s.startsWith('countrydex')), isEmpty);
  });

  test('no satellite picture stands in for a city', () {
    const town = TripStop(name: 'Bakersfield', iso: 'US', point: LatLng(35.37, -119.02));
    expect(TripArt.stop(town).map(_what), ['ranked_cities/bakersfield.jpg.jpg']);
    expect(TripArt.pin(town).map(_what), ['thumb_ranked_cities/bakersfield.jpg.jpg']);
    // Its only painting is of a namesake: nothing at all.
    const abroad = TripStop(name: 'London', iso: 'CA', point: LatLng(42.98, -81.25));
    expect(TripArt.stop(abroad), isEmpty);
    final entry = TripLogEntry(id: 'a', title: 'a', content: '', date: DateTime(2026));
    expect(TripArt.trip(entry, const TripFacts(start: null, end: null, flags: [], stops: [abroad], km: 0)).single.flag, 'CA');
  });

  test('a sight stands in for a city without a painting', () {
    Landmark sight(String name, double lat, double lon, List<String> attributes) => Landmark.fromJson({
      'name': name, 'latitude': lat, 'longitude': lon, 'countriesIsoA3': ['ITA'], 'city': 'Bologna', 'attributes': attributes,
    });
    TripLandmarks.source = [
      sight('Pizza', 44.494, 11.343, ['Restaurant']),
      sight('Far', 44.9, 11.343, ['Museum']),
      sight('Tower', 44.496, 11.35, ['Tower']),
      sight('Square', 44.49, 11.34, ['Old Town'])..localRanks['ITA'] = 9,
    ];
    addTearDown(() => TripLandmarks.source = const []);
    const bologna = LatLng(44.494, 11.343);
    expect(TripLandmarks.near(bologna).map((l) => l.name), ['Square', 'Tower']);
    expect(TripLandmarks.near(bologna, iso3: 'FRA'), isEmpty);
    expect(TripArt.sights(const TripStop(name: 'Bologna', iso: 'IT', point: bologna)).map(_what).first, 'new_countrydex/ita_square.webp');
  });

  testWidgets('a city without any picture shows its flag', (tester) async {
    for (final size in [const Size(60, 74), const Size(300, 600), const Size(400, 100)]) {
      await tester.pumpWidget(MaterialApp(home: Center(child: SizedBox.fromSize(size: size, child: const ArtImage([], flag: 'IT')))));
      expect(find.byType(TripFlagCover), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  test('the map look is kept on the phone', () async {
    SharedPreferences.setMockInitialValues({});
    expect(TripMapStyle.chosen.value, TripMapStyle.countries);
    expect(TripMapStyle.values.first, TripMapStyle.countries);
    expect([for (final s in TripMapStyle.values) s.globe], [...List.filled(7, false), true, true, true]);
    await TripMapStyle.choose(TripMapStyle.paper);
    expect((await SharedPreferences.getInstance()).getString('trip_map_style'), 'paper');
    await TripMapStyle.choose(TripMapStyle.sunset);
    for (final s in TripMapStyle.values) {
      expect(File(s.preview).existsSync(), isTrue, reason: s.preview);
      expect(s.url == null, s.credit.isEmpty);
    }
  });

  testWidgets('every map look draws, also over the date line', (tester) async {
    SharedPreferences.setMockInitialValues({});
    TripTiles.debugProvider = _NoTiles.new;
    addTearDown(() => TripTiles.debugProvider = null);
    const stops = [
      TripStop(name: 'Tokyo', iso: 'JP', point: LatLng(35.7, 139.7)),
      TripStop(name: 'Honolulu', iso: 'US', point: LatLng(21.3, -157.8)),
    ];
    for (final s in TripMapStyle.values) {
      TripMapStyle.chosen.value = s;
      await tester.pumpWidget(MaterialApp(home: TripMap(key: ValueKey(s), stops: stops)));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: s.name);
    }
    TripMapStyle.chosen.value = TripMapStyle.sunset;
  });

  test('photos are found in records however these are written', () {
    expect(
      PhotoBackup.namesIn({
        'a': '[{"photos":["/data/user/0/com.ahnlee.jidoapp/app_flutter/visit_photos/1735.jpg"]}]',
        'b': ['/var/mobile/X/Documents/visit_photos/99.HEIC', '/tmp/other/5.jpg', 'note about visit_photos'],
      }),
      {'1735.jpg', '99.HEIC'},
    );
  });
}
