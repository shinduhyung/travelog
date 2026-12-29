// Entry stamps: one per country, dated by the first landing.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/stamp_book.dart';
import 'package:jidoapp/models/airport_model.dart';

typedef EntryStamp = ({Airport airport, DateTime? day, int visits});

/// First landing in each country, oldest first.
List<EntryStamp> stampsOf(PassportStats stats, {String? homeCountry}) {
  final dated = <LoggedFlight>[];
  final undated = <LoggedFlight>[];
  for (final f in stats.items) {
    final to = f.to;
    if (to == null || !f.international) continue;
    if (homeCountry != null && to.country == homeCountry) continue;
    (f.timing.arrivalLocal != null ? dated : undated).add(f);
  }
  final datedOut = <String, EntryStamp>{};
  for (final f in dated.reversed) {
    final to = f.to!;
    final had = datedOut[to.country];
    datedOut[to.country] = (
      airport: had?.airport ?? to,
      day: had?.day ?? f.timing.arrivalLocal,
      visits: (had?.visits ?? 0) + f.log.times,
    );
  }
  final undatedOut = <String, EntryStamp>{};
  for (final f in undated.reversed) {
    final to = f.to!;
    if (datedOut[to.country] case final had?) {
      datedOut[to.country] = (
        airport: had.airport,
        day: had.day,
        visits: had.visits + f.log.times,
      );
      continue;
    }
    final had = undatedOut[to.country];
    undatedOut[to.country] = (
      airport: had?.airport ?? to,
      day: null,
      visits: (had?.visits ?? 0) + f.log.times,
    );
  }
  return [...undatedOut.values, ...datedOut.values];
}

/// The same country always gets the same stamp.
int stampSeed(EntryStamp s) => s.airport.country.codeUnits.fold(7, (a, b) => a * 31 + b);

/// One ink stamp around [centre], about 164 x 124 at [scale] 1. Each country
/// has its own design in [stampBook], after the stamp its border really uses.
void drawStamp(Pen pen, EntryStamp stamp, String country, Offset centre, double scale) {
  final canvas = pen.canvas;
  final seed = stampSeed(stamp);
  canvas.save();
  canvas.translate(centre.dx, centre.dy);
  canvas.rotate((seed % 15 - 7) * math.pi / 180);
  canvas.scale(scale);
  canvas.saveLayer(const Rect.fromLTRB(-92, -76, 92, 76), Paint()..blendMode = BlendMode.multiply);
  _Press(pen, stamp, country).print(stampDesign(stamp.airport.country));
  // Dry patches, as from a tired ink pad.
  final random = math.Random(seed);
  final rub = Paint()..blendMode = BlendMode.dstOut;
  for (var i = 0; i < 70; i++) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset((random.nextDouble() - .5) * 156, (random.nextDouble() - .5) * 124),
        width: .6 + random.nextDouble() * 2.4,
        height: .5 + random.nextDouble() * 1.4,
      ),
      rub..color = Colors.black.withValues(alpha: .35 + random.nextDouble() * .5),
    );
  }
  canvas.restore();
  canvas.restore();
}

/// Prints a design of [stampBook]; its lines are explained there.
class _Press {
  _Press(this.pen, this.stamp, this.country);
  final Pen pen;
  final EntryStamp stamp;
  final String country;
  Color ink = Pp.ink;
  Canvas get canvas => pen.canvas;

  static const _months = {
    'en': ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'],
    'es': ['ENE', 'FEB', 'MAR', 'ABR', 'MAY', 'JUN', 'JUL', 'AGO', 'SET', 'OCT', 'NOV', 'DIC'],
    'pt': ['JAN', 'FEV', 'MAR', 'ABR', 'MAI', 'JUN', 'JUL', 'AGO', 'SET', 'OUT', 'NOV', 'DEZ'],
    'fr': ['JANV', 'FEVR', 'MARS', 'AVR', 'MAI', 'JUIN', 'JUIL', 'AOUT', 'SEPT', 'OCT', 'NOV', 'DEC'],
    'ru': ['ЯНВ', 'ФЕВ', 'МАР', 'АПР', 'МАЙ', 'ИЮН', 'ИЮЛ', 'АВГ', 'СЕН', 'ОКТ', 'НОЯ', 'ДЕК'],
  };

  late String _date = '';

