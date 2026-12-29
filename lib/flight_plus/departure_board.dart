// The traveller's own flights as a departures board.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/deck_share.dart';
import 'package:jidoapp/flight_plus/flight_detail.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/flight_row.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:provider/provider.dart';

class DepartureBoardScreen extends StatefulWidget {
  const DepartureBoardScreen({super.key, this.now});
  final DateTime? now;

  @override
  State<DepartureBoardScreen> createState() => _DepartureBoardScreenState();
}

class _DepartureBoardScreenState extends State<DepartureBoardScreen> {
  Timer? _tick;
  final _key = GlobalKey();
  bool? _past;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final airlines = context.watch<AirlineProvider>();
    final airports = {
      for (final a in context.watch<AirportProvider>().allAirports) a.iataCode: a,
    };
    final split = splitFlights(airlines.allFlightLogs, airports, _now);
    final past = _past ?? split.upcoming.isEmpty;
    final flights = past ? split.past : split.upcoming;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Day.ink,
        body: RepaintBoundary(
          key: _key,
          child: ColoredBox(
            color: Day.ink,
            child: Column(
              children: [
                _head(context, past),
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + MediaQuery.paddingOf(context).bottom),
                    itemCount: flights.length + 1,
                    itemBuilder: (context, i) {
                      if (i == flights.length) return _other(past);
                      final f = flights[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _row(context, f, FlightView.of(f.log, airlines.airlines, airports), large: !past && i == 0, past: past),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(BuildContext context, bool past) => Container(
    color: Pp.ink,
    child: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Row(
            children: [
              const CloseButton(color: Colors.white),
              const Spacer(),
              IconButton(
                tooltip: tr('Share'),
                onPressed: () => shareSnapshot(context, _key, name: 'travelog_board'),
                icon: const Icon(Icons.ios_share_rounded, color: Colors.white),
              ),
              const SizedBox(width: 6),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Fit(tr(past ? 'Past flights' : 'Departures'), ppText(36, bold: true, color: Colors.white, spacing: -1)),
                      const SizedBox(height: 2),
                      Fit(
                        dateFormat('EEEE, d MMMM', DateFormat.MMMMEEEEd, dateLocale(context)).format(_now.toLocal()),
                        ppText(15, color: const Color(0xFFCFC8F2)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Semantics(
                  label: clockText(_now.toLocal()),
                  child: SizedBox.square(dimension: 88, child: CustomPaint(painter: _StationClock(_now.toLocal()))),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _other(bool past) => TextButton(
    key: const ValueKey('board-side'),
    style: TextButton.styleFrom(
      backgroundColor: const Color(0xFFE8E4F6),
      foregroundColor: Pp.violet,
      minimumSize: const Size.fromHeight(50),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: () => setState(() => _past = !past),
    child: Text(tr(past ? 'Upcoming flights' : 'Past flights'), style: ppText(15.5, bold: true, color: Pp.violet)),
  );

  Widget _row(BuildContext context, LoggedFlight f, FlightView view, {required bool large, required bool past}) {
    final t = f.timing;
    final phase = past
        ? f.log.isCanceled
              ? (text: tr('Cancelled'), color: Day.red)
              : f.delayMinutes > 0
              ? (text: '+${spanText(Duration(minutes: f.delayMinutes))}', color: Pp.coral)
              : null
        : dayPhase(t, _now);
    final day = t.day;
    final gate = [
      if (f.log.departureTerminal?.isNotEmpty ?? false) (tr('Terminal'), f.log.departureTerminal!),
      if (f.log.departureGate?.isNotEmpty ?? false) (tr('Gate'), f.log.departureGate!),
    ];
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => FlightDetailScreen(log: f.log, now: widget.now)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: large ? 18 : 14),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: large ? 92 : 78,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Fit(t.exact ? clockText(t.departureLocal) : '--:--', ppText(large ? 34 : 25, bold: true, narrow: true, height: 1.1)),
                        const SizedBox(height: 3),
                        Fit(
                          day == null ? tr('No date') : dateFormat(past ? 'd MMM y' : 'd MMM', past ? DateFormat.yMMMd : DateFormat.MMMd, dateLocale(context)).format(day),
                          ppText(14, color: Pp.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Fit(f.to?.city ?? f.log.arrivalIata ?? '–', ppText(large ? 27 : 21, bold: true, height: 1.2)),
                        const SizedBox(height: 3),
                        Fit(
                          [
                            if (f.log.departureIata != null) f.log.departureIata!,
                            if (f.log.flightNumber != 'Unknown') f.log.flightNumber,
                          ].join(' · '),
                          ppText(14, color: Pp.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 104),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        AirlineLogo(view, height: 18),
                        if (phase != null) ...[
                          const SizedBox(height: 7),
                          Fit(phase.text, ppText(13.5, bold: true, color: phase.color), align: Alignment.centerRight),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (large && gate.isNotEmpty) ...[
                const Divider(height: 28, color: Color(0xFFE3E0EE)),
                Row(
                  children: [
                    for (final (label, value) in gate)
                      SizedBox(
                        width: 104,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Fit(label, ppText(12.5, color: Pp.muted)),
                            Fit(value, ppText(19, bold: true)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StationClock extends CustomPainter {
  _StationClock(this.time);
  final DateTime time;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = Colors.white);
    Offset at(double turn, double q) => c + Offset.fromDirection(turn - 1.5707963, r * q);
    for (var i = 0; i < 60; i++) {
      final a = i * .10471976;
      canvas.drawLine(at(a, .92), at(a, i % 5 == 0 ? .74 : .84), stroke(Pp.ink, i % 5 == 0 ? 2.6 : 1));
    }
    final minute = time.minute * .10471976;
    final hour = (time.hour % 12 + time.minute / 60) * .5235988;
    canvas.drawLine(at(hour, -.14), at(hour, .48), stroke(Pp.ink, 4.8));
    canvas.drawLine(at(minute, -.14), at(minute, .72), stroke(Pp.ink, 3.4));
    canvas.drawCircle(c, 3.4, Paint()..color = Pp.coral);
  }

  @override
  bool shouldRepaint(_StationClock old) => old.time.minute != time.minute || old.time.hour != time.hour;
}
