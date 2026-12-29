import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_look.dart' show PosterText, tripPoster;
import 'package:jidoapp/trips/trip_passport.dart';
import 'package:jidoapp/trips/trip_passport_design.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

/// The passport of a year in every style but the first.
class StyledPassport extends StatelessWidget {
  const StyledPassport({super.key, required this.year, required this.totals, required this.style, required this.stickers});

  final int year;
  final TripTotals totals;
  final PassportStyle style;
  final Widget stickers;

  @override
  Widget build(BuildContext context) => switch (style) {
    PassportStyle.gold => _gold(),
    PassportStyle.suitcase => _suitcase(),
    PassportStyle.airmail => _airmail(),
    PassportStyle.pop => _pop(),
    _ => _paper(),
  };

  List<(String, String)> get _figures => [
    (tripNumber(totals.trips), tr('Trips')),
    (tripNumber(totals.flags.length), tr('Countries')),
    (tripNumber(totals.days), tr('Days')),
    ('${tripNumber(totals.km)} km', tr('Distance')),
  ];

  Widget _row(Color color, {CrossAxisAlignment align = CrossAxisAlignment.center}) => Row(
    children: [for (final (v, l) in _figures) Expanded(child: TripStat(v, l, color: color, align: align))],
  );

  Widget _year(double size, Color color, {double height = .9}) =>
      Text('$year', textScaler: TextScaler.noScaling, style: tripPoster('$year', size, color: color, height: height));

