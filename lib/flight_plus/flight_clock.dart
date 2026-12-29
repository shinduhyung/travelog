// Turns the local clock times written in a flight log into real moments.

import 'dart:math' as math;

import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:lat_lng_to_timezone/lat_lng_to_timezone.dart' as zones;
import 'package:latlong2/latlong.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

final _locations = <String, tz.Location?>{};

/// The time zone an airport keeps, or null when it cannot be told.
tz.Location? zoneOf(Airport? airport) {
  if (airport == null) return null;
  return _locations.putIfAbsent(airport.iataCode, () {
    if (!tz.timeZoneDatabase.isInitialized) tzdata.initializeTimeZones();
    try {
      return tz.getLocation(
        zones.latLngToTimezoneString(airport.latitude, airport.longitude),
      );
    } catch (_) {
      return null;
    }
  });
}

/// Offset from UTC at [moment]; sun time when the zone is unknown.
Duration offsetAt(Airport? airport, DateTime moment) {
  final zone = zoneOf(airport);
  if (zone != null) return tz.TZDateTime.from(moment, zone).timeZoneOffset;
  return Duration(hours: ((airport?.longitude ?? 0) / 15).round());
}

/// [moment] as the wall clock at [airport] shows it. The result is a UTC
/// DateTime whose fields are the local ones, so formatting never shifts it.
DateTime wallClock(Airport? airport, DateTime moment) =>
    moment.toUtc().add(offsetAt(airport, moment));

/// The moment a wall clock at [airport] shows [local].
DateTime _momentOf(Airport? airport, DateTime local) {
  final zone = zoneOf(airport);
  if (zone != null) {
    return tz.TZDateTime(
      zone,
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
    ).toUtc();
  }
  return DateTime.utc(
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute,
  ).subtract(offsetAt(airport, local));
}

// The same formula as FlightTotals, so both show one figure. Vincenty, the
// default, throws for nearly antipodal airports.
double kilometresBetween(Airport a, Airport b) =>
    const Distance(calculator: Haversine()).as(
  LengthUnit.Kilometer,
  LatLng(a.latitude, a.longitude),
  LatLng(b.latitude, b.longitude),
);

/// Block time an airliner needs for a distance.
Duration estimatedDuration(double kilometres) =>
    Duration(minutes: 35 + (kilometres / 850 * 60).round());

({int hour, int minute})? parseClock(String? text) {
  final m = RegExp(r'^\s*(\d{1,2}):(\d{2})').firstMatch(text ?? '');
  if (m == null) return null;
  final hour = int.parse(m.group(1)!), minute = int.parse(m.group(2)!);
  return hour > 23 || minute > 59 ? null : (hour: hour, minute: minute);
}

enum FlightPhase { planned, today, boarding, airborne, landed, cancelled }

/// When a logged flight leaves and lands.
class FlightTiming {
  const FlightTiming._({
    required this.from,
    required this.to,
    required this.day,
    required this.departure,
    required this.arrival,
    required this.delay,
    required this.exact,
    required this.arrivalEstimated,
    required this.cancelled,
  });

  final Airport? from, to;

  /// The calendar day of departure, null when the log has no date.
  final DateTime? day;

  /// Scheduled moments in UTC; null when the log has no usable date.
  final DateTime? departure, arrival;
  final Duration delay;

  /// The log has a departure time. Otherwise noon stands in for it.
  final bool exact;
  final bool arrivalEstimated;
  final bool cancelled;

