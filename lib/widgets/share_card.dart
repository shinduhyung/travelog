// lib/widgets/share_card.dart
//
// 지도 공유 그림 아래쪽 정보 판. 왼쪽: 지도 이름·(고지도 설명)·방문 수와 진행 막대.
// 오른쪽: 앱 로고, 민트색 앱 이름, 무료 다운로드(App Store·Google Play) 표시.

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:jidoapp/l10n/app_localizations.dart';

const shareMint = Color(0xFF3FE0C0);

class ShareCard {
  ShareCard({
    required this.kicker,
    required this.title,
    this.about,
    required this.done,
    required this.total,
    this.dark = true,
    this.style,
    this.note,
  });

  /// 숫자 옆 글. 없으면 '몇 나라 중'. 있으면 진행 막대를 그리지 않는다.
  final String? note;

  /// 지도마다 다른 판 색·글꼴. 없으면 [dark]로 기본값.
  final ShareStyle? style;

  /// 제목 위 작은 글씨(예: "Historic map · 1507").
  final String kicker;
  final String title;

  /// 고지도 설명. 없으면 생략.
  final String? about;
  final int done, total;

  /// 어두운 판(현대 지도·지구본) / 밝은 양피지 판(고지도).
  final bool dark;

  static const _pad = 56.0;
  static const _brandW = 470.0;

  ShareStyle get _s => style ?? (dark ? ShareStyle.dark : ShareStyle.parchment);
  Color get _bg => _s.bg;
  Color get _ink => _s.ink;
  Color get _accent => _s.accent;
  Color get _brand => _s.light ? const Color(0xFF0E9C85) : shareMint;

  TextPainter _text(String s, double size, FontWeight w, Color c, double maxW, {int lines = 1, double height = 1.2, double spacing = 0}) =>
      TextPainter(
        text: TextSpan(text: s, style: TextStyle(color: c, fontSize: size, fontWeight: w, height: height, letterSpacing: spacing, fontFamily: _s.font)),
        textDirection: TextDirection.ltr,
        maxLines: lines,
        ellipsis: '…',
      )..layout(maxWidth: maxW);

  late TextPainter _kicker, _title, _count, _of;
  TextPainter? _about;
  late double _left;

  /// [width] 그림 너비에 맞춰 글자를 배치하고 판 높이를 돌려준다.
  double layout(double width) {
    _left = width - _pad * 2 - _brandW - 40;
    _kicker = _text(kicker.toUpperCase(), 22, FontWeight.w800, _accent, _left, spacing: 2.5);
    _title = _text(title, 50, FontWeight.w800, _ink, _left, lines: 2, height: 1.1);
    final a = about;
    _about = a == null ? null : _text(a, 26, FontWeight.w400, _ink.withValues(alpha: .72), _left, lines: 3, height: 1.35);
    _count = _text('$done', 64, FontWeight.w800, _accent, 400, height: 1);
    _of = _text(
      note ?? tr('of {0} countries on this map').replaceAll('{0}', '$total'),
      26,
      FontWeight.w600,
      _ink.withValues(alpha: .8),
      _left - _count.width - 16,
    );
    var h = _pad + _kicker.height + 10 + _title.height;
    if (_about case final p?) h += 14 + p.height;
    h += 30 + _count.height + 18 + 10 + _pad;
    return max(h, 330);
  }

