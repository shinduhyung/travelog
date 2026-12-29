import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_item_editor.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

/// Adds a ride to the trip, or changes the one at [index] of
/// `tripItems(summary, kind)`. [from] and [to] are cities or airport codes.
/// Saves by itself.
Future<void> showTripRideSheet(
  BuildContext context,
  String entryId, {
  TripItemKind? kind,
  String? from,
  String? to,
  DateTime? date,
  int? index,
}) async {
  final logs = context.read<TripLogProvider>(), messenger = ScaffoldMessenger.maybeOf(context);
  final entry = logs.entryById(entryId);
  if (entry == null) return;
  final summary = entry.summary ?? AiSummary();
  final facts = context.tripFacts(entry), stops = rideStops(entry, facts, context.tripPlaces);
  final of = kind ?? likelyRide(stops, from, to);
  final old = index == null ? null : tripItems(summary, of).elementAtOrNull(index);
  if (index != null && old == null) return;
  final item = old ??
      TripItem(of, {
        ...newTripItem(of).data,
        'origin': from,
        'destination': to,
        of.dateKey: date == null ? null : _text(date),
      });

  Future<bool> save(AiSummary Function(AiSummary) change) async {
    try {
      // The latest one: the AI or another phone may have added to it meanwhile.
      final now = logs.entryById(entryId);
      if (now == null) return false;
      await logs.updateEntrySummary(entryId, change(now.summary ?? AiSummary()));
      return true;
    } catch (e) {
      debugPrint('Ride not saved: $e');
      messenger?.showSnackBar(SnackBar(content: Text(tr('Your changes could not be saved. Please try again.'))));
      return false;
    }
  }

  final changed = await editTripItem(
    context,
    item,
    isNew: old == null,
    stops: stops,
    rides: true,
    home: entry.home,
    imports: old != null
        ? const []
        : TripAirports.of(context).onTrip(summary, facts.start, facts.end, from: from, to: to, date: date),
    onImport: (log) => save((s) => putRide(s, flightItem(log))),
  );
  if (changed == null) return;
  await save((s) => putRide(s, changed, old));
}

String _text(DateTime day) => DateTime.utc(day.year, day.month, day.day).toIso8601String().substring(0, 10);

/// [summary] with [ride] in the place of [old], or added when there is none. A
/// ride without data takes [old] out.
AiSummary putRide(AiSummary summary, TripItem ride, [TripItem? old]) {
  if (old == null) return withTripItems(summary, ride.kind, putTripItem(tripItems(summary, ride.kind), ride));
  final there = tripItems(summary, old.kind);
  // Found by what it is: its place may have moved while the sheet was open.
  final at = there.indexWhere((i) => mapEquals(i.data, old.data));
  if (ride.data.isNotEmpty && ride.kind == old.kind) {
    return withTripItems(summary, ride.kind, putTripItem(there, ride, at < 0 ? null : at));
  }
  final without = at < 0 ? summary : withTripItems(summary, old.kind, [...there]..removeAt(at));
  return ride.data.isEmpty ? without : putRide(without, ride);
}

/// Every place of the trip a ride can lead to: the stops, the days out and home.
List<TripStop> rideStops(TripLogEntry entry, TripFacts facts, PlaceIndex places) {
  TripStop place(String name, String? iso) {
    final city = places.city(name, iso?.toUpperCase());
    return TripStop(
      name: name,
      iso: iso?.toUpperCase() ?? city?.countryIsoA2.toUpperCase(),
      point: city == null ? null : LatLng(city.latitude, city.longitude),
    );
  }

  return {
    for (final home in [?entry.home, ?entry.home?.back]) home.city: place(home.city, home.iso),
    for (final d in entry.summary?.dayTrips ?? const <DayTripLog>[]) d.city: place(d.city, d.iso),
    // A trip of countries alone has no cities to go to.
    if ((entry.summary?.cities ?? const []).any((g) => g.cities.isNotEmpty))
      for (final s in facts.route) s.name: s,
  }.values.toList();
}

/// What to offer first: a train for a short way, else a flight. The traveller
/// sees it and can change it.
TripItemKind likelyRide(List<TripStop> stops, String? from, String? to) {
  TripStop? of(String? name) => stops.where((s) => s.name == name).firstOrNull;
  final a = of(from), b = of(to);
  final km = a == null || b == null ? null : kmBetween(a, b);
  return km != null && km < 500 ? TripItemKind.train : TripItemKind.flight;
}
