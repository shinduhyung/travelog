// The seven pages of the flight passport, each 360 x 512, ready to be
// shared as pictures.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/passport_style.dart';
import 'package:jidoapp/flight_plus/stamps_card.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';

enum PassportCardKind {
  passport('Flight passport'),
  stamps('Entry stamps', Shelf.stamps),
  world('Distance'),
  airports('Airports', Shelf.airports),
  aircraft('Aircraft', Shelf.aircraft),
  delays('On time'),
  records('Records');

  const PassportCardKind(this.label, [this.shelf]);
  final String label;

  /// Set for pages whose contents the owner picks.
  final Shelf? shelf;
}

class CardData {
  CardData({
    required this.stats,
    required this.world,
    this.previous,
    this.holder = '',
    this.home,
    this.homeCountry,
    this.map,
    this.names = const {},
  });
  final PassportStats stats;

  /// The year before, for "more than last year"; null for all time.
  final PassportStats? previous;

  /// The flat world outline, for the replay and share cards.
  final ui.Path? world;
  final String holder;

  /// The airport the maps are drawn around.
  final Airport? home;

  /// Two-letter home country excluded from foreign entry stamps.
  final String? homeCountry;
  final HomeMap? map;

  /// Country names by two-letter code.
  final Map<String, String> names;

  String get period => stats.year?.toString() ?? tr('All-time');
  String country(String code) => names[code] ?? code;

  late final (List<(Airport, Airport)>, List<int>) lines = () {
    final count = <String, int>{};
    final ends = <String, (Airport, Airport)>{};
    for (final f in stats.items) {
      final pair = f.pair;
      if (pair == null || f.from == null || f.to == null) continue;
      count[pair] = (count[pair] ?? 0) + f.log.times;
      ends[pair] = (f.from!, f.to!);
    }
    return (ends.values.toList(), [for (final k in ends.keys) count[k]!]);
  }();

  late final HomeRoutes routes = HomeRoutes(map ?? HomeMap.empty(), lines.$1);

  late final Map<String, Airport> ports = {
    for (final f in stats.items) ...{
      if (f.from != null) f.from!.iataCode: f.from!,
      if (f.to != null) f.to!.iataCode: f.to!,
    },
  };

  /// Newest first.
  late final List<EntryStamp> stamps =
      stampsOf(stats, homeCountry: homeCountry ?? home?.country).reversed.toList();
  late final List<LoggedFlight> oldestFirst = stats.items.reversed.toList();
  late final int newest =
      stats.items.map((f) => f.year).nonNulls.firstOrNull ?? 0;

  /// Names of what a shelf holds, in the order [rule] asks for.
  List<String> shelf(Shelf shelf, PickOrder order) {
    switch (shelf) {
      case Shelf.stamps:
        final all = [...stamps];
        if (order == PickOrder.most) all.sort((a, b) => b.visits.compareTo(a.visits));
        return [for (final s in all) s.airport.country];
      case Shelf.airports || Shelf.aircraft:
        final all = [for (final t in shelf == Shelf.airports ? stats.airports : stats.aircraft) t.name];
        if (order != PickOrder.latest) return all;
        final known = all.toSet();
        return {
          for (final f in stats.items)
            if (shelf == Shelf.airports) ...[?f.log.arrivalIata, ?f.log.departureIata] else ?f.log.aircraft,
        }.where(known.contains).toList();
    }
  }

  /// What a page shows, and how many there are in all.
  ({List<String> shown, int total}) picked(Shelf kind, PickRule rule) {
    final all = shelf(kind, rule.order);
    if (rule.all) return (shown: all.take(kind.most).toList(), total: all.length);
    if (rule.order == PickOrder.mine) {
      final known = all.toSet();
      final mine = rule.mine.where(known.contains).take(kind.most).toList();
      if (mine.isNotEmpty) return (shown: mine, total: all.length);
    }
    return (shown: all.take(rule.count).toList(), total: all.length);
  }
}

