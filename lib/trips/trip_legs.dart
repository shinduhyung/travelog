import 'package:flutter/material.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:latlong2/latlong.dart' show Distance, LengthUnit;

enum TripLegKind {
  flight(Icons.flight_rounded, 'Flight'),
  train(Icons.train_rounded, 'Train'),
  bus(Icons.directions_bus_rounded, 'Bus'),
  ferry(Icons.directions_boat_rounded, 'Ferry'),
  car(Icons.directions_car_rounded, 'Car');

  const TripLegKind(this.icon, this.label);

  final IconData icon;
  final String label;
}

class TripLeg {
  const TripLeg(this.kind, this.from, this.to, {this.date, this.details = const [], this.index = -1, this.hours});

  final TripLegKind kind;
  final String from, to;
  final DateTime? date;

  /// Company and number.
  final List<String> details;

  /// How long it took, when that is written down.
  final double? hours;

  /// Its place in `tripItems(summary, itemKind)`, for editing it.
  final int index;

  TripItemKind get itemKind => switch (kind) {
    TripLegKind.flight => TripItemKind.flight,
    TripLegKind.train => TripItemKind.train,
    TripLegKind.bus => TripItemKind.bus,
    TripLegKind.ferry => TripItemKind.ferry,
    TripLegKind.car => TripItemKind.car,
  };
}

/// "1h 45m", "29m", "2:05", "8 hours" or "Duration: 90 min" in hours.
double? hoursOf(String? text) {
  final t = (text ?? '').toLowerCase();
  double part(String unit) => double.tryParse(RegExp('(\\d+(?:\\.\\d+)?)\\s*$unit').firstMatch(t)?.group(1) ?? '') ?? 0;
  final clock = RegExp(r'(\d+):(\d\d)').firstMatch(t);
  final h = clock != null ? int.parse(clock.group(1)!) + int.parse(clock.group(2)!) / 60 : part('d(?:ay|\\b)') * 24 + part('h') + part('m') / 60;
  return h > 0 && h < 96 ? h : null;
}

/// From one time of the day to the next, past midnight if need be.
double? hoursBetween(String? from, String? to) {
  double? at(String? text) {
    final m = RegExp(r'^\s*(\d{1,2}):(\d\d)').firstMatch(text ?? '');
    return m == null ? null : int.parse(m.group(1)!) + int.parse(m.group(2)!) / 60;
  }

  final a = at(from), b = at(to);
  return a == null || b == null || a == b ? null : (b - a) % 24;
}

/// Everything the trip was travelled with, unknown ends left out.
List<TripLeg> tripLegs(AiSummary? s) {
  if (s == null) return const [];
  bool known(String? t) => t != null && t.isNotEmpty && t != 'N/A' && !t.startsWith('Unknown');
  var flight = 0;
  TripLeg? leg(int index, TripLegKind kind, String? from, String? to, String? date, double? took, List<String?> details) =>
      known(from) && known(to)
      ? TripLeg(kind, from!, to!, date: DateTime.tryParse(date ?? ''), index: index, hours: took, details: [
          for (final d in details) if (known(d)) d!,
        ])
      : null;
  return [
    for (final a in s.flights)
      for (final f in a.flights)
        ?leg(flight++, TripLegKind.flight, f.origin, f.destination, f.flightDate, hoursOf(f.duration), [a.airlineName, f.flightNumber]),
    for (final (i, t) in s.trains.indexed) ?leg(i, TripLegKind.train, t.origin, t.destination, t.date, hoursOf(t.duration) ?? hoursBetween(t.departureTime, t.arrivalTime), [t.trainCompany, t.trainNumber]),
    for (final (i, b) in s.buses.indexed) ?leg(i, TripLegKind.bus, b.origin, b.destination, b.date, hoursOf(b.duration) ?? hoursBetween(b.departureTime, b.arrivalTime), [b.busCompany]),
    for (final (i, f) in s.ferries.indexed) ?leg(i, TripLegKind.ferry, f.origin, f.destination, f.date, hoursOf(f.duration) ?? hoursBetween(f.departureTime, f.arrivalTime), [f.ferryName]),
    for (final (i, c) in s.cars.indexed) ?leg(i, TripLegKind.car, c.origin, c.destination, c.date, hoursOf(c.duration) ?? hoursBetween(c.departureTime, c.arrivalTime), [c.carType]),
  ];
}

/// The leg that brought the traveller from one stop to the next.
TripLeg? legBetween(List<TripLeg> legs, TripStop from, TripStop to) {
  bool at(String written, TripStop s) {
    final w = plainName(written), n = plainName(s.name);
    return n.isNotEmpty && ' $w '.contains(' $n ');
  }

  return legs.where((l) => at(l.from, from) && at(l.to, to)).firstOrNull;
}

double? kmBetween(TripStop a, TripStop b) => a.point == null || b.point == null
    ? null
    : const Distance().as(LengthUnit.Kilometer, a.point!, b.point!);

/// The sign of the ride from each stop to the next.
List<IconData?> tripRides(AiSummary? summary, List<TripStop> stops) {
  final legs = tripLegs(summary);
  return [for (var i = 0; i + 1 < stops.length; i++) legBetween(legs, stops[i], stops[i + 1])?.kind.icon];
}
