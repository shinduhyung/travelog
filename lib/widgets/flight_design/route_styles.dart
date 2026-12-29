// lib/widgets/flight_design/route_styles.dart
//
// The map looks of the Route Map screen, all drawn from the country outlines:
// flat maps, globes, hemispheres, a radar centred on home and a metro-style map.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import 'flight_design_prefs.dart';

/// One direction between two airports, with how often it was flown.
class RouteLine {
  const RouteLine(this.from, this.to, this.times);

  final Airport from, to;
  final int times;
}

/// The colours of one look. [dark] also picks the colours of the list below.
class RouteLook {
  const RouteLook({
    required this.background,
    required this.land,
    required this.border,
    required this.label,
    required this.dot,
    this.route,
    this.dark = false,
  });

  final Color background, land, border, label, dot;

  /// Null keeps the user's own route gradient.
  final Color? route;
  final bool dark;

  static RouteLook of(FlightRouteStyle style) => switch (style) {
    FlightRouteStyle.nightSheet || FlightRouteStyle.street => const RouteLook(
      background: Color(0xFF0E1326),
      land: Color(0xFF222B45),
      border: Color(0xFF36426A),
      label: Colors.white,
      dot: Color(0xFFB39DFF),
      dark: true,
    ),
    FlightRouteStyle.globeNight => const RouteLook(
      background: Color(0xFF070A17),
      land: Color(0xFF2E3A66),
      border: Color(0xFF4A5A96),
      label: Colors.white,
      dot: Colors.white,
      dark: true,
    ),
    FlightRouteStyle.globeDay => const RouteLook(
      background: Color(0xFFEAF3FC),
      land: Color(0xFF9CCC65),
      border: Colors.white,
      label: Color(0xFF0D2B52),
      dot: Color(0xFFE53935),
      route: Color(0xFFE53935),
    ),
    FlightRouteStyle.atlas => const RouteLook(
      background: Color(0xFFF4E7C5),
      land: Color(0xFFE6CF9E),
      border: Color(0xFF8B6B3A),
      label: Color(0xFF4A2E12),
      dot: Color(0xFF9C2B1F),
      route: Color(0xFF9C2B1F),
    ),
    FlightRouteStyle.hemispheres => const RouteLook(
      background: Color(0xFFEFE0BC),
      land: Color(0xFFD9B877),
      border: Color(0xFF6B4A1F),
      label: Color(0xFF4A2E12),
      dot: Color(0xFF8E1B10),
      route: Color(0xFF8E1B10),
    ),
    FlightRouteStyle.radar => const RouteLook(
      background: Color(0xFF020A07),
      land: Color(0xFF0E3B28),
      border: Color(0xFF1F8A5A),
      label: Color(0xFFB6FFD9),
      dot: Color(0xFF2BFF9A),
      route: Color(0xFFB6FF5C),
      dark: true,
    ),
    FlightRouteStyle.dots => const RouteLook(
      background: Colors.white,
      land: Color(0xFFC7CBD8),
      border: Colors.transparent,
      label: Color(0xFF1F2430),
      dot: Color(0xFF6D4AE0),
      route: Color(0xFF6D4AE0),
    ),
    FlightRouteStyle.neon => const RouteLook(
      background: Color(0xFF05000F),
      land: Color(0x00000000),
      border: Color(0xFF00E5FF),
      label: Colors.white,
      dot: Color(0xFFFF2BD6),
      route: Color(0xFFFF2BD6),
      dark: true,
    ),
    FlightRouteStyle.blueprint => const RouteLook(
      background: Color(0xFF0B3D91),
      land: Color(0x00000000),
      border: Color(0xFFCFE4FF),
      label: Color(0xFFFFE066),
      dot: Color(0xFFFFE066),
      route: Color(0xFFFFE066),
      dark: true,
    ),
    FlightRouteStyle.pastel => const RouteLook(
      background: Color(0xFFCDEBFF),
      land: Color(0xFFFFD6A5),
      border: Colors.white,
      label: Color(0xFF1F2430),
      dot: Color(0xFFFF5D8F),
      route: Color(0xFF1F2430),
    ),
    FlightRouteStyle.metro => const RouteLook(
      background: Color(0xFFFAF9F5),
      land: Color(0xFFE9E6DD),
      border: Colors.white,
      label: Color(0xFF1F2430),
      dot: Color(0xFF1F2430),
    ),
  };
}