class PassportCard extends StatelessWidget {
  const PassportCard({
    super.key,
    required this.kind,
    required this.data,
    this.style = const PassportStyle(),
    this.onAll,
  });
  final PassportCardKind kind;
  final CardData data;
  final PassportStyle style;

  /// Opens everything the page has no room for.
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final picked = kind.shelf == null ? null : data.picked(kind.shelf!, style.rule(kind.shelf!));
    final more = picked != null && picked.total > picked.shown.length;
    final painter = switch (kind) {
      PassportCardKind.passport => _IdPage(data, base, dateLocale(context)),
      PassportCardKind.stamps => _StampsPage(data, base, picked!.shown, more),
      PassportCardKind.world => _DistancePage(data, base),
      PassportCardKind.airports => _AirportsPage(data, base, picked!.shown, more),
      PassportCardKind.aircraft => _AircraftPage(data, base, picked!.shown, more),
      PassportCardKind.delays => _DelayPage(data, base),
      PassportCardKind.records => _RecordsPage(data, base),
    };
    final s = data.stats;
    return MediaQuery.withNoTextScaling(
      child: Semantics(
        container: true,
        label: '${tr(kind.label)}. ${data.period}. ${tr('${grouped(s.flights)} flights')}, ${distanceText(s.km)}',
        child: SizedBox.fromSize(
          size: pageSize,
          child: ClipRRect(
            borderRadius: pageShape,
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: PaperPainter(style.pattern, style.tint, data.routes, base)),
                  ),
                ),
                Positioned.fill(
                  child: RepaintBoundary(child: CustomPaint(painter: painter)),
                ),
                if (kind == PassportCardKind.passport)
                  Positioned(left: 24, top: 404, width: 312, height: 17, child: _Flags(s.countries)),
                if (more && onAll != null)
                  Positioned(
                    left: 24,
                    top: 440,
                    width: 312,
                    height: 44,
                    child: Material(
                      color: Pp.ink,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        key: ValueKey('passport-all-${kind.shelf!.name}'),
                        borderRadius: BorderRadius.circular(10),
                        onTap: onAll,
                        child: Center(
                          child: Fit(tr('See all ${picked.total}'), ppText(15.5, bold: true, color: Colors.white), align: Alignment.center),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Flags extends StatelessWidget {
  const _Flags(this.countries);
  final List<String> countries;

  @override
  Widget build(BuildContext context) {
    const most = 10;
    final shown = countries.length > most ? countries.take(most - 1) : countries;
    return FittedBox(
      alignment: Alignment.centerLeft,
      fit: BoxFit.scaleDown,
      child: Row(
      children: [
        for (final c in shown)
          Padding(padding: const EdgeInsets.only(right: 8), child: Flag(c, width: 24)),
        if (countries.length > most)
          Text('+${countries.length - most + 1}', style: ppText(14, bold: true)),
      ],
    ));
  }
}

String _times(int n) => tr(n == 1 ? '1 visit' : '$n visits');
String _flights(int n) => tr(n == 1 ? '1 flight' : '${grouped(n)} flights');

abstract class _Page extends CustomPainter {
  _Page(this.data, this.base);
  final CardData data;
  final TextStyle base;
  PassportStats get s => data.stats;

  void draw(Pen pen);

  @override
  void paint(Canvas canvas, Size size) => draw(Pen(canvas, base));

  void head(Pen pen, String title, String sub, int page) {
    pen.text(24, 40, title, 21, bold: true, max: 270);
    pen.text(24, 58, sub, 12.5, color: Pp.muted, max: 300);
    pen.text(336, 40, two(page), 15, color: Pp.muted, narrow: true, align: 1);
  }

  void empty(Pen pen, String text) {
    // Broken by hand: the painter writes single lines.
    final words = text.split(' ');
    final lines = <String>[''];
    for (final w in words) {
      final next = '${lines.last} $w'.trim();
      next.length > 28 && lines.last.isNotEmpty ? lines.add(w) : lines.last = next;
    }
    for (final (i, l) in lines.indexed) {
      pen.text(180, 250 + i * 22, l, 15.5, color: Pp.muted, align: .5, max: 312);
    }
  }

  @override
  bool shouldRepaint(_Page old) => old.data != data || old.base != base;
}

// ------------------------------------------------------------------- 01

class _IdPage extends _Page {
  _IdPage(super.data, super.base, this.locale);
  final String? locale;

  @override
  void draw(Pen pen) {
    head(pen, tr('Flight passport'), data.holder.isEmpty ? 'Travelog · ${data.period}' : '${data.holder} · ${data.period}', 1);
    data.routes.paint(
      pen.canvas,
      const Offset(112, 172),
      76,
      land: hatch(Pp.ink.withValues(alpha: .62)),
      line: (w) => stroke(Pp.ink, w),
      sea: Colors.white54,
    );
    final home = data.home;
    final first = data.oldestFirst.map((f) => f.timing.day).nonNulls.firstOrNull;
    final fields = [
      (tr('Home airport'), home == null ? '–' : '${home.iataCode} ${home.city ?? ''}'.trim()),
      (tr('First flight'), first == null ? '–' : dateFormat('d MMM y', DateFormat.yMMMd, locale).format(first)),
      (tr('Longest'), s.longest == null ? '–' : distanceText(s.longest!.km)),
      (tr('Airports'), grouped(s.airports.length)),
    ];
    for (final (i, (label, value)) in fields.indexed) {
      pen.field(222, 98 + i * 44, label, value, size: 16, max: 114);
    }
    pen.line(24, 284, 336, 284);
    final w = pen.text(24, 344, grouped(inUnit(s.km)), 50, bold: true, spacing: -1.5, max: 210);
    pen.text(24 + w + 8, 344, tr('$distanceUnit flown'), 16, color: Pp.muted, max: 304 - w);
    for (final (i, (label, value)) in [
      (tr('Flights'), grouped(s.flights)),
      (tr('In the air'), spanText(Duration(minutes: s.minutes))),
      (tr('Countries'), '${s.countries.length}'),
    ].indexed) {
      pen.field(24 + i * 108, 368, label, value, size: 18, max: 100);
    }
    drawStrip(pen, const Rect.fromLTWH(24, 440, 312, 34), data.oldestFirst, data.newest);
  }
}

// ------------------------------------------------------------------- 02

class _StampsPage extends _Page {
  _StampsPage(super.data, super.base, this.shown, this.more);
  final List<String> shown;
  final bool more;

  @override
  void draw(Pen pen) {
    final n = data.stamps.length;
    head(pen, tr('Entry stamps'), tr(n == 1 ? '1 country' : '$n countries'), 2);
    if (shown.isEmpty) return empty(pen, tr('Your first flight abroad gets the first stamp.'));
    final by = {for (final st in data.stamps) st.airport.country: st};
    const top = 74.0;
    final bottom = more ? 428.0 : 496.0;
    final count = shown.length;
    final columns = count <= 2 ? 1 : (count <= 8 ? 2 : 3);
    final rows = (count / columns).ceil();
    final w = 324 / columns, h = (bottom - top) / rows;
    final scale = math.min(1.5, math.min(w / 168, h / 118));
    for (final (i, code) in shown.indexed) {
      final row = i ~/ columns, column = i % columns;
      final last = row == rows - 1 ? count - row * columns : columns;
      final seed = stampSeed(by[code]!);
      // Set down by hand: never quite in line.
      final off = Offset((seed % 13 - 6) * .4, (column.isOdd ? 4.0 : -4.0) + (seed ~/ 13 % 9 - 4) * .5);
      final x = 180 + (column - (last - 1) / 2) * w;
      drawStamp(pen, by[code]!, data.country(code), Offset(x, top + (row + .5) * h) + off, scale);
    }
  }

  @override
  bool shouldRepaint(_StampsPage old) => super.shouldRepaint(old) || '${old.shown}' != '$shown' || old.more != more;
}

// ------------------------------------------------------------------- 03

class _DistancePage extends _Page {
  _DistancePage(super.data, super.base);

  @override
  void draw(Pen pen) {
    head(pen, tr('Distance'), tr('Each band is one flight'), 3);
    drawSpiral(pen, data, const Offset(180, 212), 136);
    final laps = s.earthLaps;
    pen.text(180, 212, laps >= 1 ? laps.toStringAsFixed(1) : '${percent(s.km, earthKm)}%', laps >= 1 ? 50 : 42,
        bold: true, align: .5, spacing: -1.5, max: 118);
    pen.text(180, 232, tr(laps >= 1 ? 'times around Earth' : 'of the way around Earth'), 12.5, color: Pp.muted, align: .5, max: 118);
    final years = <int, double>{};
    for (final f in [...s.items, ...?data.previous?.items]) {
      if (f.year case final y?) years[y] = (years[y] ?? 0) + f.km * f.log.times;
    }
    final shown = (years.keys.toList()..sort((a, b) => b.compareTo(a))).take(3).toList()..sort();
    final most = shown.fold(1.0, (m, y) => math.max(m, years[y]!));
    var y = 459.0 - shown.length * 29;
    for (final year in shown) {
      final color = Pp.year(year, data.newest);
      pen.text(24, y + 13, '$year', 16, bold: true, narrow: true, color: color);
      pen.canvas.drawRect(Rect.fromLTWH(72, y, math.max(2, years[year]! / most * 160), 17), Paint()..color = color);
      pen.text(336, y + 13, distanceText(years[year]!), 14.5, bold: true, align: 1, max: 98);
      y += 29;
    }
    pen.line(24, 466, 336, 466);
    pen.text(24, 488, distanceText(s.km), 14.5, bold: true, max: 120);
    final next = s.km ~/ earthKm + 1;
    pen.text(336, 488, tr('${distanceText(earthKm * next - s.km)} to lap $next'), 14.5, color: Pp.muted, align: 1, max: 182);
  }
}

/// Every flight end to end, winding around the Earth once per turn.
void drawSpiral(Pen pen, CardData data, Offset centre, double radius) {
  final canvas = pen.canvas;
  final laps = data.stats.km / earthKm;
  final turns = math.max(1, laps.ceil());
  const inner = 78.0;
  final step = math.min(27.0, (radius - inner) / turns);
  final width = math.max(1.0, step * .72);
  final from = turns == 1 ? radius - 24 : radius - step * turns;
  Offset at(double t) => centre + Offset(-math.sin(2 * math.pi * t), -math.cos(2 * math.pi * t)) * (from + step * t);
  ui.Path arc(double a, double b) {
    final n = math.max(2, ((b - a) * 90).ceil());
    return ui.Path()..addPolygon([for (var i = 0; i <= n; i++) at(a + (b - a) * i / n)], false);
  }

  canvas.drawPath(arc(0, turns.toDouble()), stroke(Pp.ink.withValues(alpha: .12), width));
  var t = 0.0;
  for (final f in data.oldestFirst) {
    final end = t + f.km * f.log.times / earthKm;
    final gap = math.min(.0035, (end - t) * .15);
    if (end > t) canvas.drawPath(arc(t + gap, end - gap), stroke(Pp.year(f.year, data.newest), width));
    t = end;
  }
  final p = at(t);
  canvas.drawCircle(p, math.max(9, width * .85), Paint()..color = Pp.ink);
  pen.plane(p.dx, p.dy, -(t % 1) * 360 - 90, math.max(13, width * 1.1), Colors.white);
}

// ------------------------------------------------------------------- 04

/// A luggage tag. The large one tells take-offs and landings.
void drawTag(Pen pen, Rect box, Airport? airport, String code, int count, Color color, {bool large = false}) {
  final canvas = pen.canvas;
  final w = box.width, h = box.height;
  canvas.save();
  canvas.translate(box.left, box.top);
  final cut = large ? 12.0 : 10.0;
  final shape = ui.Path()
    ..moveTo(cut, 0)
    ..lineTo(w - cut, 0)
    ..lineTo(w, cut)
    ..lineTo(w, h - 6)
    ..quadraticBezierTo(w, h, w - 6, h)
    ..lineTo(6, h)
    ..quadraticBezierTo(0, h, 0, h - 6)
    ..lineTo(0, cut)
    ..close();
  final band = large ? 30.0 : 20.0;
  canvas.drawPath(shape, Paint()..color = Colors.white);
  canvas.save();
  canvas.clipPath(shape);
  canvas.drawRect(Rect.fromLTWH(0, 0, w, band), Paint()..color = color);
  canvas.restore();
  canvas.drawPath(shape, stroke(Pp.ink.withValues(alpha: .22), 1));
  canvas.drawCircle(Offset(w / 2, band * .47), large ? 5.5 : 4, Paint()..color = const Color(0xFFF3EEF8));
  final city = airport?.city ?? '';
  void bars(double top, double height) {
    final random = math.Random(code.hashCode & 0xffff);
    var x = 12.0;
    while (x < w - 14) {
      final b = const [1.2, 1.2, 2.4, 3.6][random.nextInt(4)];
      canvas.drawRect(Rect.fromLTWH(x, top, b, height), Paint()..color = Pp.ink);
      x += b + const [1.6, 2.6, 3.4][random.nextInt(3)];
    }
  }

  if (large) {
    pen.text(w / 2, 86, code, 50, bold: true, narrow: true, align: .5, max: w - 16);
    pen.text(w / 2, 108, city, 15, color: Pp.muted, align: .5, max: w - 16);
    pen.text(w / 2, h - 74, '$count', 40, bold: true, color: color, align: .5, max: w - 16);
    pen.text(w / 2, h - 55, tr('take-offs and landings'), 12, color: Pp.muted, align: .5, max: w - 14);
    bars(h - 42, 30);
  } else {
    pen.text(w / 2, 47, code, 25, bold: true, narrow: true, align: .5, max: w - 10);
    pen.text(w / 2, 63, city, 12, color: Pp.muted, align: .5, max: w - 10);
    if (h >= 100) {
      pen.text(w / 2, 80, _times(count), 12, bold: true, color: color, align: .5, max: w - 8);
      bars(h - 16, 10);
    } else {
      pen.text(w / 2, h - 7, _times(count), 12, bold: true, color: color, align: .5, max: w - 8);
    }
  }
  canvas.restore();
}

class TagPainter extends CustomPainter {
  TagPainter(this.airport, this.code, this.count, this.color, this.base);
  final Airport? airport;
  final String code;
  final int count;
  final Color color;
  final TextStyle base;
  @override
  void paint(Canvas canvas, Size size) => drawTag(Pen(canvas, base), Offset.zero & size, airport, code, count, color);
  @override
  bool shouldRepaint(TagPainter old) => old.code != code || old.count != count;
}

Color tagColor(int i) => const [Pp.coral, Pp.blue, Pp.green, Pp.ochre, Pp.violet, Pp.ink][i % 6];

class _AirportsPage extends _Page {
  _AirportsPage(super.data, super.base, this.shown, this.more);
  final List<String> shown;
  final bool more;

  @override
  void draw(Pen pen) {
    final places = tr(s.countries.length == 1 ? '1 country' : '${s.countries.length} countries');
    head(pen, tr('Airports'), '${tr(s.airports.length == 1 ? '1 airport' : '${s.airports.length} airports')}, $places', 4);
    if (shown.isEmpty) return empty(pen, tr('Your airports appear here.'));
    final count = {for (final t in s.airports) t.name: t.count};
    final all = data.shelf(Shelf.airports, PickOrder.most);
    void tag(int i, Rect box, {bool large = false}) =>
        drawTag(pen, box, data.ports[shown[i]], shown[i], count[shown[i]] ?? 0, tagColor(all.indexOf(shown[i])), large: large);
    final n = shown.length;
    if (n == 1) return tag(0, const Rect.fromLTWH(90, 110, 180, 300), large: true);
    final low = n > 5;
    final tall = more ? (low ? 240.0 : 344.0) : (low ? 290.0 : 380.0);
    tag(0, Rect.fromLTWH(24, 82, 150, tall), large: true);
    final side = math.min(4, n - 1), rows = (side / 2).ceil();
    final each = rows == 1 ? math.min(tall, 130.0) : (tall - 12) / 2;
    for (var i = 0; i < side; i++) {
      tag(i + 1, Rect.fromLTWH(186 + i % 2 * 78, 82 + i ~/ 2 * (each + 12), 72, each.clamp(72, 130)));
    }
    for (var i = 5; i < n; i++) {
      tag(i, Rect.fromLTWH(24 + (i - 5) * 79.5, 82 + tall + 14, 72, more ? 86 : 104));
    }
  }

  @override
  bool shouldRepaint(_AirportsPage old) => super.shouldRepaint(old) || '${old.shown}' != '$shown' || old.more != more;
}

// ------------------------------------------------------------------- 05

class _AircraftPage extends _Page {
  _AircraftPage(super.data, super.base, this.shown, this.more);
  final List<String> shown;
  final bool more;

  static const _rows = <List<int>>[[], [1], [2], [1, 2], [2, 2], [2, 3], [3, 3], [2, 2, 3], [2, 3, 3]];

  @override
  void draw(Pen pen) {
    final types = s.aircraft.length;
    head(pen, tr('Aircraft'), '${tr(types == 1 ? '1 type' : '$types types')}, ${tr('drawn to the same scale')}', 5);
    if (shown.isEmpty) return empty(pen, tr('Add the aircraft of a flight to see it here.'));
    final count = {for (final t in s.aircraft) t.name: t.count};
    final all = data.shelf(Shelf.aircraft, PickOrder.most);
    final layout = _rows[math.min(shown.length, 8)];
    final rows = <List<String>>[];
    var at = 0;
    for (final n in layout) {
      rows.add(shown.sublist(at, at += n));
    }
    final bottom = more ? 432.0 : 484.0;
    const top = 76.0, label = 42.0;
    double longest(List<String> r) => r.map((n) => frameOf(n).length).reduce(math.max);
    var k = (bottom - top - label * rows.length) / rows.map(longest).fold(0.0, (a, b) => a + b);
    for (final r in rows) {
      k = math.min(k, (318 - 8.0 * (r.length - 1)) / r.map((n) => frameOf(n).span).fold(0.0, (a, b) => a + b));
    }
    k = math.min(k, 3.1);
    final used = rows.map(longest).fold(0.0, (a, b) => a + b) * k + label * rows.length;
    var y = top + (bottom - top - used) / 2;
    for (final r in rows) {
      final base = y + longest(r) * k;
      // Wide wings take more of the row.
      final spans = [for (final n in r) math.max(frameOf(n).span * k, 74.0)];
      final gap = math.max(0.0, (324 - spans.fold(0.0, (a, b) => a + b)) / (r.length + 1));
      var x = 18 + gap;
      for (final (i, name) in r.indexed) {
        final a = frameOf(name), mid = x + spans[i] / 2;
        drawCraft(pen.canvas, a, Offset(mid, base - a.length * k / 2), k, tagColor(all.indexOf(name) + (all.length > 1 ? 5 : 0)));
        pen.text(mid, base + 19, shortAircraft(name), 14.5, bold: true, align: .5, max: spans[i] + gap - 4);
        pen.text(mid, base + 34, _flights(count[name] ?? 0), 12, color: Pp.muted, align: .5, max: spans[i] + gap - 4);
        x += spans[i] + gap;
      }
      y = base + label;
    }
    if (!more) {
      final e = 24 + 20 * k;
      pen.line(24, 492, e, 492, alpha: .45);
      pen.line(24, 488, 24, 496, alpha: .45);
      pen.line(e, 488, e, 496, alpha: .45);
      pen.text(e + 8, 496, '20 m', 12, color: Pp.muted);
    }
  }

  @override
  bool shouldRepaint(_AircraftPage old) => super.shouldRepaint(old) || '${old.shown}' != '$shown' || old.more != more;
}

// ------------------------------------------------------------------- 06

class _DelayPage extends _Page {
  _DelayPage(super.data, super.base);

  @override
  void draw(Pen pen) {
    head(pen, tr('On time'), tr('${s.delayedCount} of ${s.flights} flights ran late'), 6);
    if (s.isEmpty) return empty(pen, tr('Log a flight to fill your passport.'));
    // The latest flights that fit, oldest of them first.
    final shown = data.oldestFirst.where((f) => f.route != null).toList();
    if (shown.isEmpty) return empty(pen, tr('Log a flight to fill your passport.'));
    final rows = shown.length > 14 ? shown.sublist(shown.length - 14) : shown;
    final most = math.max(120, rows.fold(0, (m, f) => math.max(m, f.delayMinutes)));
    final k = 172 / most;
    const top = 96.0;
    final end = top + rows.length * 22 - 4;
    final hours = most / 60;
    final jump = hours <= 3 ? 1 : (hours <= 8 ? 2 : (hours / 4).ceil());
    pen.text(152, top - 10, tr('Scheduled'), 12, color: Pp.muted, align: .5, max: 66);
    for (var h = jump; h <= hours; h += jump) {
      final x = 152 + h * 60 * k;
      pen.text(x, top - 10, '+${h}h', 12, color: Pp.muted, align: .5);
      for (var y = top; y < end; y += 6) {
        pen.line(x, y, x, math.min(end, y + 2), alpha: .35);
      }
    }
    pen.line(152, top, 152, end, alpha: 1, width: 1.5);
    for (final (i, f) in rows.indexed) {
      final y = top + i * 22, late = f.delayMinutes > 0;
      pen.text(24, y + 13, f.route!.replaceAll('-', '–'), 14, bold: true, narrow: true);
      if (f.timing.day case final day?) pen.text(140, y + 13, shortMonth(day), 12, color: Pp.muted, narrow: true, align: 1);
      if (late) {
        pen.canvas.drawRect(Rect.fromLTWH(152, y + 3, math.max(3, f.delayMinutes * k), 11), Paint()..color = Pp.coral);
      }
      pen.canvas.drawCircle(Offset(152, y + 8.5), 4.2, Paint()..color = late ? const Color(0xFFF6F0F4) : Pp.green);
      pen.canvas.drawCircle(Offset(152, y + 8.5), 4.2, stroke(late ? Pp.coral : Pp.green, 2));
    }
    pen.line(24, 424, 336, 424);
    final worst = s.delayed.firstOrNull;
    final airline = s.delayAirlines.firstOrNull;
    for (final (i, (label, value)) in [
      (tr('Time lost'), s.lostMinutes == 0 ? '–' : spanText(Duration(minutes: s.lostMinutes))),
      (tr('Worst delay'), worst == null ? '–' : spanText(Duration(minutes: worst.delayMinutes))),
      (tr('Most time lost with'), airline?.name ?? '–'),
    ].indexed) {
      pen.field(24 + i * 100, 450, label, value, max: i == 2 ? 112 : 92);
    }
  }
}

// ------------------------------------------------------------------- 07

class _RecordsPage extends _Page {
  _RecordsPage(super.data, super.base);

  @override
  void draw(Pen pen) {
    head(pen, tr('Records'), tr('Arcs drawn to the same scale'), 7);
    final longest = s.longest, shortest = s.shortest;
    if (longest == null) return empty(pen, tr('Log a flight to fill your passport.'));
    pen.line(24, 232, 336, 232, alpha: 1, width: 1.5);
    final seen = <String>{};
    final arcs = [
      for (final f in s.items)
        if (f.km > 0 && f.pair != null && seen.add(f.pair!)) f,
    ]..sort((a, b) => b.km.compareTo(a.km));
    void arc(LoggedFlight f, Color color, double width, double alpha) {
      final w = f.km / longest.km * 300;
      pen.canvas.drawArc(
        Rect.fromCenter(center: Offset(30 + w / 2, 232), width: w, height: w * .86),
        math.pi,
        math.pi,
        false,
        stroke(color.withValues(alpha: alpha), width),
      );
    }

    for (final f in arcs.take(60)) {
      if (f.pair != longest.pair && f.pair != shortest?.pair) arc(f, Pp.ink, 1.2, arcs.length > 20 ? .25 : .45);
    }
    if (shortest != null) arc(shortest, Pp.blue, 3, 1);
    arc(longest, Pp.coral, 3, 1);
    pen.plane(180, 232 - 129, 90, 22, Pp.coral);
    pen.canvas.drawCircle(const Offset(30, 232), 5, Paint()..color = Pp.ink);
    for (final (x, label, f, color) in [(24.0, 'Longest', longest, Pp.coral), (190.0, 'Shortest', shortest ?? longest, Pp.blue)]) {
      pen.text(x, 262, tr(label), 12, color: Pp.muted, max: 146);
      pen.text(x, 283, (f.route ?? '').replaceAll('-', '–'), 19, bold: true, color: color, max: 146);
      pen.text(x, 301, '${distanceText(f.km)} · ${spanText(Duration(minutes: f.minutes))}', 12.5, color: Pp.muted, max: 146);
    }
    pen.line(24, 318, 336, 318);
    pen.text(24, 343, tr('Departure times'), 15, bold: true, max: 312);
    const centre = Offset(100, 424), r = 54.0;
    // Noon is at the top and midnight at the bottom.
    Offset at(double hour, double q) => centre + Offset.fromDirection(hour / 24 * 2 * math.pi + math.pi / 2, q);
    pen.canvas.drawCircle(centre, r, Paint()..color = Colors.white70);
    pen.canvas.drawArc(Rect.fromCircle(center: centre, radius: r), 0, math.pi, true, Paint()..color = Pp.ink.withValues(alpha: .14));
    pen.canvas.drawCircle(centre, r, stroke(Pp.ink, 1.5));
    for (var h = 0; h < 24; h++) {
      pen.canvas.drawLine(at(h.toDouble(), r), at(h.toDouble(), r - (h % 6 == 0 ? 9 : 5)), stroke(Pp.ink, 1));
    }
    final parts = List.filled(4, 0);
    final timed = [for (final f in s.items) if (f.timing.exact) f];
    for (final f in timed) {
      final t = f.timing.departureLocal!;
      pen.canvas.drawLine(
        centre,
        at(t.hour + t.minute / 60, r - 17),
        stroke(Pp.coral.withValues(alpha: timed.length > 30 ? .4 : 1), timed.length > 30 ? 1.4 : 2.4)..strokeCap = StrokeCap.round,
      );
      parts[t.hour >= 22 || t.hour < 5 ? 3 : (t.hour < 12 ? 0 : (t.hour < 17 ? 1 : 2))] += f.log.times;
    }
    pen.canvas.drawCircle(centre, 4, Paint()..color = Pp.coral);
    pen.text(100, 365, tr('noon'), 12, color: Pp.muted, align: .5, max: 100);
    pen.text(100, 493, tr('midnight'), 12, color: Pp.muted, align: .5, max: 100);
    void row(double y, String label, int value) {
      pen.text(194, y, label, 14, max: 112);
      pen.text(336, y, '$value', 16, bold: true, align: 1);
    }

    for (final (i, label) in const ['Morning', 'Afternoon', 'Evening', 'Night'].indexed) {
      row(368.0 + i * 22, tr(label), parts[i]);
    }
    pen.line(194, 443, 336, 443);
    row(464, tr('Landed next day'), s.redEyes);
    row(486, tr('Equator crossings'), s.equatorCrossings);
  }
}
