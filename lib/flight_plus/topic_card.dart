// An airport, airline, aircraft or route of the log as a luggage tag to share.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/airport_page.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

class TopicShareCard extends StatelessWidget {
  const TopicShareCard({super.key, required this.topic, required this.name, this.city, this.logo, required this.data});
  final LogTopic topic;
  final String name;

  /// The airport's city; null for the other topics.
  final String? city;

  /// The airline's own logo.
  final Widget? logo;

  /// Counted from this topic's own flights only.
  final CardData data;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Container(
      width: 360,
      height: 640,
      color: Pp.desk,
      padding: const EdgeInsets.all(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _Tag(topic, name, city, logo != null, data, DefaultTextStyle.of(context).style)),
          if (logo != null) Positioned(left: 34, right: 34, top: 100, height: 72, child: Center(child: logo)),
        ],
      ),
    ),
  );
}

class _Tag extends CustomPainter {
  _Tag(this.topic, this.name, this.city, this.hasLogo, this.data, this.base);
  final LogTopic topic;
  final String name;
  final String? city;
  final bool hasLogo;
  final CardData data;
  final TextStyle base;

  @override
  void paint(Canvas canvas, Size size) {
    final s = data.stats;
    final w = size.width, h = size.height, mid = w / 2;
    final color = switch (topic) {
      LogTopic.airport => Pp.coral,
      LogTopic.airline => Pp.ink,
      LogTopic.aircraft => Pp.blue,
      LogTopic.route => Pp.green,
    };
    final shape = ui.Path()
      ..moveTo(28, 0)
      ..lineTo(w - 28, 0)
      ..lineTo(w, 30)
      ..lineTo(w, h - 12)
      ..quadraticBezierTo(w, h, w - 12, h)
      ..lineTo(12, h)
      ..quadraticBezierTo(0, h, 0, h - 12)
      ..lineTo(0, 30)
      ..close();
    canvas.drawShadow(shape, const Color(0xFF1B1440), 8, false);
    canvas.drawPath(shape, Paint()..color = Colors.white);
    canvas.save();
    canvas.clipPath(shape);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, 78), Paint()..color = color);
    canvas.restore();
    canvas.drawCircle(Offset(mid, 36), 16, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(mid, 36), 12, Paint()..color = Pp.desk);
    final pen = Pen(canvas, base);
    pen.text(24, 62, 'Travelog', 14, bold: true, color: Colors.white);
    final days = [for (final f in s.items) ?f.timing.day];
    if (days.isNotEmpty) {
      pen.text(
        w - 24,
        62,
        days.first.year == days.last.year ? '${days.first.year}' : '${days.last.year}–${days.first.year}',
        14,
        color: Colors.white,
        align: 1,
      );
    }
    switch (topic) {
      case LogTopic.airport:
        pen.text(mid, 196, name, 118, bold: true, narrow: true, align: .5, spacing: -2, max: w - 40);
        pen.text(mid, 226, city ?? '', 17, color: Pp.muted, align: .5, max: w - 40);
      case LogTopic.route:
        final ends = name.split(' ↔ ');
        pen.text(24, 180, ends.first, 62, bold: true, narrow: true, max: 112);
        pen.text(w - 24, 180, ends.last, 62, bold: true, narrow: true, align: 1, max: 112);
        pen.plane(mid, 158, 90, 34, color);
        final a = data.ports[ends.first]?.city ?? '', b = data.ports[ends.last]?.city ?? '';
        pen.text(24, 206, a, 15, color: Pp.muted, max: 126);
        pen.text(w - 24, 206, b, 15, color: Pp.muted, align: 1, max: 126);
      case LogTopic.airline:
        pen.text(mid, hasLogo ? 212 : 174, name, hasLogo ? 24 : 36, bold: true, align: .5, max: w - 40);
      case LogTopic.aircraft:
        final a = frameOf(name);
        drawCraft(canvas, a, Offset(mid, 154), math.min(128 / a.length, 170 / a.span), color);
        pen.text(mid, 236, name, 21, bold: true, align: .5, max: w - 40);
    }
    pen.line(20, 252, w - 20, 252, alpha: .35);
    for (final (i, (label, value)) in [
      (tr(topic == LogTopic.airport ? 'Visits' : 'Flights'), grouped(s.flights)),
      (tr('Time'), '${grouped(s.minutes ~/ 60)} h'),
      (tr('Distance'), distanceText(s.km)),
    ].indexed) {
      pen.field(24 + i * 88, 280, label, value, size: 18, max: i == 2 ? w - 224 : 80);
    }
    // The other ends of an airport's flights, or the routes of the rest.
    final list = topic == LogTopic.route
        ? [for (final t in s.airlines) (t.name, '', t.count)]
        : topic == LogTopic.airport
        ? [
            for (final t in s.airports)
              if (t.name != name) (t.name, data.ports[t.name]?.city ?? '', t.count),
          ]
        : [for (final t in s.routes) (t.name.replaceAll('↔', '–'), '', t.count)];
    var y = 342.0;
    for (final (first, second, count) in list.take(5)) {
      final narrow = topic != LogTopic.route;
      final used = pen.text(24, y, first, narrow ? 19 : 16, bold: true, narrow: narrow, max: 180);
      if (second.isNotEmpty) pen.text(math.max(76, 34 + used), y, second, 14.5, color: Pp.muted, max: 108);
      if (count <= 4) {
        for (var i = 0; i < count; i++) {
          pen.plane(w - 32 - i * 21, y - 6, 90, 17, color);
        }
      } else {
        pen.text(w - 24, y, '×$count', 16, bold: true, color: color, align: 1);
      }
      y += 29;
    }
    final random = math.Random(name.hashCode & 0xffff);
    var x = 24.0;
    while (x < w - 28) {
      final b = const [1.5, 1.5, 3.0, 4.5][random.nextInt(4)];
      canvas.drawRect(Rect.fromLTWH(x, h - 82, b, 58), Paint()..color = Pp.ink);
      x += b + const [2.0, 3.0, 4.4][random.nextInt(3)];
    }
  }

  @override
  bool shouldRepaint(_Tag old) => old.name != name || old.data != data || old.hasLogo != hasLogo;
}