const _metroColors = [
  Color(0xFFE53935),
  Color(0xFF1E88E5),
  Color(0xFF43A047),
  Color(0xFFFB8C00),
  Color(0xFF8E24AA),
  Color(0xFF00ACC1),
  Color(0xFFC0A000),
  Color(0xFF6D4C41),
  Color(0xFF3949AB),
];

const _pastels = [
  Color(0xFFFFD6A5),
  Color(0xFFCAFFBF),
  Color(0xFFFDFFB6),
  Color(0xFFFFC6FF),
  Color(0xFFBDB2FF),
  Color(0xFFFFADAD),
  Color(0xFF9BF6C8),
];

const _greens = [
  Color(0xFF8BC34A),
  Color(0xFFAED581),
  Color(0xFF9CCC65),
  Color(0xFFC5E1A5),
  Color(0xFF7CB342),
];

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;

/// A longitude difference folded into -180..180.
double _wrap(double d) => (d + 540) % 360 - 180;

double _mercator(double lat) =>
    math.log(math.tan(math.pi / 4 + _rad(lat.clamp(-85, 85).toDouble()) / 2));

/// Points along the great circle between two airports.
List<LatLng> _arc(Airport a, Airport b, [int steps = 48]) {
  final la1 = _rad(a.latitude), lo1 = _rad(a.longitude);
  final la2 = _rad(b.latitude), lo2 = _rad(b.longitude);
  final d = math.acos(
    (math.sin(la1) * math.sin(la2) +
            math.cos(la1) * math.cos(la2) * math.cos(lo2 - lo1))
        .clamp(-1.0, 1.0),
  );
  if (d < .001) {
    return [LatLng(a.latitude, a.longitude), LatLng(b.latitude, b.longitude)];
  }
  if ((math.pi - d).abs() < .001) {
    final dLon = _wrap(b.longitude - a.longitude);
    return [
      for (var i = 0; i <= steps; i++)
        () {
          final f = i / steps;
          return LatLng(
            a.latitude + (b.latitude - a.latitude) * f,
            _wrap(a.longitude + dLon * f),
          );
        }(),
    ];
  }
  return [
    for (var i = 0; i <= steps; i++)
      () {
        final f = i / steps;
        final p = math.sin((1 - f) * d) / math.sin(d);
        final q = math.sin(f * d) / math.sin(d);
        final x =
            p * math.cos(la1) * math.cos(lo1) +
            q * math.cos(la2) * math.cos(lo2);
        final y =
            p * math.cos(la1) * math.sin(lo1) +
            q * math.cos(la2) * math.sin(lo2);
        final z = p * math.sin(la1) + q * math.sin(la2);
        return LatLng(
          _deg(math.atan2(z, math.sqrt(x * x + y * y))),
          _deg(math.atan2(y, x)),
        );
      }(),
  ];
}

/// Where places land on the canvas for one view.
sealed class _View {
  Offset? point(double lat, double lon);
}

/// Mercator centred on a longitude; the world repeats sideways.
class _Flat extends _View {
  _Flat(this.size, this.lon0) {
    // Fit the lands from the Arctic to Cape Horn inside the view.
    final span = _mercator(84) - _mercator(-57);
    world = math.min(size.width, (size.height - 70) / span * 2 * math.pi);
    k = world / (2 * math.pi);
    top = size.height / 2 + 24 + (_mercator(84) + _mercator(-57)) / 2 * k;
  }

  final Size size;
  final double lon0;
  late final double world, k, top;

  double x(double relative) => size.width / 2 + relative / 360 * world;
  double y(double lat) => top - _mercator(lat) * k;

  @override
  Offset point(double lat, double lon) => Offset(x(_wrap(lon - lon0)), y(lat));

  /// A line that stays continuous across the date line.
  Path path(Iterable<LatLng> points, {bool close = false}) {
    final path = Path();
    double? last;
    for (final p in points) {
      final relative = last == null
          ? _wrap(p.longitude - lon0)
          : last + _wrap(p.longitude - lon0 - last);
      last == null
          ? path.moveTo(x(relative), y(p.latitude))
          : path.lineTo(x(relative), y(p.latitude));
      last = relative;
    }
    if (close) path.close();
    return path;
  }
}

