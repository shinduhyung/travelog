// Two separate challenges for the distance flown: laps of the Earth, and the
// way to the Moon. The buttons above them, or a swipe, choose which one shows.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whole laps done, the share of the current one, and what is left of it.
({int done, double share, int left}) lapsOf(int km) {
  final done = km ~/ earthKm;
  return (done: done, share: km % earthKm / earthKm, left: earthKm * (done + 1) - km);
}

/// The leg between the Earth and the Moon: out, then back, and so on.
({bool back, double share, int left}) moonLeg(int km) {
  final legs = km ~/ moonKm;
  return (back: legs.isOdd, share: km % moonKm / moonKm, left: moonKm * (legs + 1) - km);
}

/// Never 100% before it is reached.
String _percent(double share) => '${(share * 100).floor()}%';

const _size = Size(362, 214);

class DistanceCards extends StatefulWidget {
  const DistanceCards({super.key, required this.km, required this.homeLongitude});
  final int km;

  /// Home is at the top of the polar map: every lap starts there.
  final double homeLongitude;

  @override
  State<DistanceCards> createState() => _DistanceCardsState();
}

class _DistanceCardsState extends State<DistanceCards> with AutomaticKeepAliveClientMixin {
  static const _key = 'flight_distance_card';

  @override
  bool get wantKeepAlive => true;

