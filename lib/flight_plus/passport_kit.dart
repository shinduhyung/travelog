// What every page of the flight passport is drawn with: ink colours, text at
// a baseline, the world seen from the home airport, paper and aircraft.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';

/// Every passport page and cover, in the proportions of a real one.
const pageSize = Size(360, 512);
const pageShape = BorderRadius.horizontal(left: Radius.circular(4), right: Radius.circular(16));

abstract final class Pp {
  static const ink = Color(0xFF2B2466);
  static const coral = Color(0xFFE2502F);
  static const green = Color(0xFF1B7A5A);
  static const blue = Color(0xFF2C62B8);
  static const ochre = Color(0xFFA8701A);
  static const violet = Color(0xFF673AB7);
  static const teal = Color(0xFF0F6E73);
  static const muted = Color(0xFF6C668F);
  static const desk = Color(0xFFECE9F5);
  static const line = Color(0xFFCFC9E2);
  static const inks = [blue, ochre, ink, green, coral, violet];
  static const tabs = [ink, blue, green, coral, ochre, violet, teal];

  /// The newest year is coral, the ones before it follow in turn.
  static Color year(int? year, int newest) =>
      const [coral, green, blue, ochre, violet, teal][year == null ? 5 : (newest - year).abs() % 6];
}

TextStyle ppText(
  double size, {
  bool bold = false,
  Color color = Pp.ink,
  bool narrow = false,
  double? height,
  double? spacing,
}) => deckText(size, weight: bold ? FontWeight.w700 : FontWeight.w400, color: color, height: height, spacing: spacing)
    .copyWith(fontFamily: narrow ? 'TravelogCondensed' : null);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String two(int n) => n.toString().padLeft(2, '0');

/// "08 MAR 24", as stamped.
String stampDate(DateTime d) => '${two(d.day)} ${_months[d.month - 1].toUpperCase()} ${two(d.year % 100)}';
String shortMonth(DateTime d) => '${_months[d.month - 1]} ${two(d.year % 100)}';

/// A canvas that writes text on a baseline, shrinking it to fit.
class Pen {
  Pen(this.canvas, this.base);
  final Canvas canvas;
  final TextStyle base;