/// A sphere seen from above [lat0],[lon0].
class _Ortho extends _View {
  _Ortho(this.centre, this.radius, this.lat0, this.lon0);

  final Offset centre;
  final double radius, lat0, lon0;

  (double, double, bool) _raw(double lat, double lon) {
    final p = _rad(lat), l = _rad(lon - lon0), c = _rad(lat0);
    return (
      math.cos(p) * math.sin(l),
      math.cos(c) * math.sin(p) - math.sin(c) * math.cos(p) * math.cos(l),
      math.sin(c) * math.sin(p) + math.cos(c) * math.cos(p) * math.cos(l) >= 0,
    );
  }

  @override
  Offset? point(double lat, double lon) {
    final (x, y, front) = _raw(lat, lon);
    return front ? centre + Offset(x, -y) * radius : null;
  }

  /// Hidden points are pushed to the rim so that filled land stays round.
  Path? ring(List<LatLng> points) {
    var seen = false;
    final out = <Offset>[];
    for (final p in points) {
      var (x, y, front) = _raw(p.latitude, p.longitude);
      if (front) {
        seen = true;
      } else {
        final length = math.sqrt(x * x + y * y);
        if (length > 0) {
          x /= length;
          y /= length;
        }
      }
      out.add(centre + Offset(x, -y) * radius);
    }
    return seen ? (Path()..addPolygon(out, true)) : null;
  }
}

/// Distance and direction from home stay true.
class _Azimuthal extends _View {
  _Azimuthal(this.centre, this.radius, this.lat0, this.lon0);

  final Offset centre;
  final double radius, lat0, lon0;

  @override
  Offset? point(double lat, double lon) {
    final p = _rad(lat), l = _rad(lon - lon0), c0 = _rad(lat0);
    final c = math.acos(
      (math.sin(c0) * math.sin(p) + math.cos(c0) * math.cos(p) * math.cos(l))
          .clamp(-1.0, 1.0),
    );
    if (c > 2.9) return null;
    final k = c > 1e-6 ? c / math.sin(c) : 1;
    final x = k * math.cos(p) * math.sin(l);
    final y =
        k *
        (math.cos(c0) * math.sin(p) - math.sin(c0) * math.cos(p) * math.cos(l));
    return centre + Offset(x, -y) * (radius / math.pi);
  }
}

/// The map of one [style] with its routes. Flat maps pinch and pan, the night
/// globes turn, and tapping an airport names it.
class RouteMapArt extends StatefulWidget {
  const RouteMapArt({
    super.key,
    required this.style,
    required this.countries,
    required this.routes,
    required this.color1,
    required this.color2,
    this.home,
    this.hubs = const {},
    this.thickness = true,
    this.airportLabel,
  });

  final FlightRouteStyle style;
  final List<Country> countries;
  final List<RouteLine> routes;
  final Color color1, color2;

  /// Where globes and the radar are centred, usually the hub.
  final Airport? home;
  final Set<String> hubs;
  final bool thickness;

  /// Text shown after tapping an airport.
  final String Function(Airport airport)? airportLabel;

  @override
  State<RouteMapArt> createState() => _RouteMapArtState();
}

