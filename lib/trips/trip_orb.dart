import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:latlong2/latlong.dart' hide Path;

const tripContinentColors = {
  'Europe': Color(0xFFFBC02D),
  'Asia': Color(0xFFF06292),
  'Africa': Color(0xFF8D6E63),
  'North America': Color(0xFF42A5F5),
  'South America': Color(0xFF66BB6A),
  'Oceania': Color(0xFFAB47BC),
};

Color continentColor(String? continent) => tripContinentColors[continent] ?? const Color(0xFF7D8CA3);

typedef Vec = (double, double, double);

Vec unitVector(double lat, double lon) {
  const k = math.pi / 180;
  final c = math.cos(lat * k);
  return (c * math.cos(lon * k), c * math.sin(lon * k), math.sin(lat * k));
}

/// A country as rings on the unit sphere, thinned to what a phone can show.
class TripLand {
  TripLand._(this.country, this.visited, this.rings, this.middle, this.reach, this.tiny);

  final Country country;
  final bool visited, tiny;
  final List<Float32List> rings;

  /// The middle of the largest piece.
  final Vec middle;

  /// Sine of the angle to the farthest point: beyond the horizon by more, it
  /// cannot be seen.
  final double reach;

  Color get color => continentColor(country.continent);

  static double _area(List<LatLng> r) {
    var a = 0.0;
    for (var i = 0; i < r.length; i++) {
      final p = r[i], q = r[(i + 1) % r.length];
      a += p.longitude * q.latitude - q.longitude * p.latitude;
    }
    return a.abs() / 2;
  }

  /// French Guiana and the islands are drawn with [overseas]: they are not what
  /// a trip to France went to.
  static TripLand? of(Country country, bool visited, {bool overseas = false}) {
    final france = visited || overseas ? country.isoA2.toUpperCase() == 'FR' : false;
    if (overseas && !france) return null;
    final all = [
      for (final p in country.polygonsData)
        if (p.isNotEmpty && p.first.length > 3 && (!france || (p.first.first.latitude < 40) == overseas)) p.first,
    ];
    if (all.isEmpty) return null;
    final size = {for (final r in all) r: _area(r)};
    final big = all.reduce((a, b) => size[b]! > size[a]! ? b : a);
    final tiny = size[big]! < 1;
    final step = visited ? .25 : .5;
    final rings = <Float32List>[];
    for (final r in all) {
      if (size[r]! < .25 && !(visited && identical(r, big) && size[r]! > .02)) continue;
      final out = <double>[];
      int? x, y;
      for (final p in r) {
        final nx = (p.longitude / step).round(), ny = (p.latitude / step).round();
        if (nx == x && ny == y) continue;
        x = nx;
        y = ny;
        final (a, b, c) = unitVector(ny * step, nx * step);
        out.addAll([a, b, c]);
      }
      if (out.length >= 9) rings.add(Float32List.fromList(out));
    }
    // The weight of the largest piece; its coast alone would pull the middle
    // towards the jagged side.
    var la = 0.0, lo = 0.0;
    final north = big.map((p) => p.latitude).reduce(math.max), south = big.map((p) => p.latitude).reduce(math.min);
    final east = big.map((p) => p.longitude).reduce(math.max), west = big.map((p) => p.longitude).reduce(math.min);
    for (final p in big) {
      la += p.latitude;
      lo += p.longitude;
    }
    final middle = unitVector((la / big.length + (north + south) / 2) / 2, (lo / big.length + (east + west) / 2) / 2);
    var near = 1.0;
    for (final r in rings) {
      for (var i = 0; i < r.length; i += 3) {
        near = math.min(near, r[i] * middle.$1 + r[i + 1] * middle.$2 + r[i + 2] * middle.$3);
      }
    }
    return TripLand._(country, visited, rings, middle, near <= 0 ? 1 : math.sqrt(1 - near * near), tiny);
  }
}

/// All countries, those of the trips marked.
class TripWorld {
  TripWorld._(this.lands);

  final List<TripLand> lands;
  late final visited = [for (final l in lands) if (l.visited) l];
  late final others = [for (final l in lands) if (!l.visited) l];
  late final byContinent = () {
    final map = <Color, List<TripLand>>{};
    for (final l in visited) {
      (map[l.color] ??= []).add(l);
    }
    return map;
  }();

  static final _cache = <(Country, bool), List<TripLand>>{};
  static TripWorld? _last;
  static List<Country>? _from;
  static int _count = 0;
  static Set<String> _flags = {};

