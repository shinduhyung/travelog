// The map page of the year story: every route takes the colours of the sky
// outside the window, by the local time below the plane.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/story_art.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

const _night = Color(0xFF1A1D3A), _land = Color(0xFF2D3158), _soft = Color(0xFFB9BEE6);

/// A flight logged without a departure time.
const _unknown = Color(0xFF8A8FB5);

/// Every route of a year without a single departure time.
const _plain = [Color(0xFF8F7BF2), Color(0xFFEBC277)];

const _sky = [
  (0.0, Color(0xFF4A50C4)),
  (4.5, Color(0xFF6A58CC)),
  (6.0, Color(0xFFF0648C)),
  (7.5, Color(0xFFFF9E57)),
  (10.0, Color(0xFFFFD84D)),
  (14.0, Color(0xFFFFE98A)),
  (17.0, Color(0xFFFFC04A)),
  (18.5, Color(0xFFFF7A4F)),
  (20.0, Color(0xFFC255B4)),
  (22.0, Color(0xFF5A53C8)),
  (24.0, Color(0xFF4A50C4)),
];

/// The colour of the sky at [hour] of the day.
Color skyAt(double hour) {
  if (!hour.isFinite) return _sky.first.$2;
  var h = hour % 24;
  if (h < 0 || h >= 24) h = 0;
  final found = _sky.indexWhere((s) => s.$1 > h);
  final i = found < 1 ? 1 : (found >= _sky.length ? _sky.length - 1 : found);
  final (a, b) = (_sky[i - 1], _sky[i]);
  return Color.lerp(a.$2, b.$2, ((h - a.$1) / (b.$1 - a.$1)).clamp(0.0, 1.0))!;
}

/// The colours along [f], from take-off to landing; null without a time.
List<Color>? skyAlong(LoggedFlight f, {int steps = 24}) {
  final start = f.timing.departure;
  if (start == null || !f.timing.exact || f.from == null || f.to == null) return null;
  const deg = math.pi / 180;
  List<double> v(double lat, double lon) =>
      [math.cos(lat * deg) * math.cos(lon * deg), math.cos(lat * deg) * math.sin(lon * deg), math.sin(lat * deg)];
  final a = v(f.from!.latitude, f.from!.longitude), b = v(f.to!.latitude, f.to!.longitude);
  final w = math.acos((a[0] * b[0] + a[1] * b[1] + a[2] * b[2]).clamp(-1, 1).toDouble());
  final antipodal = (math.pi - w).abs() < .001;
  final dLon = ((f.to!.longitude - f.from!.longitude + 540) % 360) - 180;
  final hour = start.hour + start.minute / 60;
  return [
    for (var i = 0; i <= steps; i++)
      () {
        final t = i / steps;
        final p = math.sin((1 - t) * w), q = math.sin(t * w);
        final lon = w < 1e-6
            ? f.from!.longitude
            : antipodal
            ? ((f.from!.longitude + dLon * t + 540) % 360) - 180
            : math.atan2(p * a[1] + q * b[1], p * a[0] + q * b[0]) / deg;
        return skyAt(hour + f.minutes / 60 * t + lon / 15);
      }(),
  ];
}

class _Line {
  _Line(this.metric, this.path, this.paint, this.glow, this.km);
  final ui.PathMetric metric;
  final ui.Path path;
  final Paint paint, glow;
  final double km;
}