  static FlightTiming of(FlightLog log, Map<String, Airport> airports) {
    final from = airports[log.departureIata];
    final to = airports[log.arrivalIata];
    final day = DateTime.tryParse(log.date);
    final delay = Duration(minutes: FlightTotals.minutesOf(log.delay));
    if (day == null) {
      return FlightTiming._(
        from: from,
        to: to,
        day: null,
        departure: null,
        arrival: null,
        delay: delay,
        exact: false,
        arrivalEstimated: true,
        cancelled: log.isCanceled,
      );
    }
    final clock = parseClock(log.scheduledDepartureTime);
    final depZoneAirport = from ?? to;
    final arrZoneAirport = to ?? from;
    final departure = _momentOf(
      depZoneAirport,
      DateTime(day.year, day.month, day.day, clock?.hour ?? 12,
          clock?.minute ?? 0),
    );

    final logged = FlightTotals.minutesOf(log.duration);
    final distance = from != null && to != null
        ? kilometresBetween(from, to)
        : null;
    final expected = logged > 0
        ? Duration(minutes: logged)
        : estimatedDuration(distance ?? 1500);
    var arrival = departure.add(expected);
    final landing = parseClock(log.scheduledArrivalTime);
    var estimated = logged == 0;
    if (landing != null && clock != null && arrZoneAirport != null) {
      // The log has a clock time only. The right day is the one that brings
      // the flight closest to the time it should take.
      final around = wallClock(arrZoneAirport, arrival);
      DateTime? best;
      for (var shift = -1; shift <= 1; shift++) {
        final candidate = _momentOf(
          arrZoneAirport,
          DateTime(around.year, around.month, around.day + shift,
              landing.hour, landing.minute),
        );
        if (!candidate.isAfter(departure)) continue;
        if (best == null ||
            candidate.difference(arrival).abs() <
                best.difference(arrival).abs()) {
          best = candidate;
        }
      }
      if (best != null) {
        arrival = best;
        estimated = false;
      }
    }
    return FlightTiming._(
      from: from,
      to: to,
      day: DateTime(day.year, day.month, day.day),
      departure: departure,
      arrival: arrival,
      delay: delay,
      exact: clock != null,
      arrivalEstimated: estimated,
      cancelled: log.isCanceled,
    );
  }

  DateTime? get actualDeparture => departure?.add(delay);
  DateTime? get actualArrival => arrival?.add(delay);
  Duration? get duration =>
      departure == null ? null : arrival!.difference(departure!);

  DateTime? get departureLocal =>
      departure == null ? null : wallClock(from ?? to, departure!);
  DateTime? get arrivalLocal =>
      arrival == null ? null : wallClock(to ?? from, arrival!);

  /// Calendar days between leaving and landing: 1 is "+1", -1 a day gained.
  int get dayShift {
    final a = departureLocal, b = arrivalLocal;
    if (a == null || b == null) return 0;
    return DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;
  }

  /// How far the clock moves at the destination.
  Duration get zoneShift {
    final moment = arrival;
    if (moment == null || from == null || to == null) return Duration.zero;
    return offsetAt(to, moment) - offsetAt(from, moment);
  }

  FlightPhase phaseAt(DateTime now) {
    if (cancelled) return FlightPhase.cancelled;
    final leave = actualDeparture, land = actualArrival;
    if (leave == null) return FlightPhase.landed;
    final moment = now.toUtc();
    if (!exact) {
      // Only the day is known: it is upcoming until that day is over.
      final local = (from != null || to != null)
          ? wallClock(from ?? to, moment)
          : now.toLocal();
      final today = DateTime(local.year, local.month, local.day);
      if (today.isBefore(day!)) return FlightPhase.planned;
      return today == day ? FlightPhase.today : FlightPhase.landed;
    }
    if (!moment.isBefore(land!)) return FlightPhase.landed;
    if (!moment.isBefore(leave)) return FlightPhase.airborne;
    final left = leave.difference(moment);
    if (left <= const Duration(minutes: 45)) return FlightPhase.boarding;
    if (left <= const Duration(hours: 24)) return FlightPhase.today;
    return FlightPhase.planned;
  }

  bool isUpcoming(DateTime now) => switch (phaseAt(now)) {
    FlightPhase.landed => false,
    FlightPhase.cancelled =>
      day != null &&
          !DateTime(now.year, now.month, now.day).isAfter(day!),
    _ => true,
  };

  /// 0 at take-off, 1 at landing.
  double progressAt(DateTime now) {
    final leave = actualDeparture, land = actualArrival;
    if (leave == null || land == null) return 0;
    final total = land.difference(leave).inSeconds;
    if (total <= 0) return 1;
    return (now.toUtc().difference(leave).inSeconds / total)
        .clamp(0, 1)
        .toDouble();
  }
}