  static TripWorld of(List<Country> countries, Iterable<String> flags) {
    final seen = {for (final f in flags) f.toUpperCase()};
    if (_last != null && identical(_from, countries) && _count == countries.length && seen.length == _flags.length && seen.containsAll(_flags)) {
      return _last!;
    }
    if (!identical(_from, countries) || _count != countries.length) _cache.clear();
    _from = countries;
    _count = countries.length;
    _flags = seen;
    return _last = TripWorld._([
      for (final c in countries)
        if (seen.contains(c.isoA2.toUpperCase()) case final been)
          ..._cache.putIfAbsent((c, been), () => [?TripLand.of(c, been), if (been) ?TripLand.of(c, false, overseas: true)]),
    ]);
  }
}

/// The globe seen from far away, cut exactly at the horizon.
class Orb {
  Orb(this.canvas, this.at, this.r, this.lon, this.lat, this.area) {
    const k = math.pi / 180;
    _ca = math.cos(lon * k);
    _sa = math.sin(lon * k);
    _cb = math.cos(lat * k);
    _sb = math.sin(lat * k);
  }

  final Canvas canvas;
  final Offset at;
  final double r, lon, lat;

  /// Everything that is painted, in the units of the design.
  final Rect area;
  late final double _ca, _sa, _cb, _sb;

  Rect get ball => Rect.fromCircle(center: at, radius: r);

  /// Where a point lies, and how far it is turned towards the viewer.
  (Offset, double) place(Vec v) {
    final a = v.$1 * _ca + v.$2 * _sa;
    return (
      Offset(at.dx + (v.$2 * _ca - v.$1 * _sa) * r, at.dy - (_cb * v.$3 - _sb * a) * r),
      _sb * v.$3 + _cb * a,
    );
  }

  static final _q = Float32List(60000);

  void _ring(Path path, Float32List f, double side) {
    final n = math.min(f.length ~/ 3, _q.length ~/ 3), q = _q;
    var first = -1;
    for (var i = 0, j = 0; i < n; i++, j += 3) {
      final x = f[j], y = f[j + 1], zed = f[j + 2], a = x * _ca + y * _sa;
      q[j] = y * _ca - x * _sa;
      q[j + 1] = -(_cb * zed - _sb * a);
      final z = (_sb * zed + _cb * a) * side;
      q[j + 2] = z;
      if (first < 0 && z > 0) first = i;
    }
    if (first < 0) return;
    final ox = at.dx, oy = at.dy;
    var exit = 0.0;
    path.moveTo(ox + q[first * 3] * r, oy + q[first * 3 + 1] * r);
    for (var j = 1; j <= n; j++) {
      final i = (first + j) % n * 3, o = (first + j - 1) % n * 3;
      final was = q[o + 2] > 0, now = q[i + 2] > 0;
      if (was != now) {
        final t = q[o + 2] / (q[o + 2] - q[i + 2]);
        final angle = math.atan2(q[o + 1] + (q[i + 1] - q[o + 1]) * t, q[o] + (q[i] - q[o]) * t);
        if (was) {
          exit = angle;
          path.lineTo(ox + math.cos(angle) * r, oy + math.sin(angle) * r);
        } else {
          var turn = angle - exit;
          while (turn > math.pi) {
            turn -= 2 * math.pi;
          }
          while (turn < -math.pi) {
            turn += 2 * math.pi;
          }
          path.arcTo(ball, exit, turn, false);
        }
      }
      if (now) path.lineTo(ox + q[i] * r, oy + q[i + 1] * r);
    }
    path.close();
  }

  /// The outline of [lands]; [far] is the other side, seen through the globe.
  Path lands(Iterable<TripLand> lands, {bool far = false}) {
    final path = Path(), side = far ? -1.0 : 1.0;
    for (final l in lands) {
      final (o, z) = place(l.middle);
      if (z * side < -l.reach) continue;
      if (l.tiny && l.visited) {
        // Too small to see otherwise.
        if (z * side > .05) path.addOval(Rect.fromCircle(center: o, radius: math.max(2.4, r * .017)));
        continue;
      }
      for (final f in l.rings) {
        _ring(path, f, side);
      }
    }
    return path;
  }

  Path net([int step = 15]) {
    final path = Path();
    void line(Vec Function(double t) f, int n) {
      var down = false;
      for (var i = 0; i <= n; i++) {
        final (o, z) = place(f(i / n));
        if (z > 0) {
          down ? path.lineTo(o.dx, o.dy) : path.moveTo(o.dx, o.dy);
        }
        down = z > 0;
      }
    }

    for (var l = -180; l < 180; l += step) {
      line((t) => unitVector(-90 + 180 * t, l.toDouble()), 30);
    }
    for (var b = -90 + step; b < 90; b += step) {
      line((t) => unitVector(b.toDouble(), -180 + 360 * t), 60);
    }
    return path;
  }

