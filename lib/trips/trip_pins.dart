import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_globe_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_pin_marks.dart';
import 'package:jidoapp/trips/trip_pin_style.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart' show LatLng;

/// Something to show on a trip map: a place with its picture, or an airport.
class PinSpot {
  const PinSpot({
    required this.id,
    required this.point,
    required this.name,
    this.note,
    this.images = const [],
    this.flag,
    this.icon,
    this.weight = 1,
    this.turn,
    this.color = tripAccent,
    this.selected = false,
    this.shown = true,
    this.lift = 0,
    this.onTap,
    this.onLongPress,
  });

  final Object id;
  final LatLng point;
  final String name;

  /// The line under the name: how long the stay was.
  final String? note;
  final List<ImageProvider> images;

  /// The country, for when no picture loads.
  final String? flag;

  /// Airports and ends of the trip carry a sign instead of a picture.
  final IconData? icon;

  /// Nights: a long stay gets a larger picture.
  final int weight;

  /// Which city of the trip it is; more than one when it was seen again.
  final String? turn;
  final Color color;
  final bool selected, shown;

  /// How far the pin is off the ground now, from 0 to 1.
  final double lift;
  final VoidCallback? onTap, onLongPress;
}

/// How a leg is drawn.
class PinRoute {
  const PinRoute({
    required this.from,
    required this.to,
    this.icon,
    this.style = 'solid',
    this.own = false,
    this.selected = false,
    this.progress = 1,
    this.width = 1,
    this.start = 0,
    this.end = 1,
    this.color,
    this.track = false,
    this.fromName,
    this.toName,
  });

  /// [to] runs on over the date line; see unwrapRoute.
  final LatLng from, to;
  final IconData? icon;
  final String style;

  /// [style] was picked for this very leg, and wins over the look of all lines.
  final bool own;
  final bool selected;
  final double progress, width;

  /// Where on the whole trip this leg lies, for its colour.
  final double start, end;

  /// A colour picked for this leg; null takes the one of its place on the trip.
  final Color? color;

  /// Shows the part still to come as a faint line.
  final bool track;

  /// Shown at the edge of the map when that end lies beyond it.
  final String? fromName, toName;

  /// The same leg, travelled as far as [progress].
  PinRoute at(double progress) => PinRoute(
    from: from, to: to, icon: icon, style: style, own: own, selected: selected, progress: progress, width: width,
    start: start, end: end, color: color, track: track, fromName: fromName, toName: toName,
  );

  bool get moving => progress > 0 && progress < 1;
}

const _dawn = Color(0xFFFFC46B), _dusk = Color(0xFFFF3D77);

/// The trip runs from gold through coral to pink.
Color routeColor(double t) => t < .5
    ? Color.lerp(_dawn, tripAccent, t * 2)!
    : Color.lerp(tripAccent, _dusk, t * 2 - 1)!;

const _legColours = [Color(0xFFE8562F), Color(0xFF1F9A86), Color(0xFF4F6BE0), Color(0xFFC23F86), Color(0xFFD08A12)];

/// The leg in the picked look: a curve, a high arc, or the bends of a metro map.
Path routePath(Offset a, Offset b, {bool own = false}) {
  if (own) return legPath(a, b);
  switch (TripLineStyle.chosen.value) {
    case TripLineStyle.arc:
      return legPath(a, b, bend: .46);
    case TripLineStyle.metro:
      final d = b - a, x = d.dx.abs(), y = d.dy.abs(), m = math.min(x, y), rest = (math.max(x, y) - m) / 2;
      final step = x > y ? Offset(d.dx.sign * rest, 0) : Offset(0, d.dy.sign * rest);
      return Path()..addPolygon([a, a + step, b - step, b], false);
    default:
      return legPath(a, b);
  }
}

/// The leg as a curve on the screen. It bends upwards, whichever way it runs.
Path legPath(Offset a, Offset b, {double bend = .2}) {
  final d = b - a;
  final side = d.dx >= 0 ? 1.0 : -1.0;
  final mid = (a + b) / 2 + Offset(d.dy, -d.dx) * (bend * side);
  return Path()
    ..moveTo(a.dx, a.dy)
    ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
}

Offset onScreen(MapCamera camera, LatLng p) {
  final o = camera.latLngToScreenPoint(p);
  return Offset(o.x, o.y);
}

/// The copies of the world on which [points] are in view.
List<double> worldCopies(Iterable<LatLng> points) {
  final lons = points.map((p) => p.longitude);
  return [
    0,
    if (lons.any((l) => l > 180)) -360,
    if (lons.any((l) => l < -180)) 360,
  ];
}

LatLng _east(LatLng p, double lon) => lon == 0 ? p : LatLng(p.latitude, p.longitude + lon);

/// The route as a ribbon of light, and the places as pictures that hang from
/// where they are. Pictures never cover each other: what does not fit gets
/// smaller, and at last only its light stays.
class TripPins extends StatelessWidget {
  const TripPins({
    super.key,
    required this.spots,
    this.routes = const [],
    this.scale = 1,
    this.nameScale = 1,
    this.pictures = true,
    this.names = true,
    this.safe = EdgeInsets.zero,
    this.dot = 24,
    this.buttons,
    this.playing = false,
  });

  final List<PinSpot> spots;
  final List<PinRoute> routes;
  final double scale, nameScale;
  final bool pictures, names;

  /// What lies over the map at its edges.
  final EdgeInsets safe;

  /// Top of the round buttons in the corners, if there are any.
  final double? buttons;

  /// Size of the light on each place.
  final double dot;

  /// The trip is under way: a ride shows only while somebody is on it.
  final bool playing;

  /// Marks other than pictures need the pictures to be on.
  TripPinStyle get look => pictures ? TripPinStyle.chosen.value : TripPinStyle.photo;

  @override
  Widget build(BuildContext context) => _Settled(this);

