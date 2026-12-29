// lib/widgets/state_dex/state_dex_theme.dart
//
// StateDex 공통 조각. 나라 상세 화면과 같은 밝은 카드 + 나라 테마색을 쓴다.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:latlong2/latlong.dart' show LatLng;

const kStateDexBackground = Color(0xFFF9FAFB);
const kStateDexUnvisited = Color(0xFFDDE3EA);

/// CountryDetailScreen의 섹션 헤더와 같은 모양 (왼쪽 테마색 막대).
Widget stateDexSectionHeader(String title, IconData icon, Color themeColor, {Widget? trailing}) {
  return Container(
    margin: const EdgeInsets.only(top: 20.0, bottom: 12.0),
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
    decoration: BoxDecoration(
      color: themeColor.withOpacity(0.08),
      borderRadius: BorderRadius.circular(10),
      border: Border(left: BorderSide(color: themeColor, width: 4)),
    ),
    child: Row(
      children: [
        Icon(icon, size: 22, color: themeColor),
        const SizedBox(width: 10),
        Expanded(
          child: Text(tr(title),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: themeColor)),
        ),
        if (trailing != null) trailing,
      ],
    ),
  );
}

/// 흰 카드 (나라 상세 화면의 정보 카드와 같은 그림자).
Widget stateDexCard({required Widget child, EdgeInsets padding = const EdgeInsets.all(20), EdgeInsets? margin}) {
  return Container(
    margin: margin ?? const EdgeInsets.only(bottom: 16),
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 3))],
    ),
    child: child,
  );
}

/// 지역 깃발. 깃발이 없는 지역(인도 등)은 문장. 흰 깃발도 보이게 옅은 테두리를 두른다.
class StateFlag extends StatelessWidget {
  const StateFlag({super.key, required this.info, required this.width, required this.height, this.alignment = Alignment.centerLeft});
  final StateInfo info;
  final double width, height;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      info.flagAsset!,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
    return SizedBox(
      width: width,
      height: height,
      child: Align(
        alignment: alignment,
        child: info.flag == 'flag'
            ? Container(
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.black.withOpacity(0.12), width: 0.8),
                ),
                child: ClipRRect(borderRadius: BorderRadius.circular(4), child: image),
              )
            : image,
      ),
    );
  }
}

Color stateDexOnColor(Color c) =>
    ThemeData.estimateBrightnessForColor(c) == Brightness.dark ? Colors.white : Colors.black87;

/// 지역 외곽선을 상자에 맞춰 그린다. 방문했으면 테마색, 아니면 회색.
class RegionSilhouette extends StatelessWidget {
  const RegionSilhouette({
    super.key,
    required this.outlines,
    required this.fill,
    this.stroke = Colors.white,
    this.padding = 4,
  });

  final List<List<LatLng>> outlines;
  final Color fill;
  final Color stroke;
  final double padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _SilhouettePainter(outlines, fill, stroke, padding),
        size: Size.infinite,
      );
}

class _SilhouettePainter extends CustomPainter {
  _SilhouettePainter(this.outlines, this.fill, this.stroke, this.pad);
  final List<List<LatLng>> outlines;
  final Color fill, stroke;
  final double pad;

  @override
  void paint(Canvas canvas, Size size) {
    if (outlines.isEmpty) return;
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    for (final ring in outlines) {
      for (final p in ring) {
        minX = math.min(minX, p.longitude);
        maxX = math.max(maxX, p.longitude);
        minY = math.min(minY, p.latitude);
        maxY = math.max(maxY, p.latitude);
      }
    }
    final midLat = (minY + maxY) / 2 * math.pi / 180;
    final kx = math.cos(midLat).clamp(0.2, 1.0);
    final w = (maxX - minX) * kx, h = maxY - minY;
    if (w <= 0 || h <= 0) return;
    final avail = Size(size.width - pad * 2, size.height - pad * 2);
    final s = math.min(avail.width / w, avail.height / h);
    final ox = pad + (avail.width - w * s) / 2;
    final oy = pad + (avail.height - h * s) / 2;

    final path = Path()..fillType = PathFillType.evenOdd;
    for (final ring in outlines) {
      final step = ring.length > 400 ? (ring.length / 200).ceil() : 1;
      for (var i = 0; i < ring.length; i += step) {
        final p = ring[i];
        final o = Offset(ox + (p.longitude - minX) * kx * s, oy + (maxY - p.latitude) * s);
        i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      path.close();
    }
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _SilhouettePainter old) =>
      old.fill != fill || old.stroke != stroke || !identical(old.outlines, outlines);
}
