import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The three alliances, drawn after their logos' symbols.
enum AllianceMark { skyTeam, star, oneworld }

class AllianceIcon extends StatelessWidget {
  const AllianceIcon(this.mark, {super.key, this.size = 40});

  final AllianceMark mark;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _AllianceMarkPainter(
      mark,
      Theme.of(context).textTheme.bodyMedium?.fontFamily,
    ),
  );
}

class _AllianceMarkPainter extends CustomPainter {
  _AllianceMarkPainter(this.mark, this.fontFamily);

  final AllianceMark mark;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    // Everything is drawn on a 100 x 100 board.
    canvas.scale(size.width / 100, size.height / 100);
    if (mark != AllianceMark.oneworld) {
      final tile = RRect.fromRectAndRadius(
        const Rect.fromLTWH(.75, .75, 98.5, 98.5),
        const Radius.circular(24),
      );
      canvas.drawRRect(tile, Paint()..color = Colors.white);
      canvas.drawRRect(
        tile,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFDDE1E8),
      );
    }
    switch (mark) {
      case AllianceMark.skyTeam:
        _sky(canvas);
      case AllianceMark.star:
        _star(canvas);
      case AllianceMark.oneworld:
        _world(canvas);
    }
  }

  /// Three flowing ribbons inside an open ring.
  void _sky(Canvas canvas) {
    const navy = Color(0xFF1B3377);
    final ink = Paint()..color = navy;
    canvas.save();
    canvas.translate(50, 50);
    canvas.scale(.196);
    canvas.translate(-238, -228);

    // The ring: thin at both tips, open at the upper left.
    const from = -62 * math.pi / 180, sweep = 226 * math.pi / 180;
    final outer = <Offset>[], inner = <Offset>[];
    for (var i = 0; i <= 60; i++) {
      final t = i / 60;
      final angle = from + sweep * t;
      final radius = 207 + 12 * t + 7 * math.sin(math.pi * t);
      final half = 1.5 + 11 * math.pow(math.sin(math.pi * t), .6).toDouble();
      final direction = Offset(math.cos(angle), math.sin(angle));
      outer.add(const Offset(236, 215) + direction * (radius + half));
      inner.add(const Offset(236, 215) + direction * (radius - half));
    }
    canvas.drawPath(
      Path()..addPolygon([...outer, ...inner.reversed], true),
      ink,
    );

    // A stroke whose width follows [widths], given as (position, width).
    void ribbon(Path path, List<(double, double)> widths) {
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d <= metric.length; d += 1.5) {
          final t = d / metric.length;
          var i = 1;
          while (i < widths.length - 1 && widths[i].$1 < t) {
            i++;
          }
          final (a, from) = widths[i - 1];
          final (b, to) = widths[i];
          final width = from + (to - from) * ((t - a) / (b - a)).clamp(0, 1);
          canvas.drawCircle(
            metric.getTangentForOffset(d)!.position,
            width / 2,
            ink,
          );
        }
      }
    }

    // Top ribbon, ending in the left loop.
    ribbon(
      Path()
        ..moveTo(337, 142)
        ..cubicTo(310, 112, 270, 118, 235, 150)
        ..cubicTo(190, 192, 150, 250, 105, 250)
        ..cubicTo(60, 250, 55, 215, 90, 202)
        ..cubicTo(105, 196, 135, 194, 165, 198),
      const [(0, 4), (.2, 21), (.55, 20), (.78, 15), (1, 11)],
    );
    // The thin crossing line, the right loop and the bottom ribbon.
    ribbon(
      Path()
        ..moveTo(165, 198)
        ..cubicTo(220, 208, 280, 236, 330, 243)
        ..cubicTo(375, 248, 400, 232, 390, 213)
        ..cubicTo(378, 192, 338, 202, 312, 224)
        ..cubicTo(260, 270, 222, 340, 175, 344)
        ..cubicTo(155, 346, 140, 340, 130, 330),
      const [(0, 11), (.3, 11), (.45, 18), (.7, 21), (.85, 22), (1, 4)],
    );
    // Middle ribbon.
    ribbon(
      Path()
        ..moveTo(357, 176)
        ..cubicTo(330, 156, 295, 160, 260, 193)
        ..cubicTo(215, 236, 182, 292, 150, 294)
        ..cubicTo(138, 295, 128, 291, 122, 284),
      const [(0, 4), (.3, 21), (.75, 21), (1, 4)],
    );
    canvas.restore();
  }

  /// Five faceted triangles set around a star-shaped space.
  void _star(Canvas canvas) {
    const tones = [Color(0xFFC9CACD), Color(0xFF999A9D), Color(0xFF595A5D)];
    const light = Offset(-1, -.7);
    canvas.save();
    canvas.translate(50, 52);
    canvas.scale(.62);
    for (var k = 0; k < 5; k++) {
      final turn = k * 2 * math.pi / 5;
      Offset rotate(double x, double y) => Offset(
        x * math.cos(turn) - y * math.sin(turn),
        x * math.sin(turn) + y * math.cos(turn),
      );
      // Apex, lower left and lower right of the top triangle.
      final corners = [rotate(2, -73), rotate(-33, -31), rotate(16, -24)];
      final centre = (corners[0] + corners[1] + corners[2]) / 3;
      final faces = [
        for (var i = 0; i < 3; i++) (corners[i], corners[(i + 1) % 3]),
      ];
      double lit((Offset, Offset) face) {
        final out = (face.$1 + face.$2) / 2 - centre;
        return (out.dx * light.dx + out.dy * light.dy) / out.distance;
      }

      faces.sort((a, b) => lit(b).compareTo(lit(a)));
      for (var i = 0; i < 3; i++) {
        canvas.drawPath(
          Path()..addPolygon([faces[i].$1, faces[i].$2, centre], true),
          Paint()..color = tones[i],
        );
      }
    }
    canvas.restore();
  }

  /// The navy ball with the name across it.
  void _world(Canvas canvas) {
    canvas.drawCircle(
      const Offset(50, 50),
      50,
      Paint()..color = const Color(0xFF140C80),
    );
    final style = TextStyle(
      fontFamily: fontFamily,
      color: Colors.white,
      fontSize: 40,
      letterSpacing: -1.5,
      height: 1,
    );
    final name = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        style: style,
        children: const [
          TextSpan(
            text: 'one',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          TextSpan(
            text: 'world',
            style: TextStyle(fontWeight: FontWeight.w300),
          ),
        ],
      ),
    )..layout();
    canvas.save();
    canvas.translate(50, 50);
    canvas.scale(86 / name.width);
    name.paint(canvas, Offset(-name.width / 2, -name.height / 2));
    canvas.restore();
    name.dispose();
  }

  @override
  bool shouldRepaint(_AllianceMarkPainter old) => old.mark != mark || old.fontFamily != fontFamily;
}