  Widget _build(BuildContext context, _Seats seats) {
    final globe = GlobeCamera.maybeOf(context);
    final lines = <_Line>[], places = <_Place>[];
    final Size size;
    if (globe != null) {
      size = globe.size;
      _onGlobe(globe, lines, places);
    } else {
      final camera = MapCamera.of(context);
      size = Size(camera.nonRotatedSize.x, camera.nonRotatedSize.y);
      _onMap(camera, size, lines, places);
    }
    final look = this.look, dark = TripMapStyle.chosen.value.dark, rides = TripRideIcons.shown.value;
    final badges = <(Offset, _Line)>[
      for (final l in lines)
        if (rides && !playing && l.route.icon != null && l.route.progress >= 1 && l.metric.length > 84)
          (l.metric.getTangentForOffset(l.metric.length / 2)!.position, l),
    ];
    if (!look.hangs) _stand(places, lines, size, seats, look, [for (final b in badges) b.$1]);
    _arrange(places, lines, size, seats, look);
    final exits = [if (globe == null) for (final l in lines) ..._exits(l, size, places)];
    // The chosen place lies on top.
    places.sort((a, b) => (a.spot.selected ? 1 : 0) - (b.spot.selected ? 1 : 0));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _RoutePainter(lines, TripLineStyle.chosen.value, dark)))),
        for (final (at, line) in badges)
          if (!places.any((p) => p.spot.shown && ((p.card?.inflate(8).contains(at) ?? false) || (p.body?.inflate(9).contains(at) ?? false) || (p.word?.inflate(8).contains(at) ?? false))))
            Positioned(
              left: at.dx - 13,
              top: at.dy - 13,
              child: IgnorePointer(child: _Badge(line.route, line.metric.getTangentForOffset(line.metric.length / 2)!.vector, edge: line.tone(TripLineStyle.chosen.value, dark))),
            ),
        for (final p in places)
          if (p.stands) ...[
            if (p.body != null) _Standing(key: ValueKey((p.spot.id, p.copy, look)), place: p, look: look, dark: dark),
          ] else if (!p.merged) _Hanging(
            key: ValueKey((p.spot.id, p.copy, look)),
            place: p,
            look: look,
            fresh: seats.fresh,
            dot: dot,
            names: names,
            pictures: pictures,
            nameScale: nameScale,
          ),
        for (final (at, line, name) in exits)
          Positioned(
            left: at.dx,
            top: at.dy,
            child: FractionalTranslation(
              translation: const Offset(-.5, -.5),
              child: IgnorePointer(child: _Exit(name, rides ? line.route.icon : null, line.route.color ?? routeColor((line.route.start + line.route.end) / 2))),
            ),
          ),
        // The traveller, on the way.
        for (final l in lines)
          if (l.route.moving)
            () {
              final at = l.metric.getTangentForOffset(l.metric.length * l.route.progress)!;
              final ride = rides && l.route.icon != null, size = ride ? 34.0 : 22.0;
              // It gets on at one place and off at the next.
              final p = l.route.progress, near = (math.min(p, 1 - p) * 9).clamp(.0, 1.0);
              return Positioned(
                left: at.position.dx - size / 2,
                top: at.position.dy - size / 2,
                child: IgnorePointer(
                  child: ride
                      ? Opacity(opacity: near, child: Transform.scale(scale: .5 + near * .5, child: _Badge(l.route, at.vector, size: size, moving: true)))
                      : _Glow(size: size, color: Colors.white),
                ),
              );
            }(),
      ],
    );
  }

  void _onGlobe(GlobeCamera globe, List<_Line> lines, List<_Place> places) {
    for (final r in routes) {
      final (a, za) = globe.place(r.from);
      final (b, zb) = globe.place(r.to);
      final near = za > .3 && zb > .3 && (a - b).distance < globe.r * .3;
      final way = near ? (routePath(a, b, own: r.own), 0.0, 1.0) : globe.leg(r.from, r.to);
      if (way == null) continue;
      final metrics = way.$1.computeMetrics().toList();
      if (metrics.isEmpty) continue;
      // Only a part of the way is on this side.
      final gone = ((r.progress - way.$2) / (way.$3 - way.$2)).clamp(0.0, 1.0);
      lines.add(_Line(r.progress >= 1 ? r : r.at(gone), metrics.first, flat: near));
    }
    for (final s in spots) {
      final (at, z) = globe.place(s.point);
      if (z > .04 && (Offset.zero & globe.size).inflate(120).contains(at)) places.add(_Place(s, at, 0));
    }
  }

  void _onMap(MapCamera camera, Size size, List<_Line> lines, List<_Place> places) {
    final copies = worldCopies([
      for (final s in spots) s.point,
      for (final r in routes) ...[r.from, r.to],
    ]);
    final screen = (Offset.zero & size).inflate(400);
    for (final copy in copies) {
      for (final r in routes) {
        final a = onScreen(camera, _east(r.from, copy)), b = onScreen(camera, _east(r.to, copy));
        if (!Rect.fromPoints(a, b).inflate((a - b).distance * .3 + 1).overlaps(screen)) continue;
        final metrics = routePath(a, b, own: r.own).computeMetrics().toList();
        if (metrics.isNotEmpty) lines.add(_Line(r, metrics.first));
      }
    }
    for (final copy in copies) {
      for (final s in spots) {
        final at = onScreen(camera, _east(s.point, copy));
        if ((Offset.zero & size).inflate(120).contains(at)) places.add(_Place(s, at, copy));
      }
    }
  }

  /// Where a leg leaves the map, and for where.
  List<(Offset, _Line, String)> _exits(_Line l, Size size, List<_Place> places) {
    final m = l.metric, r = l.route;
    final view = Rect.fromLTRB(34, safe.top + 22, size.width - 34, size.height - safe.bottom - 22);
    final whole = Offset.zero & size;
    final a = m.getTangentForOffset(0)!.position, b = m.getTangentForOffset(m.length)!.position;
    if (r.progress < 1 || whole.contains(a) == whole.contains(b)) return const [];
    final leaves = whole.contains(a), name = leaves ? r.toName : r.fromName;
    if (name == null) return const [];
    // From the edge inwards, to the first spot with room for the sign.
    for (var i = 0; i <= 200; i++) {
      final at = m.getTangentForOffset(m.length * (leaves ? 1 - i / 200 : i / 200))!.position;
      if (!view.contains(at)) continue;
      final sign = Rect.fromCenter(center: at, width: 76, height: 30);
      if (places.any((p) => (p.card?.overlaps(sign) ?? false) || sign.inflate(10).contains(p.at))) return const [];
      return [(at, l, name)];
    }
    return const [];
  }

  Size _measure(PinSpot s, int tier, TripPinStyle look) {
    if (s.icon != null || !pictures) {
      return Size(_chipWidth(s, nameScale, names, pictures) * (pictures ? scale : 1), 32 * math.max(nameScale, scale));
    }
    // One night is small, a week is large.
    final stay = 1 + math.min(s.weight, 7) * .035;
    final base = switch (tier) { 0 => const Size.square(92), 1 => const Size.square(72), _ => const Size.square(44) };
    final size = base * (stay * scale * (s.selected ? 1.18 : 1));
    return switch (look) {
      TripPinStyle.arch => Size(size.width * .82, size.height * 1.06),
      TripPinStyle.stamp => Size(size.width * .86, size.height * 1.05),
      TripPinStyle.sticker => size * 1.08,
      _ => size,
    };
  }

  /// Marks that stand on their place, and their names around them.
  void _stand(List<_Place> places, List<_Line> lines, Size size, _Seats seats, TripPinStyle look, List<Offset> badges) {
    final view = Rect.fromLTRB(6 + safe.left, 6 + safe.top, size.width - 6 - safe.right, size.height - 6 - safe.bottom);
    final groups = <(LatLng, double), List<_Place>>{};
    for (final p in places) {
      if (p.spot.icon != null) continue;
      p.stands = true;
      (groups[(p.spot.point, p.copy)] ??= []).add(p);
    }
    // A city seen twice is one mark; the one that shows first carries it.
    final marks = <_Place>[];
    for (final g in groups.values) {
      final p = g.where((p) => p.spot.selected).firstOrNull ?? g.first;
      final shown = g.where((p) => p.spot.shown).toList();
      p.stay = shown.fold(0, (a, b) => a + (b.spot.note == null ? 0 : b.spot.weight));
      p.text = switch (look) {
        TripPinStyle.numbers => [for (final s in shown.isEmpty ? [p] : shown) ?s.spot.turn].join('·'),
        TripPinStyle.nights => p.stay > 0 ? '${p.stay}' : '',
        _ => '',
      };
      marks.add(p);
    }
    marks.sort((a, b) {
      if (a.spot.selected != b.spot.selected) return a.spot.selected ? -1 : 1;
      return b.spot.weight.compareTo(a.spot.weight);
    });
    final taken = <Rect>[
      if (buttons case final y?) ...[Rect.fromLTWH(0, y, 70, 54), Rect.fromLTWH(size.width - 70, y, 70, 54)],
    ];
    final s = scale.clamp(.75, 2.0);
    for (final p in marks) {
      final big = s * (p.spot.selected ? 1.2 : 1);
      Rect disc(double r, [double? width]) => Rect.fromCenter(center: p.at, width: math.max(width ?? 0, r * 2), height: r * 2);
      Rect drop(double r) => Rect.fromLTWH(p.at.dx - r, p.at.dy - r * 2 - dropTip(r * 2), r * 2, r * 2 + dropTip(r * 2));
      final sizes = switch (look) {
        TripPinStyle.round => [drop(26 * big), drop(19 * big), drop(13 * big), drop(10 * big)],
        TripPinStyle.flag => [drop(16 * big), drop(12 * big), drop(9 * big)],
        TripPinStyle.numbers => [for (final r in const [13.5, 10.5]) disc(r * big, p.text.length > 2 ? r * big * .62 * p.text.length + r : null)],
        TripPinStyle.nights => [for (final k in const [1.0, .72, .5]) disc((p.stay == 0 ? 8 : math.min(8 + 7.6 * math.sqrt(p.stay), 36)) * k * big)],
        TripPinStyle.names => [disc(5 * big)],
        _ => [disc(7 * big)],
      };
      final free = sizes.where((r) => !taken.any(r.deflate(1.5).overlaps)).firstOrNull;
      // No room at all: then only a point.
      p.body = free ?? disc(5 * s);
      p.point = free == null;
      taken.add(p.body!);
    }
    if (!names || look == TripPinStyle.round || look == TripPinStyle.dots) return;
    for (final b in badges) {
      final sign = Rect.fromCircle(center: b, radius: 15);
      if (!marks.any((p) => p.body!.inflate(9).contains(b))) taken.add(sign);
    }
    final path = [
      for (final l in lines)
        for (var d = 0.0; d <= l.metric.length; d += math.max(10, l.metric.length / 40)) l.metric.getTangentForOffset(d)!.position,
    ];
    final poster = look == TripPinStyle.names;
    for (final p in marks) {
      final id = (p.spot.id, p.copy), body = p.body!;
      if (!view.inflate(10).contains(p.at)) {
        seats.last.remove(id);
        continue;
      }
      if (seats.moving && seats.gone.contains(id) && !p.spot.selected) continue;
      final name = placeName(p.spot.name);
      p.name = poster ? name.toUpperCase() : name;
      p.wordSize = (poster ? 19 : 13) * nameScale * s.clamp(.85, 1.3) * (p.spot.selected ? 1.12 : 1);
      final room = pinWordSize(p.name, p.wordSize, poster);
      Rect at(int side) => Rect.fromCenter(
        center: switch (side) {
          0 => Offset(p.at.dx, body.bottom + room.height / 2 + 1),
          1 => Offset(p.at.dx, body.top - room.height / 2 - 1),
          2 => Offset(body.right + room.width / 2 + 2, body.center.dy),
          _ => Offset(body.left - room.width / 2 - 2, body.center.dy),
        },
        width: room.width,
        height: room.height,
      );
      final last = seats.last[id]?.side;
      bool free(Rect r) => _inside(r, view) && !taken.any(r.deflate(1).overlaps);
      int? side;
      if (seats.moving && last != null && last < 4 && free(at(last))) {
        side = last;
      } else {
        var best = double.infinity;
        for (var k = 0; k < 4; k++) {
          final r = at(k);
          if (!free(r)) continue;
          final cost = k * 1.0 + path.where(r.contains).length * 4 - (k == last ? 2 : 0);
          if (cost < best) {
            best = cost;
            side = k;
          }
        }
      }
      if (side == null) {
        if (seats.last.remove(id) != null && seats.moving) seats.gone.add(id);
        continue;
      }
      seats.last[id] = (tier: 0, side: side, reach: 0);
      p.word = at(side);
      p.lean = const [Alignment.topCenter, Alignment.bottomCenter, Alignment.centerLeft, Alignment.centerRight][side];
      taken.add(p.word!);
    }
  }

  void _arrange(List<_Place> places, List<_Line> lines, Size size, _Seats seats, TripPinStyle look) {
    // Deduplicate identical (spot.point, copy) city pins so repeat visits in a
    // round-trip share a single photo/sticker pin rather than stacking two.
    final groups = <(LatLng, double), List<_Place>>{};
    for (final p in places) {
      if (!p.stands && p.spot.icon == null) {
        (groups[(p.spot.point, p.copy)] ??= []).add(p);
      }
    }
    for (final g in groups.values) {
      if (g.length <= 1) continue;
      final rep = g.where((p) => p.spot.selected).firstOrNull ??
          g.where((p) => p.spot.shown).firstOrNull ??
          g.first;
      for (final p in g) {
        if (!identical(p, rep)) p.merged = true;
      }
    }
    if (!names && !pictures) return;
    final view = Rect.fromLTRB(
      8 + safe.left,
      8 + safe.top,
      size.width - 8 - safe.right,
      size.height - 8 - safe.bottom,
    );
    final order = [for (final p in places) if (!p.stands && !p.merged) p]..sort((a, b) {
        if (a.spot.selected != b.spot.selected) return a.spot.selected ? -1 : 1;
        if ((a.spot.icon == null) != (b.spot.icon == null)) return a.spot.icon == null ? -1 : 1;
        return b.spot.weight.compareTo(a.spot.weight);
      });
    final path = [
      for (final l in lines)
        for (var d = 0.0; d <= l.metric.length; d += math.max(16, l.metric.length / 30))
          l.metric.getTangentForOffset(d)!.position,
    ];
    final many = places.where((p) => p.spot.icon == null && !p.merged).length;
    // The buttons in the upper corners.
    final taken = <Rect>[
      if (buttons case final y?) ...[
        Rect.fromLTWH(0, y, 70, 54),
        Rect.fromLTWH(size.width - 70, y, 70, 54),
      ],
      for (final p in places) ...[?p.body, ?p.word],
    ];
    final stems = <(Offset, Offset)>[];
    bool free(Rect card, Offset at) =>
        _inside(card, view) &&
        !taken.any(card.inflate(5).overlaps) &&
        !places.any((o) => !o.merged && card.inflate(7).contains(o.at)) &&
        !stems.any((s) => _crosses(card.inflate(3), s.$1, s.$2)) &&
        !taken.any((t) => _crosses(t.inflate(3), at, card.center));
    void take(_Place p, Rect card) {
      p.card = card;
      taken.add(card);
      stems.add((p.at, card.center));
    }
    for (final p in order) {
      final id = (p.spot.id, p.copy);
      if (!p.spot.selected && !view.inflate(10).contains(p.at)) {
        seats.last.remove(id);
        continue;
      }
      if (seats.moving) {
        // While the map moves a picture keeps its side, and one that had to go
        // does not come back until the map rests.
        if (seats.gone.contains(id) && !p.spot.selected) continue;
        if (seats.last[id] case final seat?) {
          final card = _card(p.at, _measure(p.spot, seat.tier, look), seat.side, seat.reach);
          if (free(card, p.at)) {
            take(p, card);
            continue;
          }
        }
      }
      _Seat? found;
      for (var tier = many > 7 && !p.spot.selected ? 1 : 0; tier < 3 && p.card == null; tier++) {
        final box = _measure(p.spot, tier, look);
        double best = double.infinity;
        // Rather a smaller picture close by than a large one on a long thread.
        for (final reach in tier == 1 ? const [16.0, 40.0, 70.0] : const [16.0, 40.0]) {
          for (var k = 0; k < 16; k++) {
            final card = _card(p.at, box, k, reach);
            if (!free(card, p.at)) continue;
            var cost = reach * 1.1 + (math.sin(-math.pi / 2 + k * math.pi / 8) + 1) * 9;
            // Rather where it already hangs.
            if (seats.last[id] == (tier: tier, side: k, reach: reach)) cost -= 14;
            if (cost >= best) continue;
            for (final o in path) {
              if (card.inflate(3).contains(o)) cost += 26;
            }
            if (cost < best) {
              best = cost;
              p.card = card;
              found = (tier: tier, side: k, reach: reach);
            }
          }
          // A longer thread only when that keeps the route in sight.
          if (best < reach + 30) break;
        }
        if (p.spot.icon != null) break;
      }
      if (p.card case final card?) take(p, card);
      if (found != null) {
        seats.last[id] = found;
      } else if (seats.last.remove(id) != null && seats.moving) {
        seats.gone.add(id);
      }
    }
  }

  /// The place of a picture of [box] that hangs [reach] away from [at], on one
  /// of sixteen sides.
  static Rect _card(Offset at, Size box, int side, double reach) {
    final angle = -math.pi / 2 + side * math.pi / 8;
    final way = Offset(math.cos(angle), math.sin(angle));
    // From the light to the edge of the picture.
    final edge = math.min(
      way.dx.abs() < .01 ? double.infinity : box.width / 2 / way.dx.abs(),
      way.dy.abs() < .01 ? double.infinity : box.height / 2 / way.dy.abs(),
    );
    return Rect.fromCenter(center: at + way * (edge + reach), width: box.width, height: box.height);
  }

  static bool _inside(Rect r, Rect view) =>
      r.left >= view.left && r.right <= view.right && r.top >= view.top && r.bottom <= view.bottom;

  static bool _crosses(Rect r, Offset a, Offset b) {
    for (var i = 0; i <= 12; i++) {
      if (r.contains(Offset.lerp(a, b, i / 12)!)) return true;
    }
    return false;
  }
}

