import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_pin_style.dart';
import 'package:jidoapp/trips/trip_sight_sheet.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

/// How a route plays: it rests at every stop, as long as the traveller stayed,
/// and every ride takes as long as it took.
class TripPace {
  /// With [back], the last way leads home: the map has to open up for it first,
  /// and the traveller is seen to arrive.
  TripPace(List<TripStop> stops, List<IconData?> rides, {List<double?> hours = const [], int longest = 36000, bool back = false}) {
    // Rides and stays are fitted in apart from each other: so ten nights always
    // take ten times as long as one, however long the ways between.
    List<int> fit(List<int> all, double share) {
      final sum = all.fold(0, (a, b) => a + b), most = longest * share;
      return sum <= most ? all : [for (final p in all) (p * most / sum).round()];
    }

    final legs = math.max(stops.length - 1, 0);
    // Without a way home the last stay is told as well.
    final rests = fit([
      for (var i = 0; i < (back || legs == 0 ? legs : legs + 1); i++) i == 0 ? math.max(restMs(stops[i].nights), 1100) : restMs(stops[i].nights),
    ], .5);
    final ways = fit([
      for (var i = 0; i < legs; i++)
        rideMs(kmBetween(stops[i], stops[i + 1]), i < rides.length ? rides[i] : null, i < hours.length ? hours[i] : null, _fastBetween(stops[i], stops[i + 1])),
    ], .5);
    if (back && legs > 0) {
      rests.last = math.max(rests.last, 2000);
      ways.last = math.max(ways.last, 1800);
    }
    _nights = [for (final s in stops) TripPlayback.byNights.value ? s.nights ?? 0 : 0];
    var at = 0;
    for (var i = 0; i < legs; i++) {
      final leave = at + rests[i];
      at = leave + ways[i];
      _legs.add((leave, at));
    }
    total = math.max(at + (legs == 0 ? 0 : back ? 1400 : math.min(rests.last, 4000)), 1);
  }

  /// When the traveller sets out on the last way.
  int get lastLeave => _legs.isEmpty ? total : _legs.last.$1;

  late final List<int> _nights;

  /// The stop the traveller rests at and how high its pin is, from 0 to 1: it
  /// rises softly and settles again, once for every night.
  (int, double) beat(double t) {
    final now = t.clamp(0.0, 1.0) * total;
    var came = 0;
    for (var i = 0; i <= _legs.length; i++) {
      final leave = i < _legs.length ? _legs[i].$1 : total;
      if (now < leave) {
        // Of a very long stay not every night: it would only tremble.
        final rest = leave - came, times = math.min(_nights[i], rest ~/ 450);
        if (now < came || times < 1) break;
        final x = ((now - came) / rest * times % 1 - .2) / .7;
        return (i, x <= 0 || x >= 1 ? 0 : math.pow(math.sin(math.pi * x), 2).toDouble());
      }
      if (i < _legs.length) came = _legs[i].$2;
    }
    return (-1, 0);
  }

  /// When each leg starts and ends.
  final _legs = <(int, int)>[];

  /// The whole way, in milliseconds, at the usual speed.
  late final int total;

  /// The same for every night; a stop without one is only touched. Or the same
  /// for every stop, if the traveller wants it so.
  static int restMs(int? nights) => TripPlayback.byNights.value ? math.max(900 * (nights ?? 1), 300) : 1300;

  /// A second for every hour on the way, whatever the distance: two hours by
  /// train take longer than one in the air. Hours that cannot be are left out.
  static int rideMs(double? km, IconData? ride, [double? hours, bool fast = false]) {
    final top = ride == TripLegKind.flight.icon || ride == null ? 1100 : ride == TripLegKind.train.icon ? 350 : 140;
    final real = hours != null && (km == null || km < 50 || km / hours < top && km / hours > 4);
    return (1000 * (real ? hours : rideHours(km, ride, fast: fast))).clamp(900, 8000).round();
  }

