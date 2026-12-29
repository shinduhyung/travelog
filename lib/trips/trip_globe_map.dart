import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/trips/trip_globe.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_orb.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:provider/provider.dart';

const _deg = math.pi / 180;

/// How a globe is seen, for what lies on it.
class GlobeCamera {
  const GlobeCamera({required this.size, required this.middle, required this.r, required this.lat, required this.lon});

  final Size size;
  final Offset middle;
  final double r, lat, lon;

  /// On the unit sphere: x right, y down, z towards the viewer.
  Vec _turn(Vec v) {
    final cl = math.cos(lon * _deg), sl = math.sin(lon * _deg), cb = math.cos(lat * _deg), sb = math.sin(lat * _deg);
    final a = v.$1 * cl + v.$2 * sl;
    return (v.$2 * cl - v.$1 * sl, -(cb * v.$3 - sb * a), sb * v.$3 + cb * a);
  }

  /// Where a place is on the screen, and how far it is turned to the viewer.
  (Offset, double) place(LatLng p) {
    final (x, y, z) = _turn(unitVector(p.latitude, p.longitude));
    return (middle + Offset(x, y) * r, z);
  }

  /// The way from [a] to [b] over the globe, as far as it can be seen, and
  /// between which parts of the way that is.
  (Path, double, double)? leg(LatLng a, LatLng b) {
    final u = unitVector(a.latitude, a.longitude), v = unitVector(b.latitude, b.longitude);
    final angle = math.acos((u.$1 * v.$1 + u.$2 * v.$2 + u.$3 * v.$3).clamp(-1.0, 1.0));
    if (angle < 1e-5 || angle > math.pi - 1e-3) return null;
    const steps = 48;
    Path? path;
    var first = 0, last = 0;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps, p = math.sin((1 - t) * angle) / math.sin(angle), q = math.sin(t * angle) / math.sin(angle);
      final (x, y, z) = _turn((p * u.$1 + q * v.$1, p * u.$2 + q * v.$2, p * u.$3 + q * v.$3));
      // Long ways rise above the ground, and show over the horizon.
      final lift = 1 + math.sin(math.pi * t) * angle * .09;
      final at = middle + Offset(x, y) * (r * lift);
      if (z < 0 && (x * x + y * y) * lift * lift < 1.0001) {
        if (path != null) break;
        continue;
      }
      if (path == null) {
        path = Path()..moveTo(at.dx, at.dy);
        first = i;
      } else {
        path.lineTo(at.dx, at.dy);
      }
      last = i;
    }
    return path == null || last == first ? null : (path, first / steps, last / steps);
  }

  static GlobeCamera? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_GlobeScope>()?.camera;
}

class _GlobeScope extends InheritedWidget {
  const _GlobeScope({required this.camera, required super.child});

  final GlobeCamera camera;

  @override
  bool updateShouldNotify(_GlobeScope old) {
    final a = camera, b = old.camera;
    return a.size != b.size || a.middle != b.middle || a.r != b.r || a.lat != b.lat || a.lon != b.lon;
  }
}

/// A trip that is being told: the globe goes along where it cannot show both
/// ends of the way at once.
class GlobeTour {
  const GlobeTour({required this.time, required this.way, required this.all, required this.before});

  final Animation<double> time;

  /// How far along [all] the traveller is now.
  final double Function() way;

  /// Every place in order, home at the ends included.
  final List<LatLng> all;

  /// How many of [all] come before the first stop of the trip.
  final int before;
}

/// A trip map on a globe: turned with one finger, brought nearer with two.
class TripGlobeMap extends StatefulWidget {
  const TripGlobeMap({
    super.key,
    required this.style,
    required this.points,
    required this.child,
    this.around,
    this.visited = const {},
    this.padding = EdgeInsets.zero,
    this.interactive = false,
    this.selected,
    this.closest = 1.45,
    this.fits = 0,
    this.tour,
  });

  final GlobeTour? tour;
  final TripMapStyle style;
  final List<LatLng> points;

  /// What to keep in view, when that is more than [points].
  final List<LatLng>? around;

  /// Two-letter codes of the countries of the trip.
  final Set<String> visited;

  /// What covers the map at its edges.
  final EdgeInsets padding;
  final bool interactive;
  final int? selected;

  /// How near a short trip is shown; at 1 the whole globe fits.
  final double closest;

  /// A new number shows the whole trip again.
  final int fits;

  /// Pins; they find the globe with [GlobeCamera.maybeOf].
  final Widget child;

