// Shared look of the flight deck: colours, dot-matrix text, split flaps, maps.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:country_flags/country_flags.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:provider/provider.dart';

abstract final class Deck {
  static const ink = Color(0xFF08090E);
  static const sheet = Color(0xFF14161D);
  static const tile = Color(0xFF1E212B);
  static const line = Color(0xFF2C303C);
  static const text = Color(0xFFF5F6FA);
  static const muted = Color(0xFF9AA0B2);
  static const green = Color(0xFF3DDC84);
  static const amber = Color(0xFFFFC53D);
  static const red = Color(0xFFFF5A4F);
  static const blue = Color(0xFF5AA9FF);
  static const violet = Color(0xFF8E6BFF);
}

const _tabular = [ui.FontFeature.tabularFigures()];

TextStyle deckText(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = Deck.text,
  double? height,
  double? spacing,
}) => TextStyle(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: spacing,
  fontFeatures: _tabular,
);

/// One line that shrinks instead of overflowing.
class Fit extends StatelessWidget {
  const Fit(this.text, this.style, {super.key, this.align = Alignment.centerLeft});
  final String text;
  final TextStyle style;
  final Alignment align;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: align,
    child: Text(text, maxLines: 1, style: style),
  );
}

class Flag extends StatelessWidget {
  const Flag(this.country, {super.key, this.width = 22});
  final String country;
  final double width;

  @override
  Widget build(BuildContext context) {
    final code = country.toUpperCase() == 'KS' ? 'XK' : country;
    return code.length != 2
        ? SizedBox(width: width)
        : CountryFlag.fromCountryCode(
            code,
            theme: ImageTheme(
              width: width,
              height: width * .68,
              shape: RoundedRectangle(width * .12),
            ),
          );
  }
}

// ---------------------------------------------------------- dot matrix

const _glyphs = <String, List<int>>{
  ' ': [0, 0, 0, 0, 0, 0, 0],
  'A': [14, 17, 17, 31, 17, 17, 17],
  'B': [30, 17, 17, 30, 17, 17, 30],
  'C': [14, 17, 16, 16, 16, 17, 14],
  'D': [30, 17, 17, 17, 17, 17, 30],
  'E': [31, 16, 16, 30, 16, 16, 31],
  'F': [31, 16, 16, 30, 16, 16, 16],
  'G': [14, 17, 16, 23, 17, 17, 15],
  'H': [17, 17, 17, 31, 17, 17, 17],
  'I': [14, 4, 4, 4, 4, 4, 14],
  'J': [7, 2, 2, 2, 2, 18, 12],
  'K': [17, 18, 20, 24, 20, 18, 17],
  'L': [16, 16, 16, 16, 16, 16, 31],
  'M': [17, 27, 21, 21, 17, 17, 17],
  'N': [17, 25, 21, 19, 17, 17, 17],
  'O': [14, 17, 17, 17, 17, 17, 14],
  'P': [30, 17, 17, 30, 16, 16, 16],
  'Q': [14, 17, 17, 17, 21, 18, 13],
  'R': [30, 17, 17, 30, 20, 18, 17],
  'S': [15, 16, 16, 14, 1, 1, 30],
  'T': [31, 4, 4, 4, 4, 4, 4],
  'U': [17, 17, 17, 17, 17, 17, 14],
  'V': [17, 17, 17, 17, 17, 10, 4],
  'W': [17, 17, 17, 21, 21, 21, 10],
  'X': [17, 17, 10, 4, 10, 17, 17],
  'Y': [17, 17, 10, 4, 4, 4, 4],
  'Z': [31, 1, 2, 4, 8, 16, 31],
  '0': [14, 17, 19, 21, 25, 17, 14],
  '1': [4, 12, 4, 4, 4, 4, 14],
  '2': [14, 17, 1, 2, 4, 8, 31],
  '3': [31, 2, 4, 2, 1, 17, 14],
  '4': [2, 6, 10, 18, 31, 2, 2],
  '5': [31, 16, 30, 1, 1, 17, 14],
  '6': [6, 8, 16, 30, 17, 17, 14],
  '7': [31, 1, 2, 4, 8, 8, 8],
  '8': [14, 17, 17, 14, 17, 17, 14],
  '9': [14, 17, 17, 15, 1, 2, 12],
  '-': [0, 0, 0, 31, 0, 0, 0],
  ':': [0, 4, 4, 0, 4, 4, 0],
  '.': [0, 0, 0, 0, 0, 12, 12],
  '/': [1, 1, 2, 4, 8, 16, 16],
  '+': [0, 4, 4, 31, 4, 4, 0],
  '>': [8, 4, 2, 1, 2, 4, 8],
  '%': [24, 25, 2, 4, 8, 19, 3],
  '!': [4, 4, 4, 4, 4, 0, 4],
};

