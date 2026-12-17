// lib/widgets/visited_globe.dart
//
// 방문한 나라를 칠한 3D 지구본. 끌어서 돌리고, 두 손가락으로 확대, 눌러서 나라 고르기.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/widgets/share_card.dart';

/// 지구본 테마의 기본 방문 색.
const globeVisitedColor = Color(0xFFFF7A59);

class VisitedGlobe extends StatefulWidget {
  const VisitedGlobe({
    super.key,
    required this.countries,
    required this.visited,
    this.tints = const {},
    this.borders = true,
    this.selectedIso,
    this.onTapCountry,
    this.centre,
    this.overlayPadding = EdgeInsets.zero,
  });

  final List<Country> countries;
  final Set<String> visited;
  final Map<String, Color> tints;
  final bool borders;
  final String? selectedIso;
  final ValueChanged<String?>? onTapCountry;

  /// 처음 바라볼 곳 (위도, 경도).
  final (double, double)? centre;
  final EdgeInsets overlayPadding;

  @override
  State<VisitedGlobe> createState() => VisitedGlobeState();
}

/// 나라 하나의 모양을 단위 구 위 좌표로 미리 바꿔 둔 것.
class _Shape {
  _Shape(this.iso, this.rings, this.lonLat);
  final String iso;
  final List<Float32List> rings; // x,y,z 반복
  final List<List<(double, double)>> lonLat; // 누르기 판정용 (첫 고리만)
}

