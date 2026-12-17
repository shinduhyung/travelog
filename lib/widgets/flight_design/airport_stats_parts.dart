// lib/widgets/flight_design/airport_stats_parts.dart
//
// The shared pieces of the Airport and Lounge statistics tabs.

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

const airportBlue = Color(0xFF1565C0);
const airportNavy = Color(0xFF0D47A1);
const loungeWine = Color(0xFFB0264E);
const statsInk = Color(0xFF1F2430);
const statsGrey = Color(0xFF8A8F9C);
const statsBackground = Color(0xFFF4F5F8);

/// The flag of a two-letter country code.
String flagOf(String? iso) {
  final code = iso?.trim().toUpperCase() ?? '';
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(code)) return '🏳️';
  return String.fromCharCodes([
    for (final letter in code.codeUnits) 0x1F1E6 + letter - 0x41,
  ]);
}

class StatsHeading extends StatelessWidget {
  const StatsHeading(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: statsInk,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

class WhiteCard extends StatelessWidget {
  const WhiteCard({super.key, required this.child, this.padding = 12});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: EdgeInsets.all(padding), child: child),
  );
}

/// A row of choices that scrolls sideways when the screen is narrow.
class StatsChoices<T> extends StatelessWidget {
  const StatsChoices({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.color = airportBlue,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final Color color;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (value, label) in options)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              key: ValueKey('choice-$value'),
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              selected: value == selected,
              selectedColor: color,
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFDCE1EC)),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: value == selected ? Colors.white : statsInk,
              ),
              label: Text(label),
              onSelected: (_) => onSelected(value),
            ),
          ),
      ],
    ),
  );
}

class YearStepper extends StatelessWidget {
  const YearStepper({super.key, required this.year, required this.onChanged});

  final int year;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        icon: const Icon(Icons.chevron_left),
        onPressed: () => onChanged(year - 1),
      ),
      Text(
        '$year',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      IconButton(
        icon: const Icon(Icons.chevron_right),
        onPressed: () => onChanged(year + 1),
      ),
    ],
  );
}

/// Ten years as lines; the first series is the filled, heavier one.
class TenYearChart extends StatelessWidget {
  const TenYearChart({
    super.key,
    required this.firstYear,
    required this.series,
  });

  final int firstYear;
  final List<(String, Color, List<int>)> series;

  @override
  Widget build(BuildContext context) {
    final top = series.expand((s) => s.$3).fold<int>(0, math.max);
    final maxY = top <= 8 ? 8.0 : ((top * 1.25) / 4).ceil() * 4.0;
    return Column(
      children: [
        SizedBox(
          height: 180,
          child: LineChart(
            LineChartData(
              minX: firstYear.toDouble(),
              maxX: firstYear + 9.0,
              minY: 0,
              maxY: maxY,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: maxY / 4,
                getDrawingHorizontalLine: (_) =>
                    const FlLine(color: Color(0xFFF0F1F5), strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    interval: maxY / 4,
                    getTitlesWidget: (value, meta) => Text(
                      '${value.round()}',
                      style: const TextStyle(fontSize: 10, color: statsGrey),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    reservedSize: 24,
                    getTitlesWidget: (value, meta) => Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${value.toInt()}'.substring(2),
                        style: const TextStyle(fontSize: 10, color: statsGrey),
                      ),
                    ),
                  ),
                ),
              ),
              lineBarsData: [
                for (final (i, (_, color, values)) in series.indexed)
                  LineChartBarData(
                    spots: [
                      for (final (year, value) in values.indexed)
                        FlSpot(firstYear + year + 0.0, value.toDouble()),
                    ],
                    color: color,
                    barWidth: i == 0 ? 3 : 2,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: i == 0,
                      color: color.withValues(alpha: .12),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (name, color, _) in series)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 9, color: color),
                  const SizedBox(width: 4),
                  Text(
                    tr(name),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: statsGrey,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
