import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart' hide Path;

/// The Earth from space with every trip on it. Turns by itself and by hand.
class TripGlobe extends StatefulWidget {
  const TripGlobe({super.key, required this.routes, required this.size, this.spin = true});

  final List<List<LatLng>> routes;
  final double size;
  final bool spin;

  /// The picture of the Earth, once it is there.
  static ui.Image? earth;

  static Future<ui.Image?>? _loading;

  static Future<ui.Image?> loadEarth() => _loading ??= () async {
    try {
      final data = await rootBundle.load('assets/trips/earth.jpg');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return earth = (await codec.getNextFrame()).image;
    } catch (e) {
      debugPrint('Globe texture: $e');
      _loading = null;
      return null;
    }
  }();

  /// The Earth of [image] as a ball of radius [r] around [o]. Triangles stand
  /// out a little at the horizon: clip them.
  static void paintEarth(Canvas canvas, ui.Image image, Offset o, double r, double lat, double lon) =>
      _paintEarth(canvas, image, o, r, lat, lon);

  @override
  State<TripGlobe> createState() => _TripGlobeState();
}

const _cols = 60, _rows = 30;
final Uint16List _faces = () {
  final faces = <int>[];
  for (var r = 0; r < _rows; r++) {
    for (var c = 0; c < _cols; c++) {
      final i = r * (_cols + 1) + c;
      faces.addAll([i, i + 1, i + _cols + 1, i + 1, i + _cols + 2, i + _cols + 1]);
    }
  }
  return Uint16List.fromList(faces);
}();

/// On the unit sphere: x right, y up, z towards the viewer.
(double, double, double) _place(double la, double lo, double lat, double lon) {
  const k = math.pi / 180;
  final p = la * k, l = (lo - lon) * k, c = lat * k;
  return (
    math.cos(p) * math.sin(l),
    math.cos(c) * math.sin(p) - math.sin(c) * math.cos(p) * math.cos(l),
    math.sin(c) * math.sin(p) + math.cos(c) * math.cos(p) * math.cos(l),
  );
}

void _paintEarth(Canvas canvas, ui.Image image, Offset o, double r, double lat, double lon) {
  final n = (_rows + 1) * (_cols + 1);
  final points = Float32List(n * 2), texture = Float32List(n * 2);
  final z = Float32List(n);
  var i = 0;
  for (var row = 0; row <= _rows; row++) {
    final la = 90 - 180 * row / _rows;
    for (var col = 0; col <= _cols; col++, i++) {
      final (x, y, depth) = _place(la, -180 + 360 * col / _cols, lat, lon);
      points[i * 2] = o.dx + x * r;
      points[i * 2 + 1] = o.dy - y * r;
      texture[i * 2] = image.width * col / _cols;
      texture[i * 2 + 1] = image.height * row / _rows;
      z[i] = depth;
    }
  }
  final seen = Uint16List(_faces.length);
  var used = 0;
  for (var f = 0; f < _faces.length; f += 3) {
    final a = _faces[f], b = _faces[f + 1], c = _faces[f + 2];
    if (z[a] + z[b] + z[c] < -.12) continue;
    seen[used++] = a;
    seen[used++] = b;
    seen[used++] = c;
  }
  canvas.drawVertices(
    ui.Vertices.raw(ui.VertexMode.triangles, points,
        textureCoordinates: texture, indices: Uint16List.sublistView(seen, 0, used)),
    BlendMode.src,
    Paint()
      ..shader = ui.ImageShader(
          image, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
          filterQuality: FilterQuality.medium)
      ..colorFilter = const ColorFilter.matrix(
          [1.35, 0, 0, 0, 10, 0, 1.35, 0, 0, 12, 0, 0, 1.35, 0, 20, 0, 0, 0, 1, 0]),
  );
}