/// How a picture hangs: its size, side, and how far from its place.
typedef _Seat = ({int tier, int side, double reach});

/// Where the pictures hung last, so they do not jump about on a moving map.
class _Seats {
  final last = <(Object, double), _Seat>{};
  final gone = <(Object, double)>{};
  bool moving = false, fresh = true;
}

/// Rebuilds the pins with the camera, and once more when it has come to rest.
class _Settled extends StatefulWidget {
  const _Settled(this.pins);

  final TripPins pins;

  @override
  State<_Settled> createState() => _SettledState();
}

class _SettledState extends State<_Settled> {
  final _seats = _Seats();
  (LatLng, double)? _camera;
  Timer? _rest;

  static final _looks = Listenable.merge([TripPinStyle.chosen, TripLineStyle.chosen, TripRideIcons.shown, TripMapStyle.chosen]);

  @override
  void initState() {
    super.initState();
    _looks.addListener(_newLook);
    if (TripArt.stickers.isEmpty) {
      TripArt.loadStickers().then((_) {
        if (mounted) _newLook();
      });
    }
  }

  void _newLook() => setState(() {
    _seats
      ..last.clear()
      ..gone.clear();
  });

  @override
  void dispose() {
    _looks.removeListener(_newLook);
    _rest?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final globe = GlobeCamera.maybeOf(context);
    final (LatLng, double) now;
    if (globe != null) {
      now = (LatLng(globe.lat, globe.lon), globe.r);
    } else {
      final camera = MapCamera.of(context);
      now = (camera.center, camera.zoom);
    }
    if (_camera != null && _camera != now) {
      _seats.moving = true;
      _rest?.cancel();
      _rest = Timer(const Duration(milliseconds: 240), () {
        if (!mounted) return;
        setState(() {
          _seats
            ..moving = false
            ..gone.clear();
        });
      });
    }
    _camera = now;
    final pins = widget.pins._build(context, _seats);
    _seats.fresh = false;
    return pins;
  }
}

