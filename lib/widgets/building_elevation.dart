import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

part 'building_elevation_models.dart';

/// Renders an orthographic elevation whose footprint uses the same scale as its height.
class BuildingElevation extends StatelessWidget {
  const BuildingElevation({
    super.key,
    required this.index,
    required this.heightRatio,
    required this.visited,
  });

  final int index;
  final double heightRatio;
  final bool visited;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _ElevationPainter(index, heightRatio, lit: false),
          ),
        ),
        _ElevationLights(
          spec: (
            index: index,
            heightRatio: heightRatio,
            size: constraints.biggest,
            density: math.min(2.0, MediaQuery.devicePixelRatioOf(context)),
          ),
          visited: visited,
        ),
      ],
    ),
  );
}

typedef _ElevationSpec = ({
  int index,
  double heightRatio,
  Size size,
  double density,
});

class _ElevationLights extends StatefulWidget {
  const _ElevationLights({required this.spec, required this.visited});

  final _ElevationSpec spec;
  final bool visited;

  @override
  State<_ElevationLights> createState() => _ElevationLightsState();
}

class _ElevationLightsState extends State<_ElevationLights> {
  ui.Image? _sprite;

  @override
  void didUpdateWidget(covariant _ElevationLights oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spec != widget.spec) {
      _sprite?.dispose();
      _sprite = null;
    }
  }

  @override
  void dispose() {
    _sprite?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    if (widget.visited && spec.size.isFinite && !spec.size.isEmpty) {
      _sprite ??= _ElevationSprites.obtain(spec);
    }
    final sprite = _sprite;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: sprite != null && widget.visited ? 1 : 0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1250),
      curve: Curves.easeInOutCubic,
      child: sprite == null ? null : RawImage(image: sprite, fit: BoxFit.fill),
      builder: (context, value, child) {
        if (value == 0 || child == null) return const SizedBox.expand();
        if (value == 1) return child;
        return ClipRect(
          clipper: _LightReveal(spec.heightRatio, value),
          child: child,
        );
      },
    );
  }
}

/// Cache only lit elevations. The animation then reveals a single texture.
class _ElevationSprites {
  static const _budget = 6 * 1024 * 1024;
  static final _images = <_ElevationSpec, ui.Image>{};
  static int _bytes = 0;

  static ui.Image obtain(_ElevationSpec spec) {
    final cached = _images.remove(spec);
    if (cached != null) {
      _images[spec] = cached;
      return cached.clone();
    }

    final width = (spec.size.width * spec.density).ceil();
    final height = (spec.size.height * spec.density).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(width / spec.size.width, height / spec.size.height);
    _ElevationPainter(
      spec.index,
      spec.heightRatio,
      lit: true,
    ).paint(canvas, spec.size);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();

    final bytes = width * height * 4;
    if (bytes > _budget) return image;
    while (_bytes + bytes > _budget) {
      final discarded = _images.remove(_images.keys.first)!;
      _bytes -= discarded.width * discarded.height * 4;
      discarded.dispose();
    }
    _images[spec] = image;
    _bytes += bytes;
    return image.clone();
  }
}

class _LightReveal extends CustomClipper<Rect> {
  const _LightReveal(this.ratio, this.progress);

  final double ratio;
  final double progress;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    size.height * (1 - ratio * progress),
    size.width,
    size.height,
  );

  @override
  bool shouldReclip(_LightReveal oldClipper) =>
      ratio != oldClipper.ratio || progress != oldClipper.progress;
}

class _Ring {
  const _Ring(
    this.height,
    this.width, [
    this.depth,
    this.shift = 0,
    this.turn = 0,
  ]);

  final double height;
  final double width;
  final double? depth;
  final double shift;
  final double turn;
}

class _Tower {
  const _Tower(
    this.plan,
    this.radius,
    this.glass,
    this.shadow,
    this.floors,
    this.rings, {
    this.trim,
    this.ribs = false,
    this.facets = false,
    this.seam = false,
    this.lattice = false,
    this.buttress = false,
    this.clock = false,
    this.portal = false,
    this.recessedRoof = false,
    this.crown = 0,
    this.belt = 0,
  });

  final List<Offset> plan;
  final double radius;
  final Color glass;
  final Color shadow;
  final int floors;
  final List<_Ring> rings;
  final Color? trim;
  final bool ribs, facets, seam, lattice, buttress, clock, portal, recessedRoof;
  final double crown;
  final int belt;
}

class _Vertex {
  const _Vertex(this.position, this.depth);

  final Offset position;
  final double depth;
}

class _Face {
  const _Face(this.a, this.b, this.c, this.d, this.index);

