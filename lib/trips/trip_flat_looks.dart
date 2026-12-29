import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_globe_looks.dart';
import 'package:jidoapp/trips/trip_look.dart';
import 'package:jidoapp/trips/trip_orb.dart';
import 'package:jidoapp/trips/trip_passport.dart' show TripWithFacts;
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart' hide Path;

/// The looks of My Trip Logs without a globe. They need at least one trip.
class TripFlatLook extends StatelessWidget {
  const TripFlatLook({super.key, required this.look, required this.data});

  final TripLook look;
  final TripLookData data;

  static Color ink(TripLook look) => switch (look) {
    TripLook.cover || TripLook.numbers || TripLook.collage => Colors.white,
    TripLook.suitcase => const Color(0xFF2C2208),
    _ => tripInk,
  };

  static bool titled(TripLook look) => switch (look) {
    TripLook.calendar || TripLook.shapes || TripLook.collage => false,
    _ => true,
  };

  @override
  Widget build(BuildContext context) => switch (look) {
    TripLook.suitcase => _Suitcase(data),
    TripLook.calendar => _Calendar(data),
    TripLook.map => _FlatMap(data),
    TripLook.strips => _Strips(data),
    TripLook.numbers => _Numbers(data),
    TripLook.shapes => _Shapes(data),
    TripLook.collage => _Collage(data),
    _ => _Cover(data),
  };
}

double _barHeight(BuildContext context) => MediaQuery.paddingOf(context).top + 54;

/// Numbers with their words, in one row.
class _Figures extends StatelessWidget {
  const _Figures(this.items, {this.size = 28});

  final List<(int, String)> items;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (final (n, label) in items)
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(tripNumber(n), style: tripPoster('0', size, color: tripInk)),
                  const SizedBox(width: 5),
                  Text(label, style: TripText.meta.copyWith(fontSize: 14.5)),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// "Show all" under a list that was cut short.
class _More extends StatelessWidget {
  const _More({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(foregroundColor: tripInk),
      child: Text(tr(open ? 'Show less' : 'Show all'), style: TripText.button.copyWith(fontSize: 14.5)),
    ),
  );
}

// Cover

class _Cover extends StatefulWidget {
  const _Cover(this.data);

  final TripLookData data;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  final _pages = PageController();
  final _row = ScrollController();
  int _at = 0;

  static const _words = 236.0;

  List<TripWithFacts> get _trips => widget.data.trips.take(20).toList();

  @override
  void dispose() {
    _pages.dispose();
    _row.dispose();
    super.dispose();
  }