  @override
  State<TripGlobeMap> createState() => _TripGlobeMapState();
}

typedef _Look = ({double lat, double lon, double near});

class _TripGlobeMapState extends State<TripGlobeMap> with SingleTickerProviderStateMixin {
  late final AnimationController _move;
  late _Look _look = _fit(), _from = _look, _to = _look;
  Curve _curve = Curves.easeInOutSine;
  double _half = 100, _startNear = 1;
  ui.Image? _earth;

  @override
  void initState() {
    super.initState();
    _move = AnimationController(vsync: this)..addListener(_step);
    if (_picked case final p?) _look = _at(p);
    widget.tour?.time.addListener(_follow);
    if (_along) _look = _onTheWay();
    _load();
  }

  /// Turned by hand: then the globe no longer goes along.
  bool _touched = false;

  /// Places this far from the middle, in radians, sink behind the horizon.
  static const _horizon = 1.1;

  bool get _along => switch (widget.tour) {
    final t? => !_touched && _picked == null && t.time.value < 1 && t.all.length > 1 && _middle(t.all).far > _horizon,
    null => false,
  };

  bool _went = false;

  void _follow() {
    if (_along) {
      _went = true;
      _move.stop();
      setState(() => _look = _onTheWay());
    } else if (_went) {
      _went = false;
      if (!_touched && _picked == null) _go(_fit());
    }
  }

  /// With the traveller, from what shows one place to what shows the next.
  _Look _onTheWay() {
    final tour = widget.tour!, all = tour.all, way = tour.way().clamp(0.0, all.length - 1.0);
    final trip = _middle(widget.points).far <= _horizon ? _fitOf(widget.points) : null;
    _Look at(int i) => trip != null && i >= tour.before && i < tour.before + widget.points.length
        ? trip
        : (lat: all[i].latitude.clamp(-60.0, 60.0), lon: all[i].longitude, near: math.min(widget.closest, 1.2));
    final i = math.min(way.floor(), all.length - 2), t = way - i, a = at(i), b = at(i + 1);
    final u = unitVector(a.lat, a.lon), v = unitVector(b.lat, b.lon);
    final angle = math.acos((u.$1 * v.$1 + u.$2 * v.$2 + u.$3 * v.$3).clamp(-1.0, 1.0));
    if (angle < 1e-4) return b;
    // Opposite ends of the earth have no one way between them.
    final s = math.max(math.sin(angle), 1e-3), p = math.sin((1 - t) * angle) / s, q = math.sin(t * angle) / s;
    final x = p * u.$1 + q * v.$1, y = p * u.$2 + q * v.$2, z = p * u.$3 + q * v.$3;
    return (
      lat: math.atan2(z, math.sqrt(x * x + y * y)) / _deg,
      lon: math.atan2(y, x) / _deg,
      // A long way is seen from a little further off.
      near: a.near + (b.near - a.near) * t - math.sin(math.pi * t) * math.min(angle, 1.0) * .15,
    );
  }

  void _load() {
    if (widget.style != TripMapStyle.globeEarth || _earth != null) return;
    _earth = TripGlobe.earth;
    if (_earth == null) {
      TripGlobe.loadEarth().then((image) {
        if (mounted) setState(() => _earth = image);
      });
    }
  }

  LatLng? get _picked => switch (widget.selected) {
    final i? when i < widget.points.length => widget.points[i],
    _ => null,
  };

  _Look _at(LatLng p) => (lat: p.latitude.clamp(-70.0, 70.0), lon: p.longitude, near: math.max(widget.closest * 1.5, _look.near));

  /// The middle of [points], and how far the furthest of them is from it.
  static ({Vec at, double far}) _middle(List<LatLng> points) {
    var x = 0.0, y = 0.0, z = 0.0;
    final all = [for (final p in points) unitVector(p.latitude, p.longitude)];
    for (final v in all) {
      x += v.$1;
      y += v.$2;
      z += v.$3;
    }
    var n = math.sqrt(x * x + y * y + z * z);
    if (n < .05) (x, y, z, n) = (all.first.$1, all.first.$2, all.first.$3, 1);
    // Tilted no further than this, so north stays up.
    final flat = math.sqrt(x * x + y * y), lat = math.asin((z / n).clamp(-1.0, 1.0)).clamp(-60 * _deg, 60 * _deg);
    final k = flat < 1e-6 ? 0.0 : math.cos(lat) / flat;
    (x, y, z, n) = k == 0 ? (math.cos(lat), 0.0, math.sin(lat), 1.0) : (x * k, y * k, math.sin(lat), 1.0);
    final far = all.fold(0.0, (a, v) => math.max(a, math.acos(((v.$1 * x + v.$2 * y + v.$3 * z) / n).clamp(-1.0, 1.0))));
    return (at: (x / n, y / n, z / n), far: far);
  }