class _Place {
  _Place(this.spot, this.at, this.copy);

  final PinSpot spot;
  final Offset at;
  final double copy;
  Rect? card;

  /// For a mark that stands on its place: itself, and its name beside it.
  bool stands = false, point = false, merged = false;
  Rect? body, word;
  String text = '', name = '';
  double wordSize = 13;
  Alignment lean = Alignment.center;
  int stay = 0;
}

class _Line {
  _Line(this.route, this.metric, {this.flat = true});

  final PinRoute route;
  final ui.PathMetric metric;

  /// False for a way around the globe.
  final bool flat;

  /// The leg's own colour, else that of its look.
  Color tone(TripLineStyle look, bool dark) => route.color ?? (route.own ? _light : switch (look) {
    TripLineStyle.ribbon => _light,
    TripLineStyle.solid => tripAccent,
    TripLineStyle.colors || TripLineStyle.metro => _legColours[(route.start / math.max(route.end - route.start, .0001)).round() % _legColours.length],
    TripLineStyle.dots => dark ? const Color(0xFFFFD27A) : tripAccent,
    TripLineStyle.arrows => dark ? Colors.white : const Color(0xFFE8562F),
    TripLineStyle.arc => dark ? const Color(0xFF7FE3FF) : const Color(0xFF3157D8),
    TripLineStyle.rail => dark ? const Color(0xFFDFE6F2) : const Color(0xFF26313F),
    TripLineStyle.dashes || TripLineStyle.fine => dark ? Colors.white : const Color(0xFF22304A),
  });