class _RouteMapArtState extends State<RouteMapArt>
    with SingleTickerProviderStateMixin {
  late final _flow = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();
  double? _lat, _lon;
  Airport? _tapped;

  bool get _turns =>
      widget.style == FlightRouteStyle.globeNight ||
      widget.style == FlightRouteStyle.globeDay;

  bool get _zooms => !_turns && widget.style != FlightRouteStyle.metro;

  @override
  void didUpdateWidget(RouteMapArt old) {
    super.didUpdateWidget(old);
    if (old.style != widget.style) {
      _lat = _lon = null;
      _tapped = null;
    }
  }

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  List<Airport> get _ports {
    final byCode = <String, Airport>{};
    for (final r in widget.routes) {
      byCode[r.from.iataCode] = r.from;
      byCode[r.to.iataCode] = r.to;
    }
    return byCode.values.toList();
  }

  List<_View> _views(Size size) {
    final home = widget.home;
    final lon = _lon ?? home?.longitude ?? 100;
    final lat = _lat ?? (home?.latitude ?? 25).clamp(-35.0, 35.0).toDouble();
    final centre = Offset(size.width / 2, size.height / 2 + 22);
    final radius = math.max(
      40.0,
      math.min(size.width / 2 - 18, size.height / 2 - 34),
    );
    switch (widget.style) {
      case FlightRouteStyle.globeNight || FlightRouteStyle.globeDay:
        return [_Ortho(centre, radius, lat, lon)];
      case FlightRouteStyle.hemispheres:
        final r = math.min(size.width / 4 - 8, size.height / 3);
        return [
          _Ortho(Offset(size.width * .27, size.height * .42), r, 20, -90),
          _Ortho(Offset(size.width * .73, size.height * .66), r, 20, 80),
        ];
      case FlightRouteStyle.radar:
        return [
          _Azimuthal(
            centre,
            radius,
            home?.latitude ?? 25,
            home?.longitude ?? 100,
          ),
        ];
      default:
        // The edges fall in the Bering Strait, so no continent is split.
        return [_Flat(size, 11)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = RouteLook.of(widget.style);
    final ports = _ports;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final views = _views(size);
        Widget art = Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _BasePainter(
                  widget.style,
                  look,
                  widget.countries,
                  views,
                ),
              ),
            ),
            CustomPaint(
              painter: _RoutePainter(
                art: widget,
                look: look,
                views: views,
                ports: ports,
                flow: _flow,
              ),
            ),
          ],
        );
        art = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            Airport? best;
            var distance = 22.0;
            for (final port in ports) {
              for (final view in views) {
                final at = view.point(port.latitude, port.longitude);
                if (at == null) continue;
                final gap = (at - d.localPosition).distance;
                if (gap < distance) {
                  best = port;
                  distance = gap;
                }
              }
            }
            setState(() => _tapped = best);
          },
          onPanUpdate: !_turns
              ? null
              : (d) {
                  final globe = views.first as _Ortho;
                  setState(() {
                    _lon = globe.lon0 - d.delta.dx * .5;
                    _lat = (globe.lat0 + d.delta.dy * .5)
                        .clamp(-80.0, 80.0)
                        .toDouble();
                  });
                },
          child: art,
        );
        if (_zooms) {
          art = InteractiveViewer(minScale: 1, maxScale: 8, child: art);
        }
        final tapped = _tapped;
        return ClipRect(
          child: ColoredBox(
            color: look.background,
            child: Stack(
              fit: StackFit.expand,
              children: [
                art,
                if (tapped != null && widget.airportLabel != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 8,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE61F2430),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          widget.airportLabel!(tapped),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Everything that does not move: sea, land and decorations.
class _BasePainter extends CustomPainter {
  _BasePainter(this.style, this.look, this.countries, this.views);

  final FlightRouteStyle style;
  final RouteLook look;
  final List<Country> countries;
  final List<_View> views;

  static Iterable<List<LatLng>> _rings(Country country) sync* {
    for (final polygon in country.polygonsData) {
      if (polygon.isNotEmpty && polygon.first.length > 2) yield polygon.first;
    }
  }

  /// Land of each country in one view.
  Iterable<(int, Path)> _land(_View view) sync* {
    for (final (i, country) in countries.indexed) {
      if (country.name == 'Antarctica') continue;
      for (final ring in _rings(country)) {
        switch (view) {
          case _Flat():
            final path = view.path(ring, close: true);
            for (final shift in [-view.world, 0.0, view.world]) {
              final moved = path.shift(Offset(shift, 0));
              if (moved.getBounds().overlaps(Offset.zero & view.size)) {
                yield (i, moved);
              }
            }
          case _Ortho():
            final path = view.ring(ring);
            if (path != null) yield (i, path);
          case _Azimuthal():
            final points = [
              for (final p in ring) ?view.point(p.latitude, p.longitude),
            ];
            if (points.length > 2) yield (i, Path()..addPolygon(points, true));
        }
      }
    }
  }

  void _graticule(Canvas canvas, _View view, Color color, int step) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..color = color;
    final path = Path();
    void line(Iterable<(double, double)> points) {
      var pen = false;
      for (final (lat, lon) in points) {
        final at = view.point(lat, lon);
        if (at == null) {
          pen = false;
          continue;
        }
        pen ? path.lineTo(at.dx, at.dy) : path.moveTo(at.dx, at.dy);
        pen = true;
      }
    }

    if (view is _Flat) {
      for (var lon = -180; lon < 180; lon += step) {
        final x = view.x(_wrap(lon - view.lon0));
        canvas.drawLine(Offset(x, 0), Offset(x, view.size.height), paint);
      }
      for (var lat = -60; lat <= 80; lat += step) {
        final y = view.y(lat * 1.0);
        canvas.drawLine(Offset(0, y), Offset(view.size.width, y), paint);
      }
      return;
    }
    for (var lon = -180; lon < 180; lon += step) {
      line([for (var lat = -80; lat <= 80; lat += 4) (lat * 1.0, lon * 1.0)]);
    }
    for (var lat = -60; lat <= 60; lat += step) {
      line([for (var lon = -180; lon <= 180; lon += 4) (lat * 1.0, lon * 1.0)]);
    }
    canvas.drawPath(path, paint);
  }

  void _compass(Canvas canvas, Offset c, double r, Color color) {
    final fill = Paint()..color = color;
    canvas.drawCircle(
      c,
      r * .62,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke,
    );
    for (var k = 0; k < 8; k++) {
      final angle = k * math.pi / 4;
      final length = k.isEven ? r : r * .55;
      Offset at(double a, double d) =>
          c + Offset(math.sin(a), -math.cos(a)) * d;
      canvas.drawPath(
        Path()..addPolygon([
          at(angle, length),
          at(angle + math.pi / 2, 5),
          at(angle - math.pi / 2, 5),
        ], true),
        fill,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = look.border;

    void countriesOf(_View view, Color Function(int) fill) {
      final paint = Paint();
      for (final (i, path) in _land(view)) {
        canvas.drawPath(path, paint..color = fill(i));
        canvas.drawPath(path, stroke);
      }
    }

    Path everything(_View view) {
      final all = Path();
      for (final (_, path) in _land(view)) {
        all.addPath(path, Offset.zero);
      }
      return all;
    }

    switch (style) {
      case FlightRouteStyle.nightSheet || FlightRouteStyle.street:
        countriesOf(views.first, (_) => look.land);
      case FlightRouteStyle.globeNight || FlightRouteStyle.globeDay:
        final globe = views.first as _Ortho;
        final box = Rect.fromCircle(center: globe.centre, radius: globe.radius);
        final night = style == FlightRouteStyle.globeNight;
        if (night) {
          canvas.drawCircle(
            globe.centre,
            globe.radius + 6,
            Paint()
              ..color = const Color(0x886D8BFF)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
          );
        }
        canvas.drawCircle(
          globe.centre,
          globe.radius,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-.25, -.3),
              colors: night
                  ? const [Color(0xFF1B2450), Color(0xFF0B1030)]
                  : const [Color(0xFF7FD3F7), Color(0xFF1565C0)],
            ).createShader(box),
        );
        if (night) _graticule(canvas, globe, const Color(0x18FFFFFF), 30);
        countriesOf(
          globe,
          (i) => night ? look.land : _greens[i % _greens.length],
        );
        canvas.drawCircle(
          globe.centre,
          globe.radius,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-.25, -.3),
              colors: [Color(0x00000000), Color(0x59000011)],
              stops: [.55, 1],
            ).createShader(box),
        );
      case FlightRouteStyle.atlas:
        _graticule(canvas, views.first, const Color(0x408B6B3A), 20);
        countriesOf(views.first, (_) => look.land);
        _compass(
          canvas,
          Offset(48, size.height - 48),
          30,
          const Color(0xFF6B4A1F),
        );
        final frame = Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF6B4A1F)
          ..strokeWidth = 2;
        canvas.drawRect((Offset.zero & size).deflate(6), frame);
        canvas.drawRect(
          (Offset.zero & size).deflate(11),
          frame..strokeWidth = .8,
        );
      case FlightRouteStyle.hemispheres:
        for (final view in views.cast<_Ortho>()) {
          final ring = Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xFF7A5A2E);
          canvas.drawCircle(view.centre, view.radius + 7, ring);
          canvas.drawCircle(
            view.centre,
            view.radius,
            Paint()..color = const Color(0xFFDCE5CF),
          );
          _graticule(canvas, view, const Color(0x557A5A2E), 20);
          countriesOf(view, (_) => look.land);
          canvas.drawCircle(view.centre, view.radius, ring..strokeWidth = 2);
        }
        _compass(
          canvas,
          Offset(size.width - 62, size.height * .24),
          26,
          const Color(0xFF7A5A2E),
        );
      case FlightRouteStyle.radar:
        final radar = views.first as _Azimuthal;
        final c = radar.centre, r = radar.radius;
        canvas.drawCircle(c, r, Paint()..color = const Color(0xFF04160F));
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
        countriesOf(radar, (_) => look.land);
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          -math.pi / 2,
          math.pi / 3,
          true,
          Paint()..color = const Color(0x242BFF9A),
        );
        canvas.restore();
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0x332BFF9A);
        for (var i = 1; i <= 3; i++) {
          canvas.drawCircle(c, r * i / 4, ring);
        }
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6;
          canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * r, ring);
        }
        canvas.drawCircle(c, r, ring..color = look.dot);
      case FlightRouteStyle.dots:
        canvas.save();
        canvas.clipPath(everything(views.first));
        final paint = Paint()..color = look.land;
        for (var y = 3.0; y < size.height; y += 6) {
          for (var x = 3.0; x < size.width; x += 6) {
            canvas.drawCircle(Offset(x, y), 2.1, paint);
          }
        }
        canvas.restore();
      case FlightRouteStyle.neon:
        final land = everything(views.first);
        canvas.drawPath(
          land,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0x8800E5FF)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        canvas.drawPath(land, stroke);
      case FlightRouteStyle.blueprint:
        final grid = Paint()..color = const Color(0x1CFFFFFF);
        for (var x = 0.0; x < size.width; x += 26) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
        }
        for (var y = 0.0; y < size.height; y += 26) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
        }
        final land = everything(views.first);
        canvas.save();
        canvas.clipPath(land);
        final hatch = Paint()..color = const Color(0x59CFE4FF);
        for (var x = -size.height; x < size.width; x += 6) {
          canvas.drawLine(
            Offset(x, size.height),
            Offset(x + size.height, 0),
            hatch,
          );
        }
        canvas.restore();
        canvas.drawPath(land, stroke);
      case FlightRouteStyle.pastel:
        countriesOf(views.first, (i) => _pastels[i % _pastels.length]);
      case FlightRouteStyle.metro:
        countriesOf(views.first, (_) => look.land);
    }
  }

  @override
  bool shouldRepaint(_BasePainter old) =>
      old.style != style ||
      old.countries.length != countries.length ||
      _signature(old.views) != _signature(views);

  static String _signature(List<_View> views) => views
      .map(
        (v) => switch (v) {
          _Flat() => 'f${v.size}${v.lon0}',
          _Ortho() => 'o${v.centre}${v.radius}${v.lat0}${v.lon0}',
          _Azimuthal() => 'a${v.centre}${v.radius}${v.lat0}${v.lon0}',
        },
      )
      .join();
}