  void _turned(int i) {
    setState(() => _at = i);
    if (_row.hasClients) {
      _row.animateTo((i * 70.0 - 120).clamp(0, _row.position.maxScrollExtent),
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data, trips = _trips;
    return Column(
      children: [
        SizedBox(
          // A square picture with the words under it.
          height: (MediaQuery.sizeOf(context).width + _words).clamp(480, 760),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pages,
                onPageChanged: _turned,
                itemCount: trips.length,
                itemBuilder: (context, i) {
                  final (entry, facts) = trips[i];
                  final days = facts.days;
                  final picture = TripLookPicture(trips[i], decode: 1200, square: true);
                  return GestureDetector(
                    onTap: () => d.onOpen(entry.id),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (!TripArt.isPhoto(TripArt.trip(entry, facts).firstOrNull?.images ?? const []))
                          SquareArt(picture, words: _words)
                        else ...[
                          picture,
                          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                            begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            colors: [Color(0xAA000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000), Color(0xE6000000)],
                            stops: [0, .24, .45, .78, 1],
                          ))),
                        ],
                        Positioned(
                          left: 22, right: 22, bottom: 92,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(entry.title.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis,
                                  style: tripPoster(entry.title.toUpperCase(), entry.title.length > 22 ? 40 : 56, color: Colors.white)),
                              const SizedBox(height: 9),
                              Text([tripDates(facts.start, facts.end), if (days != null) tripDaysCount(days)].join(', '),
                                  maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 16)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              Positioned(
                left: 0, right: 0, bottom: 20, height: 52,
                child: ListView.separated(
                  controller: _row,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
                  itemCount: trips.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => Semantics(
                    button: true,
                    selected: i == _at,
                    label: trips[i].$1.title,
                    child: GestureDetector(
                      onTap: () => _pages.animateToPage(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOut),
                      child: Container(
                        width: 62,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(9)),
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: i == _at ? Colors.white : const Color(0x55FFFFFF), width: i == _at ? 2.5 : 1),
                        ),
                        child: TripLookPicture(trips[i], decode: 240),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: _Figures([
            (d.totals.trips, tr('Trips')), (d.totals.flags.length, tr('Countries')),
            (d.cities.length, tr('Cities')), (d.totals.days, tr('Days')),
          ], size: 27),
        ),
      ],
    );
  }
}

// Suitcase

class _Suitcase extends StatefulWidget {
  const _Suitcase(this.data);

  final TripLookData data;

  @override
  State<_Suitcase> createState() => _SuitcaseState();
}

class _SuitcaseState extends State<_Suitcase> {
  final _images = OrbImages();

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(_Suitcase old) {
    super.didUpdateWidget(old);
    _ask();
  }

  void _askCities() {
    for (final c in widget.data.cities.take(40)) {
      _images.ask(c.name, TripArt.stickerImage(c.name, iso: c.iso), width: 300);
    }
  }

  void _ask() {
    if (TripArt.stickers.isEmpty) {
      TripArt.loadStickers().then((_) {
        if (mounted) {
          _askCities();
          setState(() {});
        }
      });
    } else {
      _askCities();
    }
  }

  @override
  void dispose() {
    _images.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data, s = TripOrb.scale(context), top = _barHeight(context);
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE8B93D), Color(0xFFDFA92B)],
      )),
      padding: EdgeInsets.only(top: top - 2, bottom: 26),
      child: Center(
        child: SizedBox(
          width: 341 * s,
          height: 545 * s,
          child: Stack(
            children: [
              Positioned.fill(child: ListenableBuilder(
                listenable: _images,
                builder: (_, _) {
                  // Real stickers first, then the names of cities without one.
                  final with_ = [for (final c in d.cities) if (_images[c.name] != null) c];
                  final without = [for (final c in d.cities) if (_images.failed.contains(c.name)) c];
                  return CustomPaint(painter: _CasePainter(s, [
                    for (final c in with_.take(12)) (placeName(c.name), _images[c.name], Colors.white),
                    for (final c in without.take(math.max(0, 12 - with_.length))) (placeName(c.name), null, d.theme(c.iso ?? '')),
                  ]));
                },
              )),
              Positioned(
                left: 68 * s, right: 68 * s, bottom: 0, height: 84 * s,
                child: Container(
                  padding: EdgeInsets.only(left: 28 * s, right: 10 * s),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFAF0),
                    borderRadius: BorderRadius.circular(14 * s),
                    boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 14, offset: Offset(0, 6))],
                  ),
                  child: Row(
                    children: [
                      for (final (n, label) in [(d.cities.length, tr('Cities')), (d.totals.flags.length, tr('Countries'))])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                PosterText(tripNumber(n), 40 * s, color: const Color(0xFF2C2208), align: Alignment.center),
                                PosterText(label, 15 * s, color: const Color(0xFF2C2208), align: Alignment.center),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 78 * s, bottom: 35 * s, width: 14 * s, height: 14 * s,
                child: const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0xFFDFA92B))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An aluminium case, 341 by 545 with its handle and wheels.
class _CasePainter extends CustomPainter {
  _CasePainter(this.scale, this.stickers);

  final double scale;
  final List<(String, OrbImage?, Color)> stickers;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(scale);
    const body = Rect.fromLTWH(0, 46, 341, 466);
    final shell = RRect.fromRectAndRadius(body, const Radius.circular(32));
    Paint edge(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = c;

    for (final x in const [54.0, 253.0]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 500, 34, 24), const Radius.circular(9)), Paint()..color = const Color(0xFF2D3137));
    }
    canvas
      ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(123, 10, 96, 70), const Radius.circular(14)), edge(const Color(0xFF32363C), 11))
      ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(121, 7, 100, 76), const Radius.circular(16)), edge(const Color(0x40FFFFFF), 1))
      ..drawRRect(shell.shift(const Offset(0, 16)), Paint()
        ..color = const Color(0x595C4308)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13))
      ..save()
      ..clipRRect(shell);
    for (var x = 0.0; x < 341; x += 19) {
      canvas.drawRect(Rect.fromLTWH(x, body.top, 19.5, body.height), Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFB9C0C7), Color(0xFFDFE4E8), Color(0xFFCDD3D9), Color(0xFFA2AAB3), Color(0xFF8F98A2), Color(0xFFB9C0C7)],
          stops: [0, .26, .68, .89, .95, 1],
        ).createShader(Rect.fromLTWH(x, 0, 19, 1)));
    }
    canvas
      ..drawRect(body, Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0x70FFFFFF), Color(0x00FFFFFF), Color(0x40FFFFFF), Color(0x12000000), Color(0x2E000000)],
          stops: [0, .3, .52, .78, 1],
        ).createShader(body))
      ..restore()
      ..drawRRect(shell.deflate(6), edge(const Color(0xFFE9EDF0), 2))
      ..drawRRect(shell.deflate(2.5), edge(const Color(0xFF8C959F), 5));
    for (final at in const [Offset(25, 71), Offset(316, 71), Offset(25, 487), Offset(316, 487)]) {
      final r = Rect.fromCircle(center: at, radius: 11);
      canvas.drawOval(r, Paint()
        ..shader = const RadialGradient(center: Alignment(-.3, -.4), colors: [Color(0xFFFFFFFF), Color(0xFF7F8892)], stops: [0, .8]).createShader(r));
    }

    // Fewer stickers are larger, so the case never looks half empty.
    final n = stickers.length;
    final columns = n <= 3 ? 1 : n <= 6 ? 2 : 3, rows = n == 0 ? 1 : (n / columns).ceil();
    const field = Rect.fromLTRB(22, 64, 319, 460);
    final w = field.width / columns, h = field.height / rows, side = math.min(w, h) * .94;
    const turns = [-.07, .06, -.05, .05, -.07, .07, -.05, .06, -.06, .07, -.05, .04];
    for (final (i, (name, image, color)) in stickers.indexed) {
      final row = i ~/ columns, inRow = math.min(columns, n - row * columns);
      final at = Offset(
        field.center.dx + (i % columns - (inRow - 1) / 2) * w,
        field.top + (row + .5) * h,
      );
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turns[i % turns.length]);
      if (image != null) {
        final wide = math.min(side, side * image.shape);
        image.draw(canvas, Rect.fromCenter(center: Offset.zero, width: wide, height: wide / image.shape), shadow: const Color(0x80000000), blur: 3);
      } else {
        _label(canvas, name, color, side);
      }
      canvas.restore();
    }
  }

  static void _label(Canvas canvas, String name, Color color, double side) {
    final box = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: side, height: side * .5), Radius.circular(side * .1));
    final light = color.computeLuminance() > .45, text = name.toUpperCase();
    final words = TextPainter(
      text: TextSpan(text: text, style: tripPoster(text, 40, color: light ? tripInk : Colors.white)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final k = math.min(side * .78 / words.width, side * .26 / words.height);
    canvas
      ..drawRRect(box.shift(const Offset(0, 1.5)), Paint()
        ..color = const Color(0x70000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2))
      ..drawRRect(box, Paint()..color = Colors.white)
      ..drawRRect(box.deflate(side * .035), Paint()..color = color)
      ..save()
      ..scale(k);
    words.paint(canvas, Offset(-words.width / 2, -words.height / 2));
    canvas.restore();
    words.dispose();
  }

  @override
  bool shouldRepaint(_CasePainter old) => true;
}