  /// A page inside: fields to fill in, a rubber stamp and the lines a machine reads.
  Widget _paper() {
    const ink = Color(0xFF23405C), red = Color(0xFFC2402F);
    String code(String text) => text.padRight(34, '<');
    String some(int n, String one, String many) => '$n${n == 1 ? one : many}';
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: CustomPaint(
        painter: const _Guilloche(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PosterText(tr('Travel passport'), 25, color: ink),
                            const SizedBox(height: 12),
                            for (final pair in [_figures.sublist(0, 2), _figures.sublist(2)])
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(children: [
                                  for (final (v, l) in pair)
                                    Expanded(
                                      child: Container(
                                        margin: const EdgeInsetsDirectional.only(end: 12),
                                        padding: const EdgeInsets.only(bottom: 3),
                                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x5523405C)))),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            PosterText(l, 11.5, color: const Color(0xB323405C), heavy: false, caps: false),
                                            PosterText(v, 21, color: ink, caps: false),
                                          ],
                                        ),
                                      ),
                                    ),
                                ]),
                              ),
                          ],
                        ),
                      ),
                      Transform.rotate(
                        angle: .2,
                        child: CustomPaint(
                          painter: const _RoundStamp(red),
                          child: SizedBox.square(
                            dimension: 112,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Image.asset('assets/trips/plane.webp', width: 18, height: 18, color: red),
                                _year(38, red, height: 1.05),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (totals.flags.isNotEmpty) Align(alignment: AlignmentDirectional.centerStart, child: TripFlags(totals.flags, size: 26, max: 9, restColor: ink)),
                  const SizedBox(height: 14),
                  stickers,
                ],
              ),
            ),
            Container(
              color: const Color(0x99FFFFFF),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final line in [code('P<TRAVELOG<<$year'), code('${some(totals.trips, 'TRIP', 'TRIPS')}<${some(totals.flags.length, 'COUNTRY', 'COUNTRIES')}<${some(totals.days, 'DAY', 'DAYS')}')])
                    FittedBox(
                      alignment: Alignment.centerLeft,
                      child: Row(children: [
                        for (final c in line.characters)
                          SizedBox(width: 11, child: Text(c, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: tripPoster(c, 17, color: ink, heavy: false, height: 1.25))),
                      ]),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The cover, with everything pressed in gold.
  Widget _gold() {
    const gold = Color(0xFFE7C681);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7A1B2E), Color(0xFF5B1022), Color(0xFF43091A)]),
      ),
      child: CustomPaint(
        painter: const _GoldFrame(gold),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PosterText(tr('Travel passport'), 24, color: gold, align: Alignment.center, spacing: 2.4),
              const SizedBox(height: 14),
              const Center(child: CustomPaint(size: Size(128, 92), painter: _Emblem(gold))),
              const SizedBox(height: 8),
              Center(child: _year(64, gold, height: 1)),
              const SizedBox(height: 12),
              stickers,
              const SizedBox(height: 18),
              if (totals.flags.isNotEmpty) Center(child: TripFlags(totals.flags, size: 26, max: 8, ring: gold, restColor: gold)),
              const SizedBox(height: 14),
              _row(gold),
              const SizedBox(height: 16),
              const Center(child: TripBrand(size: 17, color: gold)),
            ],
          ),
        ),
      ),
    );
  }

  /// A hard case full of stickers, with a tag on its handle.
  Widget _suitcase() {
    const dark = Color(0xFF123E44);
    return Stack(
      children: [
        // The handle, behind the case.
        Positioned(
          top: 0, left: 0, right: 0,
          child: Center(
            child: Container(
              width: 132, height: 70,
              decoration: BoxDecoration(border: Border.all(color: const Color(0xFF8A9AA3), width: 9), borderRadius: BorderRadius.circular(20)),
            ),
          ),
        ),
        for (final side in const [Alignment.bottomLeft, Alignment.bottomRight])
          Positioned.fill(
            child: Align(
              alignment: side,
              child: Container(width: 44, height: 26, margin: const EdgeInsets.symmetric(horizontal: 34), decoration: BoxDecoration(color: const Color(0xFF26333D), borderRadius: BorderRadius.circular(9))),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 40, bottom: 13),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(38),
            child: CustomPaint(
              painter: const _Ribs(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        // The tag.
                        Transform.rotate(
                          angle: -.06,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(10, 7, 18, 7),
                            decoration: BoxDecoration(color: const Color(0xFFFFF6DF), borderRadius: BorderRadius.circular(12), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 3))]),
                            child: Row(
                              children: [
                                Container(width: 11, height: 11, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF2B7F80), border: Border.all(color: const Color(0xFFCFA85A), width: 2.5))),
                                const SizedBox(width: 11),
                                _year(47, dark, height: 1),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (totals.flags.isNotEmpty) TripFlags(totals.flags, size: 27, max: 4, restColor: Colors.white),
                      ],
                    ),
                    const SizedBox(height: 14),
                    stickers,
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
                      decoration: BoxDecoration(color: const Color(0xFFFFF6DF), borderRadius: BorderRadius.circular(14)),
                      child: Column(children: [
                        _row(dark),
                        const SizedBox(height: 9),
                        const TripBrand(size: 15, color: dark),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// An envelope, stamped and cancelled.
  Widget _airmail() {
    const ink = Color(0xFF22395E), red = Color(0xFFD4473A);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: CustomPaint(
        painter: const _MailEdge(ink, red),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 30, 28, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            color: ink,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            child: const TripBrand(size: 17),
                          ),
                        ),
                        const SizedBox(height: 12),
                        PosterText(tr('Travel passport'), 26, color: ink),
                        const SizedBox(height: 10),
                        if (totals.flags.isNotEmpty) Align(alignment: AlignmentDirectional.centerStart, child: TripFlags(totals.flags, size: 24, max: 6, restColor: ink)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 132, height: 112,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          right: 0, top: 0,
                          child: CustomPaint(
                            painter: const _Perforated(),
                            child: Container(
                              width: 88, height: 108,
                              padding: const EdgeInsets.all(8),
                              child: ColoredBox(
                                color: red,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Image.asset('assets/trips/plane.webp', width: 32, height: 32, color: Colors.white),
                                    const SizedBox(height: 6),
                                    _year(32, Colors.white, height: 1),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Positioned(left: 4, top: 52, child: CustomPaint(size: Size(104, 58), painter: _Cancel(Color(0x9922395E)))),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              stickers,
              const SizedBox(height: 16),
              // Written like an address.
              for (final pair in [_figures.sublist(0, 2), _figures.sublist(2)])
                Container(
                  padding: const EdgeInsets.only(top: 6, bottom: 4),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x4D22395E)))),
                  child: Row(children: [
                    for (final (v, l) in pair)
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(child: PosterText(v, 22, color: ink, caps: false)),
                            const SizedBox(width: 6),
                            Flexible(child: PosterText(l, 14, color: const Color(0xB322395E), heavy: false, caps: false)),
                            const SizedBox(width: 6),
                          ],
                        ),
                      ),
                  ]),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Blocks of plain colour and a year as wide as the page.
  Widget _pop() {
    const ink = Color(0xFF17171B), coral = Color(0xFFFF5E46), sun = Color(0xFFFFCB3D);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: coral,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(child: PosterText(tr('Travel passport'), 19, color: ink)),
                    const SizedBox(width: 12),
                    const TripBrand(size: 18, color: ink),
                  ]),
                  // The figures stand on the edge of the next block.
                  ClipRect(
                    child: Align(
                      heightFactor: .84,
                      alignment: const Alignment(0, -.5),
                      child: FittedBox(fit: BoxFit.fitWidth, child: _year(200, ink, height: 1)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ColoredBox(color: sun, child: Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 18), child: stickers)),
          ColoredBox(
            color: ink,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (totals.flags.isNotEmpty) ...[TripFlags(totals.flags, size: 26, max: 9, restColor: Colors.white), const SizedBox(height: 14)],
                  _row(Colors.white, align: CrossAxisAlignment.start),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A passport as a slim strip: its name, its figures and stickers so large that
/// the edge cuts them.
class PassportStrip extends StatelessWidget {
  const PassportStrip({super.key, required this.year, required this.totals, required this.design});

  final int year;
  final TripTotals totals;
  final PassportDesign design;

  static const height = 78.0;

  @override
  Widget build(BuildContext context) {
    final (strong, soft) = switch (design.style) {
      PassportStyle.night => (Colors.white, const Color(0xFFFFB199)),
      PassportStyle.paper => (const Color(0xFF23405C), const Color(0xFFC2402F)),
      PassportStyle.gold => (const Color(0xFFE7C681), const Color(0xFFE7C681)),
      PassportStyle.suitcase => (Colors.white, const Color(0xFFFFE2A0)),
      PassportStyle.airmail => (const Color(0xFF22395E), const Color(0xFFD4473A)),
      PassportStyle.pop => (const Color(0xFF17171B), const Color(0xFFFFF3D6)),
    };
    final name = tr('{0} passport').toUpperCase().split('{0}');
    final cities = design.shown(totals.year);
    final body = LayoutBuilder(builder: (context, box) {
      final n = math.min(cities.length, box.maxWidth > 320 ? 3 : 2);
      const size = 92.0, step = 55.0;
      final room = n == 0 ? 20.0 : size - 12 + step * (n - 1);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = n - 1; i >= 0; i--)
            PositionedDirectional(
              end: -10 + step * i,
              top: (height - size) / 2 + const [5.0, -7.0, 8.0][i],
              child: Transform.rotate(angle: const [.16, -.1, .12][i], child: TripSticker(cities[i], size: size)),
            ),
          PositionedDirectional(
            start: 20, end: room + 6, top: 0, bottom: 0,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: name.first, style: TextStyle(color: soft)),
                      TextSpan(text: '$year', style: TextStyle(color: strong)),
                      TextSpan(text: name.length > 1 ? name[1] : '', style: TextStyle(color: soft)),
                    ]),
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: tripPoster(name.join(), 31, height: 1.05),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${tripCount(totals.days, '1 day', '{0} days')}  ·  ${tripNumber(totals.km)} km',
                    maxLines: 1,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25),
                    style: TripText.meta.copyWith(fontSize: 13.5, height: 1.2, color: strong.withValues(alpha: .82)),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    });
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: switch (design.style) {
          PassportStyle.night => PassportAurora(child: body),
          PassportStyle.paper => CustomPaint(painter: const _Guilloche(), child: body),
          PassportStyle.gold => DecoratedBox(
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF7A1B2E), Color(0xFF4A0B1D)])),
            child: Stack(
              fit: StackFit.expand,
              children: [const Padding(padding: EdgeInsets.all(5), child: CustomPaint(painter: _GoldFrame(Color(0xB3E7C681)))), body],
            ),
          ),
          PassportStyle.suitcase => CustomPaint(painter: const _Ribs(strip: true), child: body),
          PassportStyle.airmail => CustomPaint(painter: const _MailEdge(Color(0xFF22395E), Color(0xFFD4473A), 6), child: body),
          PassportStyle.pop => ColoredBox(color: const Color(0xFFFF5E46), child: body),
        },
      ),
    );
  }
}

