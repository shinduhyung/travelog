// lib/widgets/drawn_globes.dart
//
// Trip Logs에서 만든 지구본들을 나라 지도에서 쓴다. 색과 그리는 순서는
// lib/trips/trip_globe_looks.dart, lib/trips/trip_globe_map.dart와 같다.
// 움직임과 누르기는 VisitedGlobe가 맡는다.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/trips/trip_globe.dart';
import 'package:jidoapp/trips/trip_orb.dart';
import 'package:jidoapp/widgets/drawn_map.dart';

/// 지구본에 나오는 도시.
class GlobeCity {
  GlobeCity(this.name, double lat, double lon, [this.iso]) : at = unitVector(lat, lon);

  final String name;
  final String? iso;
  final Vec at;
}

/// 지구본의 가운데와 반지름. 그리기와 누르기가 함께 쓴다.
(Offset, double) globePlace(DrawnLook? look, Size size, EdgeInsets pad, double zoom) {
  final free = size.height - pad.top - pad.bottom;
  if (look == DrawnLook.sunrise) {
    // 지구 위쪽 끝만 크게 보인다.
    final r = size.width * 1.2 * zoom;
    return (Offset(size.width / 2, pad.top + free * .34 + r), r);
  }
  final part = switch (look) { DrawnLook.antique => .37, DrawnLook.ring => .33, DrawnLook.raised => .39, _ => .42 };
  return (Offset(size.width / 2, pad.top + free / 2), math.min(size.width, size.height) * part * zoom);
}

final _antiqueNames = <String, TextPainter>{};

class DrawnGlobePainter extends CustomPainter {
  DrawnGlobePainter({
    required this.look,
    required this.countries,
    required this.visited,
    required this.tints,
    required this.borders,
    required this.selected,
    required this.cities,
    required this.images,
    required this.fades,
    required this.earth,
    required this.lat,
    required this.lon,
    required this.start,
    required this.zoom,
    required this.padding,
  }) : super(
         repaint: switch (look) {
           DrawnLook.lights || DrawnLook.sunrise => CityLights.instance,
           DrawnLook.stickers => images,
           DrawnLook.ring => FlagPictures.instance,
           _ => null,
         },
       );

  final DrawnLook look;
  final List<Country> countries;
  final Set<String> visited;
  final Map<String, Color> tints;
  final bool borders;
  final String? selected;
  final List<GlobeCity> cities;
  final OrbImages images;
  final Map<String, double> fades;

  /// 위성 사진. 아직 안 왔으면 null.
  final ui.Image? earth;

  /// [start]는 처음 바라본 경도: 고리의 첫 국기가 거기 있다.
  final double lat, lon, start, zoom;
  final EdgeInsets padding;