class _TripGlobeState extends State<TripGlobe> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late final ValueNotifier<double> _lon;
  double _lat = 22, _speed = 4;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    final first = widget.routes.where((r) => r.isNotEmpty).firstOrNull?.first;
    _lon = ValueNotifier((first?.longitude ?? 20) - 12);
    if (first != null) _lat = (first.latitude * .6).clamp(-30, 32).toDouble();
    if (TripGlobe.earth == null) TripGlobe.loadEarth().then((_) => mounted ? setState(() {}) : null);
    if (widget.spin) _ticker.start();
  }

  void _tick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt > .1) return;
    // A flick slows down to the resting speed.
    final rest = _speed < 0 ? -4.0 : 4.0;
    _speed += (rest - _speed) * dt * 1.5;
    _lon.value += _speed * dt;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _lon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    // Sideways turns the globe; up and down still scrolls the page.
    onHorizontalDragUpdate: (d) => _lon.value -= d.delta.dx * .35,
    onHorizontalDragEnd: (d) =>
        _speed = (-d.velocity.pixelsPerSecond.dx * .3).clamp(-160, 160).toDouble(),
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _GlobePainter(TripGlobe.earth, widget.routes, _lon, _lat),
      ),
    ),
  );
}

class _GlobePainter extends CustomPainter {
  _GlobePainter(this.earth, this.routes, this.lon, this.lat) : super(repaint: lon);

  final ui.Image? earth;
  final List<List<LatLng>> routes;
  final ValueNotifier<double> lon;
  final double lat;

  (double, double, double) _project(double la, double lo) => _place(la, lo, lat, lon.value);

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = size.width / 2 * .84;
    final ball = Rect.fromCircle(center: o, radius: r);

    // Atmosphere
    canvas.drawCircle(
      o,
      r * 1.18,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0x995FB4FF), Color(0x333B8DE0), Color(0x003B8DE0)],
          stops: const [.80, .89, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r * 1.18)),
    );

    final image = earth;
    canvas.save();
    canvas.clipPath(Path()..addOval(ball));
    if (image == null) {
      canvas.drawCircle(o, r, Paint()..color = const Color(0xFF16395F));
    } else {
      _paintEarth(canvas, image, o, r, lat, lon.value);
    }
    // Light from the upper left, night at the lower right.
    canvas.drawRect(
      ball,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.38, -.42),
          radius: 1.15,
          colors: [Color(0x26FFFFFF), Color(0x00000000), Color(0xB3040A14)],
          stops: [0, .45, 1],
        ).createShader(ball),
    );
    canvas.restore();

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xE6FFFFFF);
    for (final route in routes) {
      for (var i = 1; i < route.length; i++) {
        _arc(canvas, o, r, route[i - 1], route[i], line);
      }
    }
    final rim = Paint()..color = Colors.white, dot = Paint()..color = tripAccent;
    for (final p in {for (final route in routes) ...route}) {
      final (x, y, z) = _project(p.latitude, p.longitude);
      if (z < .05) continue;
      final at = o + Offset(x * r, -y * r);
      canvas
        ..drawCircle(at, 4.4, rim)
        ..drawCircle(at, 2.9, dot);
    }
  }

  void _arc(Canvas canvas, Offset o, double r, LatLng a, LatLng b, Paint paint) {
    (double, double, double) unit(LatLng p) {
      const k = math.pi / 180;
      final la = p.latitude * k, lo = p.longitude * k;
      return (math.cos(la) * math.cos(lo), math.cos(la) * math.sin(lo), math.sin(la));
    }

    final (ax, ay, az) = unit(a);
    final (bx, by, bz) = unit(b);
    final angle = math.acos((ax * bx + ay * by + az * bz).clamp(-1.0, 1.0));
    if (angle < .002) return;
    final steps = (angle * 24).ceil().clamp(6, 48);
    final path = Path();
    var down = false;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final p = math.sin((1 - t) * angle) / math.sin(angle), q = math.sin(t * angle) / math.sin(angle);
      final x = p * ax + q * bx, y = p * ay + q * by, zed = p * az + q * bz;
      final la = math.atan2(zed, math.sqrt(x * x + y * y)) * 180 / math.pi;
      final lo = math.atan2(y, x) * 180 / math.pi;
      final (sx, sy, sz) = _project(la, lo);
      final lift = 1 + math.sin(t * math.pi) * (angle * .16).clamp(0, .3);
      final visible = sz > 0;
      final at = o + Offset(sx * r * lift, -sy * r * lift);
      if (visible && down) {
        path.lineTo(at.dx, at.dy);
      } else if (visible) {
        path.moveTo(at.dx, at.dy);
      }
      down = visible;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GlobePainter old) =>
      old.earth != earth || old.routes != routes || old.lat != lat;
}
