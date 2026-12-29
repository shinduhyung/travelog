// The pages of the year story, drawn on a 390 x 844 screen. Each page has a
// still part, painted once, and a moving part painted for every frame.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/stamps_card.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';

const storySize = Size(390, 844);
const foil = Color(0xFFEBC277), pale = Color(0xFFFFE9B8), cover = Color(0xFF3B1E86);
const _bars = [Pp.coral, Pp.blue, Pp.green, Pp.ochre, Pp.violet, Pp.teal];
const _lights = [Color(0xFFFF8A66), Color(0xFF7FB2FF), Color(0xFF6FD3AC), Color(0xFFF1C15F), Color(0xFFB79BFF)];

/// One page: its background, what stands still and what moves. [draw] gets
/// the seconds since the page came up.
class StoryPage {
  const StoryPage(this.color, this.draw, {this.still, this.over, this.light = false});
  final Color color;

  /// Light text on a dark page.
  final bool light;
  final void Function(StoryPen pen, double s) draw;
  final void Function(StoryPen pen)? still;

  /// Pictures on top: logos and flags.
  final List<Widget> Function(double s)? over;
}

/// 0..1 from [from] seconds on, eased.
double ease(double s, double from, [double length = .7]) =>
    Curves.easeOutCubic.transform(((s - from) / length).clamp(0, 1).toDouble());

class StoryPen extends Pen {
  StoryPen(super.canvas, super.base);

  /// Fades [draw] in while it moves up by [by].
  void rise(double s, double from, VoidCallback draw, {double by = 22, double length = .7}) {
    final v = ease(s, from, length);
    if (v <= 0) return;
    if (v >= 1) return draw();
    canvas.saveLayer(Offset.zero & storySize, Paint()..color = Colors.black.withValues(alpha: v));
    canvas.translate(0, by * (1 - v));
    draw();
    canvas.restore();
  }

  /// A heading that counts up to [value].
  void count(double s, double x, double y, num value, double size, Color color, {double spacing = 0}) =>
      text(x, y, grouped(value * ease(s, 0, 1.1)), size, bold: true, color: color, spacing: spacing, max: 340);
}

class StoryPainter extends CustomPainter {
  StoryPainter(this.page, this.s, this.base);
  final StoryPage page;

  /// Null for the still part.
  final double? s;
  final TextStyle base;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / storySize.width);
    final pen = StoryPen(canvas, base);
    s == null ? page.still?.call(pen) : page.draw(pen, s!);
  }

  @override
  bool shouldRepaint(StoryPainter old) => old.page != page || old.s != s || old.base != base;
}

/// A page as it looks once everything has moved into place.
class StoryStill extends StatelessWidget {
  const StoryStill(this.page, {super.key});
  final StoryPage page;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    return SizedBox.fromSize(
      size: storySize,
      child: MediaQuery.withNoTextScaling(
        child: ColoredBox(
          color: page.color,
          child: Stack(
            children: [
              for (final s in [null, 60.0]) Positioned.fill(child: CustomPaint(painter: StoryPainter(page, s, base))),
              ...?page.over?.call(60),
            ],
          ),
        ),
      ),
    );
  }
}

/// The part of [path] drawn after [v] of its time, one stretch after another.
void _drawOn(Canvas canvas, ui.Path path, Paint paint, double s, {double each = .9, double from = 0, double total = 2.2}) {
  final parts = path.computeMetrics().toList();
  final step = parts.length < 2 ? 0.0 : math.min(.2, total / parts.length);
  for (final (i, m) in parts.indexed) {
    final v = ease(s, from + i * step, each);
    if (v > 0) canvas.drawPath(m.extractPath(0, m.length * v), paint);
  }
}

String _airline(LoggedFlight f) => (f.log.airlineName ?? '').trim();
String cityOf(Airport a) => a.city ?? a.iataCode;
String _ends(LoggedFlight f, String joint) =>
    '${f.from == null ? f.log.departureIata : cityOf(f.from!)}$joint${f.to == null ? f.log.arrivalIata : cityOf(f.to!)}';