  Future<void> paint(Canvas canvas, Rect panel) async {
    canvas.drawRect(panel, Paint()..color = _bg);
    if (_s.bgGradient case final g?) {
      canvas.drawRect(panel, Paint()..shader = LinearGradient(colors: g, begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(panel));
    }
    if (_s.rules) {
      // 고지도: 위아래 겹줄 테두리
      final rule = Paint()..color = _accent.withValues(alpha: .8);
      for (final y in [panel.top + 14.0, panel.top + 22.0, panel.bottom - 22.0, panel.bottom - 14.0]) {
        canvas.drawRect(Rect.fromLTWH(panel.left + 24, y, panel.width - 48, y == panel.top + 14 || y == panel.bottom - 14 ? 3 : 1), rule);
      }
    } else if (_s.pixel) {
      // 픽셀: 계단 무늬 띠
      final p = Paint()..color = _accent;
      for (var x = panel.left; x < panel.right; x += 24) {
        canvas.drawRect(Rect.fromLTWH(x, panel.top, 12, 12), p);
        canvas.drawRect(Rect.fromLTWH(x + 12, panel.top + 12, 12, 6), p..color = _accent.withValues(alpha: .5));
        p.color = _accent;
      }
    } else if (_s.glow) {
      canvas.drawRect(Rect.fromLTWH(panel.left, panel.top, panel.width, 4), Paint()..color = _accent);
      canvas.drawRect(
        Rect.fromLTWH(panel.left, panel.top, panel.width, 26),
        Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_accent.withValues(alpha: .45), _accent.withValues(alpha: 0)]).createShader(Rect.fromLTWH(panel.left, panel.top, panel.width, 26)),
      );
    } else {
      canvas.drawRect(Rect.fromLTWH(panel.left, panel.top, panel.width, 6), Paint()..color = _accent);
    }

    // 왼쪽
    var y = panel.top + _pad;
    final x = panel.left + _pad;
    _kicker.paint(canvas, Offset(x, y));
    y += _kicker.height + 10;
    _title.paint(canvas, Offset(x, y));
    y += _title.height;
    if (_about case final p?) {
      y += 14;
      p.paint(canvas, Offset(x, y));
      y += p.height;
    }
    y += 30;
    _count.paint(canvas, Offset(x, y));
    _of.paint(canvas, Offset(x + _count.width + 16, y + _count.height - _of.height - 6));
    y += _count.height + 18;
    final bar = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, _left, 10), const Radius.circular(5));
    if (note == null) canvas.drawRRect(bar, Paint()..color = _ink.withValues(alpha: .12));
    final f = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    if (f > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, max(10, _left * f), 10), const Radius.circular(5)),
        Paint()..color = _accent,
      );
    }

    // 가운데 구분선
    final divX = panel.right - _pad - _brandW - 20;
    canvas.drawRect(Rect.fromLTWH(divX, panel.top + _pad, 2, panel.height - _pad * 2), Paint()..color = _ink.withValues(alpha: .12));

    // 오른쪽: 로고 + 이름 + 무료 다운로드
    final bx = divX + 40;
    const logoSize = 112.0;
    final logoRect = Rect.fromLTWH(bx, panel.top + _pad, logoSize, logoSize);
    final data = await rootBundle.load('assets/icons/app_logo_large.webp');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final logo = (await codec.getNextFrame()).image;
    canvas.drawRRect(
      RRect.fromRectAndRadius(logoRect.shift(const Offset(0, 6)), const Radius.circular(26)),
      Paint()
        ..color = Colors.black.withValues(alpha: .25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(logoRect, const Radius.circular(26)));
    canvas.drawImageRect(logo, Offset.zero & Size(logo.width.toDouble(), logo.height.toDouble()), logoRect, Paint()..filterQuality = FilterQuality.high);
    canvas.restore();
    logo.dispose();
    final nameW = _brandW - logoSize - 60;
    final name = _text('Travelog', 50, FontWeight.w900, _brand, nameW, height: 1);
    final tag = _text(tr('Map every country you visit'), 22, FontWeight.w500, _ink.withValues(alpha: .7), nameW, lines: 2, height: 1.25);
    name.paint(canvas, Offset(bx + logoSize + 22, logoRect.top + 8));
    tag.paint(canvas, Offset(bx + logoSize + 22, logoRect.top + 8 + name.height + 10));

    // 스토어 표시
    var sy = logoRect.bottom + 30;
    final free = _text(tr('Free download').toUpperCase(), 20, FontWeight.w800, _brand, _brandW - 40, spacing: 2);
    free.paint(canvas, Offset(bx, sy));
    sy += free.height + 12;
    final pillW = (_brandW - 40 - 14) / 2;
    _pill(canvas, Rect.fromLTWH(bx, sy, pillW, 64), Icons.apple, 'App Store');
    _pill(canvas, Rect.fromLTWH(bx + pillW + 14, sy, pillW, 64), Icons.play_arrow_rounded, 'Google Play');
  }

  void _pill(Canvas canvas, Rect r, IconData icon, String label) {
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(16));
    canvas.drawRRect(rr, Paint()..color = _s.light ? const Color(0xFF1A1A1A) : Colors.white);
    final fg = _s.light ? Colors.white : Colors.black;
    final ic = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: 34, color: fg),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final t = _text(label, 24, FontWeight.w700, fg, r.width - ic.width - 30);
    final total = ic.width + 8 + t.width;
    final sx = r.left + (r.width - total) / 2;
    ic.paint(canvas, Offset(sx, r.center.dy - ic.height / 2));
    t.paint(canvas, Offset(sx + ic.width + 8, r.center.dy - t.height / 2));
  }
}