// Calendar

class _Calendar extends StatefulWidget {
  const _Calendar(this.data);

  final TripLookData data;

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  static int _mode = 0;
  bool _all = false;

  Color _color(String iso) {
    final country = widget.data.places.country(iso);
    return switch (_mode) {
      0 => widget.data.theme(iso),
      1 => continentColor(country?.continent),
      _ => tripInk,
    };
  }

  @override
  Widget build(BuildContext context) {
    final dated = [for (final t in widget.data.trips) if (t.$2.start != null) t];
    final months = <(int, int), List<TripWithFacts>>{};
    for (final t in dated) {
      final from = t.$2.start!, to = t.$2.end ?? from;
      for (var m = DateTime(from.year, from.month); !m.isAfter(to); m = DateTime(m.year, m.month + 1)) {
        (months[(m.year, m.month)] ??= []).add(t);
      }
    }
    final years = {for (final k in months.keys) k.$1}.toList()..sort((a, b) => b.compareTo(a));
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, _barHeight(context) + 4, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('My Trip Logs'), style: TripText.display.copyWith(fontSize: 32)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final (i, name) in const ['Country', 'Continent', 'Black'].indexed)
                  Material(
                    color: i == _mode ? tripInk : tripPaper,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _mode = i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                        child: Text(tr(name), style: TripText.button.copyWith(fontSize: 14, color: i == _mode ? Colors.white : tripInk)),
                      ),
                    ),
                  ),
              ],
            ),
            for (final y in _all ? years : years.take(3)) ...[
              const SizedBox(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: Text('$y', style: tripPoster('$y', 34, color: tripInk))),
                  Text(tripDaysCount(_days(dated, y)), style: tripPoster(tripDaysCount(_days(dated, y)), 19, color: tripMuted, heavy: false)),
                ],
              ),
              const SizedBox(height: 8),
              for (final half in const [0, 6])
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    spacing: 5,
                    children: [
                      for (var m = half + 1; m <= half + 6; m++) Expanded(child: _month(y, m, months[(y, m)] ?? const [])),
                    ],
                  ),
                ),
            ],
            if (years.length > 3) _More(open: _all, onTap: () => setState(() => _all = !_all)),
          ],
        ),
      ),
    );
  }

  /// Days of travel inside the year, each day once.
  static int _days(List<TripWithFacts> trips, int year) {
    final days = <DateTime>{};
    for (final t in trips) {
      final from = t.$2.start!, n = daysBetween(from, t.$2.end ?? from);
      for (var i = 0; i <= n && i < 800; i++) {
        final day = DateTime.utc(from.year, from.month, from.day + i);
        if (day.year == year) days.add(day);
      }
    }
    return days.length;
  }

  Widget _month(int year, int month, List<TripWithFacts> trips) {
    final flags = {for (final t in trips) ...t.$2.flags}.take(3).toList();
    final colors = [for (final f in flags) _color(f)];
    if (trips.isNotEmpty && colors.isEmpty) colors.add(tripMuted);
    final name = tripMonth(DateTime(year, month));
    return Semantics(
      button: trips.isNotEmpty,
      child: GestureDetector(
        onTap: trips.isEmpty ? null : () => widget.data.onOpen(trips.first.$1.id),
        child: Container(
          height: 48,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: const Color(0xFFEFF1F4), borderRadius: BorderRadius.circular(9)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 1.5,
                children: [
                  for (final (i, c) in colors.indexed)
                    Expanded(
                      child: Container(
                        color: c,
                        alignment: Alignment.bottomCenter,
                        padding: const EdgeInsets.fromLTRB(3, 0, 3, 5),
                        child: i < flags.length
                            ? PosterText(widget.data.places.country(flags[i])?.isoA3 ?? flags[i], 16, color: _on(c), align: Alignment.center)
                            : null,
                      ),
                    ),
                ],
              ),
              Positioned(
                left: 6, right: 3, top: 4,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(name, style: TextStyle(fontSize: 12, height: 1.1, color: colors.isEmpty ? tripMuted : _on(colors.first))),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _on(Color c) => c.computeLuminance() > .42 ? tripInk : Colors.white;
}

// Map

class _FlatMap extends StatefulWidget {
  const _FlatMap(this.data);

  final TripLookData data;

  @override
  State<_FlatMap> createState() => _FlatMapState();
}

class _FlatMapState extends State<_FlatMap> {
  static const _size = Size(1120, 500);
  ScrollController? _scroll;

  static Offset _place(double lat, double lon) {
    final f = lat.clamp(-60.0, 80.0) * math.pi / 180;
    return Offset(((lon + 168) % 360) / 360 * _size.width,
        322 - math.log(math.tan(math.pi / 4 + f / 2)) * _size.width / (2 * math.pi));
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data, width = MediaQuery.sizeOf(context).width;
    if (_scroll == null) {
      // Opens where most of the cities are.
      final xs = [for (final c in d.cities) if (c.point case final p?) _place(p.latitude, p.longitude).dx]..sort();
      final x = xs.isEmpty ? 560.0 : xs[xs.length ~/ 2];
      _scroll = ScrollController(initialScrollOffset: (x - width / 2).clamp(0, math.max(0.0, _size.width - width)));
    }
    return Column(
      children: [
        ColoredBox(
          color: const Color(0xFFF4F6FB),
          child: SizedBox(
            height: _size.height,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: RepaintBoundary(child: CustomPaint(size: _size, painter: _FlatMapPainter(d.world, d.lands))),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: TripContinentCounts(d.continents),
        ),
      ],
    );
  }
}

class _FlatMapPainter extends CustomPainter {
  _FlatMapPainter(this.world, this.named);

  final TripWorld world;
  final List<TripLand> named;

  Path _path(TripLand l) {
    final path = Path(), france = l.country.isoA2.toUpperCase() == 'FR' && world.visited.any((v) => v.country == l.country);
    for (final piece in l.country.polygonsData) {
      if (piece.isEmpty || piece.first.length < 4) continue;
      if (france && (piece.first.first.latitude < 40) == l.visited) continue;
      Offset? last;
      double? before;
      for (final p in piece.first) {
        final o = _FlatMapState._place(p.latitude, p.longitude);
        if (last != null && (o - last).distanceSquared < .5 && o.dx != 0) continue;
        // A land over the date line starts again on the other side.
        if (before == null || (o.dx - before).abs() > 500) {
          path.moveTo(o.dx, o.dy);
        } else {
          path.lineTo(o.dx, o.dy);
        }
        before = o.dx;
        last = o;
      }
      path.close();
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFF4F6FB);
    for (final l in [...world.others, ...world.visited]) {
      if (l.country.isoA2.toUpperCase() == 'AQ') continue;
      final path = _path(l);
      canvas
        ..drawPath(path, Paint()..color = l.visited ? l.color : const Color(0xFFDDE3ED))
        ..drawPath(path, edge);
    }
    final used = <Rect>[];
    for (final l in named) {
      final m = l.middle;
      final at = _FlatMapState._place(math.asin(m.$3) * 180 / math.pi, math.atan2(m.$2, m.$1) * 180 / math.pi);
      if (l.tiny) {
        canvas
          ..drawCircle(at, 4, Paint()..color = l.color)
          ..drawCircle(at, 4, edge);
      }
      final name = tr(l.country.name).toUpperCase(), size = l.reach > .3 ? 20.0 : 12.5;
      TextPainter words(Paint? stroke) => TextPainter(
        text: TextSpan(text: name, style: stroke == null
            ? tripPoster(name, size, color: tripInk)
            : tripPoster(name, size).copyWith(foreground: stroke)),
        textDirection: TextDirection.ltr,
      )..layout();
      final top = words(null);
      final to = at - Offset(top.width / 2, l.tiny ? -5 : top.height / 2), box = to & top.size;
      if (used.any((u) => u.overlaps(box.inflate(1)))) {
        top.dispose();
        continue;
      }
      used.add(box);
      final under = words(Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white);
      under.paint(canvas, to);
      top.paint(canvas, to);
      under.dispose();
      top.dispose();
    }
  }

  @override
  bool shouldRepaint(_FlatMapPainter old) => old.world != world || old.named.length != named.length;
}

// Strips

class _Strips extends StatefulWidget {
  const _Strips(this.data);

  final TripLookData data;

  @override
  State<_Strips> createState() => _StripsState();
}

class _StripsState extends State<_Strips> {
  int _open = 0;

  @override
  Widget build(BuildContext context) {
    final d = widget.data, trips = d.trips.take(11).toList();
    return ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          SizedBox(height: _barHeight(context) + 4),
          for (final (i, (entry, facts)) in trips.indexed)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
              child: GestureDetector(
                // The open one leads to the trip.
                onTap: () => i == _open ? d.onOpen(entry.id) : setState(() => _open = i),
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 360),
                  curve: Curves.easeOutCubic,
                  height: i == _open ? 190 : 42,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      TripLookPicture(trips[i], decode: 1000, alignment: const Alignment(0, .2)),
                      DecoratedBox(decoration: BoxDecoration(gradient: i == _open
                          ? const LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xB3000000)])
                          : const LinearGradient(colors: [Color(0xAA000000), Color(0x33000000)]))),
                      Positioned(
                        left: 14, right: 14, bottom: 9,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(entry.title.toUpperCase(), maxLines: i == _open ? 2 : 1, overflow: TextOverflow.ellipsis,
                                  style: tripPoster(entry.title.toUpperCase(), i == _open ? 38 : 22, color: Colors.white)),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              facts.start == null ? '' : i == _open ? tripSpan(facts.start!, facts.end) : '${facts.start!.year}',
                              style: tripPoster(facts.start == null ? '' : tripSpan(facts.start!, facts.end), 17, color: Colors.white, heavy: false),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: _Figures([
              (d.totals.trips, tr('Trips')), (d.totals.flags.length, tr('Countries')), (d.totals.days, tr('Days')),
            ], size: 30),
          ),
        ],
      ),
    );
  }
}