  Color get _light => routeColor((route.start + route.end) / 2);
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.lines, this.look, this.dark);

  final List<_Line> lines;
  final TripLineStyle look;
  final bool dark;

  Color get _faint => dark ? const Color(0x73FFFFFF) : const Color(0x5922304A);

  @override
  void paint(Canvas canvas, Size size) {
    // Every glow first, so no leg darkens the one before it.
    for (final l in lines) {
      _draw(canvas, l, glow: true);
    }
    for (final l in lines) {
      _draw(canvas, l, glow: false);
    }
  }

  void _draw(Canvas canvas, _Line l, {required bool glow}) {
    final r = l.route, m = l.metric;
    if (glow && r.track && r.progress < 1) {
      canvas.drawPath(m.extractPath(0, m.length), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * r.width
        ..color = _faint);
    }
    final length = m.length * r.progress.clamp(0.0, 1.0);
    if (length < 1) return;
    final a = m.getTangentForOffset(0)!.position, b = m.getTangentForOffset(m.length)!.position;
    if (r.style == 'link') {
      // Between two places, by nobody knows what.
      if (glow) return;
      final dashes = Path();
      for (var d = 4.0; d < length; d += 9) {
        dashes.addPath(m.extractPath(d, math.min(d + 4, length)), Offset.zero);
      }
      canvas.drawPath(dashes, Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.8 * r.width
        ..color = dark ? const Color(0xB3FFFFFF) : const Color(0x9922304A));
      return;
    }
    if (!r.own && look != TripLineStyle.ribbon) {
      _themed(canvas, l, length, under: glow);
      return;
    }
    final from = r.color ?? routeColor(r.start), to = r.color ?? routeColor(r.end);
    final w = 3.4 * r.width * (r.selected ? 1.7 : 1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = ui.Gradient.linear(a, b, [from, to]);
    final line = switch (r.style) {
      'wavy' => _along(m, length, 4.5, 26, false),
      'spring' => _along(m, length, 5, 13, true),
      _ => m.extractPath(0, length),
    };
    if (glow) {
      canvas
        ..drawPath(line, Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w + 5
          ..color = const Color(0x66000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4))
        ..drawPath(line, paint
          ..strokeWidth = w * 2.6
          ..colorFilter = ColorFilter.mode(Colors.white.withValues(alpha: r.selected ? .95 : .6), BlendMode.modulate)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
      return;
    }
    if (r.style == 'shadow') {
      // A wide road, seen through.
      canvas
        ..drawPath(line, paint
          ..strokeWidth = w * 3
          ..colorFilter = const ColorFilter.mode(Color(0x8CFFFFFF), BlendMode.modulate))
        ..drawPath(line, Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * .4
          ..color = Colors.white);
      return;
    }
    if (r.style == 'dotted') {
      final dots = Path();
      for (var d = 0.0; d < length; d += w * 2.7) {
        dots.addPath(m.extractPath(d, math.min(d + .5, length)), Offset.zero);
      }
      canvas.drawPath(dots, paint..strokeWidth = w * 1.35);
      return;
    }
    canvas
      ..drawPath(line, paint..strokeWidth = w)
      ..drawPath(line, Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * .34
        ..color = Colors.white.withValues(alpha: r.selected ? 1 : .8));
  }

  /// A leg in the look picked for all of them. What lies [under] the lines is
  /// drawn for every leg first.
  void _themed(Canvas canvas, _Line l, double length, {required bool under}) {
    final r = l.route, m = l.metric, w = r.width * (r.selected ? 1.6 : 1), tone = l.tone(look, dark);
    final line = m.extractPath(0, length);
    void stroke(Path path, double width, Color color, {StrokeCap cap = StrokeCap.round, double blur = 0}) => canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = cap
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width * w
      ..color = color
      ..maskFilter = blur == 0 ? null : MaskFilter.blur(BlurStyle.normal, blur));
    Path pieces(double on, double off) {
      final path = Path();
      for (var d = 0.0; d < length; d += (on + off) * w) {
        path.addPath(m.extractPath(d, math.min(d + on * w, length)), Offset.zero);
      }
      return path;
    }

    switch (look) {
      case TripLineStyle.solid || TripLineStyle.colors:
        under ? stroke(line, 7, Colors.white) : stroke(line, 4.2, tone);
      case TripLineStyle.metro:
        under ? stroke(line, 8.5, Colors.white) : stroke(line, 6, tone);
      case TripLineStyle.dashes:
        if (!under) stroke(pieces(8, 8), 3.6, tone);
      case TripLineStyle.dots:
        if (!under) stroke(pieces(.4, 9.6), 5.4, tone);
      case TripLineStyle.arrows:
        if (under) return;
        final arrows = Path();
        final count = math.max(1, (m.length / (13 * w)).round() - 1);
        for (var i = 1; i <= count; i++) {
          final d = m.length * i / (count + 1);
          if (d > length) break;
          final t = m.getTangentForOffset(d)!, along = t.vector * w, across = Offset(-t.vector.dy, t.vector.dx) * w;
          final tip = t.position + along * 2.4, back = t.position - along * 3;
          arrows.addPolygon([back + across * 4.6, tip, back - across * 4.6], false);
        }
        stroke(arrows, 2.9, tone);
      case TripLineStyle.arc:
        if (under) {
          if (!l.flat) return;
          final a = m.getTangentForOffset(0)!.position, b = m.getTangentForOffset(m.length)!.position;
          final shadow = Path()
            ..moveTo(a.dx, a.dy)
            ..lineTo(a.dx + (b.dx - a.dx) * length / m.length, a.dy + (b.dy - a.dy) * length / m.length);
          stroke(shadow, 4.5, const Color(0xFF0B1A2C).withValues(alpha: dark ? .75 : .3), blur: 2.2);
        } else {
          stroke(line, 4, tone);
          stroke(line, 1.2, const Color(0xB8FFFFFF));
        }
      case TripLineStyle.rail:
        if (under) {
          stroke(line, 7.4, tone);
        } else {
          stroke(pieces(8, 8), 4.4, dark ? const Color(0xFF26313F) : Colors.white, cap: StrokeCap.butt);
        }
      case TripLineStyle.fine || TripLineStyle.ribbon:
        if (!under) stroke(line, 1.8, tone);
    }
  }

  /// The curve with waves, or loops, along it.
  static Path _along(ui.PathMetric m, double length, double height, double wave, bool loops) {
    final path = Path();
    final turns = math.max(1, (m.length / wave).round());
    for (var d = 0.0; d <= length; d += 1.5) {
      final t = m.getTangentForOffset(d)!;
      final phase = d / m.length * turns * 2 * math.pi;
      // Both ends lie on the places themselves.
      final h = height * math.min(1, math.min(d, m.length - d) / 14);
      final p = t.position +
          Offset(-t.vector.dy, t.vector.dx) * (math.sin(phase) * h) +
          (loops ? t.vector * ((math.cos(phase) - 1) * h) : Offset.zero);
      d == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  @override
  bool shouldRepaint(_RoutePainter old) => true;
}

/// What the leg was travelled with, in the middle of it.
class _Badge extends StatelessWidget {
  const _Badge(this.route, this.way, {this.size = 26, this.moving = false, this.edge});

  final PinRoute route;

  /// The direction of travel.
  final Offset way;
  final double size;
  final bool moving;
  final Color? edge;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(route.icon, size: size * .58, color: moving ? tripAccent : Colors.white);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: moving ? Colors.white : route.selected ? tripAccent : tripNavy,
        border: moving ? null : Border.all(color: edge ?? routeColor((route.start + route.end) / 2), width: 1.6),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      // A plane flies along its line; a train stays upright.
      child: route.icon == Icons.flight_rounded
          ? Transform.rotate(angle: math.atan2(way.dy, way.dx) + math.pi / 2, child: icon)
          : icon,
    );
  }
}