/// 공유 판의 지도별 모양.
class ShareStyle {
  const ShareStyle({
    required this.bg,
    required this.ink,
    required this.accent,
    this.light = false,
    this.font,
    this.bgGradient,
    this.rules = false,
    this.pixel = false,
    this.glow = false,
  });

  final Color bg, ink, accent;
  final bool light;
  final String? font;
  final List<Color>? bgGradient;
  final bool rules, pixel, glow;

  static const dark = ShareStyle(bg: Color(0xFF0D1216), ink: Colors.white, accent: shareMint);
  static const parchment = ShareStyle(
    bg: Color(0xFFF3E7CC),
    ink: Color(0xFF2E2216),
    accent: Color(0xFF8F5E36),
    light: true,
    font: 'serif',
    bgGradient: [Color(0xFFF6ECD4), Color(0xFFE9D8B4)],
    rules: true,
  );

  /// 테마 id별 모양. 고지도는 양피지.
  static ShareStyle of(String id, {required bool old}) {
    if (old) {
      return id == 'kangnido'
          ? const ShareStyle(bg: Color(0xFF123B30), ink: Color(0xFFF2E8CF), accent: Color(0xFFD9B45A), font: 'serif', bgGradient: [Color(0xFF16483A), Color(0xFF0E2E25)], rules: true)
          : parchment;
    }
    return switch (id) {
      'globe' => const ShareStyle(bg: Color(0xFF04070F), ink: Colors.white, accent: Color(0xFFFF7A59), bgGradient: [Color(0xFF0A1530), Color(0xFF04070F)], glow: true),
      'night' => const ShareStyle(bg: Color(0xFF05070D), ink: Colors.white, accent: Color(0xFFFFB45C), bgGradient: [Color(0xFF0B1022), Color(0xFF03040A)], glow: true),
      'cyber' => const ShareStyle(bg: Color(0xFF0B0418), ink: Colors.white, accent: Color(0xFFFF2AA3), font: 'monospace', bgGradient: [Color(0xFF1A0733), Color(0xFF07030F)], glow: true),
      'fog' => const ShareStyle(bg: Color(0xFF2E3742), ink: Color(0xFFF3EEE0), accent: Color(0xFFF3E6B3), bgGradient: [Color(0xFF3A4552), Color(0xFF242B34)]),
      'scratch' => const ShareStyle(bg: Color(0xFF16181D), ink: Colors.white, accent: Color(0xFFE7C36A), bgGradient: [Color(0xFF1E2128), Color(0xFF111317)]),
      'fantasy' => const ShareStyle(bg: Color(0xFFEBDDBD), ink: Color(0xFF3B2614), accent: Color(0xFF8A3B1E), light: true, font: 'serif', bgGradient: [Color(0xFFF0E4C6), Color(0xFFDCC79C)], rules: true),
      'glass' => const ShareStyle(bg: Color(0xFF0C1C3C), ink: Colors.white, accent: Color(0xFFFFCF7A), bgGradient: [Color(0xFF15295A), Color(0xFF081430)], glow: true),
      'pixel' => const ShareStyle(bg: Color(0xFF1E4FA8), ink: Colors.white, accent: Color(0xFFFFE14D), font: 'monospace', pixel: true),
      'ukiyoe' => const ShareStyle(bg: Color(0xFFF1E7D2), ink: Color(0xFF23262E), accent: Color(0xFFC8372D), light: true, font: 'serif'),
      'mars' => const ShareStyle(bg: Color(0xFF3A140A), ink: Color(0xFFFBE3D3), accent: Color(0xFF4FC3A1), bgGradient: [Color(0xFF52200F), Color(0xFF2A0D06)]),
      'd_sky' => const ShareStyle(bg: Color(0xFFFDFCF8), ink: Color(0xFF16202E), accent: Color(0xFFD98E00), light: true),
      'd_atlas' => const ShareStyle(bg: Color(0xFFFFF8E3), ink: Color(0xFF2B3448), accent: Color(0xFFD9653A), light: true),
      'd_flags' => const ShareStyle(bg: Colors.white, ink: Color(0xFF16202E), accent: Color(0xFF1F6FD1), light: true),
      'd_slate' => const ShareStyle(bg: Color(0xFF16212D), ink: Colors.white, accent: Color(0xFFFFC21A)),
      'd_mono' => const ShareStyle(bg: Color(0xFFFBC02D), ink: Color(0xFF181405), accent: Color(0xFF181405), light: true),
      'd_dots' => const ShareStyle(bg: Color(0xFFFBFAF7), ink: Color(0xFF16202E), accent: Color(0xFFFF5A36), light: true),
      'd_paper' => const ShareStyle(bg: Color(0xFFF4E9D0), ink: Color(0xFF3B2A16), accent: Color(0xFFC8503C), light: true, font: 'serif'),
      'd_sand' => const ShareStyle(bg: Color(0xFFF7EBD0), ink: Color(0xFF3F2C12), accent: Color(0xFFD5662B), light: true),
      'd_meadow' => const ShareStyle(bg: Color(0xFFE9F4DF), ink: Color(0xFF1F3315), accent: Color(0xFFD9772A), light: true),
      'd_neon' => const ShareStyle(bg: Color(0xFF0B0718), ink: Colors.white, accent: Color(0xFF3DE8FF)),
      'd_blueprint' => const ShareStyle(bg: Color(0xFF0D3166), ink: Colors.white, accent: Color(0xFFBFD9FF), font: 'monospace'),
      'g_continents' => const ShareStyle(bg: Colors.white, ink: Color(0xFF16202E), accent: Color(0xFFE0518A), light: true),
      'g_glass' => const ShareStyle(bg: Color(0xFFEDEAF8), ink: Color(0xFF27325C), accent: Color(0xFF6D5BD0), light: true),
      'g_marble' => const ShareStyle(bg: Color(0xFFEAF3FC), ink: Color(0xFF0D2B4E), accent: Color(0xFF1565C0), light: true),
      'g_lights' => const ShareStyle(bg: Color(0xFF05070F), ink: Colors.white, accent: Color(0xFFFFCF86), glow: true),
      'g_sunrise' => const ShareStyle(bg: Color(0xFF0B1433), ink: Colors.white, accent: Color(0xFFFFC98A), glow: true),
      'g_earth' => const ShareStyle(bg: Color(0xFF03060D), ink: Colors.white, accent: Color(0xFFFFC94D)),
      'g_night' => const ShareStyle(bg: Color(0xFF070A17), ink: Colors.white, accent: Color(0xFFA99BFF)),
      'g_antique' => parchment,
      'g_raised' => const ShareStyle(bg: Color(0xFF0F4A45), ink: Color(0xFFFFF0C9), accent: Color(0xFFE6BD63)),
      'g_stickers' => const ShareStyle(bg: Color(0xFF1D3557), ink: Color(0xFFFDF3DC), accent: Color(0xFFE9C46A)),
      'g_ring' => const ShareStyle(bg: Color(0xFFEFECE5), ink: Color(0xFF17233C), accent: Color(0xFF2A5AA8), light: true),
      'g_foil' => const ShareStyle(bg: Color(0xFF123B34), ink: Color(0xFFF1DFAE), accent: Color(0xFFE6C670)),
      _ => dark,
    };
  }
}