  /// About how long a ride takes when nobody wrote it down: by what it was, how
  /// far it went, and whether the country has [fast] trains.
  static double rideHours(double? km, IconData? ride, {bool fast = false}) {
    final way = km ?? 300;
    // Roads and rails wind, more so than the way of a plane or a ship.
    double at(double speed, double before, [double winds = 1.25]) => before + way * winds / speed;
    if (ride == TripLegKind.flight.icon) return at(850, .7, 1);
    if (ride == TripLegKind.train.icon) return fast && way > 60 ? at(200, .3) : at(70, .2);
    if (ride == TripLegKind.car.icon) return way < 60 ? at(45, .1) : at(80, .2);
    if (ride == TripLegKind.bus.icon) return way < 60 ? at(35, .2) : at(68, .4);
    if (ride == TripLegKind.ferry.icon) return at(35, .3, 1.1);
    // Nobody said how. Far away it was a flight, sooner so without fast trains.
    if (way > (fast ? 800 : 600)) return at(850, .7, 1);
    return fast && way > 100 ? at(200, .3) : at(70, .2);
  }

  /// Where trains run fast between the cities.
  static const _fast = {'JP', 'KR', 'CN', 'TW', 'FR', 'ES', 'IT', 'DE', 'BE', 'NL', 'GB', 'AT', 'CH', 'SE', 'SA', 'MA', 'TR'};
  static bool _fastBetween(TripStop a, TripStop b) => _fast.contains(a.iso?.toUpperCase()) && _fast.contains(b.iso?.toUpperCase());

  /// How far along the stops the traveller is at [t], from 0 to 1: 1.5 is
  /// halfway from the second to the third.
  double way(double t) {
    final now = t.clamp(0.0, 1.0) * total;
    for (final (i, (leave, arrive)) in _legs.indexed) {
      if (now <= leave) return i.toDouble();
      if (now < arrive) return i + Curves.easeInOutSine.transform((now - leave) / (arrive - leave));
    }
    return _legs.length.toDouble();
  }

  /// Where in the whole the traveller is that far along the stops.
  double when(double way) {
    var low = 0.0, high = 1.0;
    for (var i = 0; i < 24; i++) {
      final mid = (low + high) / 2;
      this.way(mid) < way ? low = mid : high = mid;
    }
    return high;
  }

  /// How long the page of a whole stay shows, before what there is to read.
  static int pageMs(int? nights) => !TripPlayback.byNights.value ? 4100 : (2600 + 1000 * math.max(nights ?? 1, 0)).clamp(3600, 12000).toInt();
}

/// Where the traveller comes from and goes back to. No places of the trip: only
/// the rides there and back show, and only while they are under way.
class TripEnds {
  const TripEnds({this.from, this.to, this.fromRide, this.toRide, this.fromHours, this.toHours});

  final TripStop? from, to;
  final IconData? fromRide, toRide;

  /// How long those rides took, if that is known.
  final double? fromHours, toHours;

  static const none = TripEnds();

  List<TripStop> around(List<TripStop> stops) => stops.isEmpty ? stops : [?from, ...stops, ?to];

  /// The rides, one for each way between [around].
  List<IconData?> rides(List<TripStop> stops, List<IconData?> between) => [
    if (from != null) fromRide,
    for (var i = 0; i + 1 < stops.length; i++) i < between.length ? between[i] : null,
    if (to != null) toRide,
  ];

  /// How long each of [rides] took.
  List<double?> hours(List<TripStop> stops, List<double?> between) => [
    if (from != null) fromHours,
    for (var i = 0; i + 1 < stops.length; i++) i < between.length ? between[i] : null,
    if (to != null) toHours,
  ];

  @override
  bool operator ==(Object other) =>
      other is TripEnds &&
      other.from?.point == from?.point &&
      other.to?.point == to?.point &&
      other.fromRide == fromRide &&
      other.toRide == toRide &&
      other.fromHours == fromHours &&
      other.toHours == toHours;

  @override
  int get hashCode => Object.hash(from?.point, to?.point, fromRide, toRide, fromHours, toHours);
}

/// Of a train to the airport and a flight, the flight tells more.
IconData? _main(Iterable<Object> way) {
  const first = [TripLegKind.flight, TripLegKind.ferry, TripLegKind.train, TripLegKind.bus, TripLegKind.car];
  final kinds = {for (final l in way.whereType<TripLeg>()) l.kind};
  return first.where(kinds.contains).firstOrNull?.icon;
}

