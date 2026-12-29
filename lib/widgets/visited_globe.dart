// lib/widgets/visited_globe.dart
//
// 방문한 나라를 칠한 3D 지구본. 끌어서 돌리고, 두 손가락으로 확대, 눌러서 나라 고르기.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_globe.dart';
import 'package:jidoapp/trips/trip_orb.dart' show Orb, OrbImages, unitVector;
import 'package:jidoapp/widgets/city_looks.dart';
import 'package:jidoapp/widgets/drawn_globes.dart';
import 'package:jidoapp/widgets/drawn_map.dart';
import 'package:jidoapp/widgets/share_card.dart';
import 'package:latlong2/latlong.dart' show LatLng;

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
    this.look,
    this.cities = const [],
    this.pins = const [],
    this.city,
    this.dress = PinDress.none,
    this.onTapPin,
    this.marked,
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

  /// Trip Logs에서 온 모습. null이면 기본 3D 지구본.
  final DrawnLook? look;

  /// 간 도시들. 불빛과 스티커 지구본에 나온다.
  final List<GlobeCity> cities;

  /// 도시 화면의 핀. [city]가 그 화면의 디자인이다.
  final List<CityPin> pins;
  final CityLook? city;
  final PinDress dress;
  final ValueChanged<PinSpot?>? onTapPin;

  /// 위치 찾기로 고른 곳 (위도, 경도). 큰 핀을 꽂는다.
  final (double, double)? marked;

  @override
  State<VisitedGlobe> createState() => VisitedGlobeState();
}

