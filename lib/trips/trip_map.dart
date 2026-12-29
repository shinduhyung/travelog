import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_globe_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_pace.dart';
import 'package:jidoapp/trips/trip_pins.dart';
import 'package:jidoapp/trips/trip_pin_style.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart';

export 'package:jidoapp/trips/trip_map_style.dart' show TripTiles;

/// Longitudes that run on across the date line (Tokyo 140, Honolulu 202), so a
/// route over the Pacific is not drawn around the whole world.
List<LatLng> unwrapRoute(List<LatLng> points) {
  final result = <LatLng>[];
  for (final p in points) {
    var lon = p.longitude;
    if (result.isNotEmpty) {
      final last = result.last.longitude;
      while (lon - last > 180) {
        lon -= 360;
      }
      while (lon - last < -180) {
        lon += 360;
      }
    }
    result.add(LatLng(p.latitude, lon));
  }
  return result;
}

/// [points] moved by whole turns so that together they take the least width, on
/// the date line too. They keep their order.
List<LatLng> gatherPoints(List<LatLng> points) {
  if (points.length < 2) return points;
  final lons = [for (final p in points) wrapLongitude(p.longitude)]..sort();
  // The trip starts east of the widest empty stretch.
  var west = lons.first, widest = lons.first + 360 - lons.last;
  for (var i = 1; i < lons.length; i++) {
    if (lons[i] - lons[i - 1] > widest) {
      widest = lons[i] - lons[i - 1];
      west = lons[i];
    }
  }
  return [
    for (final p in points)
      LatLng(p.latitude, wrapLongitude(p.longitude) + (wrapLongitude(p.longitude) < west ? 360 : 0)),
  ];
}

/// [lon] within -180..180, the only centres the map accepts.
double wrapLongitude(double lon) => (lon + 180) % 360 - 180;

/// [points] moved by whole turns, all alike, so that their middle is one the map
/// accepts: it cuts a middle past the date line off there, and would rest on the
/// open Pacific instead of on Lima at 283.
List<LatLng> centredPoints(List<LatLng> points) {
  if (points.isEmpty) return points;
  final lons = [for (final p in points) p.longitude];
  final middle = (lons.reduce(math.min) + lons.reduce(math.max)) / 2, by = wrapLongitude(middle) - middle;
  return by == 0 ? points : [for (final p in points) LatLng(p.latitude, p.longitude + by)];
}

/// The leg from [a] to [b] as a gentle curve.
List<LatLng> legCurve(LatLng a, LatLng b) {
  final dx = b.longitude - a.longitude, dy = b.latitude - a.latitude;
  final length = math.sqrt(dx * dx + dy * dy);
  if (length < .01) return [a, b];
  // Bend upwards, whichever way the leg runs.
  final side = dx >= 0 ? 1 : -1;
  final cx = (a.longitude + b.longitude) / 2 - dy * .2 * side;
  final cy = ((a.latitude + b.latitude) / 2 + dx * .2 * side).clamp(-80.0, 80.0);
  return [
    for (var i = 0; i <= 24; i++)
      () {
        final t = i / 24, u = 1 - t;
        return LatLng(
          u * u * a.latitude + 2 * u * t * cy + t * t * b.latitude,
          u * u * a.longitude + 2 * u * t * cx + t * t * b.longitude,
        );
      }(),
  ];
}

/// Map of a trip: a ribbon of light with a picture at every stop.
class TripMap extends StatefulWidget {
  const TripMap({
    super.key,
    required this.stops,
    this.images = const {},
    this.rides = const [],
    this.hours = const [],
    this.ends = TripEnds.none,
    this.dots = false,
    this.interactive = false,
    this.animate = false,
    this.clock,
    this.selected,
    this.onStop,
    this.labels = true,
    this.padding = const EdgeInsets.all(44),
    this.pin = 34,
    this.credit = true,
    this.buttons,
  });

  /// Top of the buttons in the upper corners; pictures keep clear of them.
  final double? buttons;

  /// Only stops with a position; see [TripFacts.mapped].
  final List<TripStop> stops;

  /// Picture of a stop by its name, best first.
  final Map<String, List<ImageProvider>> images;

  /// What each stop was left with, when that is known.
  final List<IconData?> rides;

  /// How long each of these rides took, when that is known.
  final List<double?> hours;

  /// Where a trip that plays comes from, and goes back to.
  final TripEnds ends;

  /// Drives the playing route from outside, from 0 to 1, as for a film made of
  /// it. It must stay the same object for as long as the map lives.
  final ValueListenable<double>? clock;

