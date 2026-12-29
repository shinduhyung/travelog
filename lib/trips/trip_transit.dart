import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_sight_sheet.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:latlong2/latlong.dart' show Distance, LatLng, LengthUnit;
import 'package:provider/provider.dart';

DateTime? _date(String? text) => DateTime.tryParse((text ?? '').split(' ').first);

/// The cities of a trip the traveller probably only changed planes in: hardly
/// a night, and nothing seen, written or photographed there. Only those not
/// decided yet; the traveller always has the last word.
///
/// [known] are cities passed through on other trips, in small letters.
List<TripStop> transitIdeas(
  TripLogEntry entry,
  TripFacts facts, {
  Set<String> known = const {},
  String? homeIso,
  bool Function(String airport, TripStop stop)? near,
}) {
  final summary = entry.summary;
  if (summary == null || facts.stops.length < 2 || summary.cities.every((g) => g.cities.isEmpty)) return const [];
  final route = facts.route;
  final flights = [for (final l in tripLegs(summary)) if (l.kind == TripLegKind.flight) l];

  bool on(TripStop s, DateTime day) =>
      s.arrival != null && daysBetween(s.arrival!, day) >= 0 && daysBetween(day, s.departure ?? s.arrival!) >= 0;
  bool at(String written, TripStop s) =>
      ' ${plainName(written)} '.contains(' ${plainName(s.name)} ') || (near?.call(written, s) ?? false);
  bool close(DateTime? a, DateTime? b) => a == null || b == null || daysBetween(a, b).abs() <= 1;

  bool used(TripStop s) =>
      !(entry.stops[s.name] ?? const TripStopNote()).isEmpty ||
      summary.dayTrips.any((d) => d.base != null && plainName(d.base!) == plainName(s.name)) ||
      summary.landmarks.any((l) {
        final day = _date(l.visitDate);
        if (l.city != null) {
          return plainName(l.city!) == plainName(s.name) && (day == null || s.arrival == null || on(s, day));
        }
        // Seen that day, and there is no other place it could have been.
        return day != null && on(s, day) && !route.any((o) => !identical(o, s) && on(o, day));
      });

  return [
    for (final (i, s) in route.indexed)
      if (s.transit == null && (s.nights ?? 0) <= 1 && !used(s))
        if (() {
          final flown = flights.any((f) => at(f.to, s) && close(f.date, s.arrival)) &&
              flights.any((f) => at(f.from, s) && close(f.date, s.departure ?? s.arrival));
          if (flown) return true;
          if (s.nights == null) return false;
          if (known.contains(s.name.toLowerCase())) return true;
          // On the way out of the own country, or back into it.
          return s.nights == 0 &&
              (i == 0 || i == route.length - 1) &&
              homeIso != null &&
              s.iso == homeIso &&
              route.any((o) => o.iso != null && o.iso != homeIso);
        }())
          s,
  ];
}

/// Keeps whether a stop was [transit] or a visit.
Future<void> setTransit(TripLogProvider logs, PlaceIndex places, String id, TripStop stop, bool transit) async {
  final before = logs.entryById(id);
  if (before == null) return;
  var done = false;
  await editTrip(logs, id, (s) {
    final cities = [
      for (final g in s.cities)
        CitiesInCountry(countryName: g.countryName, cities: [
          for (final c in g.cities)
            () {
              final (name, iso, _) = places.stay(g.countryName, c.name);
              final from = _date(c.arrivalDate);
              final same = !done &&
                  name == stop.name &&
                  iso == stop.iso &&
                  (from == null || stop.arrival == null ? from == stop.arrival : daysBetween(from, stop.arrival!) == 0);
              if (!same) return c;
              done = true;
              return c.copyWith(transit: transit);
            }(),
        ]),
    ];
    return done ? AiSummary.fromMap({...s.toMap(), 'cities': [for (final g in cities) g.toMap()]}) : null;
  });
  // Flags picked by hand do not follow by themselves.
  final now = logs.entryById(id), flags = now?.flags, iso = stop.iso;
  if (!done || flags == null || iso == null) return;
  final there = TripFacts.of(now!, places).stops.any((s) => s.iso == iso) ||
      (now.summary?.dayTrips ?? const []).any((d) => d.iso?.toUpperCase() == iso);
  if (there == flags.contains(iso)) return;
  final next = there ? [...flags, iso] : [for (final f in flags) if (f != iso) f];
  if (next.isNotEmpty) await logs.setFlags(id, next);
}

