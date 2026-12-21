import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/widgets/bordered_polygon_layer.dart';
import 'package:jidoapp/widgets/map_border_style.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('default keeps the original look', () async {
    SharedPreferences.setMockInitialValues({});
    final style = MapBorderStyle.read(await SharedPreferences.getInstance());
    expect(style.countryWidth(white: false), 0.5);
    expect(style.regionWidth(white: false), 0.2);
    expect(style.color(white: false), Colors.black26);
    expect(style.color(white: true).opacity, closeTo(0.7, 0.01));
  });

  test('slider ends: no borders, then much thicker and darker', () async {
    SharedPreferences.setMockInitialValues({MapBorderStyle.prefKey: 0.0});
    final none = MapBorderStyle.read(await SharedPreferences.getInstance());
    expect(none.countryWidth(white: false), 0);
    expect(none.regionWidth(white: false), 0);

    const thick = MapBorderStyle(MapBorderStyle.max);
    expect(thick.countryWidth(white: false), 3);
    expect(thick.regionWidth(white: false), closeTo(1.2, 1e-9));
    expect(thick.countryWidth(white: true), 1.5);
    expect(thick.color(white: false).opacity, greaterThan(0.8));
  });

  testWidgets('a map on screen follows the slider', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final polygons = [
      Polygon(
        points: const [LatLng(0, 0), LatLng(0, 9), LatLng(9, 9)],
        borderColor: Colors.white.withValues(alpha: 0.2),
        borderStrokeWidth: 0.5,
        isFilled: true,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: FlutterMap(
          options: const MapOptions(),
          children: [BorderedPolygonLayer(polygons: polygons)],
        ),
      ),
    );
    await tester.pumpAndSettle();
    Polygon shown() =>
        tester.widget<PolygonLayer>(find.byType(PolygonLayer)).polygons.single;
    expect(shown(), same(polygons.single));

    await MapBorderStyle.save(MapBorderStyle.max);
    await tester.pump();
    expect(shown().borderStrokeWidth, 1.5); // light borders stop at 3x
    expect(shown().borderColor.a, closeTo(1, 1e-6));

    await MapBorderStyle.save(0);
    await tester.pump();
    expect(shown().borderStrokeWidth, 0);
    await MapBorderStyle.save(MapBorderStyle.standard);
  });
}