  static const _washes = [
    Color(0xFFA9543F), Color(0xFF5D8272), Color(0xFFC29A3F), Color(0xFF587596), Color(0xFF8A5C70), Color(0xFF7C8A48),
  ];
  static const _greens = [Color(0xFF8BC34A), Color(0xFFAED581), Color(0xFF9CCC65), Color(0xFF7CB342)];

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(area, Paint()..color = look.sea);
    final (at, r) = globePlace(look, size, padding, zoom);
    final o = Orb(canvas, at, r, lon, lat, area);
    final world = TripWorld.of(countries, {for (final c in countries) if (visited.contains(c.isoA3)) c.isoA2});
    // 확대해도 선이 지나치게 굵어지지 않게.
    final fine = (r / 150).clamp(.6, 1.6);
    switch (look) {
      case DrawnLook.continents: _continents(o, world, fine);
      case DrawnLook.glass: _glass(o, world, fine, area);
      case DrawnLook.lights: _lights(o, world);
      case DrawnLook.sunrise: _sunrise(o, world, area);
      case DrawnLook.earth: _earth(o, world, fine, area);
      case DrawnLook.antique: _antique(o, world, fine, area);
      case DrawnLook.raised: _raised(o, world, fine);
      case DrawnLook.stickers: _stickers(o, world, fine);
      case DrawnLook.ring: _ring(o, world, fine);
      case DrawnLook.foil: _foil(o, world, fine);
      case DrawnLook.night: _night(o, world, fine);
      default: _marble(o, world, fine);
    }
    if (selected case final iso?) {
      final path = o.lands([for (final l in world.lands) if (l.country.isoA3 == iso) l]);
      o
        ..line(path, look.dark ? Colors.white : const Color(0xFF16202E), 4)
        ..line(path, const Color(0xFFFFC233), 2);
    }
    canvas.restore();
  }

  /// 간 나라를 색별로. 사용자가 고른 색이 먼저다.
  Map<Color, List<TripLand>> _groups(TripWorld world, Color Function(TripLand l) usual) {
    final map = <Color, List<TripLand>>{};
    for (final l in world.visited) {
      (map[tints[l.country.isoA3] ?? usual(l)] ??= []).add(l);
    }
    return map;
  }

  static Color _byContinent(TripLand l) => l.color;

  void _edge(Orb o, Path path, Color color, double width) {
    if (borders) o.line(path, color, width);
  }

  void _halo(Orb o, Color color, double wide) => o.canvas.drawCircle(o.at, o.r + wide, Paint()
    ..color = color
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, wide * 2));

  Shader _shade(Orb o, List<Color> colors, [List<double>? stops]) =>
      RadialGradient(center: const Alignment(-.25, -.3), colors: colors, stops: stops).createShader(o.ball);

  void _stars(Canvas canvas, Rect area) {
    final sky = math.Random(7), star = Paint();
    for (var i = 0; i < area.width * area.height / 2600; i++) {
      star.color = Colors.white.withValues(alpha: .15 + sky.nextDouble() * .5);
      canvas.drawCircle(Offset(sky.nextDouble() * area.width, sky.nextDouble() * area.height), .4 + sky.nextDouble() * .7, star);
    }
  }

  void _continents(Orb o, TripWorld world, double fine) {
    o.canvas.drawCircle(o.at + Offset(0, o.r * .12), o.r, Paint()
      ..color = const Color(0x779FB0D0)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 17));
    o.disc(Paint()..color = Colors.white);
    final rest = o.lands(world.others);
    o.fill(rest, const Color(0xFFDDE4F0));
    _edge(o, rest, const Color(0xFFA9B6CB), .7 * fine);
    o.shadow(o.lands(world.visited), const Color(0x553D4A6A), 2.5, const Offset(0, 4));
    _groups(world, _byContinent).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color);
      _edge(o, path, Colors.white, fine);
    });
  }

  void _glass(Orb o, TripWorld world, double fine, Rect area) {
    final c = o.canvas, r = o.r, q = r / 158, groups = _groups(world, _byContinent);
    c
      ..drawRect(area, Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFFD3E2F8), Color(0xFFECE6F7), Color(0xFFFBE3E6)], stops: [0, .55, 1],
        ).createShader(area))
      ..drawOval(Rect.fromCenter(center: o.at + Offset(8 * q, r + 26 * q), width: r * 1.6, height: 34 * q), Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * q)
        ..shader = ui.Gradient.linear(Offset(o.at.dx - r * .76, 0), Offset(o.at.dx + r * .76, 0), const [
          Color(0x66F06292), Color(0x55AB47BC), Color(0x6642A5F5), Color(0x66FBC02D),
        ], const [0, .33, .67, 1]));
    o
      ..disc(Paint()..color = const Color(0x3DFFFFFF))
      ..fill(o.lands(world.others, far: true), const Color(0x1F5B6FAE));
    groups.forEach((color, lands) => o.fill(o.lands(lands, far: true), color.withValues(alpha: .3)));
    o.disc(Paint()..shader = ui.Gradient.radial(o.at, r, const [
      Color(0x00FFFFFF), Color(0x3DA9BDF0), Color(0x666D86D0), Color(0xCCFFFFFF),
    ], const [.55, .91, .98, 1]));
    final rest = o.lands(world.others);
    o.fill(rest, const Color(0x80FFFFFF));
    _edge(o, rest, const Color(0xFF8FA0CF), .7 * fine);
    groups.forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color.withValues(alpha: .84));
      _edge(o, path, const Color(0xE6FFFFFF), fine);
    });
    c
      ..save()
      ..clipPath(Path()..addOval(o.ball))
      ..translate(o.at.dx - 62 * q, o.at.dy - 104 * q)
      ..rotate(-.55)
      ..drawOval(Rect.fromCenter(center: Offset.zero, width: 100 * q, height: 38 * q), Paint()
        ..color = const Color(0xB8FFFFFF)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * q))
      ..restore()
      ..drawArc(Rect.fromCircle(center: o.at, radius: r - 14 * q), .25, 1, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8 * q
        ..color = const Color(0x90FFFFFF)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * q));
    o.line(Path()..addOval(o.ball), const Color(0xE0FFFFFF), 1.4);
  }

  /// 간 도시의 불빛. 가까운 도시끼리는 빛을 나눠 가져 하얗게 뭉치지 않는다.
  void _shine(Orb o, TripWorld world, Color cold, Color gold) {
    CityLights.instance.paint(o, {for (final l in world.visited) l.country.isoA2.toUpperCase()}, cold, gold);
    final some = cities.take(150).toList(), near = math.cos(22 / o.r);
    final glow = Paint()
      ..blendMode = BlendMode.screen
      ..shader = ui.Gradient.radial(Offset.zero, 17, const [
        Color(0xFFFFF6DC), Color(0xFFFFDF9A), Color(0x66FFB04A), Color(0x00FF8A20),
      ], const [0, .08, .25, 1]);
    for (final c in some) {
      final (at, z) = o.place(c.at);
      if (z < .05) continue;
      final crowd = some.where((b) => c.at.$1 * b.at.$1 + c.at.$2 * b.at.$2 + c.at.$3 * b.at.$3 > near).length;
      o.canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..scale((.5 + z * .5) * math.max(.3, 1 / math.sqrt(crowd)))
        ..drawCircle(Offset.zero, 17, glow)
        ..restore();
    }
  }

  void _lights(Orb o, TripWorld world) {
    _stars(o.canvas, o.area);
    o.disc(Paint()..shader = ui.Gradient.radial(o.at, o.r * 1.22, const [
      Color(0x005B8CFF), Color(0x665B8CFF), Color(0x2E3F6BE0), Color(0x002040A0),
    ], const [.78, .79, .85, 1]), 1.22);
    o.disc(Paint()..shader = o.light(.35, .05, {0: Color(0xFF132044), 1: Color(0xFF060A17)}));
    final rest = o.lands(world.others);
    o.fill(rest, const Color(0xFF1B2A52));
    _edge(o, rest, const Color(0xFF3C4F85), .6);
    _groups(world, (_) => const Color(0xFF6A5230)).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color);
      _edge(o, path, const Color(0xFFE9B765), .9);
    });
    _shine(o, world, const Color(0x707FA2FF), const Color(0xCCFFC46A));
    o.disc(Paint()..shader = ui.Gradient.radial(o.at, o.r, const [
      Color(0x00000000), Color(0x55030610), Color(0x558FB4FF),
    ], const [.5, .9, 1], TileMode.clamp, null, o.at - const Offset(12, 14)));
  }

  void _sunrise(Orb o, TripWorld world, Rect area) {
    final c = o.canvas, top = o.at.dy - o.r, q = area.width / 375;
    final sun = Offset(o.at.dx + 95 * q, o.at.dy - o.r * .975);
    c
      ..drawRect(area, Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, top + 30), const [
          Color(0xFF22386F), Color(0xFF6A6AA5), Color(0xFFE79A8C), Color(0xFFFFD79A), Color(0xFFFFE9C0),
        ], const [0, .45, .75, .92, 1]))
      ..drawCircle(sun, 230 * q, Paint()..shader = ui.Gradient.radial(sun, 230 * q, const [
        Color(0xFFFFFBE8), Color(0xFFFFF0B8), Color(0x70FFD48A), Color(0x00FFB870),
      ], const [0, .1, .35, 1]));
    o.disc(Paint()..shader = ui.Gradient.radial(o.at, o.r * 1.045, const [
      Color(0x00FFFFFF), Color(0xEEFFFFFF), Color(0x99FFE0A8), Color(0x00FFC980),
    ], const [.94, .943, .96, 1]), 1.045);
    o.disc(Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(0, area.bottom), const [
      Color(0xFFC98D86), Color(0xFF66659B), Color(0xFF26376F), Color(0xFF0B1433),
    ], const [0, .14, .42, 1]));
    c
      ..save()
      ..clipPath(Path()..addOval(o.ball));
    final rest = o.lands(world.others);
    o.fill(rest, const Color(0x700D173A));
    _edge(o, rest, const Color(0x808FA0DA), .7);
    _groups(world, (_) => const Color(0x90FFD089)).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color.withValues(alpha: math.min(color.a, .72)));
      _edge(o, path, const Color(0xE0FFE2AE), 1);
    });
    _shine(o, world, const Color(0x48A9B8FF), const Color(0xC0FFD07F));
    c
      ..drawCircle(sun, 190 * q, Paint()..shader = ui.Gradient.radial(sun, 190 * q, const [
        Color(0xE0FFF3CF), Color(0x70FFC98A), Color(0x00FFB070),
      ], const [0, .3, 1]))
      ..restore();
  }

  void _earth(Orb o, TripWorld world, double fine, Rect area) {
    _stars(o.canvas, area);
    _halo(o, const Color(0x774FA3FF), 8 * fine);
    if (earth case final image?) {
      o.canvas
        ..save()
        ..clipPath(Path()..addOval(o.ball));
      TripGlobe.paintEarth(o.canvas, image, o.at, o.r, lat, lon);
      o.canvas.restore();
    } else {
      o.disc(Paint()..color = const Color(0xFF16395F));
    }
    _edge(o, o.lands(world.others), const Color(0x59FFFFFF), .6 * fine);
    _groups(world, (_) => const Color(0xFFFFC94D)).forEach((color, lands) {
      final path = o.lands(lands);
      o
        ..fill(path, color.withValues(alpha: .66))
        ..line(path, Colors.white, 1.3 * fine);
    });
    o.disc(Paint()..shader = _shade(o, const [Color(0x1FFFFFFF), Color(0x00000000), Color(0x99040A14)], const [0, .5, 1]));
  }

  void _night(Orb o, TripWorld world, double fine) {
    _halo(o, const Color(0x886D8BFF), 7 * fine);
    o
      ..disc(Paint()..shader = _shade(o, const [Color(0xFF1B2450), Color(0xFF0B1030)]))
      ..line(o.net(30), const Color(0x18FFFFFF), 1);
    final rest = o.lands(world.others);
    o.fill(rest, const Color(0xFF2E3A66));
    _edge(o, rest, const Color(0xFF6476B8), .7 * fine);
    _groups(world, (_) => const Color(0xFF7C6BF0)).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color);
      _edge(o, path, Colors.white, 1.1 * fine);
    });
    o.disc(Paint()..shader = _shade(o, const [Color(0x00000000), Color(0x59000011)], const [.55, 1]));
  }

  void _marble(Orb o, TripWorld world, double fine) {
    _halo(o, const Color(0x553F8FD8), 5 * fine);
    o.disc(Paint()..shader = _shade(o, const [Color(0xFF7FD3F7), Color(0xFF1565C0)]));
    // 색은 나라에 붙어 있어야 체크할 때 이웃 색이 바뀌지 않는다.
    for (final (i, green) in _greens.indexed) {
      o.fill(o.lands([for (final l in world.others) if (l.country.name.length % 4 == i) l]), green);
    }
    _edge(o, o.lands(world.others), Colors.white, .7 * fine);
    _groups(world, (_) => const Color(0xFFFF9F43)).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color);
      _edge(o, path, Colors.white, 1.2 * fine);
    });
    o.disc(Paint()..shader = _shade(o, const [Color(0x00000000), Color(0x59000011)], const [.55, 1]));
  }

  void _antique(Orb o, TripWorld world, double fine, Rect area) {
    final c = o.canvas, r = o.r, q = r / 142;
    Shader brass(Offset from, Offset to) => ui.Gradient.linear(from, to, const [
      Color(0xFF8A6428), Color(0xFFF0D58C), Color(0xFFA67A33), Color(0xFFFBEAB0), Color(0xFF8A6428), Color(0xFFDCB863), Color(0xFF7B5722),
    ], const [0, .17, .33, .5, .67, .83, 1]);
    c
      ..drawRect(area, Paint()..shader = const RadialGradient(radius: 1.1, colors: [Color(0xFFEFE3C8), Color(0xFFDFCFAD)]).createShader(area))
      ..drawCircle(o.at + Offset(0, 16 * q), r, Paint()
        ..color = const Color(0x664A3520)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 * q))
      ..drawRect(Rect.fromLTWH(o.at.dx - 7 * q, o.at.dy + r + 12 * q, 14 * q, 44 * q), Paint()..shader = brass(o.at - Offset(7 * q, 0), o.at + Offset(7 * q, 0)))
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(o.at.dx - 58 * q, o.at.dy + r + 54 * q, 116 * q, 15 * q), Radius.circular(6 * q)),
        Paint()..color = const Color(0xFF5B3720),
      )
      ..save()
      ..clipPath(Path()..addOval(o.ball));
    o
      ..disc(Paint()..color = const Color(0xFFF3E7C8))
      ..line(o.net(), const Color(0x598A6B42), .6);
    final rest = o.lands(world.others);
    o.fill(rest, const Color(0xFFE2CF9F));
    _edge(o, rest, const Color(0xCC8A6B42), .7 * fine);
    // 이름 순으로 색을 정해 두면 나라를 더해도 색이 그대로다.
    _groups(world, (l) => _washes[l.country.name.codeUnits.fold(0, (a, b) => a + b) % _washes.length]).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color.withValues(alpha: .77));
      _edge(o, path, const Color(0xFF4A3520), .8 * fine);
    });
    final used = <Rect>[];
    for (final l in world.visited) {
      final (at, z) = o.place(l.middle);
      if (z < .45) continue;
      final name = AppLocale.instance.countryName(l.country.name);
      final words = _antiqueNames.putIfAbsent('$name${l.reach > .3}', () => TextPainter(
        text: TextSpan(
          text: name,
          style: TextStyle(
            fontFamily: 'TripAntique', fontSize: l.reach > .3 ? 14 : 10.5, color: const Color(0xFF3A2614),
            shadows: const [Shadow(color: Color(0xFFF3E7C8), blurRadius: 2), Shadow(color: Color(0xFFF3E7C8), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout());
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
      ..rotate(.41)
      ..scale(q);
    const base = 142.0;
    Rect ring(double k) => Rect.fromCircle(center: Offset.zero, radius: base + k);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF5D401A);
    c
      ..drawArc(ring(12), -math.pi / 2, math.pi, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..shader = brass(const Offset(-190, -200), const Offset(190, 200)))
      ..drawArc(ring(6.5), -math.pi / 2, math.pi, false, edge)
      ..drawArc(ring(17.5), -math.pi / 2, math.pi, false, edge);
    for (var i = -18; i <= 18; i++) {
      final a = i * 5 * math.pi / 180, u = Offset(math.cos(a), math.sin(a));
      c.drawLine(u * (base + 7), u * (base + (i % 3 == 0 ? 15 : 11)), edge);
    }
    for (final s in const [-1.0, 1.0]) {
      c
        ..drawCircle(Offset(0, s * (base + 8)), 7, Paint()..color = const Color(0xFFD9B45F))
        ..drawCircle(Offset(0, s * (base + 8)), 7, edge);
    }
    c.restore();
  }

  void _raised(Orb o, TripWorld world, double fine) {
    final q = o.r / 150;
    o.canvas.drawOval(Rect.fromCenter(center: o.at + Offset(0, o.r + 30 * q), width: o.r * 1.44, height: 30 * q), Paint()
      ..color = const Color(0x400F4A45)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * q));
    o.disc(Paint()..shader = o.light(.4, .05, {0: Color(0xFF3AA296), .6: Color(0xFF1F7A72), 1: Color(0xFF115851)}));
    final rest = o.lands(world.others);
    o.fill(rest, const Color(0x2EFFFFFF));
    _edge(o, rest, const Color(0x99D5F0E6), .7 * fine);
    // 보는 쪽으로 돌아올수록 솟아, 가장자리 밖으로 튀어나오지 않는다.
    final pieces = [
      for (final l in world.visited)
        if (o.place(l.middle).$2 case final z when z > -l.reach)
          (o.lands([l]), .105 * ((z - .12) / .4).clamp(0.0, 1.0), tints[l.country.isoA3]),
    ];
    Path layer(double part, [Color? only, bool all = true]) {
      final out = Path();
      for (final (path, h, tint) in pieces) {
        if (!all && tint != only) continue;
        final k = 1 + h * part;
        out.addPath(path, Offset.zero, matrix4: (Matrix4.identity()
          ..translateByDouble(o.at.dx * (1 - k), o.at.dy * (1 - k), 0, 1)
          ..scaleByDouble(k, k, 1, 1)).storage);
      }
      return out;
    }

    o.shadow(layer(0), const Color(0x8007332F), 4.5, const Offset(5, 8));
    for (var i = 0; i < 9; i++) {
      o.fill(layer(i / 9), i.isOdd ? const Color(0xFFC79638) : const Color(0xFFCC9C3E));
    }
    for (final tint in {for (final p in pieces) p.$3}) {
      o.fill(layer(1, tint, false), tint ?? const Color(0xFFFFF0C9));
    }
    _edge(o, layer(1), tints.isEmpty ? const Color(0xFFB98A33) : Colors.white, .8 * fine);
  }

  void _stickers(Orb o, TripWorld world, double fine) {
    const cream = Color(0xFFFDF3DC);
    o
      ..disc(Paint()..color = cream, 1.035)
      ..disc(Paint()..color = const Color(0xFF7CC4D8));
    final rest = o.lands(world.others);
    o.fill(rest, cream);
    _edge(o, rest, const Color(0xFFC9B682), .8 * fine);
    _groups(world, (_) => const Color(0xFFF0B63E)).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color);
      _edge(o, path, cream, .9 * fine);
    });
    o.disc(Paint()..shader = o.light(.45, .3, {0: Color(0x30FFFFFF), .6: Color(0x00FFFFFF), 1: Color(0x501D3557)}));

    final placed = <Rect>[], shown = <(double, OrbImage, Rect, double)>[];
    for (final city in cities.take(60)) {
      final (at, z) = o.place(city.at);
      final image = images[city.name];
      if (image == null) {
        if (z > .1 && images.failed.contains(city.name)) {
          o.canvas
            ..drawCircle(at, 4.6, Paint()..color = Colors.white)
            ..drawCircle(at, 3, Paint()..color = const Color(0xFFD1495B));
        }
        continue;
      }
      final h = 66 * (.62 + .38 * math.max(0, z)), w = h * math.min(1.25, image.shape), tall = w / image.shape;
      final box = Rect.fromCenter(center: at - Offset(0, tall * .05), width: w, height: tall);
      final fits = z > .02 && !placed.any((p) =>
          (p.center.dx - box.center.dx).abs() < (p.width + box.width) * .43 &&
          (p.center.dy - box.center.dy).abs() < (p.height + box.height) * .43);
      if (fits) placed.add(box);
      final was = fades[city.name] ?? (fits ? 1.0 : 0.0), alpha = was + ((fits ? 1 : 0) - was) * .16;
      fades[city.name] = alpha;
      if (alpha > .03) shown.add((at.dy, image, box, alpha));
    }
    shown.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, image, box, alpha) in shown) {
      final k = .8 + .2 * alpha;
      image.draw(o.canvas, Rect.fromCenter(center: box.center, width: box.width * k, height: box.height * k),
          alpha: alpha.clamp(0, 1), shadow: const Color(0x880A182C));
    }
  }

  /// Trip Logs의 사진 고리. 나라 지도에서는 간 나라의 국기가 돈다.
  void _ring(Orb o, TripWorld world, double fine) {
    final c = o.canvas, q = o.r / 134;
    final codes = {for (final l in world.visited) l.country.isoA2}.take(14).toList();
    final cards = [
      for (final (i, code) in codes.indexed)
        if ((i / codes.length * 360 - (lon - start)) * math.pi / 180 case final a) (code, math.sin(a), math.cos(a)),
    ]..sort((a, b) => a.$3.compareTo(b.$3));
    void draw(bool front) {
      for (final (code, x, z) in cards) {
        if (front != z >= 0) continue;
        final k = (.62 + .2 * (z + 1)) * q;
        final box = Rect.fromCenter(center: o.at + Offset(x * (codes.length < 3 ? 110 : 172) * q, (34 + z * 52) * q), width: 66 * k, height: 46 * k);
        c
          ..drawRect(box.shift(Offset(0, 5 * k)), Paint()
            ..color = const Color(0x552A2418)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * k))
          ..drawRect(box, Paint()..color = Colors.white);
        final flag = FlagPictures.instance[code];
        if (flag != null) {
          c.drawImageRect(flag, Offset.zero & Size(flag.width.toDouble(), flag.height.toDouble()), box.deflate(3 * k),
              Paint()..filterQuality = FilterQuality.medium);
        }
        final haze = ((.2 - z) * .42).clamp(0.0, 1.0);
        if (haze > 0) c.drawRect(box, Paint()..color = look.sea.withValues(alpha: haze));
      }
    }

    draw(false);
    c.drawCircle(o.at + Offset(0, 14 * q), o.r, Paint()
      ..color = const Color(0x402A2418)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    o.disc(Paint()..shader = o.light(.42, .05, {0: Color(0xFF4A6694), .6: Color(0xFF2A3E63), 1: Color(0xFF17233C)}));
    final rest = o.lands(world.others);
    o.fill(rest, const Color(0xFF6F88B0));
    _edge(o, rest, const Color(0xCC2A3E63), .7 * fine);
    _groups(world, (_) => const Color(0xFFFFF4D6)).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color);
      _edge(o, path, const Color(0xCC2A3E63), .7 * fine);
    });
    draw(true);
  }

  void _foil(Orb o, TripWorld world, double fine) {
    final c = o.canvas, q = o.r / 164;
    // 지구본이 돌면 금박의 빛도 움직인다.
    final s = (o.lon * 3) % 240 - 120;
    final foil = ui.Gradient.linear(o.at + Offset(-220 + s, -160) * q, o.at + Offset(220 + s, 160) * q, const [
      Color(0xFF8F6A25), Color(0xFFD9B45A), Color(0xFFFFF1B8), Color(0xFFC4973C), Color(0xFF8F6A25),
      Color(0xFFE6C670), Color(0xFFFFF6CF), Color(0xFFB98A33), Color(0xFF80601F),
    ], const [0, .18, .3, .42, .55, .68, .76, .88, 1]);
    o
      ..disc(Paint()..shader = ui.Gradient.radial(o.at, o.r * 1.25, const [Color(0x77041612), Color(0x00041612)], const [.72, 1]), 1.25)
      ..disc(Paint()..shader = o.light(.4, .05, {0: Color(0xFF1F5A50), 1: Color(0xFF0A2A24)}))
      ..line(o.net(), const Color(0x30D9B45A), .6);
    final rest = o.lands(world.others);
    c.drawPath(rest, Paint()..shader = foil);
    _edge(o, rest, const Color(0xFF6D501A), .7 * fine);
    _groups(world, _byContinent).forEach((color, lands) {
      final path = o.lands(lands);
      o.fill(path, color);
      c
        ..save()
        ..clipPath(path);
      final scratch = Path();
      for (var i = -o.r * 2; i < o.r * 2; i += 9) {
        scratch
          ..moveTo(o.at.dx + i, o.at.dy + o.r)
          ..lineTo(o.at.dx + i + o.r * 1.58, o.at.dy - o.r);
      }
      o.line(scratch, const Color(0x55FFFFFF), 1);
      c.restore();
      _edge(o, path, const Color(0xFFFFF3C4), .9 * fine);
    });
    o
      ..disc(Paint()..shader = o.light(.3, .1, {0: Color(0x20FFFFFF), .6: Color(0x00FFFFFF), 1: Color(0x7002100D)}))
      ..line(Path()..addOval(o.ball), const Color(0xFFE6C670), 1.6);
  }

  @override
  bool shouldRepaint(DrawnGlobePainter old) =>
      old.look != look || old.lat != lat || old.lon != lon || old.zoom != zoom || old.selected != selected ||
      old.borders != borders || old.visited != visited || old.tints != tints || old.countries != countries ||
      old.cities != cities || old.earth != earth || old.padding != padding;
}
