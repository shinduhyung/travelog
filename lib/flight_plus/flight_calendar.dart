// A month of flights: flown days are filled, days still to come are ringed.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

/// Empty cells before the 1st, for a week that starts on [firstWeekday]
/// (0 is Sunday, as in MaterialLocalizations).
int leadingBlanks(int year, int month, int firstWeekday) =>
    (DateTime(year, month).weekday - firstWeekday) % 7;

/// The months with a flight, oldest first, as year * 12 + month - 1.
List<int> flightMonths(Iterable<LoggedFlight> flights) => {
  for (final f in flights)
    if (f.timing.day case final day?) day.year * 12 + day.month - 1,
}.toList()..sort();

class FlightCalendarCard extends StatefulWidget {
  const FlightCalendarCard({
    super.key,
    required this.flights,
    required this.now,
    required this.row,
  });

  /// Past and planned flights, cancelled ones left out.
  final List<LoggedFlight> flights;
  final DateTime now;

  /// Draws one flight of the day that was tapped.
  final Widget Function(LoggedFlight flight) row;

  @override
  State<FlightCalendarCard> createState() => _FlightCalendarCardState();
}

class _FlightCalendarCardState extends State<FlightCalendarCard>
    with AutomaticKeepAliveClientMixin {
  /// The open day stays open when the card scrolls away.
  @override
  bool get wantKeepAlive => true;

  int? _shown, _day;

  void _go(int month) => setState(() {
    _shown = month;
    _day = null;
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final months = flightMonths(widget.flights);
    if (months.isEmpty) return const SizedBox.shrink();
    final today = widget.now.toLocal();
    final current = today.year * 12 + today.month - 1;
    // The latest month up to now; with nothing flown yet, the first ahead.
    final shown = _shown ?? months.where((m) => m <= current).lastOrNull ?? months.first;
    final maxFutureMonth = (today.year + 10) * 12 + 11;
    // The arrows skip empty months between flights, and also step into future months.
    final back = shown > months.last + 1
        ? shown - 1
        : months.where((m) => m < shown).lastOrNull;
    final next = months.where((m) => m > shown).firstOrNull ??
        (shown < maxFutureMonth ? shown + 1 : null);
    final year = shown ~/ 12, month = shown % 12 + 1;
    final perDay = <int, List<LoggedFlight>>{};
    for (final f in widget.flights) {
      final day = f.timing.day;
      if (day != null && day.year == year && day.month == month) (perDay[day.day] ??= []).add(f);
    }
    final words = MaterialLocalizations.of(context);
    final first = words.firstDayOfWeekIndex;
    final blanks = leadingBlanks(year, month, first);
    final days = DateUtils.getDaysInMonth(year, month);
    final open = perDay[_day];

    Widget arrow(String id, IconData icon, String label, int? to) => IconButton(
      key: ValueKey('calendar-$id'),
      tooltip: tr(label),
      visualDensity: VisualDensity.compact,
      color: Day.violet,
      disabledColor: Day.line,
      onPressed: to == null ? null : () => _go(to),
      icon: Icon(icon),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 12),
      decoration: BoxDecoration(color: Day.sheet, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Fit(tr('Flight calendar'), dayText(15.5, weight: FontWeight.w800))),
              const SizedBox(width: 8),
              arrow('back', Icons.chevron_left_rounded, 'Previous month', back),
              Flexible(
                child: Fit(
                  DateFormat.yMMM(dateLocale(context)).format(DateTime(year, month)),
                  dayText(14, weight: FontWeight.w600),
                  align: Alignment.center,
                ),
              ),
              arrow('next', Icons.chevron_right_rounded, 'Next month', next),
            ],
          ),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Fit(words.narrowWeekdays[(first + i) % 7], dayText(12.5, color: Day.muted), align: Alignment.center),
                ),
            ],
          ),
          for (var week = 0; week * 7 < blanks + days; week++)
            Row(
              children: [
                for (var day = week * 7 - blanks + 1; day <= week * 7 - blanks + 7; day++)
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: day < 1 || day > days ? null : _cell(day, perDay[day] ?? const []),
                    ),
                  ),
              ],
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                if (open != null)
                  for (final f in open)
                    Padding(padding: const EdgeInsets.fromLTRB(0, 8, 6, 0), child: widget.row(f)),
                const SizedBox(width: double.infinity),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(int day, List<LoggedFlight> flights) {
    final ahead = flights.isNotEmpty && flights.every((f) => f.timing.isUpcoming(widget.now));
    final filled = flights.isNotEmpty && !ahead;
    final text = Text(
      '$day',
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      style: dayText(
        14,
        weight: flights.isEmpty ? FontWeight.w400 : FontWeight.w700,
        color: filled ? Colors.white : ahead ? Day.violet : Day.text,
      ),
    );
    if (flights.isEmpty) return Center(child: text);
    return Semantics(
      button: true,
      selected: day == _day,
      label: '$day, ${flights.length == 1 ? tr('1 flight') : tr('${flights.length} flights')}',
      excludeSemantics: true,
      child: InkResponse(
        key: ValueKey('calendar-day-$day'),
        radius: 22,
        onTap: () => setState(() => _day = _day == day ? null : day),
        child: Center(
          child: CustomPaint(
            painter: _DayMark(filled: filled, open: day == _day),
            child: SizedBox.square(dimension: 32, child: Center(child: text)),
          ),
        ),
      ),
    );
  }
}

class _DayMark extends CustomPainter {
  const _DayMark({required this.filled, required this.open});
  final bool filled, open;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero), radius = size.width / 2;
    final paint = Paint()..color = Day.violet;
    if (open) canvas.drawCircle(centre, radius + 3, Paint()..color = Day.violet.withValues(alpha: .2));
    if (filled) {
      canvas.drawCircle(centre, radius, paint);
      return;
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    const dashes = 14;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(Rect.fromCircle(center: centre, radius: radius - 1), i * 2 * math.pi / dashes, math.pi / dashes * 1.2, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DayMark old) => old.filled != filled || old.open != open;
}