  /// [align] is 0 for left, .5 for centred on [x], 1 for ending at [x].
  double text(
    double x,
    double y,
    String text,
    double size, {
    Color color = Pp.ink,
    bool bold = false,
    bool narrow = false,
    double align = 0,
    double spacing = 0,
    double max = double.infinity,
    ui.Shader? shader,
  }) {
    var style = base.merge(ppText(size, bold: bold, color: color, narrow: narrow, spacing: spacing));
    if (shader != null) {
      style = TextStyle(
        fontFamily: style.fontFamily,
        fontSize: size,
        fontWeight: style.fontWeight,
        letterSpacing: spacing,
        foreground: Paint()..shader = shader,
      );
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final k = painter.width > max ? max / painter.width : 1.0;
    canvas.save();
    canvas.translate(x - painter.width * k * align, y);
    canvas.scale(k);
    painter.paint(canvas, Offset(0, -painter.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
    canvas.restore();
    final width = painter.width * k;
    painter.dispose();
    return width;
  }

  /// A small label with its value below.
  void field(double x, double y, String label, String value, {double size = 17, double max = 96, Color color = Pp.ink}) {
    text(x, y, label, 12, color: Pp.muted, max: max);
    text(x, y + 19, value, size, bold: true, max: max, color: color);
  }

  /// Letters set around a circle, upright over the top or under the bottom.
  void arc(String text, double radius, double size, Color color, {bool under = false}) {
    final glyphs = [
      for (final c in text.characters)
        TextPainter(
          text: TextSpan(text: c, style: base.merge(ppText(size, bold: true, color: color, narrow: true))),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    const gap = 1.0;
    final total = glyphs.fold(0.0, (sum, g) => sum + g.width + gap) - gap;
    // Long names are squeezed into most of a half circle.
    final k = math.min(1.0, radius * 2.7 / math.max(1, total));
    var at = -total * k / 2;
    for (final g in glyphs) {
      final mid = (at + g.width * k / 2) / radius;
      canvas.save();
      canvas.rotate(under ? -mid : mid);
      canvas.translate(0, under ? radius : -radius);
      canvas.scale(k);
      g.paint(canvas, Offset(-g.width / 2, -g.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
      canvas.restore();
      at += (g.width + gap) * k;
      g.dispose();
    }
  }

  void line(double x1, double y1, double x2, double y2, {Color color = Pp.ink, double alpha = .3, double width = 1}) =>
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), stroke(color.withValues(alpha: alpha), width));

  void plane(double x, double y, double degrees, double size, Color color) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(degrees * math.pi / 180);
    canvas.drawPath(topPlane(size), Paint()..color = color);
    canvas.restore();
  }
}

Paint stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = color;

/// Thin level lines, the way land is printed.
Paint hatch(Color color, {double step = 2.2}) => Paint()
  ..shader = ui.Gradient.linear(
    Offset.zero,
    Offset(0, step),
    [color, color, color.withValues(alpha: 0), color.withValues(alpha: 0)],
    const [0, .46, .5, 1],
    TileMode.repeated,
  );

final ui.Shader goldFoil = ui.Gradient.linear(
  const Offset(-140, -140),
  const Offset(300, 420),
  const [Color(0xFFFFE9B8), Color(0xFFE3B563), Color(0xFFFFF0C9), Color(0xFFD79F4B), Color(0xFFFBDD9C)],
  const [0, .35, .55, .8, 1],
);

// ------------------------------------------------------- world from home

/// The world with one airport in the middle: directions and distances from it
/// are true. One unit is one radian of the Earth.
class HomeMap {
  HomeMap._(this.lat, this.lon, List<Country> countries) {
    for (final country in countries) {
      for (final polygon in country.polygonsData) {
        final ring = polygon.first;
        if (ring.length < 3) continue;
        final points = <Offset>[];
        var near = 9.0, far = 0.0;
        for (final p in ring) {
          final at = this.at(p.latitude, p.longitude);
          final r = at.distance;
          near = math.min(near, r);
          far = math.max(far, r);
          if (points.isEmpty || (at - points.last).distanceSquared > .00003) points.add(at);
        }
        // Past the far side of the Earth an outline would turn inside out.
        if (near > 2.7 || far > 2.95 || points.length < 3) continue;
        land.addPolygon(points, true);
      }
    }
  }

  /// No land, for pages made before the countries have loaded.
  factory HomeMap.empty() => HomeMap._(30, 10, const []);

  static final _made = Expando<Map<String, HomeMap>>();

  static HomeMap of(BuildContext context, Airport? home) {
    final countries = loadedCountries(context);
    final lat = home?.latitude ?? 30, lon = home?.longitude ?? 10;
    if (countries.isEmpty) return HomeMap._(lat, lon, const []);
    return (_made[countries] ??= {})['$lat,$lon'] ??= HomeMap._(lat, lon, countries);
  }

  final double lat, lon;
  final land = ui.Path();

  Offset at(double lat, double lon) {
    const deg = math.pi / 180;
    final p = this.lat * deg, q = lat * deg, d = (lon - this.lon) * deg;
    final h = math.pow(math.sin((q - p) / 2), 2) + math.cos(p) * math.cos(q) * math.pow(math.sin(d / 2), 2);
    final c = 2 * math.asin(math.sqrt(h.clamp(0, 1).toDouble()));
    final b = math.atan2(math.sin(d) * math.cos(q), math.cos(p) * math.sin(q) - math.sin(p) * math.cos(q) * math.cos(d));
    return Offset(c * math.sin(b), -c * math.cos(b));
  }

  Offset airport(Airport a) => at(a.latitude, a.longitude);

  /// The shortest way between two airports.
  ui.Path route(Airport a, Airport b, {int steps = 40}) {
    const deg = math.pi / 180;
    List<double> v(Airport p) => [
      math.cos(p.latitude * deg) * math.cos(p.longitude * deg),
      math.cos(p.latitude * deg) * math.sin(p.longitude * deg),
      math.sin(p.latitude * deg),
    ];
    final x = v(a), y = v(b);
    final w = math.acos((x[0] * y[0] + x[1] * y[1] + x[2] * y[2]).clamp(-1, 1).toDouble());
    final path = ui.Path();
    final first = airport(a);
    path.moveTo(first.dx, first.dy);
    if (w < 1e-6 || (w - math.pi).abs() < 1e-6) return path;
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final s = math.sin((1 - t) * w) / math.sin(w), u = math.sin(t * w) / math.sin(w);
      final z = [for (var k = 0; k < 3; k++) s * x[k] + u * y[k]];
      final p = at(math.asin(z[2].clamp(-1, 1).toDouble()) / deg, math.atan2(z[1], z[0]) / deg);
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }
}

/// The routes of a passport on its home map, worked out once.
class HomeRoutes {
  HomeRoutes(this.map, List<(Airport, Airport)> routes) {
    for (final (a, b) in routes) {
      path.addPath(map.route(a, b), Offset.zero);
      for (final p in [a, b]) {
        if (seen.add(p.iataCode)) dots.add(map.airport(p));
      }
    }
    far = dots.fold(0.0, (m, p) => math.max(m, p.distance));
  }
  final HomeMap map;
  final path = ui.Path();
  final dots = <Offset>[];
  final seen = <String>{};
  late final double far;

  /// How far the edge of a round map is, in radians.
  double get reach => (far * 1.12).clamp(1.5, 2.6).toDouble();

  /// The round map with a scale of degrees around it.
  void paint(
    Canvas canvas,
    Offset centre,
    double radius, {
    required Paint land,
    required Paint Function(double width) line,
    double width = 1.4,
    Color? sea,
    bool ticks = true,
  }) {
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    if (sea != null) canvas.drawCircle(Offset.zero, radius, Paint()..color = sea);
    final k = radius / reach;
    canvas.save();
    canvas.clipPath(ui.Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: radius)));
    final scale = Matrix4.diagonal3Values(k, k, 1).storage;
    canvas.drawPath(map.land.transform(scale), land);
    canvas.drawPath(
      path.transform(scale),
      line(width)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
    final dot = line(1)..style = PaintingStyle.fill;
    for (final p in dots) {
      canvas.drawCircle(p * k, width * (dots.length > 40 ? 1.1 : 1.6), dot);
    }
    canvas.drawCircle(Offset.zero, width * 2.7, dot);
    canvas.drawCircle(Offset.zero, radius, line(width));
    if (ticks) {
      final mark = line(width * .55);
      for (var i = 0; i < 72; i++) {
        final d = Offset.fromDirection(i * math.pi / 36);
        canvas.drawLine(d * (radius + 3), d * (radius + (i % 6 == 0 ? 12 : 8)), mark);
      }
    }
    canvas.restore();
  }
}

// ----------------------------------------------------------------- paper

enum PaperPattern {
  routes('My routes'),
  waves('Waves'),
  contours('Contours'),
  globe('Globe'),
  rosette('Rosette'),
  codes('Airports'),
  petals('Petals'),
  plain('Plain');

  const PaperPattern(this.label);
  final String label;
}

enum PaperTint {
  iris('Iris', [Color(0xFFE9E4FA), Color(0xFFFBF1EC), Color(0xFFE0F1EE)]),
  sand('Sand', [Color(0xFFF8F0DF), Color(0xFFF8F0DF), Color(0xFFF8F0DF)]),
  sky('Sky', [Color(0xFFE4EFF8), Color(0xFFE4EFF8), Color(0xFFE4EFF8)]),
  white('White', [Colors.white, Colors.white, Colors.white]);

  const PaperTint(this.label, this.colors);
  final String label;
  final List<Color> colors;
}

class PaperPainter extends CustomPainter {
  PaperPainter(this.pattern, this.tint, this.routes, this.base);
  final PaperPattern pattern;
  final PaperTint tint;
  final HomeRoutes? routes;
  final TextStyle base;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: tint.colors,
        ).createShader(box),
    );
    canvas.save();
    canvas.clipRect(box);
    // Drawn on a page and grown to cover larger places.
    final k = math.max(size.width / pageSize.width, size.height / pageSize.height);
    canvas.scale(k);
    const c = Color(0xFF6B5FB8);
    Paint pen(double alpha, [double width = 1]) => stroke(c.withValues(alpha: alpha), width);
    switch (pattern) {
      case PaperPattern.plain:
        break;
      case PaperPattern.routes:
        final r = routes;
        canvas.translate(250, 330);
        for (var q = 55.0; q < 620; q += 55) {
          canvas.drawCircle(Offset.zero, q, pen(.16));
        }
        if (r != null) {
          final k = 330 / r.reach;
          final scale = Matrix4.diagonal3Values(k, k, 1).storage;
          canvas.drawPath(r.map.land.transform(scale), Paint()..color = c.withValues(alpha: .075));
          canvas.drawPath(r.path.transform(scale), pen(r.dots.length > 30 ? .2 : .34, r.dots.length > 30 ? .9 : 1.3));
        }
      case PaperPattern.waves:
        for (var i = -3; i < 46; i++) {
          final path = ui.Path()..moveTo(-5, i * 12);
          for (var x = 0; x < 11; x++) {
            path.quadraticBezierTo(
              x * 36 + 18,
              i * 12 + (x.isOdd ? 11 : -11) * math.sin(i / 5 + 1),
              x * 36 + 36,
              i * 12 + 4 * math.sin(x + i / 7),
            );
          }
          canvas.drawPath(path, pen(.24, .9));
        }
      case PaperPattern.contours:
        for (var q = 1; q < 46; q++) {
          final w = math.min(1, q / 9);
          canvas.drawPath(
            ui.Path()..addPolygon([
              for (var u = 0; u < 90; u++)
                () {
                  final a = u * math.pi / 45;
                  final r = q * 13.5 *
                      (1 + w * (.20 * math.sin(2 * a + q * .05) + .13 * math.sin(3 * a + 1.3 + q * .09) + .06 * math.sin(5 * a + q * .13)));
                  return Offset(95 + q * 2.2 + r * math.cos(a), 140 + q * 2.6 + r * math.sin(a));
                }(),
            ], true),
            pen(.27, .9),
          );
        }
      case PaperPattern.globe:
        canvas.translate(180, 256);
        canvas.rotate(-.314);
        for (var i = 0; i < 8; i++) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 640 * math.cos(i * math.pi / 14).abs(), height: 640),
            pen(.24),
          );
        }
        for (var i = -7; i < 8; i++) {
          final a = i * math.pi / 16;
          canvas.drawLine(Offset(-320 * math.cos(a), 320 * math.sin(a)), Offset(320 * math.cos(a), 320 * math.sin(a)), pen(.24));
        }
      case PaperPattern.rosette:
        canvas.translate(180, 256);
        for (final r in const [150.0, 90.0]) {
          for (var i = 0; i < 22; i++) {
            canvas.save();
            canvas.rotate(i * math.pi / 22);
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 2.9, height: r * 1.1), pen(.2, .8));
            canvas.restore();
          }
        }
      case PaperPattern.codes:
        final codes = routes?.seen.take(24).toList() ?? const <String>[];
        final row = (codes.isEmpty ? ['TRAVELOG'] : codes).join(' ');
        final line = List.filled((90 / (row.length + 1)).ceil() + 1, row).join(' ');
        for (var i = 0; i < 25; i++) {
          Pen(canvas, base).text(-(i * 47) % 130 - 130, 16 + i * 22, line, 14, color: c.withValues(alpha: .1), bold: true, narrow: true, spacing: 3);
        }
      case PaperPattern.petals:
        canvas.translate(200, 300);
        for (var f = 0; f < 11; f++) {
          final t = f * 2 * math.pi / 11 + .2;
          final l = 330 * (.62 + .38 * ((f * 37 % 11) / 11));
          final tip = Offset.fromDirection(t, l);
          for (var i = 0; i < 7; i++) {
            final k = (i - 3) * .085;
            final side = Offset(math.sin(t), -math.cos(t)) * (k * 22);
            final a = Offset.fromDirection(t - .62 + k, .62 * l), b = Offset.fromDirection(t + .62 + k, .62 * l);
            canvas.drawPath(
              ui.Path()
                ..cubicTo(a.dx, a.dy, tip.dx + side.dx, tip.dy + side.dy, tip.dx, tip.dy)
                ..cubicTo(tip.dx - side.dx, tip.dy - side.dy, b.dx, b.dy, 0, 0),
              pen(.2, .7),
            );
          }
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperPainter old) =>
      old.pattern != pattern || old.tint != tint || old.routes != routes || old.base != base;
}

