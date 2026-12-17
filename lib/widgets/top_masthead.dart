import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';

/// One title design for each Top Picks list.
enum MastheadStyle {
  lakes(
    'STILL WATERS · TRUE SCALE',
    Colors.white,
    Color(0xFF4FC3F7),
    Icons.water_drop_rounded,
  ),
  rivers(
    'FROM SOURCE TO SEA',
    Colors.white,
    Color(0xFF63E0FF),
    Icons.sailing_rounded,
  ),
  squares(
    'THE WORLD\'S LIVING ROOMS',
    Color(0xFF232850),
    Color(0xFF6C63C7),
    Icons.location_city_rounded,
  ),
  falls(
    'WHERE RIVERS LEAP',
    Color(0xFF103B3C),
    Color(0xFF13877F),
    Icons.waterfall_chart_rounded,
  ),
  statues(
    'CARVED TO TOUCH THE SKY',
    Color(0xFF222C29),
    Color(0xFF365E4D),
    Icons.account_balance_rounded,
  ),
  buildings(
    'ABOVE THE CLOUDS',
    Color(0xFFF2F5FA),
    Color(0xFFE5C276),
    Icons.apartment_rounded,
  ),
  museums(
    'THE GREAT COLLECTIONS',
    Color(0xFFFFF1F3),
    Color(0xFFF4BDDA),
    Icons.museum_rounded,
  ),
  universities(
    'HALLS OF LEARNING',
    Color(0xFF1C2541),
    Color(0xFF8C2F39),
    Icons.school_rounded,
  );

  const MastheadStyle(this.kicker, this.ink, this.accent, this.icon);

  final String kicker;
  final Color ink, accent;
  final IconData icon;

  TextStyle get titleStyle => switch (this) {
        lakes => TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w300,
            letterSpacing: 1.5,
            color: ink),
        rivers => TextStyle(
            fontSize: 30,
            fontFamily: 'serif',
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w700,
            color: ink),
        squares => TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w900,
            letterSpacing: -.8,
            color: ink),
        falls => TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.2,
            color: ink),
        statues => TextStyle(
            fontSize: 29,
            fontFamily: 'serif',
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
            color: ink,
            shadows: const [
              Shadow(color: Colors.white, offset: Offset(1, 1.2)),
            ]),
        buildings => TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w200,
            letterSpacing: 2.5,
            color: ink),
        museums => TextStyle(
            fontSize: 31,
            fontFamily: 'serif',
            letterSpacing: -.8,
            color: ink),
        universities => TextStyle(
            fontSize: 30,
            fontFamily: 'serif',
            fontWeight: FontWeight.w900,
            letterSpacing: -.4,
            color: ink),
      };
}

class TopMasthead extends StatelessWidget {
  const TopMasthead({
    super.key,
    required this.style,
    required this.title,
    required this.visited,
    required this.total,
    this.onShare,
  });

  final MastheadStyle style;
  final String title;
  final int visited, total;

  /// Shows a share button opposite the back button.
  final Future<void> Function()? onShare;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!TopPickCapture.of(context) && Navigator.canPop(context))
          BackButton(color: style.ink)
        else
          const SizedBox(width: 48),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(tr(style.kicker),
                  style: TextStyle(
                      fontSize: 9.5,
                      letterSpacing: 2.8,
                      fontWeight: FontWeight.w800,
                      color: style.accent)),
            ),
            CustomPaint(
              painter: _Ornament(style),
              child: Padding(
                padding: _titlePadding,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(title, maxLines: 1, style: style.titleStyle),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(style.icon, size: 13, color: style.accent),
              const SizedBox(width: 6),
              Semantics(
                label: tr('Visited'),
                child: Text('$visited / $total',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: style.ink)),
              ),
            ]),
          ]),
        ),
        SizedBox(
          width: 48,
          child: onShare == null || TopPickCapture.of(context)
              ? null
              : TopPickShareButton(color: style.ink, onShare: onShare!),
        ),
      ]),
    );
  }

  EdgeInsets get _titlePadding => switch (style) {
        MastheadStyle.lakes ||
        MastheadStyle.rivers =>
          const EdgeInsets.fromLTRB(6, 0, 6, 9),
        MastheadStyle.squares ||
        MastheadStyle.museums =>
          const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        MastheadStyle.falls => const EdgeInsets.fromLTRB(22, 0, 22, 2),
        _ => const EdgeInsets.fromLTRB(12, 0, 12, 7),
      };
}