/// The wavy lines that keep a passport from being copied.
class _Guilloche extends CustomPainter {
  const _Guilloche();

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas
      ..clipRect(all)
      ..drawRect(all, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFBF1DE), Color(0xFFEAF0E4), Color(0xFFF8E6DC)]).createShader(all));
    final pen = Paint()..style = PaintingStyle.stroke..strokeWidth = .7;
    for (final (tint, shift, turn) in const [(Color(0x3357998F), 0.0, 1.0), (Color(0x2EC76B57), 1.7, -1.0)]) {
      pen.color = tint;
      for (var y = -40.0; y < size.height + 40; y += 9) {
        final path = Path();
        for (var x = 0.0; x <= size.width + 6; x += 6) {
          final at = y + math.sin(x / 46 + shift + y / 90) * 15 * turn + math.sin(x / 17 + y / 40) * 3;
          x == 0 ? path.moveTo(x, at) : path.lineTo(x, at);
        }
        canvas.drawPath(path, pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Guilloche old) => false;
}

class _RoundStamp extends CustomPainter {
  const _RoundStamp(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    final pen = Paint()..style = PaintingStyle.stroke..color = color;
    canvas
      ..drawCircle(c, r - 2, pen..strokeWidth = 3)
      ..drawCircle(c, r - 8, pen..strokeWidth = 1.2);
    // Short strokes between the rings of the lower and the upper half.
    for (var i = 0; i < 40; i++) {
      final a = i * math.pi / 20;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * (r - 13), c + d * (r - 17), pen..strokeWidth = 1.6);
    }
  }

  @override
  bool shouldRepaint(_RoundStamp old) => old.color != color;
}