class _Exit extends StatelessWidget {
  const _Exit(this.name, this.icon, this.color);

  final String name;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: tripNavy,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: color, width: 1.4),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2))],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 13, color: Colors.white), const SizedBox(width: 4)],
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 86),
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: _chipStyle.copyWith(fontSize: 12)),
        ),
      ],
    ),
  );
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color.withValues(alpha: .85), color.withValues(alpha: 0)], stops: const [.25, 1]),
    ),
    child: Container(
      width: size * .46,
      height: size * .46,
      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: color == Colors.white ? tripAccent : color, width: size * .1)),
    ),
  );
}

/// The light on the place, the thread, and the picture at its end.
class _Hanging extends StatefulWidget {
  const _Hanging({
    super.key,
    required this.place,
    required this.dot,
    required this.names,
    required this.pictures,
    required this.nameScale,
    required this.fresh,
    required this.look,
  });

  final _Place place;
  final TripPinStyle look;
  final double dot;
  final bool names, pictures;
  final double nameScale;

  /// The map just opened: its pictures are there at once.
  final bool fresh;

  @override
  State<_Hanging> createState() => _HangingState();
}

class _HangingState extends State<_Hanging> {
  /// Where the picture is, seen from its place; stays while it fades away.
  Rect? _last;
  late final _opens = widget.fresh;