  /// [format] is a pattern of dd, MMM or MM, and yyyy or yy, after a language.
  void _dated(String language, String format) {
    final d = stamp.day;
    if (d == null) return;
    _date = format
        .replaceAll('_', ' ')
        .replaceAll('yyyy', '${d.year}')
        .replaceAll('yy', two(d.year % 100))
        .replaceAll('dd', two(d.day))
        .replaceAll('MMM', '#')
        .replaceAll('MM', two(d.month))
        .replaceAll('#', (_months[language] ?? _months['en']!)[d.month - 1]);
  }

  String _filled(String text) {
    final a = stamp.airport, named = a.city?.trim() ?? '';
    final city = (named.isEmpty ? a.iataCode : named).toUpperCase();
    return text
        .replaceAll('{date}', _date)
        .replaceAll('{city}', city)
        .replaceAll('{code}', a.iataCode)
        .replaceAll('{country}', country.toUpperCase());
  }

  void print(String design) {
    for (final raw in design.split(';')) {
      final part = raw.trim();
      if (part.isEmpty) continue;
      final words = part.split(RegExp(r'\s+'));
      double n(int i) => double.parse(words[i]);
      String rest(int from) => _filled(words.skip(from).join(' '));
      Rect box() => Rect.fromCenter(center: Offset(n(1), n(2)), width: n(3), height: n(4));
      switch (words.first) {
        case 'ink':
          ink = Color(0xFF000000 | int.parse(words[1], radix: 16));
        case 'date':
          _dated(words[1], words[2]);
        case 'r':
          canvas.drawRRect(RRect.fromRectAndRadius(box(), Radius.circular(n(5))), stroke(ink, n(6)));
        case 'rd':
          _dashed(ui.Path()..addRRect(RRect.fromRectAndRadius(box(), Radius.circular(n(5)))), n(6));
        case 'f':
          canvas.drawRRect(RRect.fromRectAndRadius(box(), Radius.circular(n(5))), Paint()..color = ink);
        case 'o':
          canvas.drawOval(box(), stroke(ink, n(5)));
        case 'od':
          _dashed(ui.Path()..addOval(box()), n(5));
        case 'l':
          canvas.drawLine(Offset(n(1), n(2)), Offset(n(3), n(4)), stroke(ink, n(5)));
        case 'p':
          canvas.drawPath(
            ui.Path()..addPolygon([for (var i = 2; i + 1 < words.length; i += 2) Offset(n(i), n(i + 1))], true),
            stroke(ink, n(1))..strokeJoin = StrokeJoin.round,
          );
        case 'b':
          // A box whose four sides swell by the 5th and 6th numbers.
          final r = box(), x = n(5), y = n(6);
          canvas.drawPath(
            ui.Path()
              ..moveTo(r.left, r.top)
              ..quadraticBezierTo(r.center.dx, r.top - y * 2, r.right, r.top)
              ..quadraticBezierTo(r.right + x * 2, r.center.dy, r.right, r.bottom)
              ..quadraticBezierTo(r.center.dx, r.bottom + y * 2, r.left, r.bottom)
              ..quadraticBezierTo(r.left - x * 2, r.center.dy, r.left, r.top),
            stroke(ink, n(7)),
          );
        case 'w':
          // A flag-like box: top and bottom run in one wave.
          final r = box(), y = n(5);
          canvas.drawPath(
            ui.Path()
              ..moveTo(r.left, r.top)
              ..cubicTo(r.left + r.width / 3, r.top - y * 3, r.right - r.width / 3, r.top + y * 3, r.right, r.top)
              ..lineTo(r.right, r.bottom)
              ..cubicTo(r.right - r.width / 3, r.bottom + y * 3, r.left + r.width / 3, r.bottom - y * 3, r.left, r.bottom)
              ..close(),
            stroke(ink, n(6)),
          );
        case 't' || 'tl' || 'tr':
          pen.text(
            n(1),
            n(2),
            rest(5),
            n(3),
            color: ink,
            bold: true,
            narrow: true,
            align: switch (words.first) { 't' => .5, 'tl' => 0, _ => 1 },
            spacing: .6,
            max: n(4),
          );
        case 'v':
          canvas.save();
          canvas.translate(n(1), n(2));
          canvas.rotate(n(5) * math.pi / 180);
          pen.text(0, n(3) * .36, rest(6), n(3), color: ink, bold: true, narrow: true, align: .5, spacing: .6, max: n(4));
          canvas.restore();
        case 'a' || 'u' || 'g':
          _around(box(), n(5), rest(6), words.first);
        case 'i':
          _icon(words[1], Offset(n(2), n(3)), n(4));
      }
    }
  }