class VisitedGlobeState extends State<VisitedGlobe> with SingleTickerProviderStateMixin {
  late double _lat, _lon;
  double _zoom = 1;
  double _zoomStart = 1;
  Offset _vel = Offset.zero;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  List<_Shape> _shapes = const [];
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _lat = (widget.centre?.$1 ?? 25).clamp(-60.0, 60.0);
    _lon = widget.centre?.$2 ?? 100;
    _shapes = _build(widget.countries);
    _ticker = createTicker(_spin);
  }

  @override
  void didUpdateWidget(VisitedGlobe old) {
    super.didUpdateWidget(old);
    if (old.countries != widget.countries) _shapes = _build(widget.countries);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  static List<_Shape> _build(List<Country> countries) {
    final out = <_Shape>[];
    for (final c in countries) {
      final rings = <Float32List>[];
      final flat = <List<(double, double)>>[];
      for (final polygon in c.polygonsData) {
        if (polygon.isEmpty || polygon.first.length < 3) continue;
        final ring = polygon.first;
        final v = Float32List(ring.length * 3);
        final ll = <(double, double)>[];
        for (var i = 0; i < ring.length; i++) {
          final la = ring[i].latitude * math.pi / 180, lo = ring[i].longitude * math.pi / 180;
          v[i * 3] = math.cos(la) * math.cos(lo);
          v[i * 3 + 1] = math.cos(la) * math.sin(lo);
          v[i * 3 + 2] = math.sin(la);
          ll.add((ring[i].longitude, ring[i].latitude));
        }
        rings.add(v);
        flat.add(ll);
      }
      if (rings.isNotEmpty) out.add(_Shape(c.isoA3, rings, flat));
    }
    return out;
  }

  // 손을 뗀 뒤 조금 더 돈다.
  void _spin(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0 || dt > .1) return;
    setState(() {
      _move(_vel * dt);
      _vel *= math.pow(.04, dt).toDouble();
    });
    if (_vel.distance < 4) _ticker.stop();
  }

  double get _radius => math.min(_size.width, _size.height) * .42 * _zoom;

  void _move(Offset d) {
    final k = 180 / math.pi / _radius;
    _lon = _lon - d.dx * k;
    _lat = (_lat + d.dy * k).clamp(-85.0, 85.0);
  }

  /// 화면 점 → (경도, 위도). 지구본 밖이면 null.
  (double, double)? _unproject(Offset p) {
    final o = _centre(_size);
    final r = _radius;
    final x = (p.dx - o.dx) / r, y = -(p.dy - o.dy) / r;
    final s = x * x + y * y;
    if (s > 1) return null;
    final z = math.sqrt(1 - s);
    final c = _lat * math.pi / 180;
    // 화면 좌표(x 오른쪽, y 위, z 앞)를 지구 좌표로 되돌린다.
    final py = y * math.cos(c) + z * math.sin(c);
    final pz = -y * math.sin(c) + z * math.cos(c);
    final la = math.asin(py.clamp(-1.0, 1.0));
    final lo = math.atan2(x, pz) + _lon * math.pi / 180;
    var lon = lo * 180 / math.pi;
    lon = (lon + 540) % 360 - 180;
    return (lon, la * 180 / math.pi);
  }

  Offset _centre(Size size) {
    final pad = widget.overlayPadding;
    return Offset(size.width / 2, pad.top + (size.height - pad.top - pad.bottom) / 2);
  }

  static bool _inside(List<(double, double)> ring, double x, double y) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final (xi, yi) = ring[i];
      final (xj, yj) = ring[j];
      if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) inside = !inside;
    }
    return inside;
  }

  String? _hit(Offset p) {
    final ll = _unproject(p);
    if (ll == null) return null;
    for (final s in _shapes) {
      for (final ring in s.lonLat) {
        if (_inside(ring, ll.$1, ll.$2)) return s.iso;
      }
    }
    return null;
  }

  _GlobePainter _painter({required bool stars}) => _GlobePainter(
    shapes: _shapes,
    visited: widget.visited,
    tints: widget.tints,
    borders: widget.borders,
    selected: widget.selectedIso,
    lat: _lat,
    lon: _lon,
    zoom: _zoom,
    padding: widget.overlayPadding,
    stars: stars,
  );

  /// 공유용 그림: 지구본과 아래 제목 띠.
  Future<Uint8List?> exportPng(ShareCard card) async {
    const w = 1600.0, globe = 1600.0;
    final band = card.layout(w);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, globe + band), Paint()..color = _GlobePainter.space);
    final p = _GlobePainter(
      shapes: _shapes,
      visited: widget.visited,
      tints: widget.tints,
      borders: widget.borders,
      selected: null,
      lat: _lat,
      lon: _lon,
      zoom: 1.12,
      padding: EdgeInsets.zero,
      stars: true,
    );
    p.paint(canvas, const Size(w, globe));
    await card.paint(canvas, Rect.fromLTWH(0, globe, w, band));
    final picture = recorder.endRecording();
    final out = await picture.toImage(w.round(), (globe + band).round());
    picture.dispose();
    final bytes = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    return bytes?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      _size = constraints.biggest;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (_) {
          _ticker.stop();
          _zoomStart = _zoom;
        },
        onScaleUpdate: (d) => setState(() {
          if (d.pointerCount > 1) _zoom = (_zoomStart * d.scale).clamp(.8, 8.0);
          _move(d.focalPointDelta);
        }),
        onScaleEnd: (d) {
          if (d.pointerCount > 0) return;
          _vel = d.velocity.pixelsPerSecond;
          if (_vel.distance > 60) {
            _last = Duration.zero;
            _ticker
              ..stop()
              ..start();
          }
        },
        onTapUp: (d) => widget.onTapCountry?.call(_hit(d.localPosition)),
        onDoubleTap: () => setState(() => _zoom = _zoom > 1.6 ? 1 : 2.2),
        child: RepaintBoundary(
          child: CustomPaint(size: _size, painter: _painter(stars: true)),
        ),
      );
    });
  }
}

class _GlobePainter extends CustomPainter {
  _GlobePainter({
    required this.shapes,
    required this.visited,
    required this.tints,
    required this.borders,
    required this.selected,
    required this.lat,
    required this.lon,
    required this.zoom,
    required this.padding,
    required this.stars,
  });

  static const space = Color(0xFF04070F);
  static const _land = Color(0xFFD9DEE3);