/// Text on an LED board. Characters without a glyph show as a blank.
class DotMatrix extends StatelessWidget {
  const DotMatrix(this.spans, {super.key, this.dot = 2, this.dim});
  final List<(String, Color)> spans;
  final double dot;
  final Color? dim;

  @override
  Widget build(BuildContext context) {
    final length = spans.fold(0, (n, s) => n + s.$1.length);
    return Semantics(
      label: spans.map((s) => s.$1).join(),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: CustomPaint(
          size: Size(math.max(1, length * 6 - 1) * dot, 7 * dot),
          painter: _DotPainter(spans, dot, dim),
        ),
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.spans, this.dot, this.dim);
  final List<(String, Color)> spans;
  final double dot;
  final Color? dim;

  @override
  void paint(Canvas canvas, Size size) {
    var column = 0;
    for (final (text, color) in spans) {
      final on = Paint()..color = color;
      final off = dim == null ? null : (Paint()..color = dim!);
      for (final char in text.toUpperCase().split('')) {
        final rows = _glyphs[char] ?? _glyphs[' ']!;
        for (var y = 0; y < 7; y++) {
          for (var x = 0; x < 5; x++) {
            final lit = rows[y] >> (4 - x) & 1 == 1;
            final paint = lit ? on : off;
            if (paint == null) continue;
            canvas.drawCircle(
              Offset((column + x + .5) * dot, (y + .5) * dot),
              dot * .44,
              paint,
            );
          }
        }
        column += 6;
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.spans != spans || old.dot != dot;
}

// ---------------------------------------------------------- split flap

/// One tile of a departures board. It clatters through the alphabet to its
/// letter unless animations are off.
class Flap extends StatefulWidget {
  const Flap(
    this.char, {
    super.key,
    this.width = 24,
    this.height = 34,
    this.color = Colors.white,
    this.background = const Color(0xFF1B1D24),
    this.delay = Duration.zero,
    this.animate = true,
  });
  final String char;
  final double width, height;
  final Color color, background;
  final Duration delay;
  final bool animate;

  @override
  State<Flap> createState() => _FlapState();
}

class _FlapState extends State<Flap> with SingleTickerProviderStateMixin {
  static const _drum = ' ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:-.+/';
  late final _controller = AnimationController(vsync: this);
  int _start = 0;

  int _slot(String c) {
    final i = _drum.indexOf(c.toUpperCase());
    return i;
  }

  @override
  void initState() {
    super.initState();
    _run(' ');
  }

  @override
  void didUpdateWidget(Flap old) {
    super.didUpdateWidget(old);
    if (old.char != widget.char) _run(old.char);
  }

  Future<void> _run(String from) async {
    _start = math.max(0, _slot(from));
    final target = _slot(widget.char);
    if (!widget.animate || target < 0) {
      _controller.value = 1;
      return;
    }
    final steps = (target - _start) % _drum.length;
    _controller
      ..value = 0
      ..duration = widget.delay + Duration(milliseconds: 180 + steps * 26);
    try {
      await _controller.forward();
    } on TickerCanceled {
      // The board was closed while it was still turning.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _half(String char, {required bool top}) => ClipRect(
    child: Align(
      alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
      heightFactor: .5,
      child: Container(
        width: widget.width,
        height: widget.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.width * .14),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, .5, .5, 1],
            colors: [
              Color.lerp(widget.background, Colors.white, .05)!,
              widget.background,
              Color.lerp(widget.background, Colors.black, .28)!,
              Color.lerp(widget.background, Colors.black, .12)!,
            ],
          ),
        ),
        child: Text(
          char,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: widget.height * .68,
            height: 1,
            fontWeight: FontWeight.w600,
            color: widget.color,
            fontFeatures: _tabular,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    height: widget.height,
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final target = _slot(widget.char);
        if (_controller.value >= 1 || target < 0) {
          return _still(widget.char);
        }
        final total = _controller.duration!.inMilliseconds;
        final run = total - widget.delay.inMilliseconds;
        final at =
            ((_controller.value * total - widget.delay.inMilliseconds) / run)
                .clamp(0.0, 1.0);
        final steps = (target - _start) % _drum.length;
        final exact = at * steps;
        final now = _drum[(_start + exact.floor()) % _drum.length];
        final next = _drum[(_start + exact.floor() + 1) % _drum.length];
        final turn = exact - exact.floor();
        if (at <= 0 || steps == 0) return _still(now);
        // The upper leaf falls over the lower one.
        return Stack(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [_half(next, top: true), _half(now, top: false)],
            ),
            Positioned(
              top: turn < .5 ? 0 : widget.height / 2,
              child: Transform(
                alignment: turn < .5
                    ? Alignment.bottomCenter
                    : Alignment.topCenter,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .004)
                  ..rotateX(turn < .5 ? -turn * math.pi : (1 - turn) * math.pi),
                child: turn < .5
                    ? _half(now, top: true)
                    : _half(next, top: false),
              ),
            ),
            _seam(),
          ],
        );
      },
    ),
  );

  Widget _still(String char) => Stack(
    children: [
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [_half(char, top: true), _half(char, top: false)],
      ),
      _seam(),
    ],
  );

  Widget _seam() => Positioned(
    left: 0,
    right: 0,
    top: widget.height / 2 - .5,
    child: Container(height: 1, color: Colors.black.withValues(alpha: .65)),
  );
}