String _span(int minutes) => '${minutes ~/ 60}h ${two(minutes % 60)}m';

Paint _line(Color color, double width) => stroke(color, width)
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

// ------------------------------------------------------------------ pages

StoryPage startPage(CardData data, List<String> abroad) {
  const centre = Offset(195, 448), radius = 160.0;
  final r = data.routes, k = radius / r.reach;
  final scale = Matrix4.diagonal3Values(k, k, 1).storage;
  final path = r.path.transform(scale);
  final home = data.home;
  return StoryPage(
    cover,
    light: true,
    still: (pen) {
      final canvas = pen.canvas;
      canvas.translate(centre.dx, centre.dy);
      canvas.save();
      canvas.clipPath(ui.Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: radius)));
      canvas.drawPath(r.map.land.transform(scale), hatch(const Color(0xFFE8BC70), step: 2.8));
      canvas.restore();
      canvas.drawCircle(Offset.zero, radius, stroke(foil, 2.1));
      for (var i = 0; i < 72; i++) {
        final d = Offset.fromDirection(i * math.pi / 36);
        canvas.drawLine(d * (radius + 4), d * (radius + (i % 6 == 0 ? 14 : 9)), stroke(foil, 1));
      }
    },
    (pen, s) {
      final canvas = pen.canvas;
      pen.rise(s, .1, () => pen.text(195, 176, '${data.stats.year}', 118, bold: true, narrow: true, align: .5, spacing: 2, shader: goldFoil));
      pen.rise(s, .3, () => pen.text(195, 212, tr('Your year in the air'), 19, align: .5, color: foil, max: 340));
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.clipPath(ui.Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: radius)));
      _drawOn(canvas, path, _line(pale, r.dots.length > 40 ? 1.2 : 2.4), s, from: .6, each: 1.1);
      canvas.restore();
      canvas.drawCircle(centre, 7, Paint()..color = pale);
      final n = abroad.length, city = home == null ? '' : cityOf(home);
      if (n > 0 && home != null) {
        pen.rise(
          s,
          2.1,
          () => pen.text(
            195,
            732,
            tr(n == 1 ? '$city, and 1 country beyond' : '$city, and $n countries beyond', entities: [city]),
            16,
            align: .5,
            color: foil,
            max: 340,
          ),
        );
      }
    },
    over: (s) => [
      Positioned(
        left: 24,
        right: 24,
        top: 676,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (i, c) in data.stats.countries.take(9).indexed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Opacity(opacity: ease(s, 1.6 + i * .08, .4), child: Flag(c, width: 28)),
              ),
          ],
        ),
      ),
    ],
  );
}

