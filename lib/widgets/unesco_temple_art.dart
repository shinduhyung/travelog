import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/models/unesco_model.dart';

/// The silkscreen art of a site. [thumb] loads the 200px copy for list rows.
/// [fallback] shows while it loads and when it cannot be fetched.
class UnescoArt extends StatelessWidget {
  const UnescoArt(this.site,
      {super.key, required this.fallback, this.thumb = true, this.size});

  final UnescoSite site;
  final Widget fallback;
  final bool thumb;
  final double? size;

  static const String _base =
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/';

  @override
  Widget build(BuildContext context) {
    final key = site.imageKey;
    final other = SizedBox(width: size, height: size, child: fallback);
    if (key == null) return other;
    final folder = thumb ? 'unesco_art_thumb' : 'unesco_art';
    return CachedNetworkImage(
      imageUrl: '$_base$folder%2F$key.webp?alt=media',
      width: size,
      height: size,
      fit: BoxFit.cover,
      placeholder: (_, __) => other,
      errorWidget: (_, __, ___) => other,
    );
  }
}

/// The arch window in the World Heritage header: a temple at sunset, in the
/// orange family that marks UNESCO throughout the app.
class UnescoTempleArch extends StatelessWidget {
  const UnescoTempleArch({super.key, this.width = 142});

  final double width;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(width / 2),
          bottom: const Radius.circular(14),
        ),
        child: CustomPaint(
          size: Size(width, width * 184 / 142),
          painter: const _TemplePainter(),
        ),
      ),
    );
  }
}

class _TemplePainter extends CustomPainter {
  const _TemplePainter();

  static const _stone = Color(0xFFFFF4DC);
  static const _stoneShade = Color(0xFFE9A95C);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 142, size.height / 184);
    final paint = Paint()..isAntiAlias = true;
    Paint fill(int color) => paint..color = Color(color);

    const sky = Rect.fromLTWH(0, 0, 142, 184);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB9430F), Color(0xFFF08A1D), Color(0xFFFFCB72)],
          stops: [0, .55, 1],
        ).createShader(sky),
    );
    canvas.drawCircle(const Offset(104, 44), 17, fill(0xFFFFE7AE));

    final clouds = Path()
      ..moveTo(6, 38)
      ..quadraticBezierTo(16, 29, 28, 35)
      ..quadraticBezierTo(39, 29, 47, 38)
      ..close()
      ..moveTo(58, 24)
      ..quadraticBezierTo(66, 17, 74, 22)
      ..quadraticBezierTo(83, 19, 87, 24)
      ..close();
    canvas.drawPath(clouds, fill(0xE6FFE2B5));

    canvas.drawPath(
      Path()
        ..addPolygon(const [
          Offset(-4, 142), Offset(22, 118), Offset(46, 132), Offset(70, 112),
          Offset(104, 134), Offset(124, 116), Offset(146, 130),
          Offset(146, 150), Offset(-4, 150),
        ], true),
      fill(0xFF9A4A1C),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-4, 150)
        ..quadraticBezierTo(30, 132, 71, 134)
        ..quadraticBezierTo(112, 136, 146, 148)
        ..lineTo(146, 190)
        ..lineTo(-4, 190)
        ..close(),
      fill(0xFFC4651E),
    );

    _temple(canvas, 71, 70, 104);

    canvas.drawPath(
      Path()
        ..moveTo(-4, 152)
        ..quadraticBezierTo(36, 146, 71, 152)
        ..quadraticBezierTo(106, 158, 146, 150)
        ..lineTo(146, 190)
        ..lineTo(-4, 190)
        ..close(),
      fill(0xFFD87722),
    );

    final ridge = Paint()
      ..color = const Color(0xFF8F3F12)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (final (x, y, length) in const [
      (14.0, 162.0, 16.0),
      (96.0, 164.0, 20.0),
      (52.0, 171.0, 24.0),
      (20.0, 177.0, 14.0),
      (110.0, 175.0, 16.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x + length, y), ridge);
    }
    canvas.drawOval(const Rect.fromLTWH(0, 141, 24, 18), fill(0xFF6E3312));
    canvas.drawOval(const Rect.fromLTWH(118, 144, 28, 20), fill(0xFF6E3312));
  }

  /// A six-column Doric front with its apex at ([x], [y]).
  void _temple(Canvas canvas, double x, double y, double w) {
    final ink = Paint()..color = _stone;
    final shade = Paint()..color = _stoneShade;
    final h = w * .78;
    final half = w / 2;
    final pediment = h * .24;

    void triangle(double apex, double base, double spread, Paint paint) {
      canvas.drawPath(
        Path()
          ..addPolygon([
            Offset(x, apex),
            Offset(x + spread, base),
            Offset(x - spread, base),
          ], true),
        paint,
      );
    }

    triangle(y, y + pediment, half * .96, ink);
    triangle(y + pediment * .34, y + pediment * .84, half * .62, shade);

    final top = y + pediment;
    canvas.drawRect(Rect.fromLTWH(x - half * .96, top + 1.2, w * .96, h * .055), ink);
    final frieze = top + 1.2 + h * .055 + 1;
    canvas.drawRect(Rect.fromLTWH(x - half * .9, frieze, w * .9, h * .075), ink);
    for (var i = 0; i < 11; i++) {
      final left = x - half * .84 + i * (w * .84 - 3) / 10;
      canvas.drawRect(Rect.fromLTWH(left, frieze + 1, 3, h * .075 - 2), shade);
    }

    final capital = frieze + h * .075 + 1.2;
    final base = y + h * .89;
    final cw = w * .84 / 10.5;
    final shaftTop = capital + h * .03;
    for (var i = 0; i < 6; i++) {
      final cx = x - half * .84 + cw / 2 + i * (w * .84 - cw) / 5;
      canvas.drawRect(Rect.fromLTWH(cx - cw * .68, capital, cw * 1.36, h * .03), ink);
      canvas.drawPath(
        Path()
          ..addPolygon([
            Offset(cx - cw * .42, shaftTop), Offset(cx + cw * .42, shaftTop),
            Offset(cx + cw * .52, base), Offset(cx - cw * .52, base),
          ], true),
        ink,
      );
      canvas.drawPath(
        Path()
          ..addPolygon([
            Offset(cx + cw * .08, shaftTop), Offset(cx + cw * .42, shaftTop),
            Offset(cx + cw * .52, base), Offset(cx + cw * .1, base),
          ], true),
        shade,
      );
    }
    var step = base;
    for (final grow in const [1.0, 1.08, 1.16]) {
      canvas.drawRect(Rect.fromLTWH(x - half * grow, step, w * grow, h * .033), ink);
      step += h * .037;
    }
  }

  @override
  bool shouldRepaint(_TemplePainter oldDelegate) => false;
}
