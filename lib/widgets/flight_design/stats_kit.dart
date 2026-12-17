// lib/widgets/flight_design/stats_kit.dart
//
// The shared look of the flight statistics screens: tabs on top, one big
// figure with its trend, then breakdowns, rankings and boarding passes.

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

abstract final class StatsColors {
  static const background = Color(0xFFF4F5F8);
  static const ink = Color(0xFF1F2430);
  static const grey = Color(0xFF80848F);
  static const line = Color(0xFFF0F1F5);
  static const overview = Color(0xFF3B7BF6);
  static const aircraft = Color(0xFF12998A);
  static const transfer = Color(0xFFF07B3F);
  static const frequency = Color(0xFF8B5CF6);
  static const purchase = Color(0xFFC8951E);
  static const cabins = Color(0xFFE5487F);
  static const purple = Color(0xFF6D4AE0);

  /// Slices of a breakdown, largest first.
  static const series = [
    aircraft,
    overview,
    frequency,
    transfer,
    cabins,
    purchase,
    Color(0xFFB7BDCE),
  ];
}

/// Back button, title and a scrolling column of cards.
class StatsScaffold extends StatelessWidget {
  const StatsScaffold({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
    this.controller,
  });

  final String title;
  final List<Widget> children, actions;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: StatsColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
              child: Row(
                children: [
                  const BackButton(color: StatsColors.ink),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: StatsColors.ink,
                        ),
                      ),
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// White rounded card with the space above it built in.
class StatsCard extends StatelessWidget {
  const StatsCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
  });

  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null || trailing != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: StatsColors.ink,
                        ),
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      Flexible(child: trailing!),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
              ],
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

/// Segmented control. [compact] sizes to its labels, for use inside rows.
class StatsTabs extends StatelessWidget {
  const StatsTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Widget tab(int i) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(i),
      child: Container(
        alignment: compact ? null : Alignment.center,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 6,
          vertical: compact ? 6 : 9,
        ),
        decoration: BoxDecoration(
          color: i == selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            labels[i],
            maxLines: 1,
            style: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w800,
              color: i == selected ? StatsColors.ink : StatsColors.grey,
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFE7E9F0),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          for (var i = 0; i < labels.length; i++)
            compact ? Flexible(child: tab(i)) : Expanded(child: tab(i)),
        ],
      ),
    );
  }
}

/// A small pill: a value, or a button when [onTap] is set.
class StatsPill extends StatelessWidget {
  const StatsPill({super.key, required this.label, this.onTap, this.icon});

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Material(
    color: StatsColors.line,
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: StatsColors.ink,
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 4),
              Icon(icon, size: 16, color: StatsColors.ink),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Drop-down in a white pill.
class StatsDropdown<T> extends StatelessWidget {
  const StatsDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
  });

  final T value;
  final List<T> items;
  final String Function(T item) labelOf;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value,
        isExpanded: true,
        borderRadius: BorderRadius.circular(12),
        items: [
          for (final item in items)
            DropdownMenuItem<T>(
              value: item,
              child: Text(
                labelOf(item),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: StatsColors.ink,
                ),
              ),
            ),
        ],
        onChanged: onChanged,
      ),
    ),
  );
}

/// The big figure with its trend line underneath.
class StatsTrendCard extends StatelessWidget {
  const StatsTrendCard({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    required this.values,
    required this.bottomLabels,
    this.unit = '',
    this.trailing,
    this.tooltipOf,
    this.emptyText,
  });

  final String label, value, unit;
  final Color color;
  final List<double> values;

  /// One per value; long series show every other one.
  final List<String> bottomLabels;
  final Widget? trailing;
  final String Function(int index)? tooltipOf;