  @override
  Widget build(BuildContext context) {
    final place = widget.place, s = place.spot, card = place.card;
    final r = widget.dot * (s.selected ? 1.25 : 1) / 2;
    final light = Positioned(left: place.at.dx - r, top: place.at.dy - r, child: _tap(_Glow(size: r * 2, color: s.color)));
    if (card != null) _last = card.shift(-place.at);
    final last = _last;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !s.shown,
        child: AnimatedOpacity(
          opacity: s.shown ? 1 : 0,
          duration: const Duration(milliseconds: 260),
          child: last == null
              ? Stack(children: [light])
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: _opens ? 1 : 0, end: card == null ? 0 : 1),
                  duration: const Duration(milliseconds: 380),
                  onEnd: () {
                    if (mounted && widget.place.card == null) setState(() => _last = null);
                  },
                  // The picture glides to its new side when the map has moved.
                  builder: (context, seen, _) => TweenAnimationBuilder<Rect?>(
                    tween: RectTween(end: last),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeInOutCubic,
                    builder: (context, rect, _) {
                      final box = rect!.shift(place.at);
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: IgnorePointer(child: Opacity(opacity: seen, child: CustomPaint(painter: _Thread(place.at, box, inwards: widget.look != TripPinStyle.photo)))),
                          ),
                          light,
                          Positioned.fromRect(
                            rect: box,
                            child: IgnorePointer(
                              ignoring: card == null,
                              child: Opacity(
                                opacity: seen,
                                child: _lifted(s.lift, AnimatedScale(
                                  scale: s.shown ? 1 : .5,
                                  duration: const Duration(milliseconds: 420),
                                  curve: Curves.easeOutBack,
                                  child: _tap(s.icon != null || !widget.pictures
                                      ? _Chip(s, widget.nameScale, widget.names, widget.pictures)
                                      : switch (widget.look) {
                                          TripPinStyle.sticker => PinSticker(s, names: widget.names, nameScale: widget.nameScale),
                                          TripPinStyle.arch => PinArch(s, names: widget.names, nameScale: widget.nameScale),
                                          TripPinStyle.stamp => PinStamp(s, names: widget.names, nameScale: widget.nameScale),
                                          _ => PinPicture(s, names: widget.names, nameScale: widget.nameScale),
                                        }),
                                )),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ),
    );
  }

  Widget _tap(Widget child) => _pressed(widget.place.spot, child);
}

/// One night: up a little, a touch larger, and down again.
Widget _lifted(double lift, Widget child) => Transform.translate(
  offset: Offset(0, -7 * lift),
  child: Transform.scale(scale: 1 + .1 * lift, alignment: Alignment.bottomCenter, child: child),
);

Widget _pressed(PinSpot spot, Widget child) => Semantics(
  label: [placeName(spot.name), ?spot.note].join(', '),
  button: spot.onTap != null,
  excludeSemantics: true,
  child: GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: spot.onTap,
    onLongPress: spot.onLongPress,
    child: child,
  ),
);

/// A mark on the place itself, with the name beside it.
class _Standing extends StatelessWidget {
  const _Standing({super.key, required this.place, required this.look, required this.dark});

