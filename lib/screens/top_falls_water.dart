part of 'top_falls_screen.dart';

/// Water on the painted cliffs. A fall that has just been checked pours down
/// from its lip; after that it keeps flowing.
class _Water extends StatefulWidget {
  const _Water({required this.running});

  final List<bool> running;

  @override
  State<_Water> createState() => _WaterState();
}

class _WaterState extends State<_Water> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((elapsed) {
    _time.value = _base + elapsed.inMicroseconds / 1e6;
  });
  final _time = ValueNotifier<double>(0);
  double _base = 0;

  /// When each fall began to pour, on the [_time] clock.
  late final List<double?> _since = [
    for (final running in widget.running) running ? -100.0 : null,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Water oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (var i = 0; i < _since.length; i++) {
      if (!widget.running[i]) {
        _since[i] = null;
      } else {
        _since[i] ??= _time.value;
      }
    }
    _sync();
  }

  void _sync() {
    final flow = widget.running.contains(true) &&
        !MediaQuery.disableAnimationsOf(context);
    if (flow && !_ticker.isActive) {
      _base = _time.value;
      _ticker.start();
    } else if (!flow && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _WaterPainter(
              _time,
              List.of(_since),
              still: MediaQuery.disableAnimationsOf(context),
            ),
          ),
        ),
      );
}

class _WaterPainter extends CustomPainter {
  _WaterPainter(this.time, this.since, {required this.still})
      : super(repaint: time);

  final ValueNotifier<double> time;
  final List<double?> since;
  final bool still;

  /// Seconds for the first water to reach the foot.
  static const _pour = 2.6;

  static double _random(int a, int b) {
    final v = math.sin(a * 127.1 + b * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _paintingSize.width;
    // One column of the painting, and one phone point, in painted pixels.
    final column = _paintingSize.width / 10;
    canvas.save();
    canvas.scale(scale);
    const point = 3.0;
    for (var i = 0; i < since.length; i++) {
      final began = since[i];
      if (began == null) continue;
      final front =
          still ? 1.0 : ((time.value - began) / _pour).clamp(0.0, 1.0);
      // Falling water gathers speed.
      final reach = front * front * (1.6 - .6 * front);
      final height = _topMetres(i) * _pixelsPerMetre;
      final top = _paintingGround - height;
      final centre = (i + .5) * column;
      // One unbroken stream: the painted tiers are joined, ledge to ledge.
      final path = [
        for (final run in _courses[i])
          for (var k = 0; k + 2 < run.length; k += 3)
            (
              Offset(centre + run[k] * column, top + run[k + 1] * height),
              run[k + 2] * point,
              run[k + 1],
            ),
      ];
      if (reach > path.first.$3) _fall(canvas, path, reach, i * 31);
    }
    canvas.restore();
  }

  static double _topMetres(int i) =>
      const [979.0, 948, 914, 900, 896, 864, 860, 840, 840, 836][i].toDouble();

  void _fall(Canvas canvas, List<(Offset, double, double)> path, double reach,
      int seed) {
    // Cut the course where the water has got to.
    final wet = <(Offset, double)>[(path.first.$1, path.first.$2)];
    for (var k = 1; k < path.length; k++) {
      final (from, fromWidth, fromT) = path[k - 1];
      final (to, width, t) = path[k];
      if (t <= reach) {
        wet.add((to, width));
      } else {
        final f = ((reach - fromT) / (t - fromT)).clamp(0.0, 1.0);
        wet.add((
          Offset.lerp(from, to, f)!,
          ui.lerpDouble(fromWidth, width, f)!
        ));
        break;
      }
    }
    final bounds = [
      for (var k = 1; k < wet.length; k++) (wet[k].$1 - wet[k - 1].$1).distance
    ];
    final length = bounds.fold(0.0, (a, b) => a + b);
    if (length < 1) return;

    (Offset, double) at(double d) {
      var rest = d.clamp(0.0, length);
      for (var k = 0; k < bounds.length; k++) {
        if (rest <= bounds[k] || k == bounds.length - 1) {
          final f = bounds[k] == 0 ? 0.0 : rest / bounds[k];
          return (
            Offset.lerp(wet[k].$1, wet[k + 1].$1, f)!,
            ui.lerpDouble(wet[k].$2, wet[k + 1].$2, f)!
          );
        }
        rest -= bounds[k];
      }
      return wet.last;
    }

    Path sheet(double widen) {
      const step = 16.0;
      final count = (length / step).ceil();
      final left = <Offset>[], right = <Offset>[];
      for (var n = 0; n <= count; n++) {
        final d = length * n / count;
        final (p, w) = at(d);
        final sway =
            math.sin(d / 37 - time.value * 7 + seed) * math.min(w * .09, 3.5);
        final half = w * widen / 2 * (.9 + .2 * _random(seed, n));
        left.add(p.translate(sway - half, 0));
        right.add(p.translate(sway + half, 0));
      }
      return Path()..addPolygon([...left, ...right.reversed], true);
    }

    // Spray round the sheet, the sheet itself, and its bright heart.
    canvas.drawPath(
        sheet(2.1),
        Paint()
          ..color = const Color(0x40DCF2FF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
    canvas.drawPath(
        sheet(1),
        Paint()
          ..color = const Color(0xB8D4ECFA)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6));
    canvas.drawPath(
        sheet(.42),
        Paint()
          ..color = const Color(0xD9FFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2));

    // Threads of water racing downward.
    final threads = (length / 14).round().clamp(5, 90);
    final streak = Paint()..strokeCap = StrokeCap.round;
    for (var n = 0; n < threads; n++) {
      final speed = .55 + .5 * _random(seed, n + 500);
      final phase = (_random(seed, n) + time.value * speed * 420 / length) % 1;
      final d = length * phase;
      final (p, w) = at(d);
      final (q, _) = at(d + 12 + 34 * phase);
      final across = (_random(n, seed) - .5) * w * .95;
      streak
        ..strokeWidth = 1.1 + 2.1 * _random(n, seed + 3)
        ..color = (n.isEven ? Colors.white : const Color(0xFF9FD0EC))
            .withValues(alpha: .45 + .5 * _random(seed + 1, n));
      canvas.drawLine(
          p.translate(across, 0), q.translate(across * 1.08, 0), streak);
    }

    // Mist boiling up where the water lands, and at its leading edge.
    final (foot, width) = wet.last;
    final radius = width * .55 + 9;
    final puff = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    for (var n = 0; n < 9; n++) {
      final phase = (_random(seed, n + 40) + time.value * .55) % 1;
      final side = (_random(n, seed + 9) - .5) * 2;
      puff.color = Colors.white.withValues(alpha: .5 * (1 - phase));
      canvas.drawCircle(
          foot.translate(side * radius * (.5 + phase * 1.5),
              5 - phase * radius * 1.3),
          radius * (.32 + phase * .55),
          puff);
    }
    final drop = Paint();
    for (var n = 0; n < 16; n++) {
      final phase = (_random(seed + 5, n) + time.value * 1.3) % 1;
      final side = (_random(n, seed + 6) - .5) * 2;
      drop.color = Colors.white.withValues(alpha: .9 * (1 - phase));
      canvas.drawCircle(
          foot.translate(side * radius * 2 * phase,
              -radius * 3.2 * phase * (1 - phase)),
          1.2 + _random(n, seed) * 1.6,
          drop);
    }
  }

  @override
  bool shouldRepaint(_WaterPainter old) => true;
}