class _GoldFrame extends CustomPainter {
  const _GoldFrame(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..style = PaintingStyle.stroke..color = color;
    final box = Offset.zero & size;
    canvas
      ..drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(16)), pen..strokeWidth = 1.8)
      ..drawRRect(RRect.fromRectAndRadius(box.deflate(5), const Radius.circular(12)), pen..strokeWidth = .7);
  }

  @override
  bool shouldRepaint(_GoldFrame old) => old.color != color;
}

/// A globe between two branches.
class _Emblem extends CustomPainter {
  const _Emblem(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .44), r = size.height * .36;
    final pen = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.7..color = color..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, pen);
    for (final k in const [.36, .74]) {
      canvas.drawOval(Rect.fromCenter(center: c, width: r * 2 * k, height: r * 2), pen);
    }
    canvas.drawLine(c - Offset(0, r), c + Offset(0, r), pen);
    for (final y in const [-.55, 0.0, .55]) {
      final half = r * math.sqrt(1 - y * y);
      canvas.drawLine(c + Offset(-half, r * y), c + Offset(half, r * y), pen);
    }
    final leaf = Paint()..color = color;
    final R = r * 1.42;
    for (final side in const [-1.0, 1.0]) {
      final stem = Path();
      for (var i = 0; i <= 24; i++) {
        final a = math.pi / 2 - side * i / 24 * 2.25;
        final p = c + Offset(math.cos(a), math.sin(a)) * R;
        i == 0 ? stem.moveTo(p.dx, p.dy) : stem.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(stem, pen);
      for (var i = 1; i <= 8; i++) {
        final a = math.pi / 2 - side * i / 8 * 2.2;
        for (final out in const [-1.0, 1.0]) {
          canvas
            ..save()
            ..translate(c.dx + math.cos(a) * R, c.dy + math.sin(a) * R)
            ..rotate(a - side * (math.pi / 2 - out * .62))
            ..drawOval(Rect.fromLTWH(0, -2.3, 10.5, 4.6), leaf)
            ..restore();
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Emblem old) => old.color != color;
}

/// The grooves and the corners of a hard case.
class _Ribs extends CustomPainter {
  const _Ribs({this.strip = false});

  /// Only the grooves, without edge and corners.
  final bool strip;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF45ABA5), Color(0xFF2F8C8B), Color(0xFF226F73)]).createShader(all));
    final step = size.width / 9;
    for (var x = step / 2; x < size.width; x += step) {
      final groove = Rect.fromLTWH(x, 0, step * .3, size.height);
      canvas.drawRect(groove, Paint()..shader = const LinearGradient(colors: [Color(0x40083238), Color(0x14083238), Color(0x33FFFFFF)]).createShader(groove));
    }
    if (strip) return;
    canvas.drawRRect(RRect.fromRectAndRadius(all.deflate(3), const Radius.circular(35)), Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = const Color(0x59113F46));
    for (final corner in [all.topLeft, all.topRight, all.bottomLeft, all.bottomRight]) {
      canvas.drawCircle(corner, 46, Paint()..color = const Color(0xFF174B52));
    }
  }

  @override
  bool shouldRepaint(_Ribs old) => false;
}

