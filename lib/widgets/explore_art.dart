import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Flat travel-poster illustrations for the Explore screen. Drawn in code so
/// they stay sharp at any size and add nothing to the app download.
enum ExploreArt { topPicks, cultural, natural, activities, topActivities }

class ExploreArtView extends StatelessWidget {
  const ExploreArtView(this.art, {super.key});

  final ExploreArt art;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: _ExploreArtPainter(art), size: Size.infinite),
      );
}

class _ExploreArtPainter extends CustomPainter {
  const _ExploreArtPainter(this.art);

  final ExploreArt art;

  @override
  bool shouldRepaint(_ExploreArtPainter old) => old.art != art;

  @override
  void paint(Canvas canvas, Size size) {
    final design = switch (art) {
      ExploreArt.cultural || ExploreArt.natural => const Size(170, 200),
      _ => const Size(360, 170),
    };
    final sky = switch (art) {
      ExploreArt.topPicks => const Color(0xFF1D2A57),
      ExploreArt.cultural => const Color(0xFFC9501F),
      ExploreArt.natural => const Color(0xFF1F6F68),
      ExploreArt.activities => const Color(0xFF4B2A63),
      ExploreArt.topActivities => const Color(0xFFC94F7C),
    };
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _fill(sky));

    // Cover the box, keeping the ground on the bottom edge.
    final scale = math.max(size.width / design.width, size.height / design.height);
    canvas.translate((size.width - design.width * scale) / 2, size.height - design.height * scale);
    canvas.scale(scale);