// Numbers

class _Numbers extends StatefulWidget {
  const _Numbers(this.data);

  final TripLookData data;

  @override
  State<_Numbers> createState() => _NumbersState();
}

class _NumbersState extends State<_Numbers> {
  int _at = 0;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final (int value, String label, Color back, Color accent) = [
      (d.totals.days, tr('Days'), const Color(0xFF12382F), const Color(0xFFF6CF57)),
      (d.totals.trips, tr('Trips'), const Color(0xFF1F3F86), const Color(0xFFA9CBFF)),
      (d.totals.flags.length, tr('Countries'), const Color(0xFF3D2A66), const Color(0xFFD9C6FF)),
      (d.cities.length, tr('Cities'), const Color(0xFF7B2F4C), const Color(0xFFFFC2D6)),
    ][_at];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      decoration: BoxDecoration(color: back, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30))),
      padding: EdgeInsets.fromLTRB(22, _barHeight(context) + 4, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 176,
            child: PosterText(tripNumber(value), 206, color: Colors.white, spacing: -5),
          ),
          PosterText(label, 38, color: accent),
          const SizedBox(height: 16),
          SizedBox(height: 176, child: _below(d, accent)),
          const SizedBox(height: 14),
          Row(
            spacing: 6,
            children: [
              for (final (i, name) in const ['Days', 'Trips', 'Countries', 'Cities'].indexed)
                Expanded(
                  flex: i == 2 ? 5 : 4,
                  child: Material(
                    color: i == _at ? Colors.white : const Color(0x26FFFFFF),
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _at = i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 11),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(tr(name), style: TripText.button.copyWith(fontSize: 14.5, color: i == _at ? back : Colors.white)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _below(TripLookData d, Color accent) {
    switch (_at) {
      case 0:
        final now = DateTime.now();
        final cutoff = DateTime(now.year, now.month, now.day);
        final daysByYear = <int, Set<DateTime>>{};
        for (final (_, f) in d.trips) {
          final rawStart = f.start;
          if (rawStart == null) continue;
          final from = DateTime(rawStart.year, rawStart.month, rawStart.day);
          if (from.isAfter(cutoff)) continue;
          final rawEnd = f.end ?? rawStart;
          var to = DateTime(rawEnd.year, rawEnd.month, rawEnd.day);
          if (to.isAfter(cutoff)) to = cutoff;
          if (to.isBefore(from)) continue;
          final span = daysBetween(from, to);
          for (var i = 0; i <= span && i < 3660; i++) {
            final day = DateTime.utc(from.year, from.month, from.day + i);
            (daysByYear[day.year] ??= <DateTime>{}).add(day);
          }
        }
        final years = <int, int>{
          for (final MapEntry(:key, :value) in daysByYear.entries) key: value.length,
        };
        final rows = (years.entries.toList()..sort((a, b) => b.key.compareTo(a.key))).take(5).toList();
        final most = rows.fold(1, (m, e) => math.max(m, e.value));
        return LayoutBuilder(builder: (context, box) => Column(
          children: [
            for (final e in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(width: 50, child: Text('${e.key}', style: tripPoster('0', 21, color: Colors.white))),
                    Container(
                      width: math.max(4, (box.maxWidth - 110) * e.value / most),
                      height: 26,
                      decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(5)),
                    ),
                    const SizedBox(width: 10),
                    Text(tripNumber(e.value), style: tripPoster('0', 21, color: Colors.white)),
                  ],
                ),
              ),
          ],
        ));
      case 1:
        return ClipRect(
          child: Text.rich(
            TextSpan(children: [
              for (final (i, t) in d.trips.take(24).indexed)
                TextSpan(
                  text: '${t.$1.title.toUpperCase()}    ',
                  style: tripPoster(t.$1.title.toUpperCase(), 24, color: i.isOdd ? Colors.white : accent, height: 1.16),
                ),
            ]),
            maxLines: 6,
            overflow: TextOverflow.fade,
          ),
        );
      case 2:
        return _grid(
          columns: 7,
          rows: 3,
          children: [for (final l in d.lands) Padding(padding: const EdgeInsets.all(4), child: TripShape(l, color: l.color))],
        );
      default:
        return _grid(
          columns: 5,
          rows: 2,
          children: [
            for (final c in d.cities)
              Padding(
                padding: const EdgeInsets.all(3),
                child: Image(
                  image: ResizeImage(TripArt.stickerImage(c.name, iso: c.iso), width: 220),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Center(
                    child: PosterText(placeName(c.name), 17, color: accent, align: Alignment.center),
                  ),
                ),
              ),
          ],
        );
    }
  }

  static Widget _grid({required int columns, required int rows, required List<Widget> children}) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth / columns, h = box.maxHeight / rows;
      return Wrap(children: [for (final c in children.take(columns * rows)) SizedBox(width: w, height: math.min(h, w * 1.3), child: c)]);
    },
  );
}