StoryPage mapPage(CardData data) {
  final s = data.stats, map = data.routes.map;
  // One line for each way between two airports, in the order first flown.
  final ways = <String, LoggedFlight>{}, times = <String, int>{};
  for (final f in data.oldestFirst) {
    if (f.route == null || f.from == null || f.to == null || f.km <= 0) continue;
    times[f.route!] = (times[f.route!] ?? 0) + f.log.times;
    // A flight with a time stands for its route before one without.
    if (!(ways[f.route!]?.timing.exact ?? false)) {
      f.timing.exact ? ways[f.route!] = f : ways.putIfAbsent(f.route!, () => f);
    }
  }
  final raw = {for (final MapEntry(:key, value: f) in ways.entries) key: map.route(f.from!, f.to!)};

  // Framed on the routes; a year of short hops still shows the land around.
  const box = Rect.fromLTWH(30, 262, 330, 380);
  Rect? all;
  for (final p in raw.values) {
    all = all?.expandToInclude(p.getBounds()) ?? p.getBounds();
  }
  final frame = all ?? Rect.zero;
  final k = math.min(math.min(box.width / math.max(frame.width, .01), box.height / math.max(frame.height, .01)), 620.0);
  final shift = box.center - frame.center * k;
  final place = (Matrix4.translationValues(shift.dx, shift.dy, 0)..scaleByDouble(k, k, 1, 1)).storage;

  final timed = ways.values.any((f) => f.timing.exact), untimed = ways.values.any((f) => !f.timing.exact);
  final many = ways.length > 40;
  final lines = <_Line>[];
  for (final MapEntry(:key, value: f) in ways.entries) {
    final flat = raw[key]!.transform(place).computeMetrics().firstOrNull;
    if (flat == null || flat.length < .5) continue;
    // There and back run side by side.
    final paired = ways.containsKey('${f.log.arrivalIata}-${f.log.departureIata}');
    final bow = paired ? math.min(7.0, flat.length * .06) : 0.0;
    final points = [
      for (var i = 0; i <= 40; i++)
        () {
          final t = flat.getTangentForOffset(flat.length * i / 40)!;
          return t.position + Offset(-t.vector.dy, t.vector.dx) * (math.sin(i / 40 * math.pi) * bow);
        }(),
    ];
    final path = ui.Path()..addPolygon(points, false);
    final colors = skyAlong(f) ?? (timed ? const [_unknown, _unknown] : _plain);
    // The sky runs along the straight line between the ends.
    final a = points.first, chord = points.last - a, long = chord.distanceSquared;
    var last = 0.0;
    final stops = [
      for (var i = 0; i < colors.length; i++)
        last = math.max(
          last,
          () {
            final d = points[(i * 40 / (colors.length - 1)).round()] - a;
            return long == 0 ? 0.0 : ((d.dx * chord.dx + d.dy * chord.dy) / long).clamp(0.0, 1.0);
          }(),
        ),
    ];
    Paint pen(double width, double alpha) => stroke(Colors.white, width)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = ui.Gradient.linear(a, points.last, [for (final c in colors) c.withValues(alpha: alpha)], stops);
    final width = many ? 1.4 : 2.4 + math.min(1.8, (times[key]! - 1) * .35);
    lines.add(_Line(path.computeMetrics().first, path, pen(width, 1), pen(width + (many ? 3 : 6), .2), f.km));
  }
  final planes = ([...lines]..sort((a, b) => b.km.compareTo(a.km))).where((l) => l.metric.length > 60).take(12).toSet();
  final ports = [for (final a in s.airports) data.ports[a.name]].nonNulls.toList();
  Offset at(int i) => map.airport(ports[i]) * k + shift;

  return StoryPage(
    _night,
    light: true,
    still: (pen) {
      final canvas = pen.canvas;
      canvas.save();
      canvas.clipRect(Offset.zero & storySize);
      final land = map.land.transform(place);
      canvas.drawPath(land, Paint()..color = _land);
      canvas.drawPath(land, stroke(_night, .7));
      canvas.restore();
      // The land fades out below the heading and above the scale.
      void fade(Rect r, List<Color> colors, List<double> stops) => canvas.drawRect(
        r,
        Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, colors, stops),
      );
      final clear = _night.withValues(alpha: 0);
      fade(const Rect.fromLTWH(0, 0, 390, 330), [_night, _night, clear], const [0, .66, 1]);
      fade(const Rect.fromLTWH(0, 610, 390, 234), [clear, _night, _night], const [0, .3, 1]);
    },
    (pen, t) {
      final canvas = pen.canvas;
      pen.rise(t, 0, () => pen.count(t, 24, 166, inUnit(s.km), 64, Colors.white, spacing: -2.4));
      final n = s.countries.length, unit = showMiles ? 'miles' : 'kilometres';
      pen.rise(t, .15, () => pen.text(28, 198, tr(n == 1 ? '$unit, 1 country' : '$unit, $n countries'), 20, color: _soft, max: 330));
      final step = math.min(.3, 2.4 / math.max(1, lines.length));
      double grown(int i) => Curves.easeInOutCubic.transform(((t - .5 - i * step) / 1.5).clamp(0, 1).toDouble());
      for (final glow in const [true, false]) {
        for (final (i, l) in lines.indexed) {
          final v = grown(i);
          if (v > 0) canvas.drawPath(v < 1 ? l.metric.extractPath(0, l.metric.length * v) : l.path, glow ? l.glow : l.paint);
        }
      }
      for (var i = 0; i < ports.length; i++) {
        canvas.drawCircle(at(i), i == 0 ? 4.6 : (many ? 2 : 3), Paint()..color = Colors.white);
      }
      for (final (i, l) in lines.indexed) {
        if (!planes.contains(l)) continue;
        final v = grown(i);
        if (v <= 0) continue;
        // On its first way with the line, then round again.
        final done = .5 + i * step + 1.5;
        final along = v < 1 ? v : ((t - done) / (4 + l.metric.length / 60)) % 1;
        final p = l.metric.getTangentForOffset(l.metric.length * along);
        if (p != null) pen.plane(p.position.dx, p.position.dy, math.atan2(p.vector.dy, p.vector.dx) * 180 / math.pi + 90, 15, Colors.white);
      }
      _labels(pen, const Rect.fromLTWH(0, 214, 390, 450), [for (var i = 0; i < math.min(14, ports.length); i++) (ports[i].iataCode, at(i))]);
      if (!timed) return;
      pen.rise(t, 1.4, () {
        const bar = Rect.fromLTWH(24, 722, 342, 12);
        pen.text(24, 706, tr('Local time below the plane'), 16, bold: true, color: Colors.white, max: 342);
        canvas.drawRRect(
          RRect.fromRectAndRadius(bar, const Radius.circular(6)),
          Paint()..shader = ui.Gradient.linear(bar.centerLeft, bar.centerRight, [for (final c in _sky) c.$2], [for (final c in _sky) c.$1 / 24]),
        );
        for (final (hour, align) in const [(0, .0), (6, .5), (12, .5), (18, .5), (24, 1.0)]) {
          pen.text(24 + hour / 24 * 342, 754, '${two(hour)}:00', 13, align: align, color: _soft, max: 80);
        }
        if (untimed) {
          canvas.drawLine(const Offset(26, 777), const Offset(42, 777), stroke(_unknown, 3)..strokeCap = StrokeCap.round);
          pen.text(50, 781.5, tr('No departure time'), 13, color: _soft, max: 316);
        }
      });
    },
  );
}

/// Airport codes beside their dots, moved aside when two would touch.
void _labels(Pen pen, Rect box, List<(String, Offset)> all) {
  final taken = <Rect>[for (final (_, p) in all) Rect.fromCircle(center: p, radius: 4)];
  for (final (code, p) in all) {
    for (final d in const [Offset(0, -16), Offset(0, 17), Offset(24, 0), Offset(-24, 0), Offset(22, -14), Offset(-22, -14), Offset(22, 15), Offset(-22, 15)]) {
      final r = Rect.fromCenter(center: p + d, width: 34, height: 17);
      if (r.left < 4 || r.right > 386 || r.top < box.top || r.bottom > box.bottom || taken.any(r.overlaps)) continue;
      taken.add(r);
      pen.canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), Paint()..color = _night.withValues(alpha: .82));
      pen.text(r.center.dx, r.center.dy + 4.4, code, 12.5, bold: true, narrow: true, align: .5, color: Colors.white, max: 32);
      break;
    }
  }
}