/// Routes and airports; repaints as the gradient flows.
class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.art,
    required this.look,
    required this.views,
    required this.ports,
    required this.flow,
  }) : super(repaint: flow);

  final RouteMapArt art;
  final RouteLook look;
  final List<_View> views;
  final List<Airport> ports;
  final Animation<double> flow;

  double _width(int times) => !art.thickness || times <= 1
      ? 1.6
      : math.min(5, 1.6 + 3.4 * math.log(times) / math.ln10);

  /// The great circle as it is seen in [view], in pieces where it is hidden.
  List<Path> _paths(_View view, RouteLine route) {
    if (art.style == FlightRouteStyle.metro && view is _Flat) {
      final a = view.point(route.from.latitude, route.from.longitude);
      final b = view.point(route.to.latitude, route.to.longitude);
      return [_elbow(a, b)];
    }
    switch (view) {
      case _Flat():
        final path = view.path(_arc(route.from, route.to));
        return [
          for (final shift in [-view.world, 0.0, view.world])
            path.shift(Offset(shift, 0)),
        ];
      default:
        final path = Path();
        var pen = false;
        for (final p in _arc(route.from, route.to)) {
          final at = view.point(p.latitude, p.longitude);
          if (at == null) {
            pen = false;
            continue;
          }
          pen ? path.lineTo(at.dx, at.dy) : path.moveTo(at.dx, at.dy);
          pen = true;
        }
        return [path];
    }
  }

  /// Straight and 45 degree pieces only.
  static Path _elbow(Offset a, Offset b) {
    final dx = b.dx - a.dx, dy = b.dy - a.dy;
    final d = math.min(dx.abs(), dy.abs());
    return Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(a.dx + d * dx.sign, a.dy + d * dy.sign)
      ..lineTo(b.dx, b.dy);
  }

  void _code(Canvas canvas, String text, Offset at) {
    TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
            color: look.label,
          ),
        ),
        textDirection: TextDirection.ltr,
      )
      ..layout()
      ..paint(canvas, at);
  }

  static Path _dashed(Path source, double on, double off) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += on + off) {
        out.addPath(metric.extractPath(d, d + on), Offset.zero);
      }
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final style = art.style;
    final metro = style == FlightRouteStyle.metro;
    final glow =
        style == FlightRouteStyle.neon || style == FlightRouteStyle.globeNight;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (look.route == null && !metro) {
      final span = size.width / 2;
      paint.shader = LinearGradient(
        colors: [art.color1, art.color2],
        tileMode: TileMode.mirror,
      ).createShader(Rect.fromLTWH(flow.value * span * 2, 0, span, 1));
    }

    for (final view in views) {
      for (final (i, route) in art.routes.indexed) {
        final width = _width(route.times);
        paint
          ..strokeWidth = metro ? width + 2 : width
          ..color = metro
              ? _metroColors[i % _metroColors.length]
              : look.route ?? art.color1;
        for (var path in _paths(view, route)) {
          if (style == FlightRouteStyle.atlas) path = _dashed(path, 6, 4);
          if (style == FlightRouteStyle.blueprint) path = _dashed(path, 3, 3);
          if (style == FlightRouteStyle.pastel) path = _dashed(path, 1, 5);
          if (glow) {
            canvas.drawPath(
              path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = width + 3
                ..color = (look.route ?? art.color1).withValues(alpha: .5)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
            );
          }
          canvas.drawPath(path, paint);
          if (style == FlightRouteStyle.pastel) {
            for (final metric in path.computeMetrics()) {
              final tangent = metric.getTangentForOffset(metric.length * .62);
              if (tangent == null || metric.length < 30) continue;
              canvas.save();
              canvas.translate(tangent.position.dx, tangent.position.dy);
              canvas.rotate(-tangent.angle + math.pi / 2);
              final icon = String.fromCharCode(Icons.flight.codePoint);
              TextPainter(
                  text: TextSpan(
                    text: icon,
                    style: TextStyle(
                      fontFamily: Icons.flight.fontFamily,
                      fontSize: 16,
                      color: look.route,
                    ),
                  ),
                  textDirection: TextDirection.ltr,
                )
                ..layout()
                ..paint(canvas, const Offset(-8, -8));
              canvas.restore();
            }
          }
        }
      }

      for (final port in ports) {
        final at = view.point(port.latitude, port.longitude);
        if (at == null) continue;
        final hub = art.hubs.contains(port.iataCode);
        if (hub) {
          canvas.drawCircle(
            at,
            5 + 9 * flow.value,
            Paint()
              ..color = const Color(
                0xFFE91E63,
              ).withValues(alpha: .45 * (1 - flow.value)),
          );
        }
        final r = hub ? 4.6 : (metro ? 5.0 : 2.8);
        canvas.drawCircle(
          at,
          r,
          Paint()
            ..color = metro
                ? Colors.white
                : hub
                ? const Color(0xFFE91E63)
                : look.dot,
        );
        canvas.drawCircle(
          at,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = metro ? 2.4 : 1
            ..color = metro ? look.dot : Colors.white,
        );
        if (metro) _code(canvas, port.iataCode, at + const Offset(6, -15));
      }
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) => true;
}