// -------------------------------------------------------------- aircraft

/// Length, wingspan and body width in metres, and where the engines hang on
/// each wing (0 is the body, 1 the tip); none for engines at the tail.
typedef Airframe = ({double length, double span, double body, List<double> engines});

final _frames = <(RegExp, Airframe)>[
  for (final (pattern, l, s, b, e) in [
    (r'a380', 72.7, 79.8, 7.1, [.34, .62]),
    (r'a350-?10|a35k', 73.8, 64.8, 6.0, [.34]),
    (r'a350|a359', 66.8, 64.8, 6.0, [.34]),
    (r'a340-?6', 75.3, 63.5, 5.6, [.33, .62]),
    (r'a340-?5', 67.9, 63.5, 5.6, [.33, .62]),
    (r'a340', 63.6, 60.3, 5.6, [.33, .62]),
    (r'a330-?[29]00|a330-?8', 58.8, 60.3, 5.6, [.33]),
    (r'a330|a33', 63.7, 60.3, 5.6, [.33]),
    (r'a310', 46.7, 43.9, 5.6, [.34]),
    (r'a300', 54.1, 44.8, 5.6, [.34]),
    (r'a321|a21n', 44.5, 35.8, 4.0, [.33]),
    (r'a319|a19n', 33.8, 35.8, 4.0, [.33]),
    (r'a318', 31.4, 34.1, 4.0, [.33]),
    (r'a320|a20n|a32', 37.6, 35.8, 4.0, [.33]),
    (r'a220-?1|cs100', 35.0, 35.1, 3.5, [.33]),
    (r'a220|cs300', 38.7, 35.1, 3.5, [.33]),
    (r'747-?8', 76.3, 68.4, 6.5, [.36, .66]),
    (r'747', 70.7, 64.4, 6.5, [.36, .66]),
    (r'777-?9', 76.7, 71.8, 6.2, [.33]),
    (r'777-?300|77w', 73.9, 64.8, 6.2, [.33]),
    (r'777', 63.7, 60.9, 6.2, [.33]),
    (r'787-?10', 68.3, 60.1, 5.8, [.33]),
    (r'787-?8', 56.7, 60.1, 5.8, [.33]),
    (r'787', 62.8, 60.1, 5.8, [.33]),
    (r'767-?4', 61.4, 51.9, 5.0, [.33]),
    (r'767-?2', 48.5, 47.6, 5.0, [.33]),
    (r'767', 54.9, 47.6, 5.0, [.33]),
    (r'757-?3', 54.4, 38.0, 3.8, [.33]),
    (r'757', 47.3, 38.0, 3.8, [.33]),
    (r'737-?(max ?)?(10|900|9)', 42.1, 35.8, 3.8, [.31]),
    (r'737-?(max ?)?7', 33.6, 35.8, 3.8, [.31]),
    (r'737-?[3456]', 33.4, 28.9, 3.8, [.31]),
    (r'737', 39.5, 35.8, 3.8, [.31]),
    (r'717', 37.8, 28.4, 3.3, <double>[]),
    (r'707', 46.6, 44.4, 3.8, [.36, .62]),
    (r'727', 46.7, 32.9, 3.8, <double>[]),
    (r'md-?11|dc-?10', 58.6, 51.8, 6.0, [.33]),
    (r'md-?[89]|dc-?9', 45.0, 32.8, 3.3, <double>[]),
    (r'e-?(rj)?-?195', 38.7, 28.7, 3.0, [.36]),
    (r'e-?(rj)?-?190', 36.2, 28.7, 3.0, [.36]),
    (r'e-?(rj)?-?17', 31.7, 28.6, 3.0, [.36]),
    (r'erj|emb', 29.9, 20.0, 2.3, <double>[]),
    (r'crj-?(9|10)', 36.4, 24.9, 2.7, <double>[]),
    (r'crj', 32.5, 23.2, 2.7, <double>[]),
    (r'atr', 27.2, 27.1, 2.9, [.3]),
    (r'dash|q400|dhc', 32.8, 28.4, 2.7, [.3]),
    (r'superjet|ssj', 29.9, 27.8, 3.4, [.34]),
    (r'c919', 38.9, 35.8, 4.0, [.33]),
    (r'arj', 33.5, 27.3, 3.3, <double>[]),
    (r'il-?96', 55.3, 60.1, 6.1, [.36, .62]),
    (r'tu-?', 46.1, 41.8, 3.8, [.33]),
    (r'fokker|f-?(70|100)', 35.5, 28.1, 3.3, <double>[]),
    (r'concorde', 61.7, 25.6, 2.9, [.3, .5]),
  ])
    (RegExp(pattern), (length: l, span: s, body: b, engines: e)),
];