/// "2d 4h", "3h 05m" or "12m".
String spanText(Duration span) {
  final minutes = span.inMinutes.abs();
  if (minutes >= 48 * 60) {
    final hours = minutes ~/ 60 % 24;
    return hours == 0 || minutes >= 7 * 24 * 60
        ? '${minutes ~/ 1440}d'
        : '${minutes ~/ 1440}d ${hours}h';
  }
  if (minutes >= 60) {
    return '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';
  }
  return '${minutes}m';
}

String clockText(DateTime? local) => local == null
    ? '--:--'
    : '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';

/// Where the plane is after [t] of the great circle, and its heading.
({double lat, double lon, double bearing}) alongRoute(
  Airport a,
  Airport b,
  double t,
) {
  double rad(double d) => d * math.pi / 180;
  double deg(double r) => r * 180 / math.pi;
  ({double lat, double lon}) at(double f) {
    final lat1 = rad(a.latitude), lon1 = rad(a.longitude);
    final lat2 = rad(b.latitude), lon2 = rad(b.longitude);
    final d = math.acos(
      (math.sin(lat1) * math.sin(lat2) +
              math.cos(lat1) * math.cos(lat2) * math.cos(lon2 - lon1))
          .clamp(-1.0, 1.0),
    );
    if (d < 1e-4) return (lat: a.latitude, lon: a.longitude);
    if ((math.pi - d).abs() < .001) {
      final dLon = ((b.longitude - a.longitude + 540) % 360) - 180;
      return (
        lat: a.latitude + (b.latitude - a.latitude) * f,
        lon: ((a.longitude + dLon * f + 540) % 360) - 180,
      );
    }
    final p = math.sin((1 - f) * d) / math.sin(d);
    final q = math.sin(f * d) / math.sin(d);
    final x =
        p * math.cos(lat1) * math.cos(lon1) +
        q * math.cos(lat2) * math.cos(lon2);
    final y =
        p * math.cos(lat1) * math.sin(lon1) +
        q * math.cos(lat2) * math.sin(lon2);
    final z = p * math.sin(lat1) + q * math.sin(lat2);
    return (
      lat: deg(math.atan2(z, math.sqrt(x * x + y * y))),
      lon: deg(math.atan2(y, x)),
    );
  }

  final here = at(t);
  final before = at((t - .005).clamp(0, 1).toDouble());
  final after = at((t + .005).clamp(0, 1).toDouble());
  final dLon = rad(after.lon - before.lon);
  final y = math.sin(dLon) * math.cos(rad(after.lat));
  final x =
      math.cos(rad(before.lat)) * math.sin(rad(after.lat)) -
      math.sin(rad(before.lat)) * math.cos(rad(after.lat)) * math.cos(dLon);
  return (lat: here.lat, lon: here.lon, bearing: math.atan2(y, x));
}

/// Sun height above the horizon in degrees, for day/night and sunrise notes.
double sunAltitude(double lat, double lon, DateTime moment) {
  double rad(double d) => d * math.pi / 180;
  final utc = moment.toUtc();
  final days =
      utc.difference(DateTime.utc(2000, 1, 1, 12)).inSeconds / 86400.0;
  final g = rad((357.529 + .98560028 * days) % 360);
  final q = (280.459 + .98564736 * days) % 360;
  final l = rad(q + 1.915 * math.sin(g) + .020 * math.sin(2 * g));
  final e = rad(23.439 - .00000036 * days);
  final ra = math.atan2(math.cos(e) * math.sin(l), math.cos(l));
  final dec = math.asin(math.sin(e) * math.sin(l));
  final sidereal = rad((280.46061837 + 360.98564736629 * days + lon) % 360);
  final hour = sidereal - ra;
  return math.asin(
        (math.sin(rad(lat)) * math.sin(dec) +
                math.cos(rad(lat)) * math.cos(dec) * math.cos(hour))
            .clamp(-1.0, 1.0),
      ) *
      180 /
      math.pi;
}