/// The drawing around each title.
class _Ornament extends CustomPainter {
  const _Ornament(this.style);

  final MastheadStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = style.accent;
    final fill = Paint()..color = style.accent;
    final w = size.width, h = size.height, mid = w / 2;

    Path wave(double y, double amplitude, double length) {
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= w; x += 2) {
        path.lineTo(x, y + math.sin(x / length * math.pi * 2) * amplitude);
      }
      return path;
    }

    switch (style) {
      case MastheadStyle.lakes:
        // Ripples that narrow like a reflection.
        for (var i = 0; i < 3; i++) {
          final half = w * (.34 - .1 * i);
          canvas.drawLine(
              Offset(mid - half, h - 7 + i * 3.2),
              Offset(mid + half, h - 7 + i * 3.2),
              line..color = style.accent.withValues(alpha: 1 - i * .3));
        }
      case MastheadStyle.rivers:
        canvas.drawPath(wave(h - 5, 3, 46), line..strokeWidth = 2.4);
        canvas.drawPath(
            wave(h - 1, 2, 34),
            line
              ..strokeWidth = 1
              ..color = style.accent.withValues(alpha: .5));
      case MastheadStyle.squares:
        // A paved frame: four corner stones.
        for (final corner in [
          Offset.zero,
          Offset(w - 7, 0),
          Offset(0, h - 7),
          Offset(w - 7, h - 7),
        ]) {
          canvas.save();
          canvas.translate(corner.dx + 3.5, corner.dy + 3.5);
          canvas.rotate(math.pi / 4);
          canvas.drawRect(
              Rect.fromCenter(center: Offset.zero, width: 6, height: 6), fill);
          canvas.restore();
        }
      case MastheadStyle.falls:
        // Water dropping on both sides of the name.
        for (var i = 0; i < 3; i++) {
          final paint = Paint()
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round
            ..color = style.accent.withValues(alpha: .9 - i * .25);
          final x = 3.0 + i * 5.5, drop = h * (.95 - .2 * i);
          canvas.drawLine(Offset(x, 4), Offset(x, drop), paint);
          canvas.drawLine(Offset(w - x, 4), Offset(w - x, drop), paint);
        }
      case MastheadStyle.statues:
        // A stepped plinth.
        for (var i = 0; i < 2; i++) {
          final half = w * (.3 + .09 * i);
          canvas.drawRect(
              Rect.fromLTWH(mid - half, h - 6 + i * 3.6, half * 2, 2.6),
              Paint()..color = style.accent.withValues(alpha: .85 - i * .3));
        }
      case MastheadStyle.buildings:
        // A skyline standing on one line.
        const heights = [4.0, 8.0, 5.0, 12.0, 7.0, 16.0, 7.0, 12.0, 5.0, 8.0, 4.0];
        for (var i = 0; i < heights.length; i++) {
          canvas.drawRect(
              Rect.fromLTWH(
                  mid - 55 + i * 10, h - 1 - heights[i] * .45, 7, heights[i] * .45),
              fill);
        }
        canvas.drawLine(Offset(0, h), Offset(w, h), line..strokeWidth = .8);
      case MastheadStyle.museums:
        // A double picture frame.
        final frame = Offset.zero & size;
        canvas.drawRect(frame.deflate(.7), line);
        canvas.drawRect(frame.deflate(4), line..strokeWidth = .7);
      case MastheadStyle.universities:
        // A rule with a small shield in the middle.
        final y = h - 4;
        canvas.drawLine(Offset(w * .08, y), Offset(mid - 10, y), line);
        canvas.drawLine(Offset(mid + 10, y), Offset(w * .92, y), line);
        canvas.drawPath(
            Path()
              ..moveTo(mid - 5, y - 5)
              ..lineTo(mid + 5, y - 5)
              ..lineTo(mid + 5, y)
              ..quadraticBezierTo(mid + 4, y + 4, mid, y + 6)
              ..quadraticBezierTo(mid - 4, y + 4, mid - 5, y)
              ..close(),
            fill);
    }
  }

  @override
  bool shouldRepaint(_Ornament oldDelegate) => style != oldDelegate.style;
}