StoryPage flightsPage(CardData data) {
  final s = data.stats;
  final names = [for (final a in s.airlines.take(5)) a.name];
  Color inkOf(LoggedFlight f) {
    final i = names.indexOf(_airline(f));
    return i < 0 ? const Color(0xFF9A93B8) : _bars[i];
  }

  // Every flight is a bar on its month, longer for a longer flight.
  final byMonth = List.generate(12, (_) => <LoggedFlight>[]);
  for (final f in data.oldestFirst) {
    if (f.timing.day case final d?) {
      for (var i = 0; i < math.min(f.log.times, 60); i++) {
        byMonth[d.month - 1].add(f);
      }
    }
  }
  final longest = math.max(1.0, s.longest?.km ?? 1);
  const cell = 342 / 12, base = 690.0, room = 380.0;
  double raw(LoggedFlight f) => math.max(26, f.km / longest * 172);
  final tallest = byMonth.map((m) => m.fold(0.0, (n, f) => n + raw(f) + 4)).reduce(math.max);
  final k = math.min(1.0, room / math.max(1, tallest));
  final most = s.months.reduce(math.max);
  final busiest = most > 1 && s.months.where((m) => m == most).length == 1 ? s.months.indexOf(most) : null;
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December',
  ];
  return StoryPage(const Color(0xFFFBE4DA), (pen, t) {
    final canvas = pen.canvas;
    pen.rise(t, 0, () => pen.count(t, 22, 204, s.flights, 150, Pp.coral, spacing: -6));
    pen.rise(t, .2, () => pen.text(28, 240, tr(s.flights == 1 ? 'flight this year' : 'flights this year'), 22, bold: true, max: 330));
    if (busiest != null) {
      pen.rise(t, .3, () => pen.text(28, 266, tr('Most of them in ${months[busiest]}: $most'), 15, color: Pp.muted, max: 330));
    }
    canvas.drawLine(const Offset(24, base), const Offset(366, base), stroke(Pp.ink, 1.5));
    var order = 0;
    final step = math.min(.12, 2.2 / math.max(1, s.flights));
    for (final (m, list) in byMonth.indexed) {
      var y = base - 3;
      final x = 24 + m * cell;
      for (final f in list) {
        final h = raw(f) * k, gap = 4 * k;
        y -= h;
        final v = ease(t, .5 + order++ * step, .5);
        if (v > 0) {
          final top = y - 60 * (1 - v), color = inkOf(f).withValues(alpha: v);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 2.5, top, cell - 5, h), Radius.circular(math.min(3, h / 3))), Paint()..color = color);
          if (h > 20) canvas.drawCircle(Offset(x + cell / 2, top + 1), 4, Paint()..color = const Color(0xFFFBE4DA));
          final code = f.log.arrivalIata ?? '';
          if (h > 36 && code.length == 3) {
            canvas.save();
            canvas.translate(x + cell / 2 + 5, top + h - 7);
            canvas.rotate(-math.pi / 2);
            pen.text(0, 0, code, 14, bold: true, narrow: true, color: Colors.white.withValues(alpha: v));
            canvas.restore();
          }
        }
        y -= gap;
      }
      pen.text(x + cell / 2, base + 20, months[m][0], 13, bold: true, align: .5, color: list.isEmpty ? const Color(0xFFB79A92) : Pp.ink);
    }
    var x = 24.0, y = 742.0;
    for (final (i, name) in names.indexed) {
      // Measured off the page first, to know where the line breaks.
      final w = math.min(150.0, name.length * 7.1) + 26;
      if (x + w > 372) (x, y) = (24, y + 24);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y - 10, 11, 11), const Radius.circular(2.5)), Paint()..color = _bars[i]);
      x += 26 + pen.text(x + 16, y, name, 13, max: 150);
    }
  });
}

StoryPage lapsPage(CardData data) {
  final laps = data.stats.earthLaps;
  const centre = Offset(195, 470);
  final rounds = math.max(1, laps.ceil());
  // Rings from the globe out; many laps make thinner ones.
  final step = math.min(27.0, 58 / rounds), width = step * .74;
  final edge = 92 + 8 + width / 2;
  Offset at(double lap) => centre + Offset.fromDirection(-math.pi / 2 - 2 * math.pi * lap, edge + step * lap);
  ui.Path stretch(double a, double b) {
    final n = math.max(3, ((b - a) * 90).ceil());
    return ui.Path()..addPolygon([for (var i = 0; i <= n; i++) at(a + (b - a) * i / n)], false);
  }

  final legs = <(double, double)>[];
  var sum = 0.0;
  for (final f in data.oldestFirst) {
    final next = sum + f.km * f.log.times / earthKm;
    legs.add((sum, next));
    sum = next;
  }
  final all = stretch(0, math.max(.004, laps)).computeMetrics().first;
  final r = data.routes, k = 92 / r.reach;
  final land = r.map.land.transform(Matrix4.diagonal3Values(k, k, 1).storage);
  final left = (rounds - laps) * earthKm;
  final pct = percent(data.stats.km, earthKm);
  return StoryPage(
    const Color(0xFFDDF0E6),
    still: (pen) {
      final canvas = pen.canvas;
      canvas.drawPath(stretch(0, rounds.toDouble()), stroke(Pp.ink.withValues(alpha: .1), width));
      canvas.translate(centre.dx, centre.dy);
      canvas.save();
      canvas.clipPath(ui.Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 92)));
      canvas.drawPath(land, hatch(Pp.ink.withValues(alpha: .55)));
      canvas.restore();
      canvas.drawCircle(Offset.zero, 92, stroke(Pp.ink, 1.4));
    },
    (pen, t) {
      final canvas = pen.canvas;
      final whole = laps >= 1;
      pen.rise(t, 0, () => pen.text(24, 152, whole ? laps.toStringAsFixed(1) : '$pct%', 84, bold: true, color: Pp.green, spacing: -3, max: 330));
      pen.rise(t, .15, () => pen.text(28, 186, tr(whole ? 'times around the Earth' : 'of the way around the Earth'), 20, max: 330));
      final v = Curves.easeInOutCubic.transform(((t - .5) / 2.8).clamp(0, 1).toDouble());
      final reached = laps * v;
      for (final (i, (a, b)) in legs.indexed) {
        if (a >= reached) break;
        final gap = math.min(.003, (b - a) / 4);
        canvas.drawPath(stretch(a + gap, math.min(b, reached) - (b <= reached ? gap : 0)), stroke(i.isOdd ? Pp.green : const Color(0xFF5BAE8C), width));
      }
      final head = at(reached), tangent = all.getTangentForOffset(all.length * v);
      canvas.drawCircle(head, 18, Paint()..color = Pp.ink);
      if (tangent != null) {
        pen.plane(head.dx, head.dy, math.atan2(tangent.vector.dy, tangent.vector.dx) * 180 / math.pi + 90, 21, Colors.white);
      }
      if (left > 1) {
        pen.rise(t, 3.3, () => pen.text(24, 732, tr('${distanceText(left)} to go'), 27, bold: true, max: 340));
        pen.rise(t, 3.4, () => pen.text(24, 760, tr('before you finish lap $rounds'), 15.5, color: Pp.muted, max: 340));
      }
    },
  );
}

