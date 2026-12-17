// My Trips의 크리스마스 장식: 카드 위에 쌓인 눈, 옅은 눈송이, 호랑가시,
// 화면 맨 아래 눈 언덕, 캔디케인 줄무늬. 모두 [ChristmasCampaign.themeActive]일 때만 쓴다.
import 'package:flutter/material.dart';
import 'package:jidoapp/widgets/christmas/christmas_header.dart';

/// 카드 윗변에 눈을 얹는다. 터치는 그대로 카드로 지나간다.
class SnowCapped extends StatelessWidget {
  const SnowCapped({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      // 카드가 Column 안에서 차지하던 폭을 그대로 받는다
      fit: StackFit.passthrough,
      children: [
        child,
        const Positioned(
          left: 0,
          right: 0,
          top: -11,
          height: 34,
          child: IgnorePointer(child: CustomPaint(painter: _SnowCapPainter())),
        ),
      ],
    );
  }
}

class _SnowCapPainter extends CustomPainter {
  const _SnowCapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 342 × 26 도안을 카드 폭에 맞춰 늘린다
    final path = Path()
      ..moveTo(0, 26)
      ..lineTo(0, 20)
      ..cubicTo(0, 8, 10, 6, 24, 7)
      ..cubicTo(40, 0, 62, 2, 74, 8)
      ..cubicTo(92, 5, 104, 9, 118, 7)
      ..cubicTo(140, 1, 168, 3, 182, 9)
      ..cubicTo(200, 6, 214, 10, 232, 6)
      ..cubicTo(252, 0, 276, 3, 288, 8)
      ..cubicTo(306, 5, 342, 2, 342, 20)
      ..lineTo(342, 26)
      ..cubicTo(336, 16, 328, 13, 316, 14)
      ..cubicTo(310, 22, 302, 22, 298, 14)
      ..cubicTo(270, 10, 250, 17, 226, 13)
      ..cubicTo(220, 20, 212, 20, 208, 13)
      ..cubicTo(180, 10, 160, 16, 130, 13)
      ..cubicTo(126, 23, 114, 23, 111, 13)
      ..cubicTo(90, 11, 70, 15, 52, 13)
      ..cubicTo(48, 19, 40, 19, 36, 13)
      ..cubicTo(18, 11, 6, 16, 0, 26)
      ..close();
    final scaled = path.transform(Matrix4.diagonal3Values(size.width / 342, size.height / 26, 1).storage);
    canvas.drawPath(
      scaled.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0xFF608EC4).withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(scaled, Paint()..color = Colors.white);
    canvas.drawPath(
      scaled,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFB4D0EE),
    );
  }

  @override
  bool shouldRepaint(_SnowCapPainter old) => false;
}

/// 스크롤 내용 뒤에 깔리는 옅은 눈송이. 아래로 갈수록 배경이 푸르스름해진다.
class SnowyBackdropPainter extends CustomPainter {
  const SnowyBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00EEF5FD), Color(0x00EEF5FD), Color(0xFFEEF5FD)],
          stops: [0, 0.4, 1],
        ).createShader(rect),
    );
    void flakes(Offset origin, Size cell, double radius, Color color) {
      final paint = Paint()..color = color;
      for (var y = origin.dy; y < size.height; y += cell.height) {
        for (var x = origin.dx; x < size.width; x += cell.width) {
          canvas.drawCircle(Offset(x, y), radius, paint);
        }
      }
    }

    flakes(const Offset(11, 23), const Size(97, 131), 2.2, const Color(0xFFA9CBEF));
    flakes(const Offset(37, 5), const Size(61, 89), 1.6, const Color(0xFFBCD7F3));
  }

  @override
  bool shouldRepaint(SnowyBackdropPainter old) => false;
}

/// 섹션 제목 앞의 호랑가시 잎과 열매.
class HollySprig extends StatelessWidget {
  const HollySprig({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size(24, 20), painter: _HollyPainter());
}

class _HollyPainter extends CustomPainter {
  const _HollyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final leaf = Paint()..color = const Color(0xFF2F8F68);
    final left = Path()
      ..moveTo(11, 10)
      ..cubicTo(8, 2, 3, 3, 1, 2)
      ..cubicTo(2, 6, 1, 8, 3, 10)
      ..cubicTo(1, 13, 3, 15, 3, 17)
      ..cubicTo(6, 15, 10, 17, 11, 10)
      ..close();
    canvas.drawPath(left, leaf);
    canvas.drawPath(left.transform((Matrix4.translationValues(24, 0, 0)..scaleByDouble(-1, 1, 1, 1)).storage), leaf);
    canvas.drawCircle(const Offset(10, 10), 2.8, Paint()..color = ChristmasColors.red);
    canvas.drawCircle(const Offset(14.5, 9), 2.8, Paint()..color = ChristmasColors.red);
    canvas.drawCircle(const Offset(12.3, 13), 2.8, Paint()..color = const Color(0xFFB5172A));
  }

