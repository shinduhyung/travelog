// An airport, an airline or an aircraft as the traveller's own log knows it.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/deck_share.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/flight_detail.dart';
import 'package:jidoapp/flight_plus/flight_row.dart';
import 'package:jidoapp/flight_plus/passport_screen.dart' show passportData;
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/topic_card.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:provider/provider.dart';

enum LogTopic { airport, airline, aircraft, route }

class LogTopicScreen extends StatelessWidget {
  const LogTopicScreen({super.key, required this.topic, required this.name, this.now});
  final LogTopic topic;

  /// The IATA code, airline name, aircraft name or "ICN ↔ LAX".
  final String name;
  final DateTime? now;

  bool _belongs(FlightLog l) => switch (topic) {
    LogTopic.airport => l.departureIata == name || l.arrivalIata == name,
    LogTopic.airline => l.airlineName == name,
    LogTopic.aircraft => l.aircraft == name,
    LogTopic.route =>
      ([l.departureIata ?? '', l.arrivalIata ?? '']..sort()).join(' ↔ ') == name,
  };

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final moment = now ?? DateTime.now();
    final provider = context.watch<AirlineProvider>();
    final airports = {
      for (final a in context.watch<AirportProvider>().allAirports) a.iataCode: a,
    };
    final logs = provider.allFlightLogs.where(_belongs).toList();
    final stats = PassportStats.of(logs, airports, now: moment);
    final flights = splitFlights(logs, airports, moment);
    final airport = topic == LogTopic.airport ? airports[name] : null;
    final lines = <String, (Airport, Airport)>{
      for (final f in stats.items)
        if (f.pair != null && f.from != null && f.to != null) f.pair!: (f.from!, f.to!),
    };
    final days = [for (final f in stats.items) ?f.timing.day];
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Day.ink,
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 250,
              backgroundColor: Day.sheet,
              surfaceTintColor: Colors.transparent,
              foregroundColor: Day.text,
              title: Fit(name, dayText(18, weight: FontWeight.w700)),
              actions: [
                if (!stats.isEmpty)
                  IconButton(
                    key: const ValueKey('topic-share'),
                    tooltip: tr('Share'),
                    onPressed: () => showShareSheet(
                      context,
                      TopicShareCard(
                        topic: topic,
                        name: name,
                        city: airport?.city,
                        data: passportData(context, stats),
                        logo: topic == LogTopic.airline && !stats.isEmpty
                            ? AirlineLogo(FlightView.of(stats.items.first.log, context.read<AirlineProvider>().airlines, airports), height: 58)
                            : null,
                      ),
                      name: 'travelog_${topic.name}',
                    ),
                    icon: const Icon(Icons.ios_share_rounded),
                  ),
                const SizedBox(width: 4),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: CustomPaint(
                  painter: DeckMapPainter(
                    skin: dayMap,
                    world: worldPathOf(context),
                    routes: lines.values.toList(),
                    focus: lines.length == 1 ? lines.values.first : null,
                    inset: const EdgeInsets.fromLTRB(24, 80, 24, 24),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 28),
              sliver: SliverList.list(
                children: [
                  if (airport != null) _airportHead(airport, moment),
                  _figures(stats, days),
                  if (stats.delayedCount > 0) _delays(stats),
                  if (topic != LogTopic.airline) _ranking(tr('Airlines'), stats.airlines, LogTopic.airline),
                  if (topic != LogTopic.route) _ranking(tr('Routes'), stats.routes, LogTopic.route),
                  if (topic != LogTopic.aircraft) _ranking(tr('Aircraft'), stats.aircraft, LogTopic.aircraft),
                  if (topic != LogTopic.airport && topic != LogTopic.route)
                    _ranking(tr('Airports'), stats.airports, LogTopic.airport),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
                    child: Text(tr('Flights'), style: dayText(19, weight: FontWeight.w700)),
                  ),
                  for (final f in [...flights.upcoming, ...flights.past])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FlightRow(
                        flight: f,
                        view: FlightView.of(f.log, provider.airlines, airports),
                        now: moment,
                        withYear: true,
                        color: Colors.white,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(builder: (_) => FlightDetailScreen(log: f.log, now: now)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Day.sheet, borderRadius: BorderRadius.circular(20)),
    child: child,
  );

  Widget _airportHead(Airport a, DateTime moment) {
    final local = wallClock(a, moment);
    final light = sunAltitude(a.latitude, a.longitude, moment) > -1;
    return _box(
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.name, style: dayText(17, weight: FontWeight.w700)),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Flag(a.country, width: 24),
                    const SizedBox(width: 8),
                    Expanded(child: Fit(a.city ?? a.iataCode, dayText(14.5, color: Day.muted))),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FlapText(clockText(local), width: 19, height: 28, gap: 2, color: Deck.amber),
              const SizedBox(height: 5),
              Icon(light ? Icons.light_mode_rounded : Icons.nights_stay_rounded, size: 18, color: light ? Day.amber : Day.blue),
            ],
          ),
        ],
      ),
    );
  }

  Widget _figures(PassportStats s, List<DateTime> days) => _box(
    Wrap(
      spacing: 22,
      runSpacing: 14,
      children: [
        for (final (label, value) in [
          (topic == LogTopic.airport ? 'Visits' : 'Flights', '${s.flights}'),
          ('Distance', distanceText(s.km)),
          ('Time', '${grouped(s.minutes ~/ 60)} h'),
          if (days.isNotEmpty)
            days.last.year == days.first.year
                ? ('Year', '${days.first.year}')
                : ('Years', '${days.last.year}–${days.first.year % 100}'),
        ])
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(label), style: dayText(12.5, color: Day.muted)),
              Text(value, style: dayText(22, weight: FontWeight.w700)),
            ],
          ),
      ],
    ),
  );

  Widget _delays(PassportStats s) => _box(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('Late flights'), style: dayText(17, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: s.delayShare,
            minHeight: 10,
            color: Day.red,
            backgroundColor: Day.line,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          tr('${s.delayedCount} of ${s.flights} flights, ${spanText(Duration(minutes: s.averageDelay))} late on average'),
          style: dayText(14.5, color: Day.muted),
        ),
      ],
    ),
  );

  Widget _ranking(String title, List<Tally> all, LogTopic to) =>
      RankingCard(title: title, all: all, topic: to, except: name, now: now);
}

/// The most used airports, airlines, aircraft or routes; each opens its page.
class RankingCard extends StatelessWidget {
  const RankingCard({super.key, required this.title, required this.all, required this.topic, this.except, this.now});
  final String title;
  final List<Tally> all;
  final LogTopic topic;
  final String? except;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final shown = all.where((t) => t.name != except).take(5).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final most = shown.first.count;
    final cities = topic != LogTopic.airport
        ? const <String, String?>{}
        : {for (final a in context.watch<AirportProvider>().allAirports) a.iataCode: a.city};
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: Day.sheet, borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(title, style: dayText(17, weight: FontWeight.w700)),
            ),
            for (final t in shown)
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => LogTopicScreen(topic: topic, name: t.name, now: now)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: t.name,
                                children: [
                                  if (cities[t.name] case final city?)
                                    TextSpan(text: '   $city', style: dayText(14, color: Day.muted)),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: dayText(15, weight: topic == LogTopic.airport ? FontWeight.w700 : FontWeight.w500),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('${t.count}', style: dayText(15, weight: FontWeight.w700)),
                          const Icon(Icons.chevron_right_rounded, size: 18, color: Day.muted),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: t.count / most,
                          minHeight: 3,
                          color: Day.blue,
                          backgroundColor: Day.line,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