  void disc(Paint paint, [double k = 1]) => canvas.drawCircle(at, r * k, paint);

  void fill(Path path, Color color) => canvas.drawPath(path, Paint()..color = color);

  void line(Path path, Color color, double width) => canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width
      ..color = color,
  );

  void shadow(Path path, Color color, double blur, Offset by) => canvas.drawPath(
    path.shift(by),
    Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
  );

  /// Light that comes from the upper left: [shift] and [start] as parts of the
  /// radius.
  Shader light(double shift, double start, Map<double, Color> stops) => ui.Gradient.radial(
    at, r, stops.values.toList(), stops.keys.toList(), TileMode.clamp, null, at - Offset(r * shift, r * shift), r * start,
  );
}

/// Turns by itself and by hand.
class OrbView extends ChangeNotifier {
  OrbView(this.lon, this.lat, this.rest) : speed = rest;

  double lon, lat, rest, speed;

  /// Things that fade in and out while the globe turns.
  final fades = <String, double>{};

  void turn(double by) {
    lon += by;
    notifyListeners();
  }

  void step(double dt) {
    final to = speed < 0 ? -rest : rest;
    speed += (to - speed) * dt * 1.5;
    turn(speed * dt);
  }
}

/// How a globe is laid out: the design is 375 wide with 44 for the status bar.
class OrbPlan {
  const OrbPlan({required this.height, required this.y, required this.r, this.lat, this.speed = 6});

  final double height, y, r, speed;
  final double? lat;
}

class TripOrb extends StatefulWidget {
  const TripOrb({super.key, required this.plan, required this.paint, required this.start, this.over, this.under, this.repaint});

  final OrbPlan plan;
  final void Function(Orb orb, OrbView view) paint;

  /// The place it first shows.
  final LatLng? start;

  /// What lies on the globe or behind it, and moves with it.
  final Widget Function(BuildContext context, OrbView view)? over, under;
  final Listenable? repaint;

  static double scale(BuildContext context) => (MediaQuery.sizeOf(context).width / 375).clamp(.85, 1.4);

  static double height(BuildContext context, double design) =>
      (design - 44) * scale(context) + MediaQuery.paddingOf(context).top;

  @override
  State<TripOrb> createState() => _TripOrbState();
}

class _TripOrbState extends State<TripOrb> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  late final OrbView _view = OrbView(
    (widget.start?.longitude ?? 8) + 12,
    widget.plan.lat ?? ((widget.start?.latitude ?? 40) * .55).clamp(-24, 30).toDouble(),
    widget.plan.speed,
  );
  Duration _last = Duration.zero;
  bool _held = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    // It turns slowly: thirty pictures a second are enough.
    if (dt < .03) return;
    _last = now;
    if (!_held) _view.step(math.min(dt, .1));
  }

  @override
  void dispose() {
    _ticker.dispose();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = TripOrb.scale(context), top = MediaQuery.paddingOf(context).top;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Sideways turns the globe; up and down still scrolls the page.
      onHorizontalDragStart: (_) => _held = true,
      onHorizontalDragUpdate: (d) => _view.turn(-d.delta.dx * 45 / (widget.plan.r * s)),
      onHorizontalDragCancel: () => _held = false,
      onHorizontalDragEnd: (d) {
        _held = false;
        _view.speed = (-d.velocity.pixelsPerSecond.dx * .2).clamp(-140, 140).toDouble();
      },
      child: SizedBox(
        height: TripOrb.height(context, widget.plan.height),
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ?widget.under?.call(context, _view),
            RepaintBoundary(
              child: CustomPaint(painter: _OrbPainter(widget.plan, widget.paint, _view, s, top - 44 * s, widget.repaint)),
            ),
            ?widget.over?.call(context, _view),
          ],
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.plan, this.draw, this.view, this.scale, this.down, Listenable? also)
    : super(repaint: also == null ? view : Listenable.merge([view, also]));

  final OrbPlan plan;
  final void Function(Orb, OrbView) draw;
  final OrbView view;
  final double scale, down;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2 - 187.5 * scale, down)
      ..scale(scale);
    final left = 187.5 - size.width / 2 / scale;
    draw(
      Orb(canvas, Offset(187.5, plan.y), plan.r, view.lon, view.lat,
          Rect.fromLTRB(left, -down / scale, 375 - left, (size.height - down) / scale)),
      view,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrbPainter old) => true;
}