StoryPage hoursPage(CardData data) {
  final s = data.stats;
  // One box for an hour, coloured by flight, a day to the row.
  final owner = <int>[];
  var minutes = 0;
  for (final (i, f) in data.oldestFirst.indexed) {
    minutes += f.minutes * f.log.times;
    while (owner.length < (minutes / 60).round()) {
      owner.add(i % _lights.length);
    }
  }
  final rows = math.max(1, (owner.length / 24).ceil());
  final pitch = math.min(62.0, 330 / rows), high = pitch * .84;
  const x0 = 24.0, y0 = 300.0, cell = 14.25;
  var most = s.items.firstOrNull;
  for (final f in s.items) {
    if (f.minutes > most!.minutes) most = f;
  }
  final end = y0 + rows * pitch + 32;
  return StoryPage(const Color(0xFF1E1A47), light: true, (pen, t) {
    const soft = Color(0xFFBDB6E6);
    final hours = (s.minutes / 60).round();
    pen.rise(t, 0, () {
      final w = pen.text(22, 178, grouped(hours * ease(t, 0, 1.1)), 104, bold: true, color: Colors.white, spacing: -4, max: 240);
      pen.text(34 + w, 178, tr(hours == 1 ? 'hour' : 'hours'), 30, color: Colors.white, max: 100);
    });
    if (s.minutes >= 1440) {
      pen.rise(t, .2, () => pen.text(28, 212, tr('${(s.minutes / 1440).toStringAsFixed(1)} days above the ground'), 18, color: soft, max: 330));
    }
    for (var i = 0; i < 4; i++) {
      pen.text(x0 + i * 6 * cell, y0 - 10, '${i * 6}h', 12.5, color: soft);
    }
    final step = math.min(.018, 2 / math.max(1, owner.length));
    final paint = Paint();
    for (var i = 0; i < rows * 24; i++) {
      final box = Rect.fromLTWH(x0 + i % 24 * cell, y0 + i ~/ 24 * pitch, cell - 2.6, high);
      final v = i < owner.length ? ((t - .5 - i * step) / .25).clamp(0.0, 1.0) : 0.0;
      paint.color = Color.lerp(Colors.white.withValues(alpha: .09), i < owner.length ? _lights[owner[i]] : Colors.white, v)!;
      pen.canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(math.min(2.5, high / 4))), paint);
    }
    if (most case final f? when f.minutes > 0) {
      pen.rise(t, 2.6, () {
        pen.text(24, end, tr('Longest without landing'), 14, color: soft, max: 330);
        final w = pen.text(24, end + 36, _span(f.minutes), 31, bold: true, color: Colors.white);
        pen.text(44 + w, end + 36, _ends(f, ' – '), 17, color: const Color(0xFFDAD6F2), max: 320 - w);
      });
    }
    if (s.redEyes > 0) {
      pen.rise(t, 2.8, () {
        pen.text(24, end + 78, tr('Overnight flights'), 14, color: soft, max: 330);
        final w = pen.text(24, end + 108, '${s.redEyes}', 26, bold: true, color: Colors.white);
        pen.text(34 + w, end + 108, tr('landed the next day'), 17, color: const Color(0xFFDAD6F2), max: 280);
      });
    }
  });
}

