import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_look.dart';
import 'package:jidoapp/trips/trip_orb.dart';
import 'package:jidoapp/trips/trip_passport.dart' show TripWithFacts;
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart' hide Path;

/// The nine globes of My Trip Logs.
class TripGlobeLook extends StatefulWidget {
  const TripGlobeLook({super.key, required this.look, required this.data});

  final TripLook look;
  final TripLookData data;

  static Color ink(TripLook look) => switch (look) {
    TripLook.lights || TripLook.sunrise => Colors.white,
    TripLook.antique => const Color(0xFF4A3520),
    TripLook.raised => const Color(0xFF0F4A45),
    TripLook.glass => const Color(0xFF27325C),
    TripLook.stickers => const Color(0xFFFDF3DC),
    TripLook.foil => const Color(0xFFF1DFAE),
    _ => tripInk,
  };

  @override
  State<TripGlobeLook> createState() => _TripGlobeLookState();
}

class _TripGlobeLookState extends State<TripGlobeLook> {
  final _images = OrbImages();
  final _front = ValueNotifier<int>(0);

  TripLookData get d => widget.data;
  late List<(TripStop, Vec)> _cities;
  final _reach = <double, List<double>>{};
  late final Map<String, TextPainter> _names = {};

  @override
  void initState() {
    super.initState();
    _collect();
  }

  @override
  void didUpdateWidget(TripGlobeLook old) {
    super.didUpdateWidget(old);
    if (old.data != d) _collect();
  }

  void _askStickers() {
    for (final (c, _) in _cities.take(60)) {
      _images.ask(c.name, TripArt.stickerImage(c.name, iso: c.iso));
    }
  }

  void _collect() {
    _reach.clear();
    _cities = [
      for (final c in d.cities)
        if (c.point case final p?) (c, unitVector(p.latitude, p.longitude)),
    ];
    if (widget.look == TripLook.stickers) {
      if (TripArt.stickers.isEmpty) {
        TripArt.loadStickers().then((_) {
          if (mounted && widget.look == TripLook.stickers) {
            _askStickers();
            setState(() {});
          }
        });
      } else {
        _askStickers();
      }
    }
  }

  @override
  void dispose() {
    _images.dispose();
    _front.dispose();
    for (final p in _names.values) {
      p.dispose();
    }
    super.dispose();
  }

  LatLng? get _start => d.trips.expand((t) => t.$2.mapped).firstOrNull?.point;

