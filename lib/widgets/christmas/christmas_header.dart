import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Colours shared by the Christmas home theme and the sale UI.
class ChristmasColors {
  ChristmasColors._();
  static const Color red = Color(0xFFD62F3C);
  static const Color skyTop = Color(0xFFA9CDF3); // top row of header_winter.png
  static const List<Color> sale = [
    Color(0xFFB5172A),
    Color(0xFFE23D48),
    Color(0xFFF0525A),
  ];
  static const Color gold = Color(0xFFFFD166);
}

/// Winter landscape with string lights and falling snow, behind the Travelog
/// title on My Trips. Fills its parent.
class ChristmasHeaderBackground extends StatelessWidget {
  const ChristmasHeaderBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: AssetImage('assets/christmas/header_winter.png'),
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
            CustomPaint(painter: _LightsPainter()),
            Snowfall(),
          ],
        ),
      ),
    );
  }
}

class Snowfall extends StatefulWidget {
  final int count;
  const Snowfall({super.key, this.count = 34});

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _SnowPainter(_controller, widget.count)),
  );
}

class _SnowPainter extends CustomPainter {
  final Animation<double> t;
  final int count;
  _SnowPainter(this.t, this.count) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(11);
    final paint = Paint();
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < count; i++) {
      final x = rnd.nextDouble();
      final y0 = rnd.nextDouble();
      final r = 1.2 + rnd.nextDouble() * 2.0;
      // Whole laps per loop, so the animation repeats without a jump.
      final laps = 2 + rnd.nextInt(3);
      final phase = rnd.nextDouble() * 2 * math.pi;
      final y = (y0 + t.value * laps) % 1.0;
      final sway = math.sin(t.value * 2 * math.pi * laps + phase) * 8;
      paint.color = Colors.white.withValues(
        alpha: (0.55 + r * 0.14) * (1 - y * y * 0.7),
      );
      canvas.drawCircle(
        Offset(x * size.width + sway, y * (size.height + 8) - 4),
        r,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.count != count;
}

/// A drooping string of lights along the top edge.
class _LightsPainter extends CustomPainter {
  const _LightsPainter();

  static const _bulbs = [
    Color(0xFFFF5A5F),
    Color(0xFFFFD166),
    Color(0xFF34C38F),
    Color(0xFFFFFFFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final swags = (size.width / 130).round().clamp(2, 12);
    final w = size.width / swags;
    final wire = Paint()
      ..color = const Color(0xFF3B5B7A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    double yAt(double f) => 1 + 4 * 11 * f * (1 - f);
    var n = 0;
    for (var s = 0; s < swags; s++) {
      final path = Path()..moveTo(s * w, yAt(0));
      for (var k = 1; k <= 16; k++) {
        path.lineTo((s + k / 16) * w, yAt(k / 16));
      }
      canvas.drawPath(path, wire);
      for (final f in const [0.08, 0.29, 0.5, 0.71, 0.92]) {
        final c = Offset((s + f) * w, yAt(f) + 4.5);
        final color = _bulbs[n++ % _bulbs.length];
        canvas.drawCircle(
          c,
          5.5,
          Paint()
            ..color = color.withValues(alpha: 0.4)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        canvas.drawOval(
          Rect.fromCenter(center: c, width: 5, height: 7),
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LightsPainter old) => false;
}