  void _dashed(ui.Path path, double width) {
    for (final m in path.computeMetrics()) {
      final step = m.length / (m.length / 6).round();
      for (var at = 0.0; at < m.length - .1; at += step) {
        canvas.drawPath(m.extractPath(at, at + step * .6), stroke(ink, width));
      }
    }
  }

  /// Letters on an oval: over the top (a), under the bottom (u) or all the
  /// way round (g).
  void _around(Rect oval, double size, String text, String way) {
    final path = ui.Path()
      ..addArc(oval, math.pi, switch (way) { 'a' => math.pi, 'u' => -math.pi, _ => 2 * math.pi - .001 });
    final line = path.computeMetrics().first;
    final style = pen.base.merge(ppText(size, bold: true, color: ink, narrow: true));
    final glyphs = [
      for (final c in text.characters)
        TextPainter(text: TextSpan(text: c, style: style), textDirection: TextDirection.ltr)..layout(),
    ];
    const gap = .9;
    final total = glyphs.fold(0.0, (sum, g) => sum + g.width + gap);
    final room = line.length * (way == 'g' ? 1 : .94);
    final k = math.min(1.0, room / math.max(1, total));
    // All the way round, the letters are spread to close the ring.
    final spread = way == 'g' ? (line.length - total * k) / math.max(1, glyphs.length) : 0.0;
    var at = way == 'g' ? 0.0 : (line.length - total * k) / 2;
    for (final g in glyphs) {
      final t = line.getTangentForOffset((at + g.width * k / 2).clamp(0, line.length).toDouble())!;
      canvas.save();
      canvas.translate(t.position.dx, t.position.dy);
      canvas.rotate(math.atan2(t.vector.dy, t.vector.dx));
      canvas.scale(k);
      g.paint(canvas, Offset(-g.width / 2, -g.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
      canvas.restore();
      at += (g.width + gap) * k + spread;
      g.dispose();
    }
  }

  void _icon(String name, Offset at, double size) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(size / (name == 'jet' ? 40 : 20));
    final line = stroke(ink, 1.7)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = ink;
    ui.Path poly(List<double> v) =>
        ui.Path()..addPolygon([for (var i = 0; i + 1 < v.length; i += 2) Offset(v[i], v[i + 1])], true);
    ui.Path star(double r, [int points = 5, double inner = .42]) => ui.Path()
      ..addPolygon([
        for (var i = 0; i < points * 2; i++) Offset.fromDirection(-math.pi / 2 + i * math.pi / points, i.isEven ? r : r * inner),
      ], true);
    switch (name) {
      case 'plane':
        pen.plane(0, 0, 55, 20, ink);
      case 'up':
        pen.plane(0, 0, 0, 20, ink);
      case 'left':
        pen.plane(0, 0, -90, 20, ink);
      case 'right':
        pen.plane(0, 0, 90, 20, ink);
      case 'jet':
        // The jet from the side in its box, as on every Schengen stamp.
        canvas.drawRect(const Rect.fromLTRB(-20, -9, 20, 9), line);
        canvas.drawPath(poly([-15, 1, -17, -5, -14.5, -5, -11, -1, 10, -1, 15, 1.5, 13, 3, -11, 3]), line);
        canvas.drawPath(poly([-1, 1, -8, 7, -5, 7, 5, 1]), line);
      case 'in':
        canvas.drawPath(ui.Path()..addPolygon(const [Offset(-3, -4), Offset(-3, -9), Offset(10, -9), Offset(10, 9), Offset(-3, 9), Offset(-3, 4)], false), line);
        canvas.drawPath(ui.Path()..moveTo(-11, 0)..lineTo(4, 0)..moveTo(-1, -4)..lineTo(4, 0)..lineTo(-1, 4), line);
      case 'arrow':
        canvas.drawPath(ui.Path()..moveTo(10, 0)..lineTo(-10, 0)..moveTo(-4, -5)..lineTo(-10, 0)..lineTo(-4, 5), line);
      case 'down':
        canvas.drawPath(ui.Path()..moveTo(0, -10)..lineTo(0, 10)..moveTo(-5, 4)..lineTo(0, 10)..lineTo(5, 4), line);
      case 'tri':
        canvas.drawPath(poly([-9, 0, 8, -9, 8, 9]), fill);
      case 'star':
        canvas.drawPath(star(10), fill);
      case 'star0':
        canvas.drawPath(star(10), line);
      case 'sun':
        canvas.drawPath(star(10, 12, .66), fill);
      case 'eu':
        for (var i = 0; i < 12; i++) {
          final p = Offset.fromDirection(i * math.pi / 6, 9.4);
          canvas.drawPath(star(2.3).shift(p), fill);
        }
      case 'moon':
        canvas.drawPath(
          ui.Path.combine(
            ui.PathOperation.difference,
            ui.Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 10)),
            ui.Path()..addOval(Rect.fromCircle(center: const Offset(4, 0), radius: 8)),
          ),
          fill,
        );
        canvas.drawPath(star(3.4).shift(const Offset(6, 0)), fill);
      case 'crown':
        canvas.drawPath(poly([-10, 7, -11, -5, -5, 1, 0, -8, 5, 1, 11, -5, 10, 7]), fill);
      case 'shield':
        canvas.drawPath(
          ui.Path()
            ..moveTo(-8, -9)
            ..lineTo(8, -9)
            ..lineTo(8, 1)
            ..quadraticBezierTo(7, 8, 0, 11)
            ..quadraticBezierTo(-7, 8, -8, 1)
            ..close(),
          line,
        );
        canvas.drawLine(const Offset(0, -9), const Offset(0, 11), line);
        canvas.drawLine(const Offset(-8, -1), const Offset(8, -1), line);
      case 'eagle':
        canvas.drawPath(
          poly([0, -10, 2, -7, 2, -4, 11, -9, 10, 1, 5, 4, 3, 3, 5, 10, 0, 8, -5, 10, -3, 3, -5, 4, -10, 1, -11, -9, -2, -4, -2, -7]),
          fill,
        );
      case 'leaf':
        canvas.drawPath(
          poly([0, -11, 2, -7, 5, -8, 4, -2, 7, -5, 8, -3, 11, -3, 9, 1, 10, 3, 4, 6, 4, 8, .7, 7.4, .7, 12, -.7, 12, -.7, 7.4, -4, 8, -4, 6, -10, 3, -9, 1, -11, -3, -8, -3, -7, -5, -4, -2, -5, -8, -2, -7]),
          fill,
        );
      case 'palm':
        canvas.drawPath(ui.Path()..moveTo(-1, 10)..quadraticBezierTo(2, 2, 0, -4), line);
        for (final (x, y) in const [(-10.0, -2.0), (-7.0, -9.0), (2.0, -11.0), (9.0, -7.0), (10.0, 1.0)]) {
          canvas.drawPath(ui.Path()..moveTo(0, -4)..quadraticBezierTo(x * .6, y * .6 - 6, x, y), line);
        }
      case 'globe':
        canvas.drawCircle(Offset.zero, 10, line);
        canvas.drawOval(const Rect.fromLTRB(-4.5, -10, 4.5, 10), line);
        canvas.drawLine(const Offset(-10, 0), const Offset(10, 0), line);
        canvas.drawLine(const Offset(-8.6, -5), const Offset(8.6, -5), line);
        canvas.drawLine(const Offset(-8.6, 5), const Offset(8.6, 5), line);
      case 'wreath':
        for (final m in const [-1.0, 1.0]) {
          for (var i = 0; i < 6; i++) {
            final p = Offset.fromDirection(math.pi / 2 - m * (.35 + i * .42), 9);
            canvas.save();
            canvas.translate(p.dx, p.dy);
            canvas.rotate(p.direction + m * .9);
            canvas.drawOval(const Rect.fromLTRB(-3, -1.3, 3, 1.3), fill);
            canvas.restore();
          }
        }
    }
    canvas.restore();
  }
}

class StampPainter extends CustomPainter {
  StampPainter(this.stamp, this.country, this.base);
  final EntryStamp stamp;
  final String country;
  final TextStyle base;

  @override
  void paint(Canvas canvas, Size size) => drawStamp(
    Pen(canvas, base),
    stamp,
    country,
    size.center(Offset.zero),
    math.min(size.width / 170, size.height / 130),
  );

  @override
  bool shouldRepaint(StampPainter old) => old.stamp != stamp || old.country != country;
}