  final List<_Shape> shapes;
  final Set<String> visited;
  final Map<String, Color> tints;
  final bool borders;
  final String? selected;
  final double lat, lon, zoom;
  final EdgeInsets padding;
  final bool stars;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = space);
    if (stars) {
      final rnd = math.Random(7);
      final star = Paint();
      for (var i = 0; i < 160; i++) {
        star.color = Colors.white.withValues(alpha: .15 + rnd.nextDouble() * .5);
        canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height), rnd.nextDouble() * 1.1 + .3, star);
      }
    }
    final o = Offset(size.width / 2, padding.top + (size.height - padding.top - padding.bottom) / 2);
    final r = math.min(size.width, size.height) * .42 * zoom;

    // 대기 빛
    canvas.drawCircle(
      o,
      r * 1.08,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0x007FC8FF), Color(0x557FC8FF), Color(0x007FC8FF)],
          stops: const [.9, .93, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r * 1.08)),
    );
    // 바다
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.35, -.4),
          radius: 1.1,
          colors: [Color(0xFF2E7BC4), Color(0xFF123D7A), Color(0xFF081C3D)],
          stops: [0, .6, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: r)));

    // 회전: 경도 lon 이 가운데, 위도 lat 만큼 기울임.
    final l0 = lon * math.pi / 180, c = lat * math.pi / 180;
    final cl = math.cos(l0), sl = math.sin(l0), cc = math.cos(c), sc = math.sin(c);
    final fill = Paint()..isAntiAlias = true;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = const Color(0x99FFFFFF);
    final view = Rect.fromLTWH(-r * .05, -r * .05, size.width + r * .1, size.height + r * .1);
    Path? selectedPath;
    final byColor = <Color, Path>{};
    final outline = Path();

    for (final s in shapes) {
      final color = visited.contains(s.iso) ? (tints[s.iso] ?? globeVisitedColor) : _land;
      final path = byColor.putIfAbsent(color, Path.new);
      final own = s.iso == selected ? Path() : null;
      for (final v in s.rings) {
        final n = v.length ~/ 3;
        final pts = <Offset>[];
        var visible = 0;
        var minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity;
        for (var i = 0; i < n; i++) {
          final x0 = v[i * 3], y0 = v[i * 3 + 1], z0 = v[i * 3 + 2];
          // 경도 회전
          final xr = x0 * cl + y0 * sl; // 앞쪽 성분
          final yr = -x0 * sl + y0 * cl; // 오른쪽
          // 위도 기울임
          var sx = yr;
          var sy = z0 * cc - xr * sc;
          final sz = z0 * sc + xr * cc;
          if (sz >= 0) {
            visible++;
          } else {
            final k = math.sqrt(sx * sx + sy * sy);
            if (k > 0) {
              sx /= k;
              sy /= k;
            }
          }
          final p = Offset(o.dx + sx * r, o.dy - sy * r);
          if (p.dx < minX) minX = p.dx;
          if (p.dx > maxX) maxX = p.dx;
          if (p.dy < minY) minY = p.dy;
          if (p.dy > maxY) maxY = p.dy;
          pts.add(p);
        }
        if (visible < 3) continue;
        if (!view.overlaps(Rect.fromLTRB(minX, minY, maxX, maxY))) continue;
        path.addPolygon(pts, true);
        if (borders) outline.addPolygon(pts, true);
        own?.addPolygon(pts, true);
      }
      if (own != null) selectedPath = own;
    }
    byColor.forEach((color, path) => canvas.drawPath(path, fill..color = color));
    if (borders) canvas.drawPath(outline, line..strokeWidth = math.min(1.2, .5 * math.sqrt(zoom)));

    // 둥근 입체감: 가장자리로 갈수록 어둡게.
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.35, -.4),
          radius: 1.15,
          colors: [Color(0x18FFFFFF), Color(0x00000000), Color(0x66000000)],
          stops: [0, .55, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
    if (selectedPath != null) {
      canvas.drawPath(
        selectedPath,
        Paint()
          ..color = const Color(0xCCFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      canvas.drawPath(
        selectedPath,
        Paint()
          ..color = const Color(0xFFFFC233)
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1.8,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlobePainter old) =>
      old.lat != lat ||
      old.lon != lon ||
      old.zoom != zoom ||
      old.selected != selected ||
      old.borders != borders ||
      old.visited != visited ||
      old.tints != tints ||
      old.shapes != shapes ||
      old.padding != padding;
}