  final _Vertex a, b, c, d;
  final int index;

  double get depth => a.depth + b.depth + c.depth + d.depth;
  double get width =>
      ((a.position.dx - b.position.dx).abs() +
          (d.position.dx - c.position.dx).abs()) /
      2;
  Offset at(double u, double v) => Offset.lerp(
    Offset.lerp(a.position, b.position, u),
    Offset.lerp(d.position, c.position, u),
    v,
  )!;
}

class _ElevationPainter extends CustomPainter {
  const _ElevationPainter(this.index, this.heightRatio, {required this.lit});

  static const _amber = Color(0xFFFFB638);
  static const _light = Color(0xFFFFE9B0);
  static final _cos = math.cos(math.pi * .15);
  static final _sin = math.sin(math.pi * .15);

  final int index;
  final double heightRatio;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final tower = _towers[index];
    final center = size.width / 2;
    final base = size.height - .65;
    final rise = base * heightRatio;
    final span = base / 900 * tower.radius;
    final roofHigh = tower.plan
        .map((point) => .4 * point.dx + .6 * point.dy)
        .reduce(math.max);
    final rings = tower.rings
        .map(
          (ring) => _project(tower, ring, center, base, span, rise, roofHigh),
        )
        .toList();

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (!lit) {
      _silhouette(canvas, size, tower, rings, center, base, span, rise);
      canvas.restore();
      return;
    }

