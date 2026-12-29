// One flight as a row, and the lists those rows come from.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';

/// Flights still to come (soonest first) and flown ones (latest first).
({List<LoggedFlight> upcoming, List<LoggedFlight> past}) splitFlights(
  Iterable<FlightLog> logs,
  Map<String, Airport> airports,
  DateTime now,
) {
  final upcoming = <LoggedFlight>[], past = <LoggedFlight>[];
  for (final log in logs) {
    final f = LoggedFlight(log, airports);
    (f.timing.isUpcoming(now) ? upcoming : past).add(f);
  }
  int byTime(LoggedFlight a, LoggedFlight b) {
    final x = a.timing.departure, y = b.timing.departure;
    if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
    return x.compareTo(y);
  }

  upcoming.sort(byTime);
  past.sort((a, b) {
    final undated = a.timing.departure == null || b.timing.departure == null;
    return undated ? byTime(a, b) : byTime(b, a);
  });
  return (upcoming: upcoming, past: past);
}

/// The flown flight closest to today's date in an earlier year, at most three
/// days off. [past] is latest first, so the most recent year wins a tie.
({LoggedFlight flight, int years})? memoryOf(List<LoggedFlight> past, DateTime now) {
  final today = now.toLocal();
  LoggedFlight? best;
  var bestGap = 4, years = 0;
  for (final f in past) {
    final day = f.timing.day;
    if (day == null || f.log.isCanceled) continue;
    // Around New Year the anniversary can fall in the neighbouring year.
    for (final year in [today.year - 1, today.year, today.year + 1]) {
      final gap = DateTime.utc(year, day.month, day.day)
          .difference(DateTime.utc(today.year, today.month, today.day))
          .inDays
          .abs();
      if (year - day.year < 1 || gap >= bestGap) continue;
      best = f;
      bestGap = gap;
      years = year - day.year;
    }
  }
  return best == null ? null : (flight: best, years: years);
}

/// Whether every word of [query] is in the flight: city, airline, number,
/// aircraft, date, cabin, seat or registration.
bool matchesFlight(FlightLog log, Map<String, Airport> airports, String query) {
  if (query.trim().isEmpty) return true;
  final extra = FlightExtras.instance.of(log);
  final text = [
    log.flightNumber,
    log.flightNumber.replaceAll(' ', ''),
    log.airlineName,
    log.departureIata,
    log.arrivalIata,
    airports[log.departureIata]?.city,
    airports[log.arrivalIata]?.city,
    log.aircraft,
    log.date,
    log.seatClass,
    extra.tail,
    extra.seat,
  ].whereType<String>().join(' ').toLowerCase();
  return query.trim().toLowerCase().split(RegExp(r'\s+')).every(text.contains);
}

/// One flight in a list.
class FlightRow extends StatelessWidget {
  const FlightRow({
    super.key,
    required this.flight,
    required this.view,
    required this.now,
    required this.onTap,
    this.withYear = false,
    this.color,
  });

  /// Grey unless the page behind it is grey too.
  final Color? color;

  /// Names the year too, for lists that are not grouped by year.
  final bool withYear;
  final LoggedFlight flight;
  final FlightView view;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = flight, t = f.timing;
    final upcoming = t.isUpcoming(now);
    final status = dayPhase(t, now);
    final day = t.day;
    final depNow = (t.from != null || t.to != null)
        ? wallClock(t.from ?? t.to, now)
        : now.toLocal();
    final days = day == null
        ? 0
        : DateTime.utc(day.year, day.month, day.day)
              .difference(DateTime.utc(depNow.year, depNow.month, depNow.day))
              .inDays;
    // With large text the badge moves up beside the flight number, so that the
    // cities keep the whole width.
    final large = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    final badge = status.color == Day.muted || !(upcoming || t.delay > Duration.zero || f.log.isCanceled)
        ? null
        : ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 92),
            child: Fit(
              f.log.isCanceled
                  ? tr('Cancelled')
                  : t.delay > Duration.zero
                  ? '+${spanText(t.delay)}'
                  : status.text,
              dayText(13, weight: FontWeight.w700, color: status.color),
              align: Alignment.centerRight,
            ),
          );
    return Material(
      color: color ?? Day.ink,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                child: Column(
                  children: [
                    if (day == null)
                      const Icon(Icons.flight_rounded, color: Day.muted)
                    else if (upcoming && days > 0) ...[
                      Fit('$days', dayText(24, weight: FontWeight.w800, height: 1.1), align: Alignment.center),
                      Fit(tr(days == 1 ? 'day' : 'days'), dayText(12, color: Day.muted), align: Alignment.center),
                    ] else ...[
                      Text('${day.day}', style: dayText(22, weight: FontWeight.w800, height: 1.1)),
                      Fit(
                        dateFormat(withYear ? 'MMM y' : 'MMM', withYear ? DateFormat.yMMM : DateFormat.MMM, dateLocale(context)).format(day),
                        dayText(12.5, color: Day.muted),
                        align: Alignment.center,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: AirlineLogo(view, height: 13, chip: true),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(child: Fit(view.flightNo, dayText(12.5, color: Day.muted))),
                        if (badge != null && large) ...[const SizedBox(width: 7), badge],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Fit(
                      '${f.from?.city ?? f.log.departureIata ?? '?'} → ${f.to?.city ?? f.log.arrivalIata ?? '?'}',
                      dayText(16.5, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Fit(
                      [
                        '${f.log.departureIata ?? '---'}–${f.log.arrivalIata ?? '---'}',
                        if (t.exact) clockText(t.departureLocal),
                        if (f.km > 0) distanceText(f.km),
                        if (f.log.times > 1) '×${f.log.times}',
                      ].join('  ·  '),
                      dayText(13, color: Day.muted),
                    ),
                  ],
                ),
              ),
              if (badge != null && !large) ...[const SizedBox(width: 10), badge],
            ],
          ),
        ),
      ),
    );
  }
}
