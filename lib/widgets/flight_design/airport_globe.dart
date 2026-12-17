// lib/widgets/flight_design/airport_globe.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/models/country_model.dart';

/// One airport on the globe.
typedef GlobeDot = ({double lat, double lon, Color color, bool hub});

/// Visited airports as dots on a light globe that turns when dragged sideways.
class AirportGlobe extends StatefulWidget {
  const AirportGlobe({
    super.key,
    required this.countries,
    required this.dots,
    required this.size,
    this.centre,
  });

  final List<Country> countries;
  final List<GlobeDot> dots;
  final double size;

  /// Where the globe first faces, usually the hub.
  final (double, double)? centre;

  @override
  State<AirportGlobe> createState() => _AirportGlobeState();
}

class _AirportGlobeState extends State<AirportGlobe> {
  double? _lon;

  @override
  Widget build(BuildContext context) {
    final lon = _lon ?? widget.centre?.$2 ?? 100;
    final lat = (widget.centre?.$1 ?? 25).clamp(-35.0, 35.0);
    return GestureDetector(
      // Sideways turns the globe; up and down still scrolls the page.
      onHorizontalDragUpdate: (d) =>
          setState(() => _lon = lon - d.delta.dx * .5),
      child: SizedBox(
        height: widget.size,
        width: double.infinity,
        child: Center(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _AirportGlobePainter(
                countries: widget.countries,
                dots: widget.dots,
                lat: lat.toDouble(),
                lon: lon.toDouble(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AirportGlobePainter extends CustomPainter {
  _AirportGlobePainter({
    required this.countries,
    required this.dots,
    required this.lat,
    required this.lon,
  });

  final List<Country> countries;
  final List<GlobeDot> dots;
  final double lat, lon;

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

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 8;
    final o = size.center(Offset.zero);
    canvas.drawCircle(o, r, Paint()..color = const Color(0xFFCFE6FA));

    final graticule = Path();
    void trace(Iterable<(double, double)> points) {
      var drawing = false;
      for (final (la, lo) in points) {
        final (x, y, z) = _project(la, lo);
        final at = o + Offset(x * r, -y * r);
        if (z < 0) {
          drawing = false;
        } else if (drawing) {
          graticule.lineTo(at.dx, at.dy);
        } else {
          graticule.moveTo(at.dx, at.dy);
          drawing = true;
        }
      }
    }

    for (var lo = -180; lo < 180; lo += 30) {
      trace([for (var la = -90; la <= 90; la += 5) (la * 1.0, lo * 1.0)]);
    }
    for (var la = -60; la <= 60; la += 30) {
      trace([for (var lo = -180; lo <= 180; lo += 5) (la * 1.0, lo * 1.0)]);
    }
    canvas.drawPath(
      graticule,
      Paint()
        ..color = Colors.white.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );

    final land = Path();
    for (final country in countries) {
      for (final polygon in country.polygonsData) {
        final points = <Offset>[];
        var visible = 0;
        for (final point in polygon.first) {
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
    canvas.drawPath(land, Paint()..color = Colors.white);
    canvas.drawPath(
      land,
      Paint()
        ..color = const Color(0xFFB8CBE0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6,
    );

    // Hubs last, so they stay on top of their neighbours.
    for (final dot in [
      ...dots.where((d) => !d.hub),
      ...dots.where((d) => d.hub),
    ]) {
      final (x, y, z) = _project(dot.lat, dot.lon);
      if (z <= 0) continue;
      final at = o + Offset(x * r, -y * r);
      if (dot.hub) {
        canvas.drawCircle(
          at,
          11,
          Paint()..color = const Color(0xFFFFB300).withValues(alpha: .4),
        );
        canvas.drawCircle(at, 7, Paint()..color = const Color(0xFFFFB300));
        canvas.drawCircle(at, 4.5, Paint()..color = dot.color);
      } else {
        canvas.drawCircle(at, 4.6, Paint()..color = Colors.white);
        canvas.drawCircle(at, 3.8, Paint()..color = dot.color);
      }
    }
  }

  @override
  bool shouldRepaint(_AirportGlobePainter old) =>
      old.lat != lat ||
      old.lon != lon ||
      old.countries != countries ||
      !identical(old.dots, dots);
}