/// A country cut out in one colour.
class TripShape extends StatelessWidget {
  const TripShape(this.land, {super.key, required this.color});

  final TripLand land;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.expand(child: CustomPaint(painter: _ShapePainter(land, color)));
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.land, this.color);

  final TripLand land;
  final Color color;

  static final _shapes = <String, Path>{};

  /// The mainland and the pieces near it, in degrees narrowed by latitude.
  static Path _shape(TripLand land) => _shapes.putIfAbsent(land.country.isoA2, () {
    double area(List<LatLng> r) {
      var a = 0.0;
      for (var i = 0; i < r.length; i++) {
        final p = r[i], q = r[(i + 1) % r.length];
        a += p.longitude * q.latitude - q.longitude * p.latitude;
      }
      return a.abs() / 2;
    }

    Rect box(List<LatLng> r) => r.fold(
      Rect.fromLTRB(r.first.longitude, r.first.latitude, r.first.longitude, r.first.latitude),
      (b, p) => b.expandToInclude(Rect.fromLTRB(p.longitude, p.latitude, p.longitude, p.latitude)),
    );
    final rings = [for (final p in land.country.polygonsData) if (p.isNotEmpty && p.first.length > 3) p.first];
    final big = rings.reduce((a, b) => area(b) > area(a) ? b : a);
    final main = box(big), size = area(big);
    // Alaska and Hawaii would leave the rest too small to know.
    final near = land.country.isoA2 == 'US' ? 1.0 : math.max(main.width, main.height) * .95;
    final k = math.cos(main.center.dy * math.pi / 180);
    final path = Path();
    for (final r in rings) {
      if (!identical(r, big)) {
        final b = box(r);
        // Russia and Fiji go on past the date line.
        if (area(r) < size * .004 || (b.center - main.center).distance > near) continue;
      }
      path.addPolygon([for (final p in r) Offset(p.longitude * k, -p.latitude)], true);
    }
    return path;
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = _shape(land), b = path.getBounds();
    if (b.isEmpty) return;
    final k = math.min(size.width / b.width, size.height / b.height);
    canvas
      ..translate(size.width / 2 - b.center.dx * k, size.height / 2 - b.center.dy * k)
      ..scale(k)
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.land.country != land.country || old.color != color;
}

// Countries

class _Shapes extends StatefulWidget {
  const _Shapes(this.data);

  final TripLookData data;

  @override
  State<_Shapes> createState() => _ShapesState();
}

class _ShapesState extends State<_Shapes> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.data, lands = _all ? d.lands : d.lands.take(15).toList();
    final title = tr('My Trip Logs').toUpperCase();
    return Container(
      color: const Color(0xFFF4F6FB),
      padding: EdgeInsets.fromLTRB(22, _barHeight(context), 22, 24),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: SizedBox(width: 175, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: tripPoster(title, 45, color: tripInk, height: .92))),
              )),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    PosterText(tripNumber(d.totals.flags.length), 60, color: tripInk),
                    PosterText(tr('Countries'), 17, color: tripInk),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          LayoutBuilder(builder: (context, box) {
            final columns = box.maxWidth > 560 ? 5 : 3, w = (box.maxWidth - 20 * (columns - 1)) / columns;
            return Wrap(
              spacing: 20,
              runSpacing: 26,
              children: [
                for (final l in lands)
                  SizedBox(
                    width: w,
                    child: Column(
                      children: [
                        SizedBox.square(dimension: math.min(w, 90), child: TripShape(l, color: l.color)),
                        const SizedBox(height: 9),
                        PosterText(tr(l.country.name), 20, color: l.color, align: Alignment.center),
                      ],
                    ),
                  ),
              ],
            );
          }),
          if (d.lands.length > 15) ...[
            const SizedBox(height: 14),
            _More(open: _all, onTap: () => setState(() => _all = !_all)),
          ],
        ],
      ),
    );
  }
}