Airframe frameOf(String aircraft) {
  final name = aircraft.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  for (final (pattern, frame) in _frames) {
    if (pattern.hasMatch(name)) return frame;
  }
  return (length: 40, span: 36, body: 3.9, engines: const [.33]);
}

/// An aircraft from above, nose up, [k] pixels to the metre.
void drawCraft(Canvas canvas, Airframe a, Offset centre, double k, Color color) {
  final h = a.length / 2, s = a.span / 2, f = a.body / 2, l = a.length;
  canvas.save();
  canvas.translate(centre.dx, centre.dy);
  canvas.scale(k);
  final fill = Paint()..color = color;
  final wy = -h * .16, ch = l * .19;
  for (final m in const [-1.0, 1.0]) {
    for (final q in a.engines) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(m * s * q - 1.6, wy - ch * .42 + s * q * .62 - 3.2, 3.2, 6.4), const Radius.circular(1.5)),
        fill,
      );
    }
    if (a.engines.isEmpty) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(m * (f + 1.2), h * .55), width: 2, height: 6), const Radius.circular(1)),
        fill,
      );
    }
    canvas.drawPath(
      ui.Path()
        ..moveTo(m * f * .6, wy - ch * .42)
        ..lineTo(m * s, wy + s * .56)
        ..lineTo(m * s, wy + s * .56 + l * .028)
        ..lineTo(m * s * .36, wy + ch * .98)
        ..lineTo(m * f * .6, wy + ch * 1.02)
        ..close(),
      fill,
    );
    final ts = a.span * .17;
    canvas.drawPath(
      ui.Path()
        ..moveTo(m * f * .3, h - l * .125)
        ..lineTo(m * ts, h - l * .045)
        ..lineTo(m * ts, h - l * .012)
        ..lineTo(m * f * .3, h - l * .045)
        ..close(),
      fill,
    );
  }
  canvas.drawPath(
    ui.Path()
      ..moveTo(0, -h)
      ..cubicTo(f * .8, -h + 1, f, -h + 4, f, -h + a.body * 1.3)
      ..lineTo(f, h - l * .24)
      ..quadraticBezierTo(f * .8, h - l * .08, f * .28, h)
      ..lineTo(-f * .28, h)
      ..quadraticBezierTo(-f * .8, h - l * .08, -f, h - l * .24)
      ..lineTo(-f, -h + a.body * 1.3)
      ..cubicTo(-f, -h + 4, -f * .8, -h + 1, 0, -h)
      ..close(),
    fill,
  );
  canvas.drawPath(
    ui.Path()
      ..moveTo(-f * .5, -h + 2.6)
      ..quadraticBezierTo(0, -h + 1.2, f * .5, -h + 2.6),
    stroke(const Color(0xFFF1ECF7), .9),
  );
  canvas.restore();
}

