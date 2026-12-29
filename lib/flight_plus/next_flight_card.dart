// The next flight as a ticket on the Flights tab, dressed like the design
// around it. It is only there while a flight is ahead or in the air.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/flight_row.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/flight_design_prefs.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';

/// The flight to show: the first one ahead that is not cancelled.
LoggedFlight? nextFlightOf(Iterable<FlightLog> logs, Map<String, Airport> airports, DateTime now) =>
    splitFlights(logs, airports, now).upcoming.where((f) => !f.log.isCanceled).firstOrNull;

class _Look {
  const _Look({
    this.paper = Colors.white,
    this.text = Day.text,
    this.muted = const Color(0xFF6B7180),
    this.accent = Day.violet,
    this.band = Day.violet,
    this.bandText = Colors.white,
    this.bandNote,
    this.tear = const Color(0xFFD6DAE3),
    this.border,
    this.radius = 18,
    this.font,
    this.shadow = true,
    this.plate = false,
    this.big = false,
  });

  /// [band] is the strip at the top; null leaves it the colour of the paper.
  final Color paper, text, muted, accent, bandText, tear;
  final Color? band, bandNote;
  final BorderSide? border;
  final double radius;
  final String? font;
  final bool shadow;

  /// Sets the airline logo on white.
  final bool plate;

  /// The time left as a headline, for Big Numbers.
  final bool big;
}

const _looks = {
  FlightMenuStyle.nightSheet: _Look(),
  FlightMenuStyle.globe: _Look(),
  FlightMenuStyle.bigNumbers: _Look(
    paper: Color(0xFFF0ECFD),
    band: null,
    bandText: Day.violet,
    tear: Color(0xFFD3C8F3),
    shadow: false,
    big: true,
  ),
  FlightMenuStyle.boarding: _Look(accent: Color(0xFF1F4FD1), band: Color(0xFFFFC83D), bandText: Day.text),
  FlightMenuStyle.terminal: _Look(
    paper: Color(0xFF0C111D),
    text: Color(0xFFFFC857),
    muted: Color(0xFF9AA9C6),
    accent: Color(0xFF00E5FF),
    band: Color(0xFF121B2E),
    bandText: Color(0xFF00E5FF),
    bandNote: Color(0xFFFF6BAE),
    tear: Color(0xFF2A3A5C),
    border: BorderSide(color: Color(0x8800E5FF)),
    font: 'monospace',
    shadow: false,
    plate: true,
  ),
  FlightMenuStyle.atlas: _Look(
    paper: Color(0xFFFBF4E0),
    text: Color(0xFF2F281C),
    muted: Color(0xFF75643F),
    accent: Color(0xFF1F3A5F),
    band: null,
    bandText: Color(0xFF8C2F22),
    tear: Color(0xFFBBA675),
    border: BorderSide(color: Color(0xFF8A7548), width: 1.5),
    radius: 5,
    font: 'Georgia',
    shadow: false,
  ),
  FlightMenuStyle.roundHub: _Look(
    accent: Color(0xFF5B2BC9),
    band: null,
    bandText: Color(0xFF5B2BC9),
    border: BorderSide(color: Color(0xFFBDBDBD), width: 2),
    radius: 24,
    shadow: false,
  ),
  FlightMenuStyle.sky: _Look(
    paper: Color(0xF26B62A6),
    text: Colors.white,
    muted: Color(0xFFE4E0F5),
    accent: Colors.white,
    band: Color(0x2BFFFFFF),
    tear: Color(0x77FFFFFF),
    border: BorderSide(color: Color(0x66FFFFFF)),
    shadow: false,
    plate: true,
  ),
};