// Collage

class _Collage extends StatelessWidget {
  const _Collage(this.data);

  final TripLookData data;

  @override
  Widget build(BuildContext context) {
    final d = data, trips = d.trips;
    Widget picture(int i) {
      final (entry, _) = trips[i];
      return GestureDetector(
        onTap: () => d.onOpen(entry.id),
        child: Stack(
          fit: StackFit.expand,
          children: [
            TripLookPicture(trips[i], decode: i == 0 ? 1100 : 760),
            Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 0, 11, 9),
                child: Text(entry.title.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: tripPoster(entry.title.toUpperCase(), i == 0 ? 30 : 20, color: Colors.white)
                        .copyWith(shadows: const [Shadow(color: Color(0xB3000000), blurRadius: 5, offset: Offset(0, 1))])),
              ),
            ),
          ],
        ),
      );
    }

    Widget number(int n, String label, Color back, Color ink) => Container(
      color: back,
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: PosterText(tripNumber(n), 62, color: ink)),
          PosterText(label, 17, color: ink),
        ],
      ),
    );
    final counts = [
      number(d.totals.trips, tr('Trips'), const Color(0xFF42A5F5), Colors.white),
      number(d.totals.flags.length, tr('Countries'), const Color(0xFFFBC02D), tripInk),
      number(d.totals.days, tr('Days'), const Color(0xFFF06292), Colors.white),
    ];
    final h = (MediaQuery.sizeOf(context).width * .28).clamp(100.0, 170.0);
    // Few trips: the numbers stand in one row and no cell stays empty.
    final rows = <Widget>[
      SizedBox(height: h * 2, child: picture(0)),
      if (trips.length < 4)
        SizedBox(height: h, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [for (final c in counts) Expanded(child: c)]))
      else
        for (var i = 0; i < 3; i++)
          SizedBox(
            height: h,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: i == 1
                  ? [Expanded(flex: 2, child: picture(i + 1)), Expanded(child: counts[i])]
                  : [Expanded(child: counts[i]), Expanded(flex: 2, child: picture(i + 1))],
            ),
          ),
      if (trips.length case 2 || 3) for (var i = 1; i < trips.length; i++) SizedBox(height: h * 1.2, child: picture(i)),
      if (trips.length > 4) SizedBox(height: h * 1.2, child: picture(4)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Container(
          color: tripInk,
          padding: EdgeInsets.fromLTRB(18, _barHeight(context), 18, 14),
          child: PosterText(tr('My Trip Logs'), 52, color: Colors.white),
        ),
        ...rows,
      ],
    );
  }
}