/// Paper with the red and blue edge of an airmail letter.
class _MailEdge extends CustomPainter {
  const _MailEdge(this.blue, this.red, [this.edge = 12]);

  final Color blue, red;
  final double edge;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..color = const Color(0xFFFCF6EA));
    canvas
      ..save()
      ..clipPath(Path.combine(PathOperation.difference, Path()..addRect(all), Path()..addRect(all.deflate(edge))));
    final band = edge * 5 / 3;
    var i = 0;
    for (var x = -size.height; x < size.width + size.height; x += band * 1.5, i++) {
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..lineTo(x + band, size.height)
          ..lineTo(x + band + size.height, 0)
          ..lineTo(x + size.height, 0)
          ..close(),
        Paint()..color = i.isEven ? red : blue,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MailEdge old) => false;
}

/// The bitten edge of a postage stamp.
class _Perforated extends CustomPainter {
  const _Perforated();

  @override
  void paint(Canvas canvas, Size size) {
    var paper = Path()..addRect(Offset.zero & size);
    final holes = Path();
    void row(int n, Offset Function(double) at) {
      for (var i = 0; i <= n; i++) {
        holes.addOval(Rect.fromCircle(center: at(i / n), radius: 2.7));
      }
    }

    row(11, (t) => Offset(size.width * t, 0));
    row(11, (t) => Offset(size.width * t, size.height));
    row(13, (t) => Offset(0, size.height * t));
    row(13, (t) => Offset(size.width, size.height * t));
    paper = Path.combine(PathOperation.difference, paper, holes);
    canvas
      ..drawShadow(paper, const Color(0x99000000), 2, false)
      ..drawPath(paper, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Perforated old) => false;
}

/// A postmark with its waves.
class _Cancel extends CustomPainter {
  const _Cancel(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.8..color = color;
    final r = size.height / 2 - 3, c = Offset(r + 3, size.height / 2);
    canvas
      ..drawCircle(c, r, pen)
      ..drawCircle(c, r * .66, pen);
    for (var i = 0; i < 5; i++) {
      final y = c.dy + (i - 2) * r * .4;
      final path = Path();
      for (var x = c.dx + r + 1; x <= size.width; x += 3) {
        final at = y + math.sin((x - c.dx) / 7) * 3;
        x == c.dx + r + 1 ? path.moveTo(x, at) : path.lineTo(x, at);
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(_Cancel old) => old.color != color;
}

/// Where a passport is made one's own: its style, the lie of its stickers and
/// which cities they are.
class PassportPanel extends StatefulWidget {
  const PassportPanel({super.key, required this.year, required this.trips, required this.design, required this.onDesign});

  final int year;
  final List<TripWithFacts> trips;
  final PassportDesign design;
  final ValueChanged<PassportDesign> onDesign;

  @override
  State<PassportPanel> createState() => _PassportPanelState();
}

class _PassportPanelState extends State<PassportPanel> {
  int _tab = 0;

  PassportDesign get _d => widget.design;

  Widget _choice({required bool on, required String label, required VoidCallback onTap, required Widget child}) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 84,
        child: Column(
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 84,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF0F5),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: on ? tripAccent : const Color(0x00FFFFFF), width: 2.5),
                ),
                child: child,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TripText.label.copyWith(color: on ? tripInk : tripMuted, fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    ),
  );

