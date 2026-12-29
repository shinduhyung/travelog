// 지구 반대편 여행: 카메라가 바다 한가운데 멈추지 않고 여행지까지 따라가는지 본다.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_globe_map.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_pace.dart';
import 'package:jidoapp/trips/trip_pin_style.dart';
import 'package:jidoapp/trips/trip_pins.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _size = Size(390, 844);
const _padding = EdgeInsets.fromLTRB(64, 135, 64, 304);

TripStop _stop(String name, double lat, double lon, [int nights = 3]) =>
    TripStop(name: name, iso: 'PE', point: LatLng(lat, lon), arrival: DateTime(2025, 1, 1), departure: DateTime(2025, 1, 1 + nights));

final _seoul = _stop('Seoul', 37.46, 126.44), _lima = _stop('Lima', -12.05, -77.04), _cusco = _stop('Cusco', -13.5, -71.97);
final _rio = _stop('Rio de Janeiro', -22.9, -43.2), _buenos = _stop('Buenos Aires', -34.6, -58.4), _paris = _stop('Paris', 48.86, 2.35);
final _tokyo = _stop('Tokyo', 35.68, 139.7), _la = _stop('Los Angeles', 34.05, -118.24);
final _key = GlobalKey();

/// Whether [p] can be seen now where nothing covers the map.
bool _sees(WidgetTester tester, LatLng p) {
  final context = tester.element(find.byType(TripPins));
  final free = Rect.fromLTRB(0, 60, _size.width, _size.height - 200);
  if (GlobeCamera.maybeOf(context) case final globe?) {
    final (at, z) = globe.place(p);
    return z > .2 && free.contains(at);
  }
  final camera = MapCamera.of(context);
  return [-360, 0, 360].any((turn) => free.contains(onScreen(camera, LatLng(p.latitude, p.longitude + turn))));
}

Future<void> _shot(WidgetTester tester, String name) async {
  final folder = Platform.environment['TRIP_SHOTS'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final image = await (_key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
    File('$folder/far_$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final style in [if (Platform.environment['FAR'] != 'globe') TripMapStyle.countries, if (Platform.environment['FAR'] != 'flat') TripMapStyle.globeDay]) {
    for (final (name, stops) in [
      ('one', [_lima]),
      ('two', [_lima, _cusco]),
      ('round', [_lima, _rio, _buenos]),
      ('chile', [_buenos]),
      ('world', [_paris, _lima, _cusco]),
      ('own', [_seoul, _lima, _cusco]),
      ('around', [_paris, _tokyo, _la, _paris]),
    ]) {
      testWidgets('${style.name}: $name', (tester) async {
        tester.view
          ..physicalSize = _size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final before = TripMapStyle.chosen.value;
        TripMapStyle.chosen.value = style;
        addTearDown(() => TripMapStyle.chosen.value = before);
        final flight = TripLegKind.flight.icon;
        final ends = name == 'own' ? TripEnds.none : TripEnds(from: _seoul, to: _seoul, fromRide: flight, toRide: flight);
        await tester.pumpWidget(RepaintBoundary(
          key: _key,
          child: MaterialApp(home: Scaffold(body: TripMap(stops: stops, ends: ends, animate: true, padding: _padding, credit: false))),
        ));
        final all = ends.around(stops), pace = TripPace(all, ends.rides(stops, const []), back: ends.to != null);
        var now = 0;
        final lost = <String>[];
        for (var ms = 0; ms <= pace.total + 2600; ms += 200) {
          await tester.pump(Duration(milliseconds: ms == 0 ? 0 : 200));
          now = ms;
          final way = pace.way(now / pace.total), at = way.round().clamp(0, all.length - 1);
          final seen = all.where((s) => _sees(tester, s.point!)).map((s) => s.name).toSet();
          // At rest the stop itself, on the way at least one end of it.
          final near = (way - at).abs() < .02 ? [all[at]] : [all[way.floor()], all[way.ceil()]];
          // Halfway around the globe both ends are behind it: the plane is not.
          if (style.globe && (way - way.floor() - .5).abs() < .2) continue;
          if (now < pace.total && !near.any((s) => seen.contains(s.name))) lost.add('${way.toStringAsFixed(2)} ${near.map((s) => s.name)}');
          if (now % 1400 == 0) await _shot(tester, '${style.name}_${name}_${(now ~/ 100).toString().padLeft(3, '0')}');
        }
        debugPrint('${style.name} $name lost: ${lost.length} ${lost.take(4)}');
        expect(lost, isEmpty);
        // It comes to rest on the trip.
        expect(_sees(tester, stops.last.point!), isTrue, reason: 'ends away from the trip');
      });
    }
  }

  // 인천-동남아: 귀국 비행기가 뜰 때부터 내린 뒤까지 화면 안에 있어야 한다.
  final hanoi = _stop('Hanoi', 21.03, 105.85), saigon = _stop('Ho Chi Minh City', 10.82, 106.63);
  for (final style in [TripMapStyle.countries, TripMapStyle.globeDay]) {
    for (final (name, stops) in [('one', [saigon]), ('two', [hanoi, saigon]), ('japan', [_stop('Osaka', 34.69, 135.5), _tokyo])]) {
      for (final speed in [1.0, 1.6]) {
        testWidgets('${style.name}: the flight home of $name shows to its end at $speed', (tester) async {
          tester.view
            ..physicalSize = _size
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final before = TripMapStyle.chosen.value, was = TripPlayback.speed.value;
          TripMapStyle.chosen.value = style;
          TripPlayback.speed.value = speed;
          addTearDown(() {
            TripMapStyle.chosen.value = before;
            TripPlayback.speed.value = was;
          });
          final flight = TripLegKind.flight.icon;
          final ends = TripEnds(from: _seoul, to: _seoul, fromRide: flight, toRide: flight);
          await tester.pumpWidget(MaterialApp(home: Scaffold(body: TripMap(stops: stops, ends: ends, animate: true, padding: _padding, credit: false))));
          final all = ends.around(stops), pace = TripPace(all, ends.rides(stops, const []), back: true);
          final length = TripPlayback.ms(pace.total), lost = <String>[];
          var landed = 0, flown = 0;
          for (var ms = 50; ms < length - 50; ms += 50) {
            await tester.pump(const Duration(milliseconds: 50));
            final way = pace.way(ms / length) - (all.length - 2);
            if (way <= 0) continue;
            if (way < 1) {
              flown += 50;
              final plane = find.byIcon(flight).evaluate();
              if (way > .06 && way < .94 && plane.isEmpty) lost.add('no plane at $way');
              for (final e in plane) {
                final at = tester.getCenter(find.byWidget(e.widget));
                if (!const Rect.fromLTRB(0, 0, 390, 844).contains(at)) lost.add('$at at $way');
              }
            } else {
              landed += 50;
              if (!_sees(tester, _seoul.point!)) lost.add('home at ${way.toStringAsFixed(2)}');
            }
          }
          debugPrint('${style.name} $name $speed: flown $flown landed $landed lost ${lost.length} ${lost.take(3)}');
          expect(lost, isEmpty);
          expect(flown, greaterThan(900));
          expect(landed, greaterThan(600));
        });
      }
    }
  }
}