  /// Lights without pictures, for a map the size of a stamp.
  final bool dots;
  final bool interactive, animate, labels, credit;
  final int? selected;
  final ValueChanged<int>? onStop;
  final EdgeInsets padding;
  final double pin;

  @override
  State<TripMap> createState() => _TripMapState();
}

class _TripMapState extends State<TripMap> with TickerProviderStateMixin {
  final _map = MapController();
  late final AnimationController _route, _move;
  late TripPace _pace;
  late List<LatLng> _points;

  /// With the places before and after the trip, while it plays.
  late List<LatLng> _all;
  late List<IconData?> _rides;

  /// East to west more than one view can hold.
  static bool _spread(List<LatLng> points) {
    if (points.isEmpty) return false;
    final lons = [for (final p in points) p.longitude];
    return lons.reduce(math.max) - lons.reduce(math.min) >= 175;
  }

  /// The first and the last place of [_all] in view now.
  (int, int) _view = (0, 0);
  bool _ready = false;

  /// Moved by hand: then it stays there when the room for it changes.
  bool _moved = false;

  /// Where the map opens. Worked out here: left to the map itself, it first
  /// loads its default place and then drops the pictures it already has.
  MapCamera? _opening;

  @override
  void initState() {
    super.initState();
    _route = AnimationController(vsync: this)..addListener(_follow);
    _move = AnimationController(vsync: this);
    TripPlayback.changes.addListener(_replay);
    _build();
    _view = _viewAt(widget.animate ? 0 : 1);
    if (widget.clock case final clock?) {
      clock.addListener(_tick);
      _tick();
    } else {
      widget.animate ? _route.forward() : _route.value = 1;
    }
  }

  void _tick() => _route.value = widget.clock!.value;

  /// The longest a route may take: where it can be used at once, less.
  void _setPace() {
    _rides = _ends.rides(widget.stops, widget.rides);
    _pace = TripPace(_ends.around(widget.stops), _rides, hours: _ends.hours(widget.stops, widget.hours), longest: widget.interactive ? 24000 : 36000, back: _ends.to != null);
    _route.duration = Duration(milliseconds: TripPlayback.ms(_pace.total));
  }

  /// Goes on from where the traveller is, at the new speed.
  void _replay() {
    final way = _pace.way(_route.value), plays = _route.isAnimating;
    _setPace();
    if (!plays) return;
    _route.value = _pace.when(way);
    _route.forward();
  }

  void _build() {
    _setPace();
    _all = unwrapRoute([for (final s in _ends.around(widget.stops)) s.point!]);
    _points = _all.sublist(_before, _before + widget.stops.length);
  }

  /// One city has no way of its own: the one there and back stays in view.
  bool get _alone => widget.stops.length == 1;
  TripEnds get _ends => widget.animate || _alone ? widget.ends : TripEnds.none;
  int get _before => _ends.from == null || widget.stops.isEmpty ? 0 : 1;

  /// Home comes into view for the way from it and back, not for the trip. What
  /// is too far apart for one view shows leg by leg.
  (int, int) _viewAt(double t) {
    bool fits(int a, int b) => !_spread(_all.sublist(a, b + 1));

    final last = _all.length - 1, first = _before, end = first + widget.stops.length - 1;
    if (last < 1) return (0, last);
    final near = _alone && [for (final p in _all) (p.longitude - _all[first].longitude).abs()].reduce(math.max) < 60;
    if (near || _alone && !widget.animate) return (0, last);
    if (t < 1) {
      final way = _pace.way(t);
      if (first > 0 && way < .55) return fits(0, end) ? (0, end) : (0, 1);
      // Opened up before the traveller leaves: the map takes longer to move
      // than a short flight home.
      final lead = 1600 * _pace.total / math.max(_route.duration?.inMilliseconds ?? 1, 1);
      if (_ends.to != null && (way > end + .001 || way > end - .001 && t * _pace.total >= _pace.lastLeave - lead)) return fits(first, last) ? (first, last) : (end, last);
      if (!fits(first, end)) {
        final leg = way.floor().clamp(first, end - 1);
        return (leg, leg + 1);
      }
    }
    return (first, end);
  }

  void _follow() {
    final view = _viewAt(_route.value);
    if (view == _view) return;
    setState(() => _view = view);
    if (!_moved && widget.selected == null) _focus(null);
  }

  List<LatLng> get _seen => _all.sublist(_view.$1, _view.$2 + 1);