List<Airport>? _list;
int _count = -1;
final _spots = <String, Airport>{};

extension TripTransitContext on BuildContext {
  /// Whether an airport, by its code, is the one of [stop] or close to it.
  bool Function(String airport, TripStop stop) get tripAirportNear {
    final all = read<AirportProvider>().allAirports;
    if (!identical(_list, all) || _count != all.length) {
      _list = all;
      _count = all.length;
      _spots
        ..clear()
        ..addAll({for (final a in all) a.iataCode.toUpperCase(): a});
    }
    return (code, stop) {
      final a = _spots[code.trim().toUpperCase()], b = stop.point;
      if (a == null) return false;
      if (b == null || a.latitude == 0 && a.longitude == 0) return plainName(a.city ?? '') == plainName(stop.name);
      return const Distance().as(LengthUnit.Kilometer, LatLng(a.latitude, a.longitude), b) < 60;
    };
  }

  List<TripStop> tripTransitIdeas(TripLogEntry entry, TripFacts facts) {
    // Most trips have nothing to ask about.
    if (facts.stops.length < 2 || !facts.route.any((s) => s.transit == null && (s.nights ?? 0) <= 1)) return const [];
    return transitIdeas(
      entry,
      facts,
      known: {
        for (final e in read<TripLogProvider>().entries)
          if (e.id != entry.id)
            for (final g in e.summary?.cities ?? const <CitiesInCountry>[])
              for (final c in g.cities)
                if (c.transit == true) c.name.split('|').first.trim().toLowerCase(),
      },
      homeIso: (entry.home?.iso ?? tripPlaces.country(read<CountryProvider>().homeCountryIsoA3)?.isoA2)?.toUpperCase(),
      near: tripAirportNear,
    );
  }

  Future<void> saveTransit(String id, TripStop stop, bool transit) async {
    final messenger = ScaffoldMessenger.maybeOf(this);
    try {
      await setTransit(read<TripLogProvider>(), tripPlaces, id, stop, transit);
    } catch (e) {
      debugPrint('Transit not saved: $e');
      messenger?.showSnackBar(SnackBar(content: Text(tr('Your changes could not be saved. Please try again.'))));
    }
  }
}

const transitIcon = Icons.connecting_airports_rounded;

/// Asks whether a stop was a visit or only on the way, and keeps the answer.
Future<void> showTransitSheet(BuildContext context, String entryId, TripStop stop) async {
  final now = stop.transit == true;
  final picked = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: tripSheetShape,
    builder: (sheet) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TripHandle(),
            Row(
              children: [
                TripThumb(stop: stop, size: 52),
                const SizedBox(width: 14),
                Expanded(child: Text(placeName(stop.name), style: TripText.section)),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                for (final (value, icon, label) in [
                  (false, Icons.place_rounded, 'Visited'),
                  (true, transitIcon, 'Transit'),
                ]) ...[
                  if (value) const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: value == now,
                      child: Material(
                        color: value == now ? tripInk : tripPaper,
                        borderRadius: BorderRadius.circular(20),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.of(sheet).pop(value),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
                            child: Column(
                              children: [
                                Icon(icon, size: 28, color: value == now ? Colors.white : tripInk),
                                const SizedBox(height: 8),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(tr(label),
                                      style: TripText.title.copyWith(fontSize: 16, color: value == now ? Colors.white : tripInk)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (picked != null && picked != now && context.mounted) await context.saveTransit(entryId, stop, picked);
}