    final foot = Rect.fromCenter(
      center: Offset(center, base - 1),
      width: span * 2.75,
      height: 13,
    );
    canvas.drawOval(
      foot,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xCCFFC667), Color(0x55EF9D3F), Color(0x00EF9D3F)],
          stops: [0, .38, 1],
        ).createShader(foot),
    );
    if (tower.portal) canvas.saveLayer(Offset.zero & size, Paint());
    final windowGlow = Path();
    for (var tier = 1; tier < rings.length; tier++) {
      final low = rings[tier - 1];
      final high = rings[tier];
      final start = tower.rings[tier - 1].height;
      final end = tower.rings[tier].height;
      if ((end - start).abs() < .00001) {
        final cap = _polygon(low.map((vertex) => vertex.position));
        final ledge = Color.lerp(tower.shadow, tower.glass, .65)!;
        canvas.drawPath(cap, Paint()..color = ledge);
        if (tower.trim != null && span > 9 && end < .96) {
          canvas.drawPath(
            cap,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = .45
              ..color = tower.trim!.withValues(alpha: .52),
          );
        }
        continue;
      }
      final faces = <_Face>[];
      for (var i = 0; i < low.length; i++) {
        final j = (i + 1) % low.length;
        if (low[i].position.dx + high[i].position.dx >
            low[j].position.dx + high[j].position.dx) {
          faces.add(_Face(low[i], low[j], high[j], high[i], i));
        }
      }
      faces.sort((a, b) => a.depth.compareTo(b.depth));
      for (final face in faces) {
        _facade(canvas, tower, face, tier, start, end, rise, span, windowGlow);
      }
    }
    canvas.drawPath(
      windowGlow,
      Paint()
        ..color = const Color(0x55FFB45C)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.1),
    );
    _paintRoof(canvas, tower, rings.last);
    if (tower.portal) {
      _portal(canvas, center, base, span, rise);
      canvas.restore();
    }
    if (tower.clock) _crescent(canvas, center, base, rise, _light);

    final summit = rings.last
        .map((vertex) => vertex.position)
        .reduce((a, b) => a.dy < b.dy ? a : b);
    final beacon = Rect.fromCircle(
      center: summit,
      radius: math.max(4.0, span * .23),
    );
    canvas.drawCircle(
      summit,
      beacon.width / 2,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFDE5AD), Color(0xB5FFD46E), Color(0x00FFAE24)],
          stops: [0, .21, 1],
        ).createShader(beacon),
    );
    _line(
      canvas,
      summit.translate(-3, 0),
      summit.translate(3, 0),
      const Color(0xCCFFE8A7),
      .45,
    );
    canvas.drawCircle(summit, .85, Paint()..color = _light);
    canvas.restore();
  }

  void _paintRoof(Canvas canvas, _Tower tower, List<_Vertex> rim) {
    final outer = rim.map((vertex) => vertex.position).toList();
    final outline = _polygon(outer);
    if (!tower.recessedRoof) {
      canvas.drawPath(
        outline,
        Paint()..color = Color.lerp(tower.shadow, tower.glass, .91)!,
      );
      return;
    }

    final center = outer.reduce((a, b) => a + b) / outer.length.toDouble();
    final inner = _polygon(
      outer.map((point) => Offset.lerp(center, point, .73)!),
    );
    canvas.drawPath(
      outline,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF526673), Color(0xFF263744)],
        ).createShader(outline.getBounds()),
    );
    canvas.drawPath(inner, Paint()..color = const Color(0xFF15242D));
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .42
        ..color = const Color(0xAAADC2C5),
    );
  }

  void _silhouette(
    Canvas canvas,
    Size size,
    _Tower tower,
    List<List<_Vertex>> rings,
    double center,
    double base,
    double span,
    double rise,
  ) {
    final left = <Offset>[];
    final right = <Offset>[];
    for (final ring in rings) {
      left.add(
        ring.reduce((a, b) => a.position.dx < b.position.dx ? a : b).position,
      );
      right.add(
        ring.reduce((a, b) => a.position.dx > b.position.dx ? a : b).position,
      );
    }
    final summit = rings.last
        .reduce((a, b) => a.position.dy < b.position.dy ? a : b)
        .position;
    final outline = _polygon([...left, summit, ...right.reversed]);
    if (tower.portal) canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawPath(
      outline,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A2436), Color(0xFF101827), Color(0xFF0A101B)],
          stops: [0, .39, 1],
        ).createShader(outline.getBounds()),
    );
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .62
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xB47B8DA8), Color(0x775F718D), Color(0x4F687990)],
        ).createShader(outline.getBounds()),
    );
    if (tower.portal) {
      _portal(canvas, center, base, span, rise);
      canvas.restore();
    }
    if (tower.clock) {
      _crescent(canvas, center, base, rise, const Color(0xFF4C5469));
    }
  }

  void _portal(
    Canvas canvas,
    double center,
    double base,
    double span,
    double rise,
  ) {
    final opening = [
      Offset(center - span * .33, base - rise * .963),
      Offset(center + span * .32, base - rise * .955),
      Offset(center + span * .21, base - rise * .923),
      Offset(center - span * .24, base - rise * .928),
    ];
    canvas.drawPath(_polygon(opening), Paint()..blendMode = BlendMode.clear);
    _line(
      canvas,
      opening[2],
      opening[3],
      lit ? const Color(0xAAE3EFFF) : const Color(0x705C6B83),
      .65,
    );
  }

  void _crescent(
    Canvas canvas,
    double center,
    double base,
    double rise,
    Color color,
  ) {
    final radius = math.max(1.3, rise * .011);
    final tip = Offset(center, base - rise + radius);
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: tip, radius: radius)),
      Path()..addOval(
        Rect.fromCircle(
          center: tip + Offset(radius * .33, -radius * .28),
          radius: radius * .81,
        ),
      ),
    );
    canvas.drawPath(crescent, Paint()..color = color);
  }

  List<_Vertex> _project(
    _Tower tower,
    _Ring ring,
    double center,
    double base,
    double span,
    double rise,
    double roofHigh,
  ) {
    final ct = math.cos(ring.turn);
    final st = math.sin(ring.turn);
    return List.generate(tower.plan.length, (index) {
      final point = tower.plan[index];
      final setback = tower.buttress
          ? 1 -
                const [.04, .18, .11][index ~/ 5] *
                    math.sin(ring.height * math.pi)
          : 1.0;
      final crown =
          tower.crown *
          math.max(0, (ring.height - .83) / .17) *
          (roofHigh - .4 * point.dx - .6 * point.dy);
      final x = point.dx * ring.width;
      final z = point.dy * (ring.depth ?? ring.width);
      final tx = (x * ct - z * st) * setback + ring.shift;
      final tz = (x * st + z * ct) * setback;
      final depth = -tx * _sin + tz * _cos;
      return _Vertex(
        Offset(
          center + span * (tx * _cos + tz * _sin),
          base - rise * (ring.height - crown) + span * depth * .105,
        ),
        depth,
      );
    });
  }

  void _facade(
    Canvas canvas,
    _Tower tower,
    _Face face,
    int tier,
    double start,
    double end,
    double rise,
    double span,
    Path windowGlow,
  ) {
    final width = face.width;
    final height = (end - start) * rise;
    final outline = _polygon([
      face.a.position,
      face.b.position,
      face.c.position,
      face.d.position,
    ]);
    final light = ((face.b.depth - face.a.depth) * .9 + width / span).clamp(
      0.0,
      1.0,
    );
    final reflection = .30 + .55 * light;
    final glass = Color.lerp(tower.glass, _amber, .08 + light * .06)!;
    canvas.drawPath(
      outline,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(tower.shadow, glass, (reflection + .22).clamp(0, 1))!,
            Color.lerp(tower.shadow, glass, reflection)!,
            Color.lerp(tower.shadow, glass, reflection * .72)!,
          ],
          stops: const [0, .44, 1],
        ).createShader(outline.getBounds()),
    );
    _line(
      canvas,
      face.a.position,
      face.d.position,
      Color.lerp(tower.shadow, glass, (reflection + .24).clamp(0, 1))!,
      .46,
    );
    if (width < 1.1 || height < 2.2) return;

    if (tower.facets && height > 13) {
      final split = tier.isOdd ? face.b.position : face.c.position;
      canvas.drawPath(
        _polygon([face.a.position, split, face.d.position]),
        Paint()..color = (tower.trim ?? tower.glass).withValues(alpha: .20),
      );
      _line(
        canvas,
        split,
        tier.isOdd ? face.d.position : face.a.position,
        (tower.trim ?? tower.glass).withValues(alpha: .50),
        .54,
      );
    }

    final floors = math.max(1, ((end - start) * tower.floors).round());
    final bays = math.max(1, (width / (tower.ribs ? 3.3 : 4.7)).round());
    final windows = Path();
    final highlights = Path();
    for (var floor = 0; floor < floors; floor++) {
      final row = (start * tower.floors).round() + floor;
      final belt = tower.belt != 0 && row % tower.belt == 0;
      final y = (floor + .11) / floors;
      _line(
        canvas,
        face.at(.02, y),
        face.at(.98, y),
        belt ? const Color(0x78CAE4E9) : const Color(0x5620223C),
        belt ? .8 : .38,
      );
      for (var bay = 0; bay < bays; bay++) {
        final seed =
            (row * 241 + bay * 43 + face.index * 11 + index * 31) % 139;
        if (seed % 7 > 3) continue;
        final left = (bay + .16) / bays;
        final right = (bay + .83) / bays;
        final floorStart = (floor + .23) / floors;
        final floorEnd = (floor + .74) / floors;
        final path = seed % 5 < 2 ? highlights : windows;
        path.addPolygon([
          face.at(left, floorStart),
          face.at(right, floorStart),
          face.at(right, floorEnd),
          face.at(left, floorEnd),
        ], true);
      }
    }
    for (var bay = 1; bay < bays; bay++) {
      _line(
        canvas,
        face.at(bay / bays, 0),
        face.at(bay / bays, 1),
        const Color(0x69B1C8E6),
        tower.ribs ? .5 : .36,
      );
    }
    if (tower.lattice && width > 5 && height > 13) {
      final braces = (height / 22).ceil();
      for (var brace = 0; brace < braces; brace++) {
        _line(
          canvas,
          face.at(.06, brace / braces),
          face.at(.94, (brace + 1) / braces),
          const Color(0x73DFEBF8),
          .59,
        );
      }
    }
    canvas.drawPath(windows, Paint()..color = const Color(0xD9FFBB54));
    windowGlow.addPath(highlights, Offset.zero);
    canvas.drawPath(highlights, Paint()..color = _light);
    if (tower.seam && face.index % 6 == 1) {
      _line(
        canvas,
        face.at(.022, 0),
        face.at(.022, 1),
        const Color(0xDDFFE1AB),
        .7,
      );
    }
    if (tower.clock && start == .70 && end == .82) _clock(canvas, face);
  }

  void _clock(Canvas canvas, _Face face) {
    final center = face.at(.5, .51);
    final radius = math.min(
      face.width * .38,
      (face.at(.5, .12).dy - face.at(.5, .88).dy).abs() * .55,
    );
    if (radius < 1.2) return;
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF17684C));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .87
        ..color = _light,
    );
    for (var mark = 0; mark < 12; mark++) {
      final angle = math.pi * mark / 6;
      final direction = Offset(math.cos(angle), math.sin(angle));
      _line(
        canvas,
        center + direction * radius * .76,
        center + direction * radius * .90,
        const Color(0xFFECE9BE),
        .48,
      );
    }
    _line(canvas, center, center + Offset(-.27, -.41) * radius, _light, .74);
    _line(canvas, center, center + Offset(.53, -.29) * radius, _light, .68);
  }

  Path _polygon(Iterable<Offset> vertices) =>
      Path()..addPolygon(vertices.toList(), true);

  void _line(Canvas canvas, Offset a, Offset b, Color color, double width) {
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = color
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_ElevationPainter oldDelegate) =>
      index != oldDelegate.index ||
      heightRatio != oldDelegate.heightRatio ||
      lit != oldDelegate.lit;
}