  Widget _strip(List<Widget> items) => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 18),
    itemCount: items.length,
    separatorBuilder: (_, _) => const SizedBox(width: 10),
    itemBuilder: (_, i) => items[i],
  );

  Widget _styles() => _strip([
    for (final s in PassportStyle.values)
      _choice(
        on: s == _d.style,
        label: tr(s.label),
        onTap: () => widget.onDesign(_d.copyWith(style: s)),
        // The page itself, small.
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: FittedBox(
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  child: SizedBox(width: 380, child: TripPassportCard(year: widget.year, trips: widget.trips, design: PassportDesign(style: s, cities: _d.shown(TripTotals(widget.trips).year).take(4).toList()))),
                ),
              ),
            ),
          ),
        ),
      ),
  ]);

  Widget _layouts(YearCities year) {
    final n = _d.shown(year).length;
    return _strip([
      for (final l in PassportLayout.values)
        _choice(
          on: l == _d.layout,
          label: tr(l.label),
          onTap: () => widget.onDesign(l != PassportLayout.free ? _d.copyWith(layout: l) : _d.free.isEmpty ? _d.loosened(year) : _d.copyWith(layout: l)),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: l == PassportLayout.free
                ? const Icon(Icons.open_with_rounded, color: tripInk, size: 34)
                : CustomPaint(size: Size.infinite, painter: _Lie(l, n.clamp(5, 9))),
          ),
        ),
    ]);
  }

  Widget _cities(YearCities year) {
    final shown = _d.shown(year);
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 82, mainAxisExtent: 92, crossAxisSpacing: 8, mainAxisSpacing: 6),
      itemCount: year.all.length,
      itemBuilder: (_, i) {
        final city = year.all[i], on = shown.contains(city);
        return Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onDesign(_d.toggled(city, year)),
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedOpacity(opacity: on ? 1 : .38, duration: const Duration(milliseconds: 150), child: TripSticker(city, size: 62)),
                      PositionedDirectional(
                        end: 2, top: 0,
                        child: Container(
                          width: 22, height: 22,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: on ? tripAccent : Colors.white, border: Border.all(color: on ? Colors.white : const Color(0xFFC6CDD8), width: 2)),
                          child: Icon(on ? Icons.check_rounded : Icons.add_rounded, size: 14, color: on ? Colors.white : tripMuted),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(cityLabel(city), maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: TripText.label.copyWith(color: tripInk)),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final year = TripTotals(widget.trips).year;
    return Container(
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      padding: EdgeInsets.fromLTRB(0, 14, 0, 14 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 18),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFFEDF0F5), borderRadius: BorderRadius.circular(15)),
            child: Row(
              children: [
                for (final (i, label) in const ['Style', 'Layout', 'Stickers'].indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == _tab,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _tab = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: i == _tab ? Colors.white : const Color(0x00FFFFFF), borderRadius: BorderRadius.circular(12)),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr(label), maxLines: 1, style: TripText.title.copyWith(fontSize: 15, color: i == _tab ? tripInk : tripMuted))),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(height: 138, child: switch (_tab) { 0 => _styles(), 1 => _layouts(year), _ => _cities(year) }),
        ],
      ),
    );
  }
}

/// A sketch of how stickers lie.
class _Lie extends CustomPainter {
  const _Lie(this.layout, this.n);

  final PassportLayout layout;
  final int n;

  @override
  void paint(Canvas canvas, Size size) {
    final (spots, tall) = arrangeStickers(layout, n);
    final w = math.min(size.width, size.height / tall);
    canvas.translate((size.width - w) / 2, (size.height - w * tall) / 2);
    for (final (i, s) in spots.indexed) {
      final box = Rect.fromCenter(center: Offset.zero, width: s.size * w * .84, height: s.size * w * .84);
      canvas
        ..save()
        ..translate(s.x * w, s.y * w)
        ..rotate(s.angle)
        ..drawRRect(RRect.fromRectAndRadius(box, Radius.circular(box.width * .24)), Paint()..color = [tripAccent, const Color(0xFF3E7BFA), const Color(0xFFFFB92E), const Color(0xFF2FA98C)][i % 4])
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Lie old) => old.layout != layout || old.n != n;
}