/// Where nine thousand cities shine at night.
class CityLights extends ChangeNotifier {
  CityLights._() {
    _load();
  }

  static final CityLights instance = CityLights._();

  Float32List _at = Float32List(0);
  final _size = <int>[];
  final _iso = <String>[];

  Future<void> _load() async {
    try {
      final data = await rootBundle.load('assets/trips/lights.bin');
      final n = data.lengthInBytes ~/ 8, at = Float32List(n * 3);
      for (var i = 0; i < n; i++) {
        final (x, y, z) = unitVector(data.getInt16(i * 8 + 2, Endian.little) / 100, data.getInt16(i * 8, Endian.little) / 100);
        at
          ..[i * 3] = x
          ..[i * 3 + 1] = y
          ..[i * 3 + 2] = z;
        _size.add(data.getUint8(i * 8 + 4));
        _iso.add(String.fromCharCodes([data.getUint8(i * 8 + 5), data.getUint8(i * 8 + 6)]));
      }
      _at = at;
      notifyListeners();
    } catch (e) {
      debugPrint('City lights: $e');
    }
  }

  final _bucket = [for (var i = 0; i < 6; i++) Float32List(18000)];
  final _used = List.filled(6, 0);

  void paint(Orb o, Set<String> warm, Color cold, Color gold) {
    _used.fillRange(0, 6, 0);
    for (var i = 0; i < _size.length; i++) {
      final x = _at[i * 3], y = _at[i * 3 + 1], zed = _at[i * 3 + 2], a = x * o._ca + y * o._sa;
      if (o._sb * zed + o._cb * a < .04) continue;
      final b = (warm.contains(_iso[i]) ? 3 : 0) + (_size[i] < 7 ? 0 : _size[i] < 14 ? 1 : 2);
      final at = _used[b];
      _bucket[b]
        ..[at] = o.at.dx + (y * o._ca - x * o._sa) * o.r
        ..[at + 1] = o.at.dy - (o._cb * zed - o._sb * a) * o.r;
      _used[b] = at + 2;
    }
    for (var b = 0; b < 6; b++) {
      if (_used[b] == 0) continue;
      o.canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.sublistView(_bucket[b], 0, _used[b]),
        Paint()
          ..blendMode = BlendMode.plus
          ..strokeCap = StrokeCap.round
          ..strokeWidth = const [.75, 1.05, 1.45, 1.0, 1.4, 1.9][b]
          ..color = b < 3 ? cold : gold,
      );
    }
  }
}

/// Pictures that are drawn on a canvas. The first of the sources that loads.
class OrbImages extends ChangeNotifier {
  final _images = <String, OrbImage>{};
  final _asked = <String>{};
  bool _gone = false;

  OrbImage? operator [](String key) => _images[key];

  Iterable<String> get ready => _images.keys;

  /// The ones that turned out to have no picture.
  final failed = <String>{};

  void ask(String key, ImageProvider source, {int width = 260}) {
    if (!_asked.add(key)) return;
    final stream = ResizeImage(source, width: width).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      stream.removeListener(listener);
      if (_gone) {
        info.dispose();
        return;
      }
      _images[key] = OrbImage(info);
      notifyListeners();
    }, onError: (_, _) {
      stream.removeListener(listener);
      if (_gone) return;
      failed.add(key);
      notifyListeners();
    });
    stream.addListener(listener);
  }

  @override
  void dispose() {
    _gone = true;
    for (final i in _images.values) {
      i.info.dispose();
    }
    super.dispose();
  }
}

class OrbImage {
  const OrbImage(this.info);

  final ImageInfo info;

  double get shape => info.image.width / info.image.height;

  void draw(Canvas canvas, Rect to, {double alpha = 1, Color shadow = const Color(0x66000000), double blur = 4}) {
    final image = info.image, from = Offset.zero & Size(image.width.toDouble(), image.height.toDouble());
    canvas.drawImageRect(
      image,
      from,
      to.shift(Offset(0, blur * .5)),
      Paint()
        ..colorFilter = ColorFilter.mode(shadow.withValues(alpha: shadow.a * alpha), BlendMode.srcIn)
        ..imageFilter = ui.ImageFilter.blur(sigmaX: blur * .4, sigmaY: blur * .4),
    );
    canvas.drawImageRect(image, from, to, Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, alpha));
  }
}