/// [logo] draws the airline of a flight, [flights] holds one for each.
StoryPage airlinesPage(CardData data, Widget Function(String name, double height) logo) {
  final all = data.stats.airlines, first = all.first, rest = all.skip(1).take(4).toList();
  final km = data.stats.items.where((f) => _airline(f) == first.name).fold(0.0, (n, f) => n + f.km * f.log.times);
  Rect row(int i) => Rect.fromLTWH(24, 500 + i * 66, 342, 56);
  return StoryPage(
    const Color(0xFFCFE3F4),
    (pen, t) {
      final canvas = pen.canvas;
      pen.rise(t, 0, () => pen.text(24, 136, tr('You flew most with'), 20, max: 330));
      final v = ease(t, .25, .55), plate = Rect.fromCenter(center: const Offset(195, 240), width: 342 * (.85 + .15 * v), height: 152 * (.85 + .15 * v));
      final shape = RRect.fromRectAndRadius(plate, const Radius.circular(18));
      canvas.drawRRect(
        shape.shift(const Offset(0, 5)),
        Paint()
          ..color = const Color(0xFF1B1440).withValues(alpha: .16 * v)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawRRect(shape, Paint()..color = Colors.white.withValues(alpha: v));
      pen.rise(t, .5, () {
        final w = pen.text(22, 424, '${first.count}', 92, bold: true, spacing: -3, max: 200);
        pen.text(34 + w, 424, tr('of ${data.stats.flights} flights'), 24, max: 300 - w);
      });
      if (km > 0) pen.rise(t, .6, () => pen.text(28, 454, tr('${distanceText(km)} together'), 16, color: Pp.muted, max: 330));
      for (final (i, a) in rest.indexed) {
        pen.rise(t, .9 + i * .13, () {
          canvas.drawRRect(RRect.fromRectAndRadius(row(i), const Radius.circular(12)), Paint()..color = Colors.white);
          if (a.count <= 5) {
            for (var j = 0; j < a.count; j++) {
              pen.plane(346 - j * 24, row(i).center.dy, 90, 19, _bars[i + 1]);
            }
          } else {
            pen.plane(346, row(i).center.dy, 90, 19, _bars[i + 1]);
            pen.text(330, row(i).center.dy + 7, '${a.count}', 20, bold: true, align: 1, color: _bars[i + 1]);
          }
        });
      }
    },
    over: (t) => [
      Positioned(
        left: 44,
        right: 44,
        top: 180,
        height: 120,
        child: Opacity(opacity: ease(t, .4, .5), child: Center(child: logo(first.name, 68))),
      ),
      for (final (i, a) in rest.indexed)
        Positioned(
          left: 38,
          top: row(i).top,
          height: 56,
          width: 180,
          child: Opacity(
            opacity: ease(t, 1.05 + i * .13, .5),
            child: Align(alignment: Alignment.centerLeft, child: logo(a.name, 30)),
          ),
        ),
    ],
  );
}

StoryPage aircraftPage(CardData data) {
  final all = data.stats.aircraft, first = all.first, rest = all.skip(1).take(4).toList();
  final frame = frameOf(first.name);
  final k = math.min(4.3, math.min(300 / frame.length, 336 / frame.span)), others = all.length - 1;
  final top = 432 - frame.length * k / 2, bottom = 432 + frame.length * k / 2;
  final side = math.min(366.0, 180 + frame.span * k / 2 + 26);
  String times(int n) => tr(n == 1 ? '1 flight' : '$n flights');
  return StoryPage(const Color(0xFFF3EAD6), (pen, t) {
    final canvas = pen.canvas;
    pen.rise(t, 0, () => pen.text(24, 136, tr('Your aircraft of the year'), 20, max: 330));
    pen.rise(t, .1, () => pen.text(24, 184, first.name, 42, bold: true, spacing: -1, max: 340));
    pen.rise(t, .3, () => drawCraft(canvas, frame, const Offset(180, 432), k, Pp.coral), by: 160, length: 1.1);
    final v = ease(t, 1.2, .7);
    if (v > 0) {
      canvas.drawLine(Offset(side, top), Offset(side, top + (bottom - top) * v), stroke(Pp.ink, 1.4));
      canvas.drawLine(Offset(side - 6, top), Offset(side + 6, top), stroke(Pp.ink, 1.4));
      if (v == 1) canvas.drawLine(Offset(side - 6, bottom), Offset(side + 6, bottom), stroke(Pp.ink, 1.4));
      canvas.save();
      canvas.translate(side - 8, 500);
      canvas.rotate(-math.pi / 2);
      pen.text(0, 0, '${frame.length.toStringAsFixed(1)} m', 14, color: Pp.ink.withValues(alpha: v));
      canvas.restore();
    }
    pen.rise(t, 1.3, () {
      pen.text(24, 668, times(first.count), 27, bold: true, max: 330);
      if (others > 0) pen.text(24, 692, tr(others == 1 ? 'and one other type' : 'and $others other types'), 15, color: Pp.muted, max: 330);
    });
    for (final (i, a) in rest.indexed) {
      pen.rise(t, 1.5 + i * .1, () {
        final f = frameOf(a.name), x = 58.0 + i * 91;
        drawCraft(canvas, f, Offset(x, 784 - f.length * .46), .92, const [Pp.ink, Pp.green, Pp.ochre, Pp.blue][i]);
        pen.text(x, 804, shortAircraft(a.name), 13, bold: true, align: .5, max: 86);
        pen.text(x, 820, times(a.count), 12, align: .5, color: Pp.muted, max: 86);
      });
    }
  });
}

/// [fresh] holds the stamps of countries never entered before this year.
StoryPage stampsPage(CardData data, List<EntryStamp> fresh, int ever) {
  final isNew = fresh.isNotEmpty;
  final shown = isNew ? fresh : data.stamps.reversed.toList();
  final n = shown.length, few = shown.take(8).toList();
  final spots = switch (few.length) {
    1 => const [Offset(195, 430)],
    2 => const [Offset(150, 340), Offset(240, 540)],
    <= 4 => const [Offset(112, 324), Offset(278, 370), Offset(116, 536), Offset(274, 580)],
    <= 6 => const [Offset(106, 284), Offset(282, 300), Offset(108, 440), Offset(280, 456), Offset(106, 592), Offset(282, 608)],
    _ => const [
      Offset(106, 264), Offset(282, 276), Offset(108, 384), Offset(280, 396),
      Offset(106, 504), Offset(282, 516), Offset(108, 624), Offset(280, 636),
    ],
  };
  final size = few.length == 1 ? 1.7 : few.length == 2 ? 1.35 : (few.length <= 4 ? 1.12 : (few.length <= 6 ? 1.05 : .88));
  return StoryPage(const Color(0xFFE6E0F6), (pen, t) {
    pen.rise(t, 0, () {
      final w = pen.text(24, 150, '$n', 84, bold: true, color: Pp.violet, max: 160);
      pen.text(34 + w, 150, tr(isNew ? (n == 1 ? 'new country' : 'new countries') : (n == 1 ? 'country stamped' : 'countries stamped')), 30, bold: true, spacing: -.5, max: 320 - w);
    });
    if (isNew) pen.rise(t, .2, () => pen.text(28, 182, tr(n == 1 ? 'Your first stamp from there' : 'A first stamp from each one'), 16, color: Pp.muted, max: 330));
    for (final (i, stamp) in few.indexed) {
      final v = ((t - .6 - i * .3) / .26).clamp(0.0, 1.0);
      if (v <= 0) continue;
      // Comes down on the page rather than fading in.
      final press = 1 + .7 * (1 - Curves.easeIn.transform(v));
      pen.canvas.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: v));
      drawStamp(pen, stamp, data.country(stamp.airport.country), spots[i], size * press);
      pen.canvas.restore();
    }
    if (n > few.length) pen.rise(t, 2.6, () => pen.text(366, 716, '+${n - few.length}', 24, bold: true, align: 1, color: Pp.violet));
    if (ever > 1) {
      pen.rise(t, 2.8, () => pen.text(24, 752, tr('$ever countries in your passport'), 21, bold: true, max: 340));
    }
  });
}