/// 나라 하나의 모양을 단위 구 위 좌표로 미리 바꿔 둔 것.
class _Shape {
  _Shape(this.iso, this.rings, this.lonLat);
  final String iso;
  final List<Float32List> rings; // x,y,z 반복
  final List<List<List<(double, double)>>> lonLat; // 누르기 판정용 (다각형별 바깥 고리, 구멍들)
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
    if (widget.look == DrawnLook.sunrise) _lat = (_lat - 36).clamp(-60.0, 24.0);
    _ticker = createTicker(_spin);
    TripArt.loadStickers();
    _prepare();
  }

  @override
  void didUpdateWidget(VisitedGlobe old) {
    super.didUpdateWidget(old);
    if (old.countries != widget.countries) _shapes = _build(widget.countries);
    if (old.look != widget.look) {
      _touched = false;
      _turn();
    }
    _prepare();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _images.dispose();
    super.dispose();
  }

  final _images = OrbImages();
  final _fades = <String, double>{};

  /// 만지기 전까지는 Trip Logs처럼 천천히 돈다.
  bool _touched = false;
  double _wait = 0;

  void _askStickers() {
    for (final c in widget.cities.take(60)) {
      _images.ask(c.name, TripArt.stickerImage(c.name, iso: c.iso));
    }
  }

  void _prepare() {
    final look = widget.look;
    if (look == null) return;
    if (look == DrawnLook.stickers) {
      if (TripArt.stickers.isEmpty) {
        TripArt.loadStickers().then((_) {
          if (mounted && widget.look == DrawnLook.stickers) {
            _askStickers();
            setState(() {});
          }
        });
      } else {
        _askStickers();
      }
    }
    if (look == DrawnLook.earth && TripGlobe.earth == null) {
      TripGlobe.loadEarth().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _turn();
  }

  void _turn() {
    if (!_idle || _ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  bool get _idle => widget.look != null && !_touched && !MediaQuery.disableAnimationsOf(context);

  static List<_Shape> _build(List<Country> countries) {
    final out = <_Shape>[];
    for (final c in countries) {
      final rings = <Float32List>[];
      final flat = <List<List<(double, double)>>>[];
      for (final polygon in c.polygonsData) {
        if (polygon.isEmpty || polygon.first.length < 3) continue;
        final outerArea = _signedArea(polygon.first);
        final parts = <List<(double, double)>>[];
        for (var k = 0; k < polygon.length; k++) {
          var ring = polygon[k];
          if (ring.length < 3) continue;
          // 구멍(남아공 속 레소토 등)은 바깥 고리와 반대로 돌려야 칠에서 빠진다.
          if (k > 0 && _signedArea(ring) * outerArea > 0) ring = ring.reversed.toList();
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
          parts.add(ll);
        }
        flat.add(parts);
      }
      if (rings.isNotEmpty) out.add(_Shape(c.isoA3, rings, flat));
    }
    return out;
  }

  static double _signedArea(List<LatLng> ring) {
    var sum = 0.0;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      sum += ring[j].longitude * ring[i].latitude - ring[i].longitude * ring[j].latitude;
    }
    return sum;
  }

  // 손을 뗀 뒤 조금 더 돈다.
  void _spin(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0 || dt > .1) return;
    if (_aim case final aim?) {
      final k = 1 - math.pow(.02, dt).toDouble();
      final east = (aim.$2 - _lon + 540) % 360 - 180;
      setState(() {
        _lat += (aim.$1 - _lat) * k;
        _lon += east * k;
        _zoom += (math.max(_zoom, 1.6) - _zoom) * k;
      });
      if ((aim.$1 - _lat).abs() + east.abs() < .3) {
        _aim = null;
        _ticker.stop();
      }
      return;
    }
    if (_idle && _vel == Offset.zero) {
      // 천천히 돌므로 초당 서른 번이면 넉넉하다. 나라를 보는 동안은 멈춘다.
      _wait += dt;
      if (_wait < .03 || widget.selectedIso != null) return;
      setState(() => _lon += _wait * (widget.look == DrawnLook.sunrise ? 2.2 : 5));
      _wait = 0;
      return;
    }
    setState(() {
      _move(_vel * dt);
      _vel *= math.pow(.04, dt).toDouble();
    });
    if (_vel.distance < 4) _ticker.stop();
  }

  (double, double)? _aim;

  /// 그곳이 가운데 오도록 돌린다.
  void turnTo(double lat, double lon) {
    _touched = true;
    _vel = Offset.zero;
    lat = lat.clamp(-70.0, 70.0);
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _lat = lat;
        _lon = lon;
      });
      return;
    }
    _aim = (lat, lon);
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  /// 위치 찾기 핀이 화면에 놓일 곳. 지구 뒤쪽이면 null.
  Offset? get _markAt {
    final m = widget.marked;
    if (m == null) return null;
    final (at, r) = globePlace(widget.look, _size, widget.overlayPadding, _zoom);
    final (o, z) = Orb(Canvas(ui.PictureRecorder()), at, r, _lon, _lat, Offset.zero & _size).place(unitVector(m.$1, m.$2));
    return z > .06 ? o : null;
  }

  @visibleForTesting
  Offset? get debugMark => _markAt;

  List<PinSpot> _spots() => _spotsOn(_size, widget.overlayPadding, _zoom);

  List<PinSpot> _spotsOn(Size size, EdgeInsets padding, double zoom) {
    if (widget.pins.isEmpty) return const [];
    final (at, r) = globePlace(widget.look, size, padding, zoom);
    final orb = Orb(Canvas(ui.PictureRecorder()), at, r, _lon, _lat, Offset.zero & size);
    return gatherPins([
      for (final p in widget.pins)
        if (orb.place(p.ball) case (final o, final z) when z > .06) (p, o),
    ], (p) => pinRadius(p, widget.dress), gather: widget.city?.gathers ?? false);
  }

  double get _radius => globePlace(widget.look, _size, widget.overlayPadding, _zoom).$2;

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
    return globePlace(widget.look, size, widget.overlayPadding, _zoom).$1;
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
      for (final polygon in s.lonLat) {
        if (_inside(polygon.first, ll.$1, ll.$2) &&
            !polygon.skip(1).any((hole) => _inside(hole, ll.$1, ll.$2))) {
          return s.iso;
        }
      }
    }
    return null;
  }

  CustomPainter _drawn(DrawnLook look, {required double zoom, required EdgeInsets padding, String? selected}) => DrawnGlobePainter(
    look: look,
    countries: widget.countries,
    visited: widget.visited,
    tints: widget.tints,
    borders: widget.borders,
    selected: selected,
    cities: widget.cities,
    images: _images,
    fades: _fades,
    earth: TripGlobe.earth,
    lat: _lat,
    lon: _lon,
    start: widget.centre?.$2 ?? 100,
    zoom: zoom,
    padding: padding,
  );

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
    if (widget.look == DrawnLook.ring) {
      await FlagPictures.instance.ready([for (final c in widget.countries) if (widget.visited.contains(c.isoA3)) c.isoA2]);
    }
    final p = widget.look != null ? _drawn(widget.look!, zoom: widget.look == DrawnLook.sunrise ? 1 : 1.05, padding: EdgeInsets.zero) : _GlobePainter(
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
    // 스티커·불빛·선이 화면에서 보던 크기 비율로 나오도록 작은 화면에 그려 키운다.
    const k = 4.0, small = Size(w / k, globe / k);
    if (widget.look == null) {
      p.paint(canvas, const Size(w, globe));
    } else {
      canvas
        ..save()
        ..clipRect(const Rect.fromLTWH(0, 0, w, globe))
        ..scale(k);
      p.paint(canvas, small);
      canvas.restore();
    }
    if (widget.city case final city? when widget.pins.isNotEmpty) {
      canvas
        ..save()
        ..clipRect(const Rect.fromLTWH(0, 0, w, globe))
        ..scale(k);
      paintPins(canvas, Offset.zero & small, _spotsOn(small, EdgeInsets.zero, widget.look == DrawnLook.sunrise ? 1 : 1.05),
          look: city, dress: widget.dress, names: false, images: _images);
      canvas.restore();
    }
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
          _touched = true;
          _aim = null;
          _vel = Offset.zero;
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
        onTapUp: (d) {
          widget.onTapPin?.call(nearestPin(_spots(), d.localPosition));
          widget.onTapCountry?.call(_hit(d.localPosition));
        },
        onDoubleTap: () => setState(() => _zoom = _zoom > 1.6 ? 1 : 2.2),
        child: RepaintBoundary(
          child: CustomPaint(size: _size, foregroundPainter: widget.city == null ? null : _GlobePins(_spots(), widget.city!, widget.dress, _images, _markAt), painter: widget.look == null
              ? _painter(stars: true)
              : _drawn(widget.look!, zoom: _zoom, padding: widget.overlayPadding, selected: widget.selectedIso)),
        ),
      );
    });
  }
}

class _GlobePins extends CustomPainter {
  _GlobePins(this.spots, this.look, this.dress, this.images, this.mark) : super(repaint: FlagPictures.instance);

  final List<PinSpot> spots;
  final CityLook look;
  final PinDress dress;
  final OrbImages images;

  /// 위치 찾기 핀의 끝이 닿는 곳.
  final Offset? mark;

  @override
  void paint(Canvas canvas, Size size) {
    paintPins(canvas, Offset.zero & size, spots, look: look, dress: dress, names: false, images: images);
    if (mark case final at?) {
      const icon = Icons.location_on;
      final pin = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily, fontSize: 44, height: 1, color: const Color(0xFFE53935),
            shadows: const [Shadow(color: Colors.white, blurRadius: 3), Shadow(color: Color(0xAA000000), blurRadius: 6, offset: Offset(0, 2))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // 그림 아래쪽 1/12은 빈칸이라 그만큼 내려야 끝이 닿는다.
      pin.paint(canvas, at - Offset(pin.width / 2, pin.height * 11 / 12));
      pin.dispose();
    }
  }

  @override
  bool shouldRepaint(_GlobePins old) => true;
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