  /// Shown instead of the chart when there is nothing to draw.
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final empty = values.length < 2 || values.every((v) => v == 0);
    final top = empty ? 1.0 : values.reduce(math.max);
    final step = values.length > 8 ? 2 : 1;
    return StatsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: StatsColors.grey),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      text: value,
                      children: [
                        if (unit.isNotEmpty)
                          TextSpan(
                            text: ' $unit',
                            style: const TextStyle(
                              fontSize: 13,
                              color: StatsColors.grey,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: StatsColors.ink,
                    ),
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Flexible(child: trailing!),
              ],
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 140,
            child: empty
                ? Center(
                    child: Text(
                      emptyText ?? tr('No data'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: StatsColors.grey),
                    ),
                  )
                : LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: top * 1.12,
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(),
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            reservedSize: 22,
                            getTitlesWidget: (x, meta) {
                              final i = x.round();
                              if (i != x ||
                                  i < 0 ||
                                  i >= bottomLabels.length ||
                                  (values.length - 1 - i) % step != 0) {
                                return const SizedBox.shrink();
                              }
                              return SideTitleWidget(
                                axisSide: meta.axisSide,
                                child: Text(
                                  bottomLabels[i],
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: StatsColors.grey,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          getTooltipColor: (_) => StatsColors.ink,
                          getTooltipItems: (spots) => [
                            for (final spot in spots)
                              LineTooltipItem(
                                tooltipOf?.call(spot.x.round()) ??
                                    spot.y.toStringAsFixed(0),
                                const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (var i = 0; i < values.length; i++)
                              FlSpot(i.toDouble(), values[i]),
                          ],
                          color: color,
                          barWidth: 3,
                          isCurved: true,
                          preventCurveOverShooting: true,
                          dotData: const FlDotData(show: false),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                color.withValues(alpha: .32),
                                color.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class StatsShare {
  const StatsShare(this.label, this.count, this.color, {this.onTap});

  final String label;
  final num count;
  final Color color;
  final VoidCallback? onTap;
}

/// A proportion bar with its legend; stands in for a pie chart.
class StatsShareCard extends StatelessWidget {
  const StatsShareCard({
    super.key,
    required this.title,
    required this.shares,
    this.trailing,
    this.emptyText,
  });

  final String title;
  final List<StatsShare> shares;
  final Widget? trailing;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final total = shares.fold<num>(0, (sum, s) => sum + s.count);
    return StatsCard(
      title: title,
      trailing: trailing,
      child: total <= 0
          ? Text(
              emptyText ?? tr('No data'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: StatsColors.grey),
            )
          : Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: SizedBox(
                    height: 14,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final s in shares)
                          if (s.count > 0)
                            Expanded(
                              flex: math.max(
                                1,
                                (s.count / total * 1000).round(),
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(right: 2),
                                color: s.color,
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final s in shares)
                  InkWell(
                    onTap: s.onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: s.color,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: StatsColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${s.count}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: StatsColors.ink,
                            ),
                          ),
                          SizedBox(
                            width: 52,
                            child: Text(
                              '${(s.count / total * 100).toStringAsFixed(0)}%',
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 12,
                                color: StatsColors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class StatsRank {
  const StatsRank({
    required this.title,
    required this.value,
    required this.weight,
    this.subtitle,
    this.leading,
    this.onTap,
  });

  final String title, value;

  /// Sets the bar length relative to the other rows.
  final num weight;
  final String? subtitle;
  final Widget? leading;
  final VoidCallback? onTap;
}

/// Numbered rows with a bar each, in one card.
class StatsRankList extends StatelessWidget {
  const StatsRankList({
    super.key,
    required this.color,
    required this.rows,
    this.title,
    this.trailing,
    this.emptyText,
  });

  final Color color;
  final List<StatsRank> rows;
  final String? title, emptyText;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final top = rows.fold<num>(0, (m, r) => math.max(m, r.weight));
    return StatsCard(
      title: title,
      trailing: trailing,
      child: rows.isEmpty
          ? Text(
              emptyText ?? tr('No data'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: StatsColors.grey),
            )
          : Column(
              children: [
                for (var i = 0; i < rows.length; i++) _row(i, rows[i], top),
              ],
            ),
    );
  }

  Widget _row(int i, StatsRank row, num top) => InkWell(
    onTap: row.onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '#${i + 1}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ),
          ),
          if (row.leading != null) ...[row.leading!, const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: StatsColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      row.value,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: StatsColors.ink,
                      ),
                    ),
                  ],
                ),
                if (row.subtitle != null)
                  Text(
                    row.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: StatsColors.grey,
                    ),
                  ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: top <= 0 ? 0 : (row.weight / top).toDouble(),
                    minHeight: 6,
                    color: color,
                    backgroundColor: StatsColors.line,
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

/// The dashed "pick a date range" button.
class StatsDashedButton extends StatelessWidget {
  const StatsDashedButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.calendar_today,
    this.color = StatsColors.purple,
  });

  final String label;
  final VoidCallback onTap;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: CustomPaint(
          painter: _DashedBorder(color),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: color),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 4.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// Title, explanation and a switch.
class StatsSwitch extends StatelessWidget {
  const StatsSwitch({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => StatsCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: StatsColors.ink,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: StatsColors.grey,
                  ),
                ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: StatsColors.purple,
        ),
      ],
    ),
  );
}

/// A flight as a little boarding pass.
class StatsPass extends StatelessWidget {
  const StatsPass({
    super.key,
    required this.tag,
    required this.color,
    required this.from,
    required this.to,
    this.date = '',
    this.footer = '',
    this.onTap,
  });

  final String tag, date, from, to, footer;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget code(String text, AlignmentGeometry align) => Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: align,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: StatsColors.ink,
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: color,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tag.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Text(
                      date,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                child: Row(
                  children: [
                    code(from, Alignment.centerLeft),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: RotatedBox(
                        quarterTurns: 1,
                        child: Icon(Icons.flight, color: color, size: 22),
                      ),
                    ),
                    code(to, Alignment.centerRight),
                  ],
                ),
              ),
              if (footer.isNotEmpty)
                Container(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFDDDDDD))),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    footer,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: StatsColors.ink,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