    switch (art) {
      case ExploreArt.topPicks:
        _topPicks(canvas);
      case ExploreArt.cultural:
        _cultural(canvas);
      case ExploreArt.natural:
        _natural(canvas);
      case ExploreArt.activities:
        _activities(canvas);
      case ExploreArt.topActivities:
        _topActivities(canvas);
    }
  }

  static Paint _fill(Color color) => Paint()..color = color;

  static void _poly(Canvas c, List<double> xy, Color color) {
    final path = Path()..moveTo(xy[0], xy[1]);
    for (var i = 2; i < xy.length; i += 2) {
      path.lineTo(xy[i], xy[i + 1]);
    }
    c.drawPath(path..close(), _fill(color));
  }

  static void _rect(Canvas c, double l, double t, double r, double b, Color color) =>
      c.drawRect(Rect.fromLTRB(l, t, r, b), _fill(color));

  /// Round-topped doorway.
  static void _arch(Canvas c, double cx, double bottom, double width, double height, Color color) {
    final r = width / 2;
    final path = Path()
      ..moveTo(cx - r, bottom)
      ..lineTo(cx - r, bottom - height + r)
      ..arcToPoint(Offset(cx + r, bottom - height + r), radius: Radius.circular(r))
      ..lineTo(cx + r, bottom)
      ..close();
    c.drawPath(path, _fill(color));
  }

  /// Bulbous dome with a finial, sitting on [bottom].
  static void _dome(Canvas c, double cx, double bottom, double w, double h, Color color) {
    final path = Path()
      ..moveTo(cx - w * .40, bottom)
      ..cubicTo(cx - w * .66, bottom - h * .45, cx - w * .10, bottom - h * .62, cx, bottom - h)
      ..cubicTo(cx + w * .10, bottom - h * .62, cx + w * .66, bottom - h * .45, cx + w * .40, bottom)
      ..close();
    c.drawPath(path, _fill(color));
    _rect(c, cx - .8, bottom - h - 8, cx + .8, bottom - h + 2, color);
  }

  /// The Colosseum and the Great Wall under a night sky.
  void _topPicks(Canvas c) {
    const sky = Color(0xFF1D2A57);
    const moon = Color(0xFFFFE3A3);
    const far = Color(0xFF2E3F75);
    const near = Color(0xFF3D5290);
    const wall = Color(0xFF9FB0DA);
    const stone = Color(0xFFF1E6CF);
    const stoneShade = Color(0xFFD5C5A5);
    const ground = Color(0xFF111A3A);

    c.drawCircle(const Offset(298, 38), 20, _fill(moon));
    c.drawCircle(const Offset(289, 32), 18, _fill(sky));
    for (final (x, y, r) in [
      (26.0, 26.0, 1.6), (62.0, 52.0, 1.1), (104.0, 20.0, 1.3), (146.0, 34.0, 1.0),
      (232.0, 18.0, 1.5), (258.0, 62.0, 1.0), (338.0, 76.0, 1.3), (16.0, 80.0, 1.0),
    ]) {
      c.drawCircle(Offset(x, y), r, _fill(moon));
    }

    // Hills, with the Great Wall running along the right one.
    c.drawPath(
      Path()
        ..moveTo(-60, 170)
        ..lineTo(-60, 116)
        ..quadraticBezierTo(30, 62, 120, 130)
        ..lineTo(160, 170)
        ..close(),
      _fill(far),
    );
    c.drawPath(
      Path()
        ..moveTo(170, 170)
        ..quadraticBezierTo(250, 92, 300, 108)
        ..quadraticBezierTo(350, 124, 420, 80)
        ..lineTo(420, 170)
        ..close(),
      _fill(near),
    );
    final ridge = Path()
      ..moveTo(222, 138)
      ..quadraticBezierTo(262, 104, 300, 109)
      ..quadraticBezierTo(342, 118, 392, 90);
    c.drawPath(
      ridge,
      Paint()
        ..color = wall
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    for (final metric in ridge.computeMetrics()) {
      for (var d = 3.0; d < metric.length; d += 9) {
        final p = metric.getTangentForOffset(d)!.position;
        _rect(c, p.dx - 2, p.dy - 6.5, p.dx + 2, p.dy - 2, wall);
      }
    }
    for (final (x, y) in [(262.0, 115.0), (342.0, 113.0)]) {
      _rect(c, x - 8, y - 20, x + 8, y + 6, wall);
      for (var i = -8.0; i <= 4; i += 6) {
        _rect(c, x + i, y - 25, x + i + 4, y - 20, wall);
      }
      _arch(c, x, y - 4, 6, 10, ground);
    }

    // Colosseum: three arcades, the upper wall broken away on the right.
    c.drawPath(
      Path()
        ..moveTo(74, 160)
        ..lineTo(74, 58)
        ..quadraticBezierTo(130, 42, 168, 50)
        ..lineTo(172, 66)
        ..lineTo(186, 68)
        ..lineTo(190, 86)
        ..lineTo(206, 90)
        ..lineTo(210, 106)
        ..lineTo(226, 110)
        ..lineTo(226, 160)
        ..close(),
      _fill(stone),
    );
    _rect(c, 74, 91, 210, 95, stoneShade);
    _rect(c, 74, 125, 226, 129, stoneShade);
    for (var x = 87.0; x <= 215; x += 18) {
      _arch(c, x, 160, 11, 25, sky);
      _arch(c, x, 121, 11, 21, sky);
      if (x <= 195) _arch(c, x, 87, 10, 19, sky);
    }
    for (var x = 87.0; x <= 160; x += 18) {
      _rect(c, x - 3, 57, x + 3, 63, sky);
    }

    _rect(c, -60, 159, 420, 170, ground);

    // Cypresses framing the scene.
    for (final (x, h) in [(34.0, 58.0), (52.0, 40.0), (244.0, 34.0)]) {
      c.drawOval(Rect.fromLTWH(x - h * .13, 161 - h, h * .26, h), _fill(ground));
    }
  }

  void _cultural(Canvas c) {
    const sun = Color(0xFFF2A35C);
    const wall = Color(0xFFFCE5C6);
    const roof = Color(0xFF45190B);
    const wood = Color(0xFF8E2F10);

    c.drawCircle(const Offset(126, 92), 30, _fill(sun));

    // A two-tier palace gate: swept eaves over timber walls on a stone base.
    void eaves(double top, double half, double ridge) {
      final path = Path()
        ..moveTo(85 - ridge, top)
        ..lineTo(85 + ridge, top)
        ..quadraticBezierTo(85 + half - 18, top + 17, 85 + half, top + 13)
        ..lineTo(85 + half - 7, top + 23)
        ..lineTo(85 - half + 7, top + 23)
        ..lineTo(85 - half, top + 13)
        ..quadraticBezierTo(85 - half + 18, top + 17, 85 - ridge, top)
        ..close();
      c.drawPath(path, _fill(roof));
    }

    _rect(c, 46, 108, 124, 132, wall);
    for (var x = 50.0; x <= 116; x += 13) {
      _rect(c, x, 108, x + 4, 132, wood);
    }
    eaves(88, 58, 30);
    _rect(c, 36, 144, 134, 168, wall);
    for (var x = 40.0; x <= 126; x += 17) {
      _rect(c, x, 144, x + 5, 168, wood);
    }
    eaves(122, 72, 46);

    _rect(c, 18, 167, 152, 200, const Color(0xFFE9B98C));
    _rect(c, 18, 167, 152, 171, wall);
    _arch(c, 85, 200, 24, 27, roof);
    _arch(c, 49, 200, 17, 21, roof);
    _arch(c, 121, 200, 17, 21, roof);
    _rect(c, -40, 196, 210, 200, roof);
  }

  void _natural(Canvas c) {
    const sun = Color(0xFFFFC978);
    const far = Color(0xFF4C998C);
    const near = Color(0xFF15514C);
    const snow = Color(0xFFF6F1E7);
    const water = Color(0xFF8CCBBE);
    const pine = Color(0xFF0A302E);

    c.drawCircle(const Offset(128, 78), 22, _fill(sun));
    _poly(c, [-40, 172, 52, 90, 144, 172], far);
    _poly(c, [52, 90, 70, 106, 60, 103, 54, 110, 46, 102, 34, 106], snow);
    _poly(c, [30, 172, 112, 104, 210, 172], near);
    _poly(c, [112, 104, 132, 118, 120, 116, 113, 123, 105, 115, 93, 120], snow);

    _rect(c, -40, 166, 210, 200, water);
    for (final (x, y, w) in [(70.0, 176.0, 46.0), (104.0, 186.0, 34.0), (52.0, 193.0, 24.0)]) {
      _rect(c, x, y, x + w, y + 2, snow);
    }

    void tree(double x, double base, double h) {
      for (var i = 0; i < 3; i++) {
        final y = base - h * .26 * i;
        final half = h * (.28 - .06 * i);
        _poly(c, [x - half, y - h * .08, x, y - h * .5, x + half, y - h * .08], pine);
      }
      _rect(c, x - 1.5, base - h * .1, x + 1.5, base + 2, pine);
    }

    _poly(c, [-40, 164, 46, 176, 62, 200, -40, 200], pine);
    _poly(c, [210, 170, 150, 178, 132, 200, 210, 200], pine);
    tree(14, 172, 52);
    tree(34, 180, 36);
    tree(155, 184, 44);
  }

  /// An amusement park at dusk: Ferris wheel, carousel and coaster.
  void _activities(Canvas c) {
    const ground = Color(0xFF2A1540);
    const cream = Color(0xFFFBEBD0);
    const pink = Color(0xFFE6789A);
    const yellow = Color(0xFFFFD46B);
    const teal = Color(0xFF6FC3B8);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    for (final (x, y) in [
      (30.0, 24.0), (70.0, 54.0), (150.0, 18.0), (204.0, 40.0),
      (330.0, 22.0), (348.0, 66.0), (186.0, 76.0),
    ]) {
      c.drawCircle(Offset(x, y), 1.3, _fill(yellow));
    }

    // Ferris wheel.
    const hub = Offset(92, 80);
    const radius = 62.0;
    _poly(c, [92, 80, 58, 160, 68, 160], cream);
    _poly(c, [92, 80, 126, 160, 116, 160], cream);
    c.drawCircle(hub, radius, stroke(cream, 3));
    for (var i = 0; i < 10; i++) {
      final angle = i * math.pi / 5 - .3;
      final p = hub + Offset(math.cos(angle), math.sin(angle)) * radius;
      c.drawLine(hub, p, stroke(cream, 1.3));
      c.drawPath(
        Path()
          ..moveTo(p.dx - 8, p.dy + 2)
          ..lineTo(p.dx + 8, p.dy + 2)
          ..quadraticBezierTo(p.dx + 7, p.dy + 14, p.dx, p.dy + 14)
          ..quadraticBezierTo(p.dx - 7, p.dy + 14, p.dx - 8, p.dy + 2)
          ..close(),
        _fill([pink, yellow, teal][i % 3]),
      );
    }
    c.drawCircle(hub, 7, _fill(yellow));

    // Carousel.
    _poly(c, [178, 112, 232, 66, 286, 112], pink);
    _poly(c, [205, 112, 232, 66, 220, 112], cream);
    _poly(c, [244, 112, 232, 66, 259, 112], cream);
    c.drawLine(const Offset(232, 66), const Offset(232, 52), stroke(cream, 2));
    _poly(c, [232, 52, 248, 57, 232, 62], yellow);
    _rect(c, 186, 112, 278, 118, cream);
    for (final x in [192.0, 214.0, 246.0, 268.0]) {
      _rect(c, x, 118, x + 4, 160, cream);
    }
    _rect(c, 183, 152, 281, 160, ground);

    // Roller coaster.
    for (final (x, y) in [(286.0, 85.0), (304.0, 75.0), (322.0, 102.0), (340.0, 132.0), (360.0, 126.0)]) {
      c.drawLine(Offset(x, y), Offset(x, 160), stroke(teal, 1.6));
    }
    c.drawPath(
      Path()
        ..moveTo(262, 158)
        ..cubicTo(282, 60, 310, 60, 326, 112)
        ..cubicTo(342, 164, 350, 150, 420, 78),
      stroke(teal, 5),
    );

    _rect(c, -60, 159, 420, 179, ground);
  }

  /// Hot-air balloons over hills at sunrise.
  void _topActivities(Canvas c) {
    const cream = Color(0xFFFBEBD0);
    const yellow = Color(0xFFFFD46B);
    const teal = Color(0xFF6FC3B8);
    const plum = Color(0xFF4B2A63);

    c.drawCircle(const Offset(180, 138), 58, _fill(const Color(0xFFF6B7A0)));
    for (final (x, y, w) in [(30.0, 40.0, 40.0), (246.0, 26.0, 32.0), (300.0, 92.0, 44.0)]) {
      c.drawRRect(
        RRect.fromLTRBR(x, y, x + w, y + 6, const Radius.circular(3)),
        _fill(const Color(0x55FFFFFF)),
      );
    }

    void hill(Color color, List<double> p) => c.drawPath(
          Path()
            ..moveTo(-60, 170)
            ..lineTo(-60, p[0])
            ..quadraticBezierTo(p[1], p[2], p[3], p[4])
            ..quadraticBezierTo(p[5], p[6], 420, p[7])
            ..lineTo(420, 170)
            ..close(),
          _fill(color),
        );
    hill(const Color(0xFF8A3D73), [120, 60, 86, 170, 140, 270, 176, 104]);
    hill(plum, [160, 90, 118, 200, 152, 290, 128, 142]);

    void balloon(double x, double y, double r, Color color, Color stripe) {
      final envelope = Path()
        ..moveTo(x - r * .28, y + r * 1.25)
        ..cubicTo(x - r * 1.5, y + r * .1, x - r, y - r * 1.1, x, y - r * 1.1)
        ..cubicTo(x + r, y - r * 1.1, x + r * 1.5, y + r * .1, x + r * .28, y + r * 1.25)
        ..close();
      c.drawPath(envelope, _fill(color));
      c.save();
      c.clipPath(envelope);
      c.drawOval(Rect.fromLTRB(x - r * .42, y - r * 1.2, x + r * .42, y + r * 1.5), _fill(stripe));
      c.restore();
      final rope = Paint()
        ..color = cream
        ..strokeWidth = 1;
      c.drawLine(Offset(x - r * .26, y + r * 1.25), Offset(x - r * .18, y + r * 1.6), rope);
      c.drawLine(Offset(x + r * .26, y + r * 1.25), Offset(x + r * .18, y + r * 1.6), rope);
      _rect(c, x - r * .22, y + r * 1.55, x + r * .22, y + r * 1.9, const Color(0xFF5A2A18));
    }

    balloon(100, 58, 31, cream, const Color(0xFFD8432F));
    balloon(206, 46, 23, yellow, plum);
    balloon(285, 68, 17, teal, cream);
    balloon(40, 100, 11, yellow, cream);
  }
}