  @override
  bool shouldRepaint(_HollyPainter old) => false;
}

/// 화면 맨 아래의 눈 언덕, 나무, 눈사람. 폭에 맞춰 높이가 정해진다.
class SnowHillScene extends StatelessWidget {
  const SnowHillScene({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
        child: AspectRatio(aspectRatio: 390 / 96, child: CustomPaint(painter: _HillPainter())),
      );
}

class _HillPainter extends CustomPainter {
  const _HillPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 390);
    canvas.drawPath(
      Path()
        ..moveTo(0, 62)
        ..cubicTo(70, 34, 140, 46, 200, 58)
        ..cubicTo(270, 72, 320, 36, 390, 50)
        ..lineTo(390, 96)
        ..lineTo(0, 96)
        ..close(),
      Paint()..color = const Color(0xFFE3EEFA),
    );
    _tree(canvas, const Offset(48, 56), .9, const Color(0xFF4E9C7C));
    _tree(canvas, const Offset(74, 62), .65, const Color(0xFF6DB396));
    _tree(canvas, const Offset(318, 52), 1, const Color(0xFF4E9C7C));
    _tree(canvas, const Offset(346, 58), .7, const Color(0xFF6DB396));
    canvas.drawPath(
      Path()
        ..moveTo(0, 78)
        ..cubicTo(80, 58, 150, 82, 230, 76)
        ..cubicTo(300, 70, 340, 62, 390, 76)
        ..lineTo(390, 96)
        ..lineTo(0, 96)
        ..close(),
      Paint()..color = Colors.white,
    );
    _snowman(canvas, const Offset(196, 62));
  }

  void _tree(Canvas canvas, Offset at, double scale, Color color) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    canvas.drawPath(
      Path()
        ..addPolygon(const [
          Offset(0, -40), Offset(11, -22), Offset(6, -22), Offset(16, -8), Offset(10, -8), Offset(20, 6),
          Offset(-20, 6), Offset(-10, -8), Offset(-16, -8), Offset(-6, -22), Offset(-11, -22),
        ], true),
      Paint()..color = color,
    );
    canvas.drawRect(const Rect.fromLTWH(-3, 6, 6, 7), Paint()..color = const Color(0xFF8B6B52));
    canvas.restore();
  }

  void _snowman(Canvas canvas, Offset at) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    final snow = Paint()..color = Colors.white;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFC9DBEF);
    for (final (center, radius) in const [(Offset(0, 8), 10.0), (Offset(0, -6), 7.0)]) {
      canvas.drawCircle(center, radius, snow);
      canvas.drawCircle(center, radius, edge);
    }
    final red = Paint()..color = ChristmasColors.red;
    canvas.drawRRect(RRect.fromLTRBR(-6, -17, 6, -10, const Radius.circular(1.5)), red);
    canvas.drawRect(const Rect.fromLTWH(-9, -11.5, 18, 2.5), red);
    final eye = Paint()..color = const Color(0xFF333333);
    canvas.drawCircle(const Offset(-2.4, -7), 1, eye);
    canvas.drawCircle(const Offset(2.4, -7), 1, eye);
    canvas.drawPath(
      Path()..addPolygon(const [Offset(0, -5), Offset(7, -4), Offset(0, -3)], true),
      Paint()..color = const Color(0xFFF59E0B),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-7, 0)
        ..quadraticBezierTo(0, 3, 7, 0),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = ChristmasColors.red,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HillPainter old) => false;
}

/// 진행 막대 위에 얹는 막대사탕 줄무늬. 아래 색(단색·무지개)이 그대로 비친다.
class CandyStripePainter extends CustomPainter {
  const CandyStripePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.65)
      ..strokeWidth = 4;
    for (var x = -size.height; x < size.width + size.height; x += 12.7) {
      canvas.drawLine(Offset(x, size.height + 2), Offset(x + size.height + 4, -2), paint);
    }
  }

  @override
  bool shouldRepaint(CandyStripePainter old) => false;
}