  String _signature(TripMap w) => w.stops.map((s) => '${s.name}${s.point}').join() + (w.animate || w.stops.length == 1 ? '${w.ends.from?.point}${w.ends.to?.point}' : '');

  @override
  void didUpdateWidget(TripMap old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.rides, widget.rides) || !listEquals(old.hours, widget.hours) || old.ends != widget.ends) {
      _setPace();
      if (_route.isAnimating) _route.forward();
    }
    if (_signature(old) != _signature(widget)) {
      _build();
      _move.stop();
      _moved = false;
      _view = _viewAt(widget.animate ? 0 : 1);
      if (_ready && _points.isNotEmpty) _map.fitCamera(_fit());
      if (widget.animate) _route.forward(from: 0);
    } else if (old.selected != widget.selected) {
      _moved = false;
      // A chosen city must not be one the route has yet to reach.
      if (widget.selected != null) _route.value = 1;
      _focus(widget.selected);
    } else if (old.padding != widget.padding && !_moved) {
      _focus(widget.selected);
    }
  }

  @override
  void dispose() {
    TripPlayback.changes.removeListener(_replay);
    widget.clock?.removeListener(_tick);
    _route.dispose();
    _move.dispose();
    _map.dispose();
    super.dispose();
  }

  CameraFit _fit() => CameraFit.coordinates(
    coordinates: centredPoints(_spread(_seen) ? gatherPoints(_seen) : [
      if (_seen.length == 1) _seen.first,
      for (var i = 1; i < _seen.length; i++) ...legCurve(_seen[i - 1], _seen[i]),
    ]),
    padding: widget.padding,
    maxZoom: widget.animate && _alone ? 6 : 7.5,
  );

  void _focus(int? index) {
    if (!_ready || _points.isEmpty) return;
    final from = _map.camera;
    final MapCamera to;
    if (index == null || index >= _points.length) {
      to = _fit().fit(from);
    } else {
      // Centre the stop in the part of the map that nothing covers, near enough
      // to tell it apart but with the cities around it still in view.
      final zoom = math.max(from.zoom, math.min(_fit().fit(from).zoom + .5, 7.0));
      final shift = (widget.padding.bottom - widget.padding.top) / 2;
      final p = from.project(LatLng(_points[index].latitude, wrapLongitude(_points[index].longitude)), zoom);
      to = from.withPosition(
        center: from.unproject(math.Point(p.x, p.y + shift), zoom),
        zoom: zoom,
      );
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _move.stop();
      _map.move(to.center, to.zoom);
      return;
    }
    final curve = CurvedAnimation(parent: _move, curve: Curves.easeInOutSine);
    // The short way round, over the date line when that is nearer.
    final east = wrapLongitude(to.center.longitude - from.center.longitude);
    final fromY = from.project(from.center, 0).y, toY = from.project(to.center, 0).y;
    void tick() {
      final t = curve.value, zoom = from.zoom + (to.zoom - from.zoom) * t;
      // Nearing a place it slides evenly to the middle, and leaving one evenly
      // away: otherwise the map would close in on the empty sea between them.
      final done = to.zoom > from.zoom
          ? 1 - (1 - t) * math.pow(2, from.zoom - zoom)
          : t * math.pow(2, to.zoom - zoom);
      _map.move(
        LatLng(
          from.unproject(math.Point(0, fromY + (toY - fromY) * done), 0).latitude,
          wrapLongitude(from.center.longitude + east * done),
        ),
        zoom,
      );
    }

    // A longer way takes longer, so the eye can follow.
    final way = math.sqrt(math.pow(to.center.latitude - from.center.latitude, 2) + east * east) * math.pow(2, from.zoom) * 256 / 360;
    _move
      ..stop()
      ..reset()
      ..duration = Duration(milliseconds: (800 + way * .9 + (to.zoom - from.zoom).abs() * 450).clamp(800, 2000).round());
    curve.addListener(tick);
    _move.forward().whenCompleteOrCancel(() {
      curve
        ..removeListener(tick)
        ..dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_points.isEmpty) return const ColoredBox(color: tripNavy, child: _EmptySea());
    return ValueListenableBuilder(
      valueListenable: TripMapStyle.chosen,
      builder: (context, style, _) => style.globe ? _globe(style) : _flat(),
    );
  }

  Set<String> get _visited => {for (final s in widget.stops) ?s.iso?.toUpperCase()};

  Widget _globe(TripMapStyle style) {
    final n = _points.length;
    // The flat map is gone; it opens anew when it comes back.
    _move.stop();
    _ready = _moved = false;
    _opening = null;
    return TripGlobeMap(
      style: style,
      points: _points,
      around: _alone && !widget.animate || _view.$2 - _view.$1 >= n - 1 ? _seen : _points,
      visited: _visited,
      padding: widget.padding,
      interactive: widget.interactive,
      selected: widget.selected,
      closest: widget.dots ? 1.2 : 1.45,
      tour: widget.animate ? GlobeTour(time: _route, way: () => _pace.way(_route.value), all: _all, before: _before) : null,
      child: Stack(fit: StackFit.expand, children: [_pins(), if (widget.credit) _credit()]),
    );
  }

  Widget _pins() => AnimatedBuilder(
    animation: _route,
    builder: (context, _) {
      final n = _points.length, before = _before;
      // The ways from home and back are gone when the trip has been told.
      final done = _route.value >= 1 && !_alone;
      final way = _pace.way(_route.value);
      final (rests, lift) = _route.value >= 1 ? (-1, 0.0) : _pace.beat(_route.value);
      return TripPins(
        dot: widget.dots ? 13 : 24,
        buttons: widget.buttons,
        // A trip that is told shows a ride only while somebody is on it.
        playing: widget.animate,
        scale: widget.pin / 42,
        names: widget.labels && !widget.dots,
        pictures: !widget.dots,
        safe: EdgeInsets.fromLTRB(0, math.max(widget.padding.top - 62, 0), 0, math.max(widget.padding.bottom - 46, 0)),
        routes: [
          for (var i = 0; i + 1 < _all.length; i++)
            if (!done || i >= before && i + 1 < before + n) PinRoute(
              from: _all[i],
              to: _all[i + 1],
              icon: widget.dots ? null : _rides[i],
              width: widget.dots || i < before || i + 1 >= before + n ? .62 : 1,
              progress: (way - i).clamp(0.0, 1.0),
              start: n < 2 ? 0 : ((i - before) / (n - 1)).clamp(0, 1),
              end: n < 2 ? 0 : ((i + 1 - before) / (n - 1)).clamp(0, 1),
            ),
        ],
        spots: [
          for (final (i, s) in widget.stops.indexed)
            PinSpot(
              id: i,
              point: _points[i],
              name: s.name,
              note: switch (s.nights) { final int k when k > 0 => tripCount(k, '1 night', '{0} nights'), _ => null },
              weight: s.nights ?? 1,
              turn: '${i + 1}',
              images: widget.images[s.name] ?? const [],
              flag: s.iso,
              color: n == 1 ? tripAccent : routeColor(i / (n - 1)),
              selected: i == widget.selected,
              shown: way >= before + i - .001,
              lift: rests == before + i ? lift : 0,
              onTap: widget.onStop == null ? null : () => widget.onStop!(i),
            ),
        ],
      );
    },
  );

  Widget _credit() => Align(
    alignment: Alignment.bottomLeft,
    child: Padding(
      padding: EdgeInsets.fromLTRB(12, 6, 12, math.max(widget.padding.bottom - 30, 6)),
      child: const TripMapCredit(),
    ),
  );

  Widget _flat() {
    return LayoutBuilder(builder: (context, box) {
      final opening = _opening ??= _fit().fit(MapCamera(
        crs: const Epsg3857(),
        center: const LatLng(0, 0),
        zoom: 1,
        rotation: 0,
        nonRotatedSize: math.Point(math.max(box.maxWidth, 1), math.max(box.maxHeight, 1)),
        minZoom: 1,
        maxZoom: 13,
      ));
      return ColoredBox(
      color: tripNavy,
      child: FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: opening.center,
          initialZoom: opening.zoom,
          backgroundColor: tripNavy,
          minZoom: 1,
          maxZoom: 13,
          onMapReady: () => _ready = true,
          onPositionChanged: (_, byHand) {
            if (!byHand) return;
            _moved = true;
            // The fingers win over a flight that is under way.
            _move.stop();
          },
          interactionOptions: InteractionOptions(
            flags: widget.interactive
                ? InteractiveFlag.all & ~InteractiveFlag.rotate
                : InteractiveFlag.none,
          ),
        ),
        children: [
          TripTiles(visited: _visited),
          _pins(),
          if (widget.credit) _credit(),
        ],
      ),
    );
    });
  }
}

class _EmptySea extends StatelessWidget {
  const _EmptySea();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1C3C5E), tripNavy],
      ),
    ),
    child: Center(child: Icon(Icons.explore_outlined, color: Color(0x40FFFFFF), size: 72)),
  );
}