/// The year on one card, 318 x 566, to share.
class YearPoster extends StatelessWidget {
  const YearPoster({super.key, required this.data, this.logo});
  final CardData data;
  final Widget? logo;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: SizedBox(
      width: 318,
      height: 566,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _PosterPainter(data, logo != null, DefaultTextStyle.of(context).style))),
          Positioned(
            left: 20,
            right: 20,
            top: 424,
            child: Row(
              children: [
                for (final c in data.stats.countries.take(8))
                  Padding(padding: const EdgeInsetsDirectional.only(end: 7.5), child: Flag(c, width: 27)),
              ],
            ),
          ),
          if (logo != null) Positioned(left: 28, top: 466, width: 120, height: 34, child: Center(child: logo)),
        ],
      ),
    ),
  );
}

class _PosterPainter extends CustomPainter {
  _PosterPainter(this.data, this.hasLogo, this.base);
  final CardData data;
  final bool hasLogo;
  final TextStyle base;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Pen(canvas, base), s = data.stats;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)), Paint()..color = cover);
    pen.text(20, 56, '${s.year}', 46, bold: true, narrow: true, spacing: 1, shader: goldFoil);
    pen.text(298, 40, 'TRAVELOG', 14, bold: true, narrow: true, spacing: 3, align: 1, color: foil);
    pen.text(298, 58, data.holder, 13.5, align: 1, color: foil, max: 150);
    data.routes.paint(
      canvas,
      const Offset(159, 200),
      112,
      land: hatch(const Color(0xFFE8BC70), step: 2.6),
      line: (w) => stroke(pale, w),
      width: 1.8,
    );
    for (final (x, value, label, max) in [
      (20.0, grouped(s.flights), tr(s.flights == 1 ? 'flight' : 'flights'), 62.0),
      (96.0, grouped(inUnit(s.km)), distanceUnit, 126.0),
      (236.0, grouped(s.minutes / 60), tr('hours'), 62.0),
    ]) {
      pen.text(x, 372, value, 30, bold: true, spacing: -.8, color: Colors.white, max: max);
      pen.text(x, 390, label, 13.5, color: foil, max: max);
    }
    pen.line(20, 408, 298, 408, color: foil, alpha: .4);
    if (hasLogo) {
      final top = s.airlines.first;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(20, 460, 136, 46), const Radius.circular(9)), Paint()..color = Colors.white);
      pen.text(170, 480, top.name, 15.5, bold: true, color: Colors.white, max: 128);
      pen.text(170, 498, tr(top.count == 1 ? '1 flight' : '${top.count} flights'), 13.5, color: foil, max: 128);
    }
    final laps = s.earthLaps;
    pen.text(
      20,
      538,
      tr(laps >= 1 ? '${laps.toStringAsFixed(1)} times around the Earth' : '${percent(s.km, earthKm)}% of the way around the Earth'),
      15,
      bold: true,
      color: Colors.white,
      max: 196,
    );
    if (s.aircraft.firstOrNull case final plane?) {
      pen.text(298, 538, shortAircraft(plane.name), 15, bold: true, align: 1, color: Colors.white, max: 76);
    }
  }

  @override
  bool shouldRepaint(_PosterPainter old) => old.data != data || old.hasLogo != hasLogo || old.base != base;
}