/// All of [way] together; null when one of them is not known.
double? _took(Iterable<Object> way) {
  final legs = way.whereType<TripLeg>();
  if (legs.isEmpty || legs.any((l) => l.hours == null)) return null;
  return legs.fold<double>(0, (sum, l) => sum + l.hours!);
}

extension TripRidesContext on BuildContext {
  /// Where the traveller said the trip starts and ends; else what the notes
  /// say of it. The latter is only for the ride: it is no stop, and neither
  /// its flag nor its country shows.
  TripEnds tripEnds(TripLogEntry entry, TripFacts facts) {
    final home = entry.home, stops = facts.mapped, summary = entry.summary;
    if (stops.isEmpty) return TripEnds.none;
    final airports = read<AirportProvider>().allAirports;
    LatLng? airport(String? code) {
      final a = code == null ? null : airports.where((a) => a.iataCode.toUpperCase() == code.toUpperCase()).firstOrNull;
      return a == null ? null : LatLng(a.latitude, a.longitude);
    }

    TripStop? at(String name, String? iso, LatLng? point, TripStop next) {
      if (point == null || point.latitude == 0 && point.longitude == 0) return null;
      final stop = TripStop(name: name, iso: iso, point: point, arrival: DateTime(2000), departure: DateTime(2000));
      // A trip around the corner needs no way there.
      return (kmBetween(stop, next) ?? 0) < 20 ? null : stop;
    }

    LatLng? city(String name, String? iso) => switch (tripPlaces.city(name, iso)) {
      final c? => LatLng(c.latitude, c.longitude),
      null => null,
    };
    TripStop? place(TripHome? h, TripStop next) =>
        h == null ? null : at(h.city, h.iso, city(h.city, h.iso) ?? airport(h.airport), next);

    // "ICN", "ICN Incheon Airport", "Incheon (ICN)" or "Seoul".
    TripStop? written(String? text, TripStop next) {
      final name = text?.trim() ?? '';
      if (name.isEmpty || name == 'N/A' || name.startsWith('Unknown')) return null;
      return at(name, null, airport(tripAirportCode(name)) ?? city(name, null), next);
    }

    final line = tripTimeline(entry);
    final arriving = line.stays.firstOrNull?.arrivedBy ?? const <TripLeg>[];
    final from = home != null
        ? place(home.from, stops.first)
        : written(summary?.startLocation, stops.first) ?? written(arriving.firstOrNull?.from, stops.first);
    final to = home != null
        ? place(home.to, stops.last)
        : written(summary?.endLocation, stops.last) ?? written(line.leaving.lastOrNull?.to, stops.last);
    // Whoever named an airport flew from it, and nobody drives that far.
    IconData? ride(Iterable<Object> way, TripHome? h, TripStop? end, TripStop next) =>
        _main(way) ??
        (h?.airport != null || end != null && (kmBetween(end, next) ?? 0) > 900 ? TripLegKind.flight.icon : null);
    return TripEnds(
      from: from,
      to: to,
      fromRide: ride(arriving, home?.from, from, stops.first),
      toRide: ride(line.leaving, home?.to, to, stops.last),
      fromHours: _took(arriving),
      toHours: _took(line.leaving),
    );
  }

  /// How long the rides of [tripRideIcons] took, where that is written down.
  List<double?> tripRideHours(TripLogEntry entry, TripFacts facts) {
    final stops = facts.mapped, legs = tripLegs(entry.summary), stays = tripTimeline(entry).stays;
    final same = stays.length == facts.stops.length;
    return [
      for (var i = 0; i + 1 < stops.length; i++)
        switch (legBetween(legs, stops[i], stops[i + 1])) {
          final leg? => leg.hours,
          null => same ? _took(stays[facts.stops.indexOf(stops[i + 1])].arrivedBy) : null,
        },
    ];
  }

  /// What each stop on the map was left with. Knows airports by their codes.
  List<IconData?> tripRideIcons(TripLogEntry entry, TripFacts facts) {
    final stops = facts.mapped;
    if (stops.length < 2) return const [];
    final plain = tripRides(entry.summary, stops);
    final stays = tripTimeline(entry).stays;
    if (stays.length != facts.stops.length) return plain;
    return [
      for (var i = 0; i + 1 < stops.length; i++) plain[i] ?? _main(stays[facts.stops.indexOf(stops[i + 1])].arrivedBy),
    ];
  }
}
