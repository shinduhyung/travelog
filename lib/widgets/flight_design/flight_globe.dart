// lib/widgets/flight_design/flight_globe.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';

/// The routes on a globe that turns when dragged sideways.
class FlightGlobe extends StatefulWidget {
  const FlightGlobe({
    super.key,
    required this.countries,
    required this.routes,
    required this.routeColor,
    required this.background,
    required this.size,
    this.centre,
  });

  final List<Country> countries;
  final List<(Airport, Airport)> routes;
  final Color routeColor, background;
  final double size;

  /// Where the globe first faces, usually the hub.
  final Airport? centre;

  @override
  State<FlightGlobe> createState() => _FlightGlobeState();
}

class _FlightGlobeState extends State<FlightGlobe> {
  double? _lon;

  @override
  Widget build(BuildContext context) {
    final lon = _lon ?? widget.centre?.longitude ?? 100;
    final lat = (widget.centre?.latitude ?? 25).clamp(-35.0, 35.0);
    return GestureDetector(
      // Sideways turns the globe; up and down still scrolls the page.
      onHorizontalDragUpdate: (d) =>
          setState(() => _lon = lon - d.delta.dx * .5),
      child: ColoredBox(
        color: widget.background,
        child: SizedBox(
          height: widget.size,
          child: Center(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.square(widget.size),
                painter: _GlobePainter(
                  countries: widget.countries,
                  routes: widget.routes,
                  color: widget.routeColor,
                  lat: lat.toDouble(),
                  lon: lon.toDouble(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlobePainter extends CustomPainter {
  _GlobePainter({
    required this.countries,
    required this.routes,
    required this.color,
    required this.lat,
    required this.lon,
  }) : signature = routes.map((r) => '${r.$1.iataCode}${r.$2.iataCode}').join();

  final List<Country> countries;
  final List<(Airport, Airport)> routes;
  final Color color;
  final double lat, lon;
  final String signature;

  static double _rad(double d) => d * math.pi / 180;

  /// Unit-sphere position: x right, y up, z toward the viewer.
  (double, double, double) _project(double la, double lo) {
    final p = _rad(la), l = _rad(lo - lon), c = _rad(lat);
    return (
      math.cos(p) * math.sin(l),
      math.cos(c) * math.sin(p) - math.sin(c) * math.cos(p) * math.cos(l),
      math.sin(c) * math.sin(p) + math.cos(c) * math.cos(p) * math.cos(l),
    );
  }

  (double, double, double) _vector(Airport a) {
    final la = _rad(a.latitude), lo = _rad(a.longitude);
    return (
      math.cos(la) * math.cos(lo),
      math.cos(la) * math.sin(lo),
      math.sin(la),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 14;
    final o = size.center(Offset.zero);
    canvas.drawCircle(o, r + 12, Paint()..color = const Color(0x2E7FC8FF));
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.4),
          colors: [Color(0xFF6EC3FF), Color(0xFF1B4FB8)],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );

    final land = Path();
    for (final country in countries) {
      for (final polygon in country.polygonsData) {
        final ring = polygon.first;
        if (ring.length < 3) continue;
        final points = <Offset>[];
        var visible = 0;
        for (final point in ring) {
          var (x, y, z) = _project(point.latitude, point.longitude);
          if (z >= 0) {
            visible++;
          } else {
            // Behind the globe: hold the point on the rim.
            final k = math.sqrt(x * x + y * y);
            if (k > 0) {
              x /= k;
              y /= k;
            }
          }
          points.add(o + Offset(x * r, -y * r));
        }
        if (visible >= 3) land.addPolygon(points, true);
      }
    }
    canvas.drawPath(land, Paint()..color = const Color(0xFFBFE8B0));
    canvas.drawPath(
      land,
      Paint()
        ..color = const Color(0xFF7BB877)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6,
    );

    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final (from, to) in routes) {
      final a = _vector(from), b = _vector(to);
      final angle = math.acos(
        (a.$1 * b.$1 + a.$2 * b.$2 + a.$3 * b.$3).clamp(-1.0, 1.0),
      );
      if (angle < .001) continue;
      final path = Path();
      var drawing = false;
      for (var i = 0; i <= 40; i++) {
        final f = i / 40;
        final p = math.sin((1 - f) * angle) / math.sin(angle);
        final q = math.sin(f * angle) / math.sin(angle);
        final x = p * a.$1 + q * b.$1;
        final y = p * a.$2 + q * b.$2;
        final z = p * a.$3 + q * b.$3;
        final (px, py, pz) = _project(
          math.atan2(z, math.sqrt(x * x + y * y)) * 180 / math.pi,
          math.atan2(y, x) * 180 / math.pi,
        );
        // Flights arc a little above the ground.
        final lift = 1 + math.sin(math.pi * f) * angle * .06;
        final at = o + Offset(px * r * lift, -py * r * lift);
        if (pz < 0) {
          drawing = false;
        } else if (drawing) {
          path.lineTo(at.dx, at.dy);
        } else {
          path.moveTo(at.dx, at.dy);
          drawing = true;
        }
      }
      canvas.drawPath(path, line);
      for (final airport in [from, to]) {
        final (x, y, z) = _project(airport.latitude, airport.longitude);
        if (z > 0) {
          canvas.drawCircle(
            o + Offset(x * r, -y * r),
            3,
            Paint()..color = Colors.white,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_GlobePainter old) =>
      old.lat != lat ||
      old.lon != lon ||
      old.color != color ||
      old.signature != signature ||
      old.countries != countries;
}