class FlapText extends StatelessWidget {
  const FlapText(
    this.text, {
    super.key,
    this.length,
    this.width = 24,
    this.height = 34,
    this.gap = 3,
    this.color = Colors.white,
    this.background = const Color(0xFF1B1D24),
    this.delay = Duration.zero,
    this.animate = true,
  });
  final String text;
  final int? length;
  final double width, height, gap;
  final Color color, background;
  final Duration delay;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final size = length ?? text.length;
    final shown = text.padRight(size).substring(0, size);
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < size; i++)
              Padding(
                padding: EdgeInsets.only(right: i == size - 1 ? 0 : gap),
                child: Flap(
                  shown[i],
                  width: width,
                  height: height,
                  color: color,
                  background: background,
                  animate: animate &&
                      !(MediaQuery.maybeOf(context)?.disableAnimations ??
                          false),
                  delay: delay + Duration(milliseconds: i * 35),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- map

class MapSkin {
  const MapSkin({
    this.sea = const Color(0xFF080B14),
    this.land = const Color(0xFF1C2233),
    this.border = const Color(0xFF2E3750),
    this.route = const Color(0xFFFFFFFF),
    this.dot = const Color(0xFFFFFFFF),
    this.plane = const Color(0xFFFFFFFF),
    this.glow = true,
    this.dots = true,
  });
  final Color sea, land, border, route, dot, plane;
  final bool glow, dots;
}

/// The world, or a frame around [focus], with routes, night and a plane.
class DeckMapPainter extends CustomPainter {
  DeckMapPainter({
    required this.world,
    required this.routes,
    this.weights,
    this.skin = const MapSkin(),
    this.focus,
    this.progress,
    this.now,
    this.inset = EdgeInsets.zero,
    this.reveal = 1,
    this.faint = false,
    this.flying,
  });

  /// A flight under way on the whole map: its route and how far it is.
  final ((Airport, Airport), double)? flying;

  /// Draws [focus] dimly, for a cancelled flight.
  final bool faint;

  final ui.Path? world;
  final List<(Airport, Airport)> routes;

  /// Times each route was flown; thicker lines for more.
  final List<int>? weights;
  final MapSkin skin;

  /// Frames the map on this route and draws the plane on it.
  final (Airport, Airport)? focus;
  final double? progress;

  /// Shades the night side for this moment.
  final DateTime? now;

  /// Space covered by other widgets, kept free of the route.
  final EdgeInsets inset;

  /// How much of every route is drawn, for the draw-on effect.
  final double reveal;

  static List<Offset> _joined(List<List<Offset>> parts) {
    final out = <Offset>[];
    var shift = 0.0;
    for (final part in parts) {
      for (final p in part) {
        if (out.isNotEmpty) {
          final gap = p.dx + shift - out.last.dx;
          if (gap > worldSize / 2) shift -= worldSize;
          if (gap < -worldSize / 2) shift += worldSize;
        }
        out.add(Offset(p.dx + shift, p.dy));
      }
    }
    return out;
  }

  Rect _frame(Size size, List<Offset>? line) {
    if (line == null) {
      const width = worldSize;
      return Rect.fromCenter(
        center: mercator(22, 10),
        width: width,
        height: width * size.height / size.width,
      );
    }
    var box = Rect.fromPoints(line.first, line.first);
    for (final p in line) {
      box = box.expandToInclude(Rect.fromPoints(p, p));
    }
    final free = inset.deflateSize(size);
    var w = math.max(box.width, 26) * 1.35, h = math.max(box.height, 18) * 1.6;
    if (w / h < free.width / free.height) {
      w = h * free.width / free.height;
    } else {
      h = w * free.height / free.width;
    }
    final scale = free.width / w;
    final left = box.center.dx - w / 2 - inset.left / scale;
    final top = box.center.dy - h / 2 - inset.top / scale;
    return Rect.fromLTWH(left, top, size.width / scale, size.height / scale);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = skin.sea);
    final focused = focus;
    final main = focused == null
        ? null
        : _joined(greatCircle(focused.$1, focused.$2, steps: 80));
    final frame = _frame(size, main);
    final scale = size.width / frame.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    canvas.translate(-frame.left, -frame.top);

    final outline = world;
    for (final shift in const [-worldSize, 0.0, worldSize]) {
      if (frame.right < shift || frame.left > shift + worldSize) continue;
      canvas.save();
      canvas.translate(shift, 0);
      if (outline != null) {
        canvas.drawPath(outline, Paint()..color = skin.land);
        canvas.drawPath(
          outline,
          Paint()
            ..color = skin.border
            ..style = PaintingStyle.stroke
            ..strokeWidth = .6 / scale,
        );
      }
      if (now != null) _night(canvas, scale);
      canvas.restore();
    }

    final most = weights == null || weights!.isEmpty
        ? 1
        : weights!.reduce(math.max);
    for (var i = 0; i < routes.length; i++) {
      final r = routes[i];
      if (focused != null &&
          r.$1.iataCode == focused.$1.iataCode &&
          r.$2.iataCode == focused.$2.iataCode) {
        continue;
      }
      final weight = weights == null ? 1 : weights![i];
      final width = 1.1 + (most <= 1 ? 0 : 1.7 * (weight - 1) / (most - 1));
      for (final part in greatCircle(r.$1, r.$2)) {
        if (part.length < 2) continue;
        _line(canvas, part, width / scale, focused == null ? .95 : .18);
      }
    }
    if (skin.dots) {
      for (final r in routes) {
        for (final a in [r.$1, r.$2]) {
          _dot(canvas, mercator(a.latitude, a.longitude), 1.9 / scale,
              focused == null ? 1 : .35);
        }
      }
    }
    if (main != null) _focus(canvas, main, scale);
    if (flying case (final route, final t)?) _fly(canvas, route, t, scale);
    canvas.restore();
  }

  void _fly(Canvas canvas, (Airport, Airport) route, double t, double scale) {
    // The line may come in two parts, one on each edge of the map.
    final metrics = [
      for (final part in greatCircle(route.$1, route.$2, steps: 60))
        if (part.length > 1) ...(ui.Path()..addPolygon(part, false)).computeMetrics(),
    ];
    var left = metrics.fold(0.0, (n, m) => n + m.length) * t;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    ui.Tangent? head;
    for (final m in metrics) {
      final piece = math.min(left, m.length);
      final path = m.extractPath(0, piece);
      canvas.drawPath(path, line..color = skin.route.withValues(alpha: .25)..strokeWidth = 8 / scale);
      canvas.drawPath(path, line..color = skin.route..strokeWidth = 2.4 / scale);
      head = m.getTangentForOffset(piece) ?? head;
      left -= piece;
      if (left <= 0) break;
    }
    if (head == null) return;
    canvas.save();
    canvas.translate(head.position.dx, head.position.dy);
    canvas.rotate(math.atan2(head.vector.dy, head.vector.dx) + math.pi / 2);
    canvas.scale(1 / scale);
    final plane = topPlane(24);
    canvas.drawPath(
      plane,
      Paint()
        ..color = skin.sea
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    canvas.drawPath(plane, Paint()..color = skin.plane);
    canvas.restore();
  }

  void _line(Canvas canvas, List<Offset> points, double width, double alpha) {
    var path = ui.Path()..addPolygon(points, false);
    if (reveal < 1) {
      final cut = ui.Path();
      for (final metric in path.computeMetrics()) {
        cut.addPath(metric.extractPath(0, metric.length * reveal), Offset.zero);
      }
      path = cut;
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    if (skin.glow) {
      canvas.drawPath(
        path,
        paint
          ..color = skin.route.withValues(alpha: alpha * .16)
          ..strokeWidth = width * 4,
      );
    }
    canvas.drawPath(
      path,
      paint
        ..color = skin.route.withValues(alpha: alpha)
        ..strokeWidth = width,
    );
  }

  void _dot(Canvas canvas, Offset at, double radius, double alpha) =>
      canvas.drawCircle(
        at,
        radius,
        Paint()..color = skin.dot.withValues(alpha: alpha),
      );

  void _focus(Canvas canvas, List<Offset> line, double scale) {
    final path = ui.Path()..addPolygon(line, false);
    final metric = path.computeMetrics().firstOrNull;
    if (metric == null) return;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      path,
      base
        ..color = skin.route.withValues(alpha: progress == null && !faint ? .95 : .28)
        ..strokeWidth = 2.6 / scale,
    );
    final t = progress;
    if (t != null) {
      final flown = metric.extractPath(0, metric.length * t);
      canvas.drawPath(
        flown,
        base
          ..color = skin.route.withValues(alpha: .2)
          ..strokeWidth = 9 / scale,
      );
      canvas.drawPath(
        flown,
        base
          ..color = skin.route
          ..strokeWidth = 3 / scale,
      );
    }
    for (final p in [line.first, line.last]) {
      canvas.drawCircle(p, 6 / scale, Paint()..color = skin.sea);
      canvas.drawCircle(p, 4 / scale, Paint()..color = skin.dot);
    }
    if (t == null) return;
    final spot = metric.getTangentForOffset(metric.length * t);
    if (spot == null) return;
    canvas.save();
    canvas.translate(spot.position.dx, spot.position.dy);
    canvas.rotate(math.atan2(spot.vector.dy, spot.vector.dx) + math.pi / 2);
    canvas.scale(1 / scale);
    canvas.drawCircle(
      Offset.zero,
      19,
      Paint()..color = skin.route.withValues(alpha: .18),
    );
    final plane = topPlane(30);
    canvas.drawPath(
      plane,
      Paint()
        ..color = skin.sea
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    canvas.drawPath(plane, Paint()..color = skin.plane);
    canvas.restore();
  }

  void _night(Canvas canvas, double scale) {
    // One column per 4 degrees, dark from the terminator to the night pole.
    const step = 4;
    final day = ui.Path();
    for (var lon = -180; lon < 180; lon += step) {
      final mid = lon + step / 2;
      double? edge;
      final northDark = sunAltitude(84, mid, now!) < 0;
      for (var lat = 84; lat >= -84; lat -= 3) {
        if ((sunAltitude(lat.toDouble(), mid, now!) < 0) != northDark) {
          edge = lat + 1.5;
          break;
        }
      }
      if (edge == null && !northDark) continue;
      final top = mercator(northDark ? 84 : edge!, lon.toDouble());
      final bottom = mercator(
        northDark ? (edge ?? -84) : -84,
        (lon + step).toDouble(),
      );
      day.addRect(Rect.fromPoints(top, bottom).inflate(.05));
    }
    canvas.drawPath(
      day,
      Paint()
        ..color = Colors.black.withValues(alpha: .34)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 / scale.clamp(.2, 4)),
    );
  }

  @override
  bool shouldRepaint(DeckMapPainter old) =>
      old.world != world ||
      !listEquals(old.routes, routes) ||
      old.faint != faint ||
      old.flying != flying ||
      old.focus != focus ||
      old.progress != progress ||
      old.reveal != reveal ||
      old.skin != skin ||
      old.now?.minute != now?.minute;
}

/// An airliner from above, nose up, [size] tall, centred on the origin.
ui.Path topPlane(double size) {
  final path = ui.Path()
    ..moveTo(0, -50)
    ..cubicTo(4, -50, 5.5, -42, 5.5, -34)
    ..lineTo(5.5, -15)
    ..lineTo(46, 12)
    ..lineTo(46, 20)
    ..lineTo(5.5, 7)
    ..lineTo(4.5, 32)
    ..lineTo(17, 42)
    ..lineTo(17, 48)
    ..lineTo(0, 43)
    ..lineTo(-17, 48)
    ..lineTo(-17, 42)
    ..lineTo(-4.5, 32)
    ..lineTo(-5.5, 7)
    ..lineTo(-46, 20)
    ..lineTo(-46, 12)
    ..lineTo(-5.5, -15)
    ..lineTo(-5.5, -34)
    ..cubicTo(-5.5, -42, -4, -50, 0, -50)
    ..close();
  final k = size / 100;
  return path.transform(
    (Matrix4.identity()..scaleByDouble(k, k, 1, 1)).storage,
  );
}

/// Phase in words with its colour.
({String text, Color color}) phaseLabel(FlightTiming timing, DateTime now) {
  final phase = timing.phaseAt(now);
  final late = timing.delay > Duration.zero;
  final delayed = late
      ? tr('Delayed ${spanText(timing.delay)}')
      : tr('On time');
  return switch (phase) {
    FlightPhase.cancelled => (text: tr('Cancelled'), color: Deck.red),
    FlightPhase.airborne => (
      text: tr('In the air'),
      color: late ? Deck.amber : Deck.green,
    ),
    FlightPhase.boarding => (text: tr('Boarding soon'), color: Deck.amber),
    FlightPhase.landed => (
      text: late ? tr('Landed ${spanText(timing.delay)} late') : tr('Landed'),
      color: late ? Deck.amber : Deck.muted,
    ),
    _ => (
      text: late ? delayed : tr('Scheduled'),
      color: late ? Deck.amber : Deck.green,
    ),
  };
}

/// Countries once they are loaded, without waiting for them.
List<Country> loadedCountries(BuildContext context) {
  try {
    return context.read<CountryProvider>().allCountries;
  } on ProviderNotFoundException {
    return const [];
  }
}

/// The locale for DateFormat, or null when its data is not loaded.
String? dateLocale(BuildContext context) {
  final code = Localizations.maybeLocaleOf(context)?.languageCode;
  try {
    return code != null && DateFormat.localeExists(code) ? code : null;
  } catch (_) {
    // Thrown while no date names are loaded at all; English needs none.
    return null;
  }
}

/// Dates in the order of the language: "12월 24일", not "24 12월". English keeps
/// [english], the short form of departure boards.
DateFormat dateFormat(String english, DateFormat Function([dynamic locale]) own, String? locale) =>
    locale == null || locale.startsWith('en') ? DateFormat(english, locale) : own(locale);