/// Draws one aircraft as large as its box allows.
class CraftPainter extends CustomPainter {
  CraftPainter(this.name, this.color);
  final String name;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final a = frameOf(name);
    drawCraft(canvas, a, size.center(Offset.zero), math.min(size.width / a.span, size.height / a.length), color);
  }

  @override
  bool shouldRepaint(CraftPainter old) => old.name != name || old.color != color;
}

/// Flights as bars side by side, thicker for longer ones, coloured by year.
void drawStrip(Pen pen, Rect box, List<LoggedFlight> oldestFirst, int newest) {
  if (oldestFirst.isEmpty) return;
  // Hundreds of flights would be thinner than a hair, so the newest are kept.
  final items = oldestFirst.length > 90 ? oldestFirst.sublist(oldestFirst.length - 90) : oldestFirst;
  final weight = [for (final f in items) math.pow(math.max(f.km, 150), .6).toDouble()];
  final gap = math.min(5.0, box.width / items.length * .32);
  final unit = math.min(
    (box.width - gap * (items.length - 1)) / weight.fold(0.0, (a, b) => a + b),
    60 / weight.reduce(math.max),
  );
  var x = box.left, written = -99.0;
  int? before;
  for (final (i, f) in items.indexed) {
    final w = weight[i] * unit, year = f.timing.day?.year;
    final color = Pp.year(year, newest);
    pen.canvas.drawRect(Rect.fromLTWH(x, box.top, w, box.height), Paint()..color = color);
    if (year != null && year != before && x - written > 30 && x < box.right - 24) {
      pen.text(x, box.bottom + 14, '$year', 12, bold: true, narrow: true, color: color);
      written = x;
    }
    before = year;
    x += w + gap;
  }
}