  _Look _fitOf(List<LatLng> points) {
    final (at: (x, y, z), :far) = _middle(points);
    return (
      lat: math.asin(z.clamp(-1.0, 1.0)) / _deg,
      lon: math.atan2(y, x) / _deg,
      near: far > 1.2 ? 1 : (.72 / math.max(math.sin(far), .01)).clamp(1.0, widget.closest),
    );
  }

  /// The whole trip in the middle, as near as it fits. What lies around it is
  /// left out when the two do not fit on one side of the globe, and of a trip
  /// around the world the side with most of its places shows.
  _Look _fit() {
    final trip = widget.points, around = widget.around ?? trip;
    if (around.isEmpty) return (lat: 20, lon: 10, near: 1);
    if (trip.isEmpty || _middle(around).far <= _horizon) return _fitOf(around);
    if (_middle(trip).far <= _horizon) return _fitOf(trip);
    var best = const <LatLng>[];
    for (final p in trip) {
      final u = unitVector(p.latitude, p.longitude);
      final side = [
        for (final q in trip)
          if (unitVector(q.latitude, q.longitude) case final v when u.$1 * v.$1 + u.$2 * v.$2 + u.$3 * v.$3 > math.cos(_horizon)) q,
      ];
      if (side.length >= best.length) best = side;
    }
    return _middle(best).far <= _horizon ? _fitOf(best) : (lat: 20, lon: best.last.longitude, near: 1);
  }

  @override
  void didUpdateWidget(TripGlobeMap old) {
    super.didUpdateWidget(old);
    _load();
    if (old.tour?.time != widget.tour?.time) {
      old.tour?.time.removeListener(_follow);
      widget.tour?.time.addListener(_follow);
    }
    final moved = old.points.length != widget.points.length || Iterable<int>.generate(old.points.length).any((i) => old.points[i] != widget.points[i]);
    if (moved) {
      _move.stop();
      _touched = false;
      _look = _along ? _onTheWay() : _fit();
    } else if (old.selected != widget.selected) {
      _went = false;
      _go(_picked == null ? _fit() : _at(_picked!));
    } else if (_along) {
      return;
    } else if (old.fits != widget.fits || _picked == null && old.around?.length != widget.around?.length) {
      _go(_fit());
    }
  }

  void _go(_Look to, {Curve curve = Curves.easeInOutSine, int? ms}) {
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _look = to);
      return;
    }
    _from = _look;
    // The short way round.
    _to = (lat: to.lat, lon: _look.lon + (to.lon - _look.lon + 180) % 360 - 180, near: to.near);
    _curve = curve;
    final way = (_to.lon - _from.lon).abs() + (_to.lat - _from.lat).abs();
    _move
      ..duration = Duration(milliseconds: ms ?? (800 + way * 8).clamp(800, 1800).round())
      ..forward(from: 0);
  }

  void _step() {
    final t = _curve.transform(_move.value);
    double mix(double a, double b) => a + (b - a) * t;
    setState(() => _look = (lat: mix(_from.lat, _to.lat), lon: mix(_from.lon, _to.lon), near: mix(_from.near, _to.near)));
  }

  /// A finger's way over the globe in degrees.
  _Look _pushed(Offset by, double near) {
    final k = 1 / (_half * near * _deg);
    return (
      lat: (_look.lat + by.dy * k).clamp(-80.0, 80.0),
      lon: _look.lon - by.dx * k / math.max(.35, math.cos(_look.lat * _deg)),
      near: near,
    );
  }

  @override
  void dispose() {
    widget.tour?.time.removeListener(_follow);
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest, p = widget.padding;
      final free = math.max(size.height - p.vertical, 0.0);
      _half = math.max(24, math.min(size.width * .46, free / 2 + 26));
      final camera = GlobeCamera(
        size: size,
        middle: Offset(size.width / 2, p.top + free / 2),
        r: _half * _look.near,
        lat: _look.lat,
        lon: _look.lon,
      );
      final countries = Provider.of<CountryProvider?>(context)?.allCountries ?? const [];
      final globe = RepaintBoundary(
        child: CustomPaint(
          size: size,
          painter: TripGlobePainter(widget.style, camera, TripWorld.of(countries, widget.visited), _earth),
        ),
      );
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!widget.interactive)
              globe
            else
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: (_) {
                  _touched = true;
                  _move.stop();
                  _startNear = _look.near;
                },
                onScaleUpdate: (d) => setState(() => _look = _pushed(d.focalPointDelta, (_startNear * d.scale).clamp(.8, 7.0))),
                onScaleEnd: (d) {
                  final v = d.velocity.pixelsPerSecond;
                  // A flick runs out slowly.
                  if (v.distance > 120 && !MediaQuery.disableAnimationsOf(context)) {
                    final to = _pushed(v * .22, _look.near);
                    _from = _look;
                    _to = to;
                    _curve = Curves.decelerate;
                    _move
                      ..duration = const Duration(milliseconds: 750)
                      ..forward(from: 0);
                  }
                },
                child: globe,
              ),
            _GlobeScope(camera: camera, child: widget.child),
          ],
        ),
      );
    },
  );
}