  void _setFront(int i) {
    if (_front.value == i) return;
    // Found while painting, told after it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _front.value = i;
    });
  }

  Widget _orb(
    OrbPlan plan,
    void Function(Orb, OrbView) paint, {
    Decoration background = const BoxDecoration(),
    Widget Function(BuildContext, OrbView)? under,
    Widget Function(BuildContext, OrbView)? over,
    Listenable? repaint,
    List<Widget> words = const [],
  }) => DecoratedBox(
    decoration: background,
    child: Stack(
      children: [
        TripOrb(plan: plan, paint: paint, start: _start, under: under, over: over, repaint: repaint),
        ...words,
      ],
    ),
  );

  Widget _low(Widget child, {double bottom = 26, double side = 24}) =>
      Positioned(left: side, right: side, bottom: bottom, child: IgnorePointer(child: child));

  Widget _twoLines(double size, Color color) {
    final words = tr('My Trip Logs').toUpperCase();
    return TripHeading(words, width: 190, lines: 2, style: tripPoster(words, size, color: color, height: .92));
  }

  @override
  Widget build(BuildContext context) => switch (widget.look) {
    TripLook.sunrise => _sunrise(),
    TripLook.antique => _antique(),
    TripLook.continents => _continents(),
    TripLook.raised => _raised(),
    TripLook.glass => _glass(),
    TripLook.stickers => _stickers(),
    TripLook.orbit => _orbit(),
    TripLook.foil => _foil(),
    _ => _lights(),
  };

  // City lights

  /// How far the light of each city may reach: cities close to each other share
  /// one glow, or a well travelled corner would be a white patch.
  List<double> _glows(double r) => _reach[r] ??= [
    for (final (_, a) in _cities.take(150))
      1 / math.sqrt(_cities.take(150).where((b) => a.$1 * b.$2.$1 + a.$2 * b.$2.$2 + a.$3 * b.$2.$3 > math.cos(22 / r)).length),
  ];

  void _shine(Orb o, Color cold, Color gold) {
    CityLights.instance.paint(o, {for (final f in d.totals.flags) f.toUpperCase()}, cold, gold);
    final reach = _glows(o.r);
    final glow = Paint()
      ..blendMode = BlendMode.screen
      ..shader = ui.Gradient.radial(Offset.zero, 17, const [
        Color(0xFFFFF6DC), Color(0xFFFFDF9A), Color(0x66FFB04A), Color(0x00FF8A20),
      ], const [0, .08, .25, 1]);
    for (final (i, (_, v)) in _cities.take(150).indexed) {
      final (at, z) = o.place(v);
      if (z < .05) continue;
      o.canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..scale((.5 + z * .5) * math.max(.3, reach[i]))
        ..drawCircle(Offset.zero, 17, glow)
        ..restore();
    }
  }

  Widget _lights() => _orb(
    const OrbPlan(height: 590, y: 288, r: 166, speed: 5),
    (o, _) {
      o.disc(Paint()..shader = ui.Gradient.radial(o.at, o.r * 1.22, const [
        Color(0x005B8CFF), Color(0x665B8CFF), Color(0x2E3F6BE0), Color(0x002040A0),
      ], const [.78, .79, .85, 1]), 1.22);
      o.disc(Paint()..shader = o.light(.35, .05, {0: Color(0xFF132044), 1: Color(0xFF060A17)}));
      o.fill(o.lands(d.world.others), const Color(0xFF1B2A52));
      o.fill(o.lands(d.world.visited), const Color(0xFF3A3350));
      _shine(o, const Color(0x707FA2FF), const Color(0xCCFFC46A));
      o.disc(Paint()..shader = ui.Gradient.radial(o.at, o.r, const [
        Color(0x00000000), Color(0x55030610), Color(0x558FB4FF),
      ], const [.5, .9, 1], TileMode.clamp, null, o.at - const Offset(12, 14)));
    },
    repaint: CityLights.instance,
    background: const BoxDecoration(color: Color(0xFF05070F)),
    words: [
      _low(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('My Trip Logs'), style: TripText.display.copyWith(color: Colors.white, fontSize: 34, letterSpacing: -1.2)),
          const SizedBox(height: 7),
          Text('${tripCountries(d.totals.flags.length)}, ${tripCities(d.cities.length)}',
              style: const TextStyle(color: Color(0xFFFFCF86), fontSize: 16)),
        ],
      )),
    ],
  );

  // Sunrise

  Widget _sunrise() => _orb(
    // Only the top of the globe shows, so it looks from far below the city.
    OrbPlan(height: 610, y: 760, r: 455, speed: 2.2, lat: ((_start?.latitude ?? 48) - 36).clamp(-60, 24).toDouble()),
    (o, _) {
      final sun = Offset(o.at.dx + 95, o.at.dy - o.r * .975);
      final c = o.canvas;
      c.drawCircle(sun, 230, Paint()..shader = ui.Gradient.radial(sun, 230, const [
        Color(0xFFFFFBE8), Color(0xFFFFF0B8), Color(0x70FFD48A), Color(0x00FFB870),
      ], const [0, .1, .35, 1]));
      o.disc(Paint()..shader = ui.Gradient.radial(o.at, o.r * 1.045, const [
        Color(0x00FFFFFF), Color(0xEEFFFFFF), Color(0x99FFE0A8), Color(0x00FFC980),
      ], const [.94, .943, .96, 1]), 1.045);
      o.disc(Paint()..shader = ui.Gradient.linear(Offset(0, o.at.dy - o.r), Offset(0, o.area.bottom), const [
        Color(0xFFC98D86), Color(0xFF66659B), Color(0xFF26376F), Color(0xFF0B1433),
      ], const [0, .1, .32, 1]));
      c
        ..save()
        ..clipPath(Path()..addOval(o.ball));
      o.fill(o.lands(d.world.others), const Color(0x700D173A));
      o.fill(o.lands(d.world.visited), const Color(0x38FFD89A));
      _shine(o, const Color(0x48A9B8FF), const Color(0xC0FFD07F));
      c.drawCircle(sun, 190, Paint()..shader = ui.Gradient.radial(sun, 190, const [
        Color(0xE0FFF3CF), Color(0x70FFC98A), Color(0x00FFB070),
      ], const [0, .3, 1]));
      c.restore();
      final low = Rect.fromLTRB(o.area.left, 470, o.area.right, o.area.bottom);
      c.drawRect(low, Paint()..shader = ui.Gradient.linear(low.topLeft, low.bottomLeft, const [
        Color(0x000B1433), Color(0xD80B1433), Color(0xFF0B1433),
      ], const [0, .55, 1]));
    },
    repaint: CityLights.instance,
    background: const BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF22386F), Color(0xFF6A6AA5), Color(0xFFE79A8C), Color(0xFFFFD79A), Color(0xFFFFE9C0)],
      stops: [0, .26, .41, .5, .54],
    )),
    words: [
      Positioned(
        left: 24, right: 90,
        top: MediaQuery.paddingOf(context).top + 60,
        child: IgnorePointer(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 210),
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: TripHeading(tr('My Trip Logs'), width: 200,
                style: TripText.display.copyWith(color: Colors.white, fontSize: 43, letterSpacing: -1.7, height: 1.05)),
          ),
        )),
      ),
      _low(_figures(Colors.white, Colors.white)),
    ],
  );

  Widget _figures(Color number, Color label) => Row(
    children: [
      for (final (i, (n, t)) in [
        (d.totals.trips, tr('Trips')), (d.totals.flags.length, tr('Countries')), (d.totals.days, tr('Days')),
      ].indexed) ...[
        if (i > 0) const SizedBox(width: 14),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: [AlignmentDirectional.centerStart, Alignment.center, AlignmentDirectional.centerEnd][i],
            child: Text.rich(TextSpan(children: [
              TextSpan(text: tripNumber(n), style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700, letterSpacing: -.8, color: number)),
              TextSpan(text: '  $t', style: TextStyle(fontSize: 14.5, color: label)),
            ])),
          ),
        ),
      ],
    ],
  );

  // Antique

  static const _washes = [
    Color(0xFFA9543F), Color(0xFF5D8272), Color(0xFFC29A3F), Color(0xFF587596), Color(0xFF8A5C70), Color(0xFF7C8A48),
  ];

  Shader _brass(double x) => ui.Gradient.linear(Offset(x - 190, -200), Offset(x + 190, 200), const [
    Color(0xFF8A6428), Color(0xFFF0D58C), Color(0xFFA67A33), Color(0xFFFBEAB0), Color(0xFF8A6428), Color(0xFFDCB863), Color(0xFF7B5722),
  ], const [0, .17, .33, .5, .67, .83, 1]);

  void _paintAntique(Orb o, OrbView view) {
    final c = o.canvas, r = o.r;
    c
      ..drawCircle(o.at + const Offset(0, 16), r, Paint()
        ..color = const Color(0x664A3520)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10))
      ..drawRect(Rect.fromLTWH(o.at.dx - 7, o.at.dy + r + 12, 14, 90), Paint()
        ..shader = ui.Gradient.linear(Offset(o.at.dx - 7, 0), Offset(o.at.dx + 7, 0), const [Color(0xFF8A6428), Color(0xFFF0D58C), Color(0xFF9A7030)], const [0, .4, 1]))
      ..save()
      ..clipPath(Path()..addOval(o.ball));
    o.disc(Paint()..color = const Color(0xFFF3E7C8));
    o.line(o.net(), const Color(0x598A6B42), .6);
    final rest = o.lands(d.world.others);
    o.fill(rest, const Color(0xFFE2CF9F));
    o.line(rest, const Color(0xAA8A6B42), .55);
    for (final (i, l) in d.lands.indexed) {
      final path = o.lands([l]), wash = _washes[i % _washes.length];
      o.fill(path, wash.withValues(alpha: .77));
      o.line(path, const Color(0xFF4A3520), .8);
    }
    final used = <Rect>[];
    for (final l in d.lands) {
      final (at, z) = o.place(l.middle);
      if (z < .45) continue;
      final words = _name(l);
      final box = Rect.fromCenter(center: at, width: words.width, height: words.height * .8);
      if (used.any((u) => u.overlaps(box.inflate(1)))) continue;
      used.add(box);
      words.paint(c, at - Offset(words.width / 2, words.height / 2));
    }
    o.disc(Paint()
      ..blendMode = BlendMode.multiply
      ..shader = o.light(.42, .1, {0: Colors.white, .6: Color(0xFFFBEED0), 1: Color(0xFFB08A58)}));
    c
      ..restore()
      ..save()
      ..translate(o.at.dx, o.at.dy)
      ..rotate(.41);
    Rect ring(double k) => Rect.fromCircle(center: Offset.zero, radius: r + k);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF5D401A);
    c.drawArc(ring(12), -math.pi / 2, math.pi, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..shader = _brass(0));
    c
      ..drawArc(ring(6.5), -math.pi / 2, math.pi, false, edge)
      ..drawArc(ring(17.5), -math.pi / 2, math.pi, false, edge);
    for (var i = -18; i <= 18; i++) {
      final a = i * 5 * math.pi / 180, u = Offset(math.cos(a), math.sin(a));
      c.drawLine(u * (r + 7), u * (r + (i % 3 == 0 ? 15 : 11)), edge);
    }
    for (final s in const [-1.0, 1.0]) {
      c
        ..drawCircle(Offset(0, s * (r + 8)), 7, Paint()..color = const Color(0xFFD9B45F))
        ..drawCircle(Offset(0, s * (r + 8)), 7, edge);
    }
    c.restore();
  }

  TextPainter _name(TripLand l) => _names.putIfAbsent(tr(l.country.name), () => TextPainter(
    text: TextSpan(
      text: tr(l.country.name),
      style: TextStyle(
        fontFamily: 'TripAntique', fontSize: l.reach > .3 ? 14 : 10.5, color: const Color(0xFF3A2614),
        shadows: const [Shadow(color: Color(0xFFF3E7C8), blurRadius: 2), Shadow(color: Color(0xFFF3E7C8), blurRadius: 3)],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout());

  Widget _antique() => _orb(
    const OrbPlan(height: 640, y: 322, r: 142, speed: 4),
    _paintAntique,
    background: const BoxDecoration(gradient: RadialGradient(radius: 1.1, colors: [Color(0xFFEFE3C8), Color(0xFFDFCFAD)])),
    words: [
      Positioned(
        left: 24, right: 24,
        top: MediaQuery.paddingOf(context).top + 46,
        child: IgnorePointer(child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(tr('My Trip Logs'), style: const TextStyle(fontFamily: 'TripAntique', fontSize: 37, color: Color(0xFF4A3520))),
        )),
      ),
      _low(
        Center(
          child: Container(
            width: 252, height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF4B2C18), width: 4),
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6B4328), Color(0xFF4B2C18)]),
              border: Border.all(color: const Color(0xFFC79C55), width: 5),
              boxShadow: const [BoxShadow(color: Color(0x554A3520), blurRadius: 14, offset: Offset(0, 8))],
            ),
            child: Center(child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${tripCountries(d.totals.flags.length)}, ${tripDaysCount(d.totals.days)}',
                  style: const TextStyle(fontFamily: 'TripAntique', fontSize: 19, color: Color(0xFFF3E4BD))),
            )),
          ),
        ),
      ),
    ],
  );

  // Continents

  Widget _continents() => _orb(
    const OrbPlan(height: 640, y: 270, r: 163, speed: 7),
    (o, _) {
      o.canvas.drawCircle(o.at + const Offset(0, 20), o.r, Paint()
        ..color = const Color(0x779FB0D0)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 17));
      o.disc(Paint()..color = Colors.white);
      final rest = o.lands(d.world.others);
      o.fill(rest, const Color(0xFFE3E8F2));
      o.line(rest, Colors.white, .8);
      o.shadow(o.lands(d.world.visited), const Color(0x553D4A6A), 2.5, const Offset(0, 4));
      for (final MapEntry(:key, :value) in d.world.byContinent.entries) {
        final path = o.lands(value);
        o.fill(path, key);
        o.line(path, Colors.white, 1);
      }
      var best = -1.0, front = 0;
      for (final (i, l) in d.lands.indexed) {
        final z = o.place(l.middle).$2;
        if (z > best) (best, front) = (z, i);
      }
      _setFront(front);
    },
    background: const BoxDecoration(color: Color(0xFFF4F6FB)),
    words: [
      _low(bottom: 104, SizedBox(
        height: 66,
        child: ValueListenableBuilder(
          valueListenable: _front,
          builder: (_, i, _) => i >= d.lands.length
              ? PosterText(tr('My Trip Logs'), 54, align: Alignment.center)
              : PosterText(tr(d.lands[i].country.name), 66, color: d.lands[i].color, align: Alignment.center),
        ),
      )),
      _low(side: 16, TripContinentCounts(d.continents)),
    ],
  );

  // Raised

  Widget _raised() => _orb(
    const OrbPlan(height: 640, y: 278, r: 150),
    (o, _) {
      final c = o.canvas;
      c.drawOval(Rect.fromCenter(center: o.at + Offset(0, o.r + 30), width: o.r * 1.44, height: 30), Paint()
        ..color = const Color(0x400F4A45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
      o.disc(Paint()..shader = o.light(.4, .05, {0: Color(0xFF3AA296), .6: Color(0xFF1F7A72), 1: Color(0xFF115851)}));
      final rest = o.lands(d.world.others);
      o.fill(rest, const Color(0x1CFFFFFF));
      o.line(rest, const Color(0x440F5851), .7);
      // The land rises as it turns towards the viewer, so nothing sticks out
      // over the edge.
      final pieces = [
        for (final l in d.lands)
          if (o.place(l.middle).$2 case final z when z > -l.reach) (o.lands([l]), .105 * ((z - .12) / .4).clamp(0.0, 1.0)),
      ];
      Path layer(double part) {
        final all = Path();
        for (final (path, h) in pieces) {
          final k = 1 + h * part;
          all.addPath(path, Offset.zero, matrix4: (Matrix4.identity()
            ..translateByDouble(o.at.dx * (1 - k), o.at.dy * (1 - k), 0, 1)
            ..scaleByDouble(k, k, 1, 1)).storage);
        }
        return all;
      }

      o.shadow(layer(0), const Color(0x8007332F), 4.5, const Offset(5, 8));
      for (var i = 0; i < 9; i++) {
        o.fill(layer(i / 9), i.isOdd ? const Color(0xFFC79638) : const Color(0xFFCC9C3E));
      }
      final top = layer(1);
      o.fill(top, const Color(0xFFFFF0C9));
      o.line(top, Colors.white, .8);
    },
    background: const BoxDecoration(color: Color(0xFFBFE0D2)),
    words: [
      _low(Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: SizedBox(width: 190, child: _twoLines(50, const Color(0xFF0F4A45))),
          )),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                PosterText(tripNumber(d.totals.flags.length), 82, color: const Color(0xFF0F4A45), spacing: -1),
                PosterText(tr('Countries'), 22, color: const Color(0xFF0F4A45)),
              ],
            ),
          ),
        ],
      )),
    ],
  );

  // Glass

  Widget _glass() => _orb(
    const OrbPlan(height: 640, y: 268, r: 158),
    (o, _) {
      final c = o.canvas, r = o.r;
      c.drawOval(Rect.fromCenter(center: o.at + Offset(8, r + 26), width: r * 1.6, height: 34), Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)
        ..shader = ui.Gradient.linear(Offset(o.at.dx - 120, 0), Offset(o.at.dx + 120, 0), const [
          Color(0x66F06292), Color(0x55AB47BC), Color(0x6642A5F5), Color(0x66FBC02D),
        ], const [0, .33, .67, 1]));
      o.disc(Paint()..color = const Color(0x3DFFFFFF));
      o.fill(o.lands(d.world.others, far: true), const Color(0x1F5B6FAE));
      for (final MapEntry(:key, :value) in d.world.byContinent.entries) {
        o.fill(o.lands(value, far: true), key.withValues(alpha: .3));
      }
      o.disc(Paint()..shader = ui.Gradient.radial(o.at, r, const [
        Color(0x00FFFFFF), Color(0x3DA9BDF0), Color(0x666D86D0), Color(0xCCFFFFFF),
      ], const [.55, .91, .98, 1]));
      final rest = o.lands(d.world.others);
      o.fill(rest, const Color(0x80FFFFFF));
      o.line(rest, const Color(0xB0FFFFFF), .6);
      for (final MapEntry(:key, :value) in d.world.byContinent.entries) {
        final path = o.lands(value);
        o.fill(path, key.withValues(alpha: .84));
        o.line(path, const Color(0xE6FFFFFF), 1);
      }
      c
        ..save()
        ..clipPath(Path()..addOval(o.ball))
        ..translate(o.at.dx - 62, o.at.dy - 104)
        ..rotate(-.55)
        ..drawOval(const Rect.fromLTRB(-50, -19, 50, 19), Paint()
          ..color = const Color(0xB8FFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9))
        ..restore()
        ..drawArc(Rect.fromCircle(center: o.at, radius: r - 14), .25, 1, false, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..color = const Color(0x90FFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      o.line(Path()..addOval(o.ball), const Color(0xE0FFFFFF), 1.4);
    },
    background: const BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFFD3E2F8), Color(0xFFECE6F7), Color(0xFFFBE3E6)], stops: [0, .55, 1],
    )),
    words: [
      _low(side: 20, Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(tr('My Trip Logs'), style: TripText.display.copyWith(color: const Color(0xFF27325C), fontSize: 32, letterSpacing: -1.1)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (i, (n, t)) in [
                (d.totals.trips, tr('Trips')), (d.totals.flags.length, tr('Countries')), (d.totals.days, tr('Days')),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 9),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0x8AFFFFFF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xC0FFFFFF)),
                    ),
                    child: TripStat(tripNumber(n), t, color: const Color(0xFF27325C), align: CrossAxisAlignment.start),
                  ),
                ),
              ],
            ],
          ),
        ],
      )),
    ],
  );

  // Stickers

  void _paintStickers(Orb o, OrbView view) {
    const cream = Color(0xFFFDF3DC);
    o.disc(Paint()..color = cream, 1.035);
    o.disc(Paint()..color = const Color(0xFF7CC4D8));
    final rest = o.lands(d.world.others), been = o.lands(d.world.visited);
    o.fill(rest, cream);
    o.line(rest, const Color(0xFFE3D5B2), .8);
    o.fill(been, const Color(0xFFE9C46A));
    o.line(been, cream, .8);
    o.disc(Paint()..shader = o.light(.45, .3, {0: Color(0x30FFFFFF), .6: Color(0x00FFFFFF), 1: Color(0x501D3557)}));

    // The latest cities first; one that would cover another waits.
    final placed = <Rect>[], shown = <(double, OrbImage, Rect, double)>[];
    for (final (city, v) in _cities.take(60)) {
      final (at, z) = o.place(v);
      final image = _images[city.name];
      if (image == null) {
        if (z > .1 && _images.failed.contains(city.name)) {
          o.canvas
            ..drawCircle(at, 4.6, Paint()..color = Colors.white)
            ..drawCircle(at, 3, Paint()..color = const Color(0xFFD1495B));
        }
        continue;
      }
      final h = 80 * (.62 + .38 * math.max(0, z)), w = h * math.min(1.25, image.shape), tall = w / image.shape;
      final box = Rect.fromCenter(center: at - Offset(0, tall * .05), width: w, height: tall);
      final fits = z > .02 && !placed.any((p) =>
          (p.center.dx - box.center.dx).abs() < (p.width + box.width) * .43 &&
          (p.center.dy - box.center.dy).abs() < (p.height + box.height) * .43);
      if (fits) placed.add(box);
      final was = view.fades[city.name] ?? (fits ? 1.0 : 0.0), alpha = was + ((fits ? 1 : 0) - was) * .16;
      view.fades[city.name] = alpha;
      if (alpha > .03) shown.add((at.dy, image, box, alpha));
    }
    shown.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, image, box, alpha) in shown) {
      final k = .8 + .2 * alpha;
      image.draw(o.canvas, Rect.fromCenter(center: box.center, width: box.width * k, height: box.height * k),
          alpha: alpha.clamp(0, 1), shadow: const Color(0x880A182C));
    }
  }

  Widget _stickers() => _orb(
    const OrbPlan(height: 640, y: 290, r: 152),
    _paintStickers,
    repaint: _images,
    background: const BoxDecoration(color: Color(0xFF1D3557)),
    words: [
      _low(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PosterText(tr('My Trip Logs'), 58, color: const Color(0xFFFDF3DC)),
          const SizedBox(height: 5),
          PosterText('${tripCities(d.cities.length)}, ${tripCountries(d.totals.flags.length)}', 22,
              color: const Color(0xFFA9C9DD), heavy: false, caps: false),
        ],
      )),
    ],
  );

  // Photo ring

  Widget _orbit() {
    final trips = d.trips.take(11).toList();
    Widget cards(OrbView view, {required bool front}) => LayoutBuilder(builder: (context, box) => ListenableBuilder(
      listenable: view,
      builder: (context, _) {
        final s = TripOrb.scale(context), top = MediaQuery.paddingOf(context).top - 44 * s;
        final start = (_start?.longitude ?? 8) + 12;
        final all = [
          for (final (i, t) in trips.indexed)
            if ((i / trips.length * 360 - (view.lon - start)) * math.pi / 180 case final a) (i, t, math.sin(a), math.cos(a)),
        ]..sort((a, b) => a.$4.compareTo(b.$4));
        if (front && all.isNotEmpty) _setFront(all.last.$1);
        return Stack(children: [
          for (final (i, t, x, z) in all)
            if (front == z >= 0)
              if ((.58 + .21 * (z + 1)) * s case final k)
                Positioned(
                  key: ValueKey(t.$1.id),
                  left: box.maxWidth / 2 + x * (trips.length < 3 ? 120 : 190) * s - 56 * k,
                  top: top + (310 + z * 62) * s - 40 * k,
                  width: 112 * k,
                  height: 80 * k,
                  child: Transform.rotate(
                    angle: math.sin(i * 2.1) * .05,
                    child: GestureDetector(
                      onTap: front ? () => d.onOpen(t.$1.id) : null,
                      child: Container(
                        padding: EdgeInsets.all(4 * k),
                        foregroundDecoration: BoxDecoration(
                          color: const Color(0xFFEFECE5).withValues(alpha: ((.2 - z) * .42).clamp(0, 1)),
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          boxShadow: [BoxShadow(color: const Color(0x552A2418), blurRadius: 14 * k, offset: Offset(0, 7 * k))],
                        ),
                        child: TripLookPicture(t, decode: 360),
                      ),
                    ),
                  ),
                ),
        ]);
      },
    ));
    return _orb(
      const OrbPlan(height: 640, y: 248, r: 134, speed: 8),
      (o, _) {
        o.canvas.drawCircle(o.at + const Offset(0, 14), o.r, Paint()
          ..color = const Color(0x402A2418)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
        o.disc(Paint()..shader = o.light(.42, .05, {0: Color(0xFF4A6694), .6: Color(0xFF2A3E63), 1: Color(0xFF17233C)}));
        final rest = o.lands(d.world.others), been = o.lands(d.world.visited);
        o.fill(rest, const Color(0xFF6F88B0));
        o.line(rest, const Color(0x802A3E63), .5);
        o.fill(been, const Color(0xFFFFF4D6));
        o.line(been, const Color(0x802A3E63), .5);
      },
      background: const BoxDecoration(color: Color(0xFFEFECE5)),
      under: (_, view) => cards(view, front: false),
      over: (_, view) => cards(view, front: true),
      words: [
        _low(Column(
          children: [
            ValueListenableBuilder(
              valueListenable: _front,
              builder: (_, i, _) {
                final t = trips.elementAtOrNull(i);
                return Column(children: [
                  if (t == null)
                    FittedBox(fit: BoxFit.scaleDown, child: Text(tr('My Trip Logs'), maxLines: 1, style: TripText.display.copyWith(fontSize: 29)))
                  else
                    Text(t.$1.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.display.copyWith(fontSize: 29)),
                  const SizedBox(height: 5),
                  Text(t == null ? '' : tripDates(t.$2.start, t.$2.end), maxLines: 1, style: const TextStyle(fontSize: 15.5, color: Color(0xFF6B675D))),
                ]);
              },
            ),
            const SizedBox(height: 26),
            _figures(tripInk, const Color(0xFF6B675D)),
          ],
        )),
      ],
    );
  }

  // Gold foil

  Widget _foil() => _orb(
    const OrbPlan(height: 640, y: 280, r: 164),
    (o, _) {
      final c = o.canvas;
      // The shine moves as the globe turns.
      final s = (o.lon * 3) % 240 - 120;
      final foil = ui.Gradient.linear(Offset(o.at.dx - 220 + s, o.at.dy - 160), Offset(o.at.dx + 220 + s, o.at.dy + 160), const [
        Color(0xFF8F6A25), Color(0xFFD9B45A), Color(0xFFFFF1B8), Color(0xFFC4973C), Color(0xFF8F6A25),
        Color(0xFFE6C670), Color(0xFFFFF6CF), Color(0xFFB98A33), Color(0xFF80601F),
      ], const [0, .18, .3, .42, .55, .68, .76, .88, 1]);
      o.disc(Paint()..shader = ui.Gradient.radial(o.at, o.r * 1.25, const [Color(0x77041612), Color(0x00041612)], const [.72, 1]), 1.25);
      o.disc(Paint()..shader = o.light(.4, .05, {0: Color(0xFF1F5A50), 1: Color(0xFF0A2A24)}));
      o.line(o.net(), const Color(0x30D9B45A), .6);
      final rest = o.lands(d.world.others);
      c.drawPath(rest, Paint()..shader = foil);
      o.line(rest, const Color(0xFF6D501A), .6);
      for (final MapEntry(:key, :value) in d.world.byContinent.entries) {
        final path = o.lands(value);
        o.fill(path, key);
        c
          ..save()
          ..clipPath(path);
        final scratch = Path();
        for (var i = -300.0; i < 700; i += 9) {
          scratch
            ..moveTo(i, o.at.dy + 165)
            ..lineTo(i + 260, o.at.dy - 165);
        }
        o.line(scratch, const Color(0x55FFFFFF), 1);
        c.restore();
        o.line(path, const Color(0xFFFFF3C4), .9);
      }
      o.disc(Paint()..shader = o.light(.3, .1, {0: Color(0x20FFFFFF), .6: Color(0x00FFFFFF), 1: Color(0x7002100D)}));
      o.line(Path()..addOval(o.ball), const Color(0xFFE6C670), 1.6);
    },
    background: const BoxDecoration(color: Color(0xFF123B34)),
    words: [
      _low(Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: SizedBox(width: 190, child: _twoLines(50, const Color(0xFFF1DFAE))),
          )),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final t in [tripCountries(d.totals.flags.length), tripTrips(d.totals.trips)])
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: PosterText(t, 22, color: const Color(0xFFF1DFAE), heavy: false, caps: false, align: AlignmentDirectional.centerEnd),
                  ),
              ],
            ),
          ),
        ],
      )),
    ],
  );
}

/// The picture of a trip, with the app's usual ways out when it has none.
class TripLookPicture extends StatelessWidget {
  const TripLookPicture(this.trip, {super.key, this.decode = 900, this.alignment = Alignment.center, this.square = false});

  final TripWithFacts trip;
  final int decode;
  final Alignment alignment;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final pic = TripArt.trip(trip.$1, trip.$2).firstOrNull;
    if (pic == null) return const TripBlankCover();
    return SizedBox.expand(child: ArtImage(pic.images, square: square, flag: pic.flag, decode: decode, alignment: alignment, fallback: const TripBlankCover()));
  }
}

/// How many countries of each continent, in its colour.
class TripContinentCounts extends StatelessWidget {
  const TripContinentCounts(this.counts, {super.key});

  final List<(String, int)> counts;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (name, n) in counts)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(
              children: [
                PosterText(tripNumber(n), 31, color: continentColor(name), align: Alignment.center),
                const SizedBox(height: 2),
                PosterText(tr(name), 14, color: continentColor(name), align: Alignment.center),
              ],
            ),
          ),
        ),
    ],
  );
}