  final _Place place;
  final TripPinStyle look;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final p = place, s = p.spot, body = p.body!;
    // Small marks are as easy to hit as large ones.
    final reach = Rect.fromCenter(center: body.center, width: math.max(body.width, 40), height: math.max(body.height, 40));
    final chosen = s.selected;
    final mark = p.point
        ? PinDisc('', color: tripAccent, ink: Colors.white)
        : switch (look) {
            TripPinStyle.round || TripPinStyle.flag => PinDrop(s, flag: look == TripPinStyle.flag),
            TripPinStyle.numbers => PinDisc(p.text, color: chosen ? tripNavy : tripAccent, ink: Colors.white),
            TripPinStyle.nights => PinDisc(
              p.text,
              color: chosen ? tripAccent : dark ? const Color(0xFFFFC46B) : tripNavy,
              ink: dark && !chosen ? tripInk : Colors.white,
            ),
            TripPinStyle.names => PinDisc('', color: chosen ? tripAccent : tripInk, ink: Colors.white),
            _ => PinDisc('', color: chosen ? tripNavy : tripAccent, ink: Colors.white),
          };
    final drops = !p.point && (look == TripPinStyle.round || look == TripPinStyle.flag);
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !s.shown,
        child: AnimatedOpacity(
          opacity: s.shown ? 1 : 0,
          duration: const Duration(milliseconds: 260),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fromRect(
                rect: reach,
                child: _pressed(
                  s,
                  Center(
                    child: _lifted(s.lift, AnimatedScale(
                      scale: s.shown ? 1 : .4,
                      alignment: drops ? Alignment.bottomCenter : Alignment.center,
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutBack,
                      child: SizedBox.fromSize(size: body.size, child: mark),
                    )),
                  ),
                ),
              ),
              if (p.word case final word?)
                TweenAnimationBuilder<Rect?>(
                  tween: RectTween(end: word.shift(-p.at)),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeInOutCubic,
                  builder: (context, rect, child) => Positioned.fromRect(rect: rect!.shift(p.at), child: child!),
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: PinWord(p.name, lean: p.lean, size: p.wordSize, poster: look == TripPinStyle.names, dark: dark, selected: chosen),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thread extends CustomPainter {
  _Thread(this.at, this.card, {this.inwards = false});

  final Offset at;
  final Rect card;

  /// Runs on behind the picture, whose edge is not that of its box.
  final bool inwards;

  @override
  void paint(Canvas canvas, Size size) {
    // To the nearest point of the picture.
    final to = inwards ? card.center : Offset(
      at.dx.clamp(card.left + math.min(18, card.width / 2), card.right - math.min(18, card.width / 2)),
      at.dy.clamp(card.top + math.min(18, card.height / 2), card.bottom - math.min(18, card.height / 2)),
    );
    canvas
      ..drawLine(at, to, Paint()
        ..strokeWidth = 3.5
        ..color = const Color(0x4D000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2))
      ..drawLine(at, to, Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Thread old) => old.at != at || old.card != card || old.inwards != inwards;
}

/// A place as a small print: its picture to the edge, its name on it.
@visibleForTesting
class PinPicture extends StatelessWidget {
  const PinPicture(this.spot, {super.key, required this.names, required this.nameScale});

  final PinSpot spot;
  final bool names;
  final double nameScale;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, words = names && w > 58;
      final round = w * .2;
      return Container(
        padding: EdgeInsets.all(spot.selected ? 3 : 2.2),
        decoration: BoxDecoration(
          color: spot.selected ? tripAccent : Colors.white,
          borderRadius: BorderRadius.circular(round),
          boxShadow: const [
            BoxShadow(color: Color(0x73000000), blurRadius: 16, offset: Offset(0, 7)),
            BoxShadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(round - 2),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B5B84), tripNavy]),
                ),
              ),
              if (spot.images.isNotEmpty || spot.flag != null)
                ArtImage(spot.images, square: true, flag: spot.flag, decode: 320, fallback: const SizedBox.shrink()),
              if (words) ...[
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x00000000), Color(0xD9060E1A)],
                      stops: [0, .38, 1],
                    ),
                  ),
                ),
                PositionedDirectional(
                  start: w * .085,
                  end: w * .06,
                  bottom: w * .08,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          placeName(spot.name),
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(color: Colors.white, fontSize: w * .175 * nameScale, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -.3),
                        ),
                      ),
                      if (spot.note case final note?)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            note,
                            maxLines: 1,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(color: const Color(0xD9FFFFFF), fontSize: w * .125 * nameScale, height: 1.25, fontWeight: FontWeight.w500),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

const _chipStyle = TextStyle(color: Colors.white, fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.1);
final _widths = <String, double>{};

double _chipWidth(PinSpot s, double nameScale, bool names, bool pictures) {
  final sign = pictures && s.icon != null ? 32.0 : 14.0;
  if (!names) return 32;
  final text = placeName(s.name);
  return sign + 12 + math.min(150, _widths[text] ??= () {
    final painter = TextPainter(text: TextSpan(text: text, style: _chipStyle), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    final width = painter.width + 1;
    painter.dispose();
    return width;
  }()) * nameScale;
}

/// An airport, or a place shown by its name alone.
class _Chip extends StatelessWidget {
  const _Chip(this.spot, this.nameScale, this.names, this.pictures);

  final PinSpot spot;
  final double nameScale;
  final bool names, pictures;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: spot.selected ? tripAccent : const Color(0xE60B1A2C),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0x59FFFFFF)),
      boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 10, offset: Offset(0, 4))],
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: pictures && spot.icon != null ? 8 : 12),
          if (pictures && spot.icon != null) Icon(spot.icon, size: 16, color: Color.lerp(spot.color, Colors.white, .35)),
          if (names) ...[
            if (pictures && spot.icon != null) const SizedBox(width: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 150 * nameScale),
              child: Text(
                placeName(spot.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: TextScaler.noScaling,
                style: _chipStyle.copyWith(fontSize: 12.5 * nameScale),
              ),
            ),
          ],
          SizedBox(width: names ? 12 : 8),
        ],
      ),
    ),
  );
}