/// The globe itself, in the looks of the flight maps.
class TripGlobePainter extends CustomPainter {
  const TripGlobePainter(this.style, this.camera, this.world, this.earth);

  final TripMapStyle style;
  final GlobeCamera camera;
  final TripWorld world;
  final ui.Image? earth;

  static const _greens = [Color(0xFF8BC34A), Color(0xFFAED581), Color(0xFF9CCC65), Color(0xFF7CB342)];

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(style.sea, BlendMode.src);
    final o = Orb(canvas, camera.middle, camera.r, camera.lon, camera.lat, Offset.zero & size);
    // Fine on a stamp, stronger on a whole screen.
    final fine = (camera.r / 150).clamp(.45, 1.0);
    Shader glow(List<Color> colors, [List<double>? stops]) =>
        RadialGradient(center: const Alignment(-.25, -.3), colors: colors, stops: stops).createShader(o.ball);
    void halo(Color color, double wide) => o.canvas.drawCircle(
      o.at,
      o.r * 1.0 + wide * fine,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, wide * 2 * fine),
    );

    if (style == TripMapStyle.globeEarth) {
      final sky = math.Random(7), star = Paint();
      for (var i = 0; i < size.width * size.height / 2600; i++) {
        star.color = Colors.white.withValues(alpha: .15 + sky.nextDouble() * .5);
        canvas.drawCircle(Offset(sky.nextDouble() * size.width, sky.nextDouble() * size.height), .4 + sky.nextDouble() * .7, star);
      }
      halo(const Color(0x774FA3FF), 8);
      if (earth case final image?) {
        canvas
          ..save()
          ..clipPath(Path()..addOval(o.ball));
        TripGlobe.paintEarth(canvas, image, o.at, o.r, o.lat, o.lon);
        canvas.restore();
      } else {
        o.disc(Paint()..color = const Color(0xFF16395F));
      }
      o.line(o.lands(world.visited), const Color(0xCCFFFFFF), 1.1 * fine);
      o.disc(Paint()..shader = glow(const [Color(0x1FFFFFFF), Color(0x00000000), Color(0x99040A14)], const [0, .5, 1]));
      return;
    }

    final night = style == TripMapStyle.globeNight;
    halo(night ? const Color(0x886D8BFF) : const Color(0x553F8FD8), night ? 7 : 5);
    o.disc(Paint()
      ..shader = glow(night ? const [Color(0xFF1B2450), Color(0xFF0B1030)] : const [Color(0xFF7FD3F7), Color(0xFF1565C0)]));
    if (night) o.line(o.net(30), const Color(0x18FFFFFF), 1);
    if (night) {
      final rest = o.lands(world.others);
      o
        ..fill(rest, style.land!)
        ..line(rest, style.line!, .7 * fine);
    } else {
      for (final (i, green) in _greens.indexed) {
        o.fill(o.lands([for (final (n, l) in world.others.indexed) if (n % _greens.length == i) l]), green);
      }
      o.line(o.lands(world.others), style.line!, .7 * fine);
    }
    // The countries of the trip stand out.
    final been = o.lands(world.visited);
    o
      ..fill(been, night ? const Color(0xFF7C6BF0) : const Color(0xFFFFC94D))
      ..line(been, Colors.white, 1.2 * fine)
      ..disc(Paint()..shader = glow(const [Color(0x00000000), Color(0x59000011)], const [.55, 1]));
  }

  @override
  bool shouldRepaint(TripGlobePainter old) =>
      old.style != style || old.camera != camera || old.world != world || old.earth != earth;
}