class NextFlightCard extends StatelessWidget {
  const NextFlightCard({
    super.key,
    required this.style,
    required this.flight,
    required this.view,
    required this.now,
    this.onTap,
  });
  final FlightMenuStyle style;
  final LoggedFlight flight;
  final FlightView view;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: FlightExtras.instance,
    builder: (context, _) => _card(context, _looks[style]!),
  );

  Widget _card(BuildContext context, _Look look) {
    TextStyle text(double size, Color color, [FontWeight weight = FontWeight.w400]) => deckText(
      size,
      color: color,
      weight: weight,
      height: 1.25,
    ).copyWith(fontFamily: look.font, fontFamilyFallback: look.font == 'Georgia' ? const ['serif'] : null);

    final t = flight.timing;
    final phase = t.phaseAt(now);
    final air = phase == FlightPhase.airborne;
    final moment = now.toUtc();
    final date = DateFormat.MMMd(dateLocale(context)).format(t.day!);
    final left = air
        ? spanText(t.actualArrival!.difference(moment))
        : t.exact
        ? spanText(t.actualDeparture!.difference(moment))
        : null;
    final note = left == null
        ? (phase == FlightPhase.today ? tr('Today') : date)
        : air
        ? tr('Lands in $left')
        : tr('Leaves in $left');
    final leave = leavePlan(flight, FlightExtras.instance.of(flight.log)).firstOrNull;
    final soon = leave != null && leave.at.isAfter(moment) && leave.at.difference(moment).inHours < 36;
    final log = flight.log;
    final terminal = terminalName(air ? log.arrivalTerminal : log.departureTerminal);
    final gate = (air ? log.arrivalGate : log.departureGate) ?? '';
    final facts = [
      ('Flight', view.flightNo),
      if (terminal.isNotEmpty) ('Terminal', terminal),
      if (gate.isNotEmpty) ('Gate', gate),
      if (air && t.to != null)
        ('Local time', clockText(wallClock(t.to, now)))
      else if (soon)
        ('Leave home', clockText(wallClock(t.from, leave.at)))
      else
        ('Date', date),
    ];

    Widget end(bool leaving) {
      final code = (leaving ? log.departureIata : log.arrivalIata) ?? '---';
      final airport = leaving ? t.from : t.to;
      final at = leaving ? t.actualDeparture : t.actualArrival;
      final clock = t.exact && at != null ? clockText(wallClock(airport, at)) : null;
      final side = leaving ? Alignment.centerLeft : Alignment.centerRight;
      return Expanded(
        flex: 10,
        child: Column(
          crossAxisAlignment: leaving ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Fit(code, text(look.big ? 21 : 29, look.text, FontWeight.w700).copyWith(height: 1.05), align: side),
            Fit([airport?.city ?? airport?.name ?? '', ?clock].where((s) => s.isNotEmpty).join(' · '), text(12, look.muted), align: side),
          ],
        ),
      );
    }

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ColoredBox(
          color: look.band ?? Colors.transparent,
          child: Padding(
            padding: EdgeInsets.fromLTRB(15, look.band == null ? 9 : 8, 15, look.band == null ? 0 : 8),
            child: Row(
              children: [
                Icon(air ? Icons.flight_takeoff : Icons.confirmation_number_outlined, size: 15, color: look.bandText),
                const SizedBox(width: 6),
                Expanded(
                  child: Fit(tr(air ? 'In the air' : 'Next flight').toUpperCase(), text(12.5, look.bandText, FontWeight.w600)),
                ),
                if (!look.big) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Fit(
                      note,
                      text(13, look.bandNote ?? look.bandText, FontWeight.w700),
                      align: Alignment.centerRight,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (look.big)
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 3, 15, 0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 330,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(child: Fit(left ?? note, text(34, look.text, FontWeight.w900).copyWith(height: 1.05))),
                    if (left != null) ...[
                      const SizedBox(width: 8),
                      Flexible(child: Fit(tr(air ? 'until landing' : 'until departure'), text(12.5, look.muted))),
                    ],
                  ],
                ),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(15, look.big ? 5 : 9, 15, look.big ? 6 : 8),
          child: Row(
            children: [
              end(true),
              const SizedBox(width: 8),
              Expanded(
                flex: 9,
                child: Column(
                  children: [
                    if (!look.big)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: AirlineLogo(view, height: 18, chip: look.plate, fallbackColor: look.text),
                        ),
                      ),
                    SizedBox(
                      height: 18,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _WayPainter(look.accent, look.muted, air ? t.progressAt(now) : null),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              end(false),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: CustomPaint(size: const Size(double.infinity, 2), painter: _TearPainter(look.tear)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(15, 6, 9, 8),
          child: Row(
            children: [
              for (final (i, (label, value)) in facts.indexed)
                Expanded(
                  flex: i == 0 || i == facts.length - 1 ? 5 : 4,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Fit(tr(label), text(12, look.muted)),
                        Fit(value, text(14, i == facts.length - 1 ? look.accent : look.text, FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              Icon(Icons.chevron_right_rounded, size: 20, color: look.muted),
            ],
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(look.radius),
          boxShadow: look.shadow
              ? const [BoxShadow(color: Color(0x400A1030), blurRadius: 20, offset: Offset(0, 5))]
              : null,
        ),
        child: Material(
          color: look.paper,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(look.radius),
            side: look.border ?? BorderSide.none,
          ),
          child: InkWell(key: const ValueKey('next-flight'), onTap: onTap, child: body),
        ),
      ),
    );
  }
}

/// The line between the two airports; in the air the plane is where it is.
class _WayPainter extends CustomPainter {
  const _WayPainter(this.color, this.rest, this.progress);
  final Color color, rest;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, half = 11.0;
    final x = progress == null ? size.width / 2 : half + (size.width - half * 2) * progress!;
    final line = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    line.color = progress == null ? color : rest.withValues(alpha: .6);
    if (x + half < size.width) canvas.drawLine(Offset(x + half, y), Offset(size.width, y), line);
    line
      ..color = color
      ..strokeWidth = progress == null ? 1.5 : 3.5;
    if (x > half) canvas.drawLine(Offset(0, y), Offset(x - half, y), line);
    canvas
      ..translate(x, y)
      ..rotate(1.5707963);
    canvas.drawPath(topPlane(18), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WayPainter old) => old.color != color || old.progress != progress;
}

class _TearPainter extends CustomPainter {
  const _TearPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width - 3; x += 9) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 5, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_TearPainter old) => old.color != color;
}