  final _pages = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted || prefs.getString(_key) != 'moon' || !_pages.hasClients) return;
      _pages.jumpToPage(1);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _changed(int page) async {
    setState(() => _page = page);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, page == 1 ? 'moon' : 'earth');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final world = loadedCountries(context);
    return Column(
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: const Color(0xFFE6E3F1), borderRadius: BorderRadius.circular(13)),
          child: Stack(
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                alignment: _page == 0 ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                child: const FractionallySizedBox(
                  widthFactor: .5,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                      boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 4, offset: Offset(0, 1))],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, id, label) in const [(0, 'earth', 'Around the Earth'), (1, 'moon', 'To the Moon')])
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: _page == i,
                        child: GestureDetector(
                          key: ValueKey('distance-$id'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _pages.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                          ),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Fit(
                                tr(label),
                                dayText(13.5, weight: FontWeight.w700, color: _page == i ? Day.violet : Day.muted),
                                align: Alignment.center,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 9),
        AspectRatio(
          aspectRatio: _size.width / _size.height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: PageView(
              controller: _pages,
              onPageChanged: _changed,
              children: [
                // Pictures with writing in them: they grow with the phone.
                for (final card in [
                  EarthLapCard(km: widget.km, homeLongitude: widget.homeLongitude, world: world),
                  MoonCard(km: widget.km, world: world),
                ])
                  MediaQuery.withNoTextScaling(
                    child: FittedBox(child: SizedBox.fromSize(size: _size, child: card)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class EarthLapCard extends StatelessWidget {
  const EarthLapCard({super.key, required this.km, required this.homeLongitude, required this.world});
  final int km;
  final double homeLongitude;
  final List<Country> world;

  @override
  Widget build(BuildContext context) {
    final lap = lapsOf(km);
    final first = lap.done ~/ 5 * 5;
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 0, 16, 0),
        child: Row(
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(168),
                painter: _RingPainter(_polar(world), homeLongitude, lap.share),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Fit(tr(lap.done == 0 ? 'Once around the Earth' : 'Around the Earth'), dayText(12.5, color: Day.muted)),
                  Fit(
                    lap.done == 0
                        ? _percent(lap.share)
                        : tr('${((km / earthKm * 10).floor() / 10).toStringAsFixed(1)} laps'),
                    dayText(38, weight: FontWeight.w800, color: Day.violet, height: 1.15, spacing: -1),
                  ),
                  Fit(tr('${distanceText(km)} flown'), dayText(13, color: Day.muted)),
                  const SizedBox(height: 9),
                  Fit(tr('${distanceText(lap.left)} to go'), dayText(14.5, weight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        for (var i = first; i < first + 5; i++) _chip(i, lap.done),
                      ],
                    ),
                  ),
                  const SizedBox(height: 3),
                  Fit(tr('laps'), dayText(12, color: Day.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(int i, int done) {
    final now = i == done;
    return Container(
      height: 23,
      constraints: const BoxConstraints(minWidth: 23),
      margin: const EdgeInsets.only(right: 5),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: i < done ? Day.violet : now ? Colors.white : const Color(0xFFEFECF8),
        borderRadius: BorderRadius.circular(12),
        border: now ? Border.all(color: _orange, width: 2) : null,
      ),
      child: Text(
        '${i + 1}',
        style: dayText(
          12,
          weight: FontWeight.w700,
          height: 1,
          color: i < done ? Colors.white : now ? const Color(0xFFD9640F) : const Color(0xFF8E86AC),
        ),
      ),
    );
  }
}

const _orange = Color(0xFFFF8A3D);

class MoonCard extends StatelessWidget {
  const MoonCard({super.key, required this.km, required this.world});
  final int km;
  final List<Country> world;

  @override
  Widget build(BuildContext context) {
    final leg = moonLeg(km);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(.5, -1),
          end: Alignment(-.5, 1),
          stops: [0, .62, 1],
          colors: [Color(0xFF3D2C94), Color(0xFF150F42), Color(0xFF0D0A2C)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            bottom: 38,
            child: RepaintBoundary(
              child: CustomPaint(painter: _MoonPainter(_globe(world), leg.share, leg.back)),
            ),
          ),
          Positioned(
            left: 16,
            top: 13,
            width: 250,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Fit(tr(leg.back ? 'Back from the Moon' : 'To the Moon'), dayText(12.5, color: const Color(0xFFCFC6FF))),
                Fit(
                  _percent(leg.share),
                  dayText(38, weight: FontWeight.w800, color: Colors.white, height: 1.15, spacing: -1),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 38,
            child: ColoredBox(
              color: const Color(0x14FFFFFF),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(child: Fit(tr('${distanceText(km)} flown'), dayText(13, color: const Color(0xFFE6E1FF)))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Fit(
                        tr('${distanceText(leg.left)} to go'),
                        dayText(13, weight: FontWeight.w700, color: const Color(0xFFFFD84D)),
                        align: Alignment.centerRight,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------- outlines

final _polarPaths = Expando<Path>(), _globePaths = Expando<Path>();

/// Every outline, points placed by [place] on a disc of radius 1. A shape for
/// which no point is in [sight] is left out.
Path _outline(
  List<Country> world,
  Offset Function(double lat, double lon) place, {
  required bool Function(double lat, double lon) sight,
}) {
  final path = Path();
  for (final country in world) {
    for (final polygon in country.polygonsData) {
      final ring = polygon.first;
      if (ring.length < 6 || !ring.any((p) => sight(p.latitude, p.longitude))) continue;
      final points = <Offset>[];
      for (final p in ring) {
        final at = place(p.latitude, p.longitude);
        if (points.isEmpty || (at - points.last).distanceSquared > .00002) points.add(at);
      }
      if (points.length > 3) path.addPolygon(points, true);
    }
  }
  return path;
}

/// The Earth seen from above the North Pole, longitude 0 straight up and east
/// counterclockwise, cut off at 45° south.
Path _polar(List<Country> world) => _polarPaths[world] ??= _outline(world, (lat, lon) {
  final a = -lon * math.pi / 180 - math.pi / 2;
  final r = (90 - math.max(lat, -45)) / 135;
  return Offset(math.cos(a), math.sin(a)) * r;
}, sight: (lat, lon) => lat > -45);

const _tilt = 35 * math.pi / 180, _facing = 100.0;

double _depth(double lat, double lon) {
  final a = lat * math.pi / 180, l = (lon - _facing) * math.pi / 180;
  return math.sin(_tilt) * math.sin(a) + math.cos(_tilt) * math.cos(a) * math.cos(l);
}

/// The Earth from space over Asia. Points behind it slide to the rim.
Path _globe(List<Country> world) => _globePaths[world] ??= _outline(world, (lat, lon) {
  final a = lat * math.pi / 180, l = (lon - _facing) * math.pi / 180;
  final at = Offset(
    math.cos(a) * math.sin(l),
    -(math.cos(_tilt) * math.sin(a) - math.sin(_tilt) * math.cos(a) * math.cos(l)),
  );
  return _depth(lat, lon) >= 0 || at.distance == 0 ? at : at / at.distance;
}, sight: (lat, lon) => _depth(lat, lon) > 0);

// ---------------------------------------------------------- painters

/// A plane on a round badge, nose along [angle].
void _badge(Canvas canvas, Offset at, double angle, double radius, Color back, Color plane) {
  canvas.drawCircle(at, radius, Paint()..color = back);
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(angle + math.pi / 2);
  canvas.drawPath(topPlane(radius * 1.25), Paint()..color = plane);
  canvas.restore();
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.land, this.home, this.share);
  final Path land;
  final double home, share;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / 184);
    const earth = 62.0, ring = 77.0;
    canvas.drawCircle(Offset.zero, earth, Paint()..color = const Color(0xFFD9ECFB));
    canvas
      ..save()
      ..rotate(home * math.pi / 180)
      ..scale(earth);
    final green = Paint()..color = const Color(0xFF6CC68B);
    canvas.drawPath(land, green);
    // Hides the hairlines between countries.
    canvas.drawPath(
      land,
      Paint()
        ..color = green.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = .008,
    );
    canvas.restore();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(Offset.zero, ring, line..color = const Color(0xFFEBE7F8));
    final box = Rect.fromCircle(center: Offset.zero, radius: ring);
    if (share > 0) canvas.drawArc(box, -math.pi / 2, -2 * math.pi * share, false, line..color = Day.violet);
    canvas.drawLine(
      const Offset(0, -69),
      const Offset(0, -86),
      Paint()
        ..color = _orange
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    final a = -math.pi / 2 - 2 * math.pi * share;
    _badge(canvas, Offset(math.cos(a), math.sin(a)) * ring, a - math.pi / 2, 15, _orange, Colors.white);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.land != land || old.home != home || old.share != share;
}

class _MoonPainter extends CustomPainter {
  const _MoonPainter(this.land, this.share, this.back);
  final Path land;
  final double share;
  final bool back;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 362, size.height / 176);
    for (var i = 0; i < 46; i++) {
      canvas.drawCircle(
        Offset(i * 97 % 362, (i * 53 + 7) % 176),
        .5 + i % 3 * .35,
        Paint()..color = Colors.white.withValues(alpha: .25 + i % 4 * .15),
      );
    }
    const earth = Offset(14, 184), moon = Offset(324, 44);
    canvas.drawCircle(earth, 78, Paint()..color = const Color(0x2E6FC3FF));
    final disc = Rect.fromCircle(center: earth, radius: 70);
    canvas.drawCircle(
      earth,
      70,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.4),
          radius: .8,
          stops: [0, .65, 1],
          colors: [Color(0xFF6FC3FF), Color(0xFF2F7FE6), Color(0xFF1B3F9C)],
        ).createShader(disc),
    );
    canvas
      ..save()
      ..translate(earth.dx, earth.dy)
      ..scale(70);
    canvas.drawPath(land, Paint()..color = const Color(0xFF8FDC9A));
    canvas.restore();
    canvas.drawCircle(
      earth,
      70,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.44),
          radius: .85,
          stops: [.5, 1],
          colors: [Color(0x00000011), Color(0x80050A33)],
        ).createShader(disc),
    );

    canvas.drawCircle(moon, 34, Paint()..color = const Color(0x14FFFFFF));
    canvas.drawCircle(moon, 25, Paint()..color = const Color(0xFFE9E6DF));
    for (final (x, y, r) in const [(-7.5, -5.0, 6.0), (8.75, 7.5, 7.5), (6.25, -12.5, 3.25)]) {
      canvas.drawCircle(moon + Offset(x, y), r, Paint()..color = const Color(0xFFD0CBC1));
    }
    if (back) {
      // Planted on the way there.
      canvas.drawLine(const Offset(325, 7), const Offset(325, 21), Paint()..color = Colors.white..strokeWidth = 1.4);
      canvas.drawPath(
        Path()
          ..moveTo(325.5, 7)
          ..lineTo(336, 7)
          ..lineTo(333, 10.5)
          ..lineTo(336, 14)
          ..lineTo(325.5, 14)
          ..close(),
        Paint()..color = const Color(0xFFFF7A59),
      );
    }

    final way = (Path()
          ..moveTo(66, 128)
          ..cubicTo(140, 122, 226, 112, 302, 56))
        .computeMetrics()
        .first;
    for (var d = 0.0; d < way.length; d += 7) {
      canvas.drawCircle(way.getTangentForOffset(d)!.position, .95, Paint()..color = const Color(0xFFA99FE0));
    }
    final at = way.length * (back ? 1 - share : share);
    canvas.drawPath(
      back ? way.extractPath(at, way.length) : way.extractPath(0, at),
      Paint()
        ..color = const Color(0xFFFFD84D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );
    final spot = way.getTangentForOffset(at)!;
    final angle = math.atan2(spot.vector.dy, spot.vector.dx) + (back ? math.pi : 0);
    _badge(canvas, spot.position, angle, 18, Colors.white, Day.violet);
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.land != land || old.share != share || old.back != back;
}
