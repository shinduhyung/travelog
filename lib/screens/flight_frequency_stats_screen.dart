// lib/screens/flight_frequency_stats_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:provider/provider.dart';
import 'package:collection/collection.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'dart:math' as math;
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/stats_kit.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

enum StatSource { flights, airports }

enum FrequencyChartType {
  year('Busiest Year', 'yyyy'),
  month('Busiest Month', 'MMMM'),
  dayOfWeek('Busiest Day of the Week', 'E'),
  hour('Busiest Time of Day', '');

  const FrequencyChartType(this.title, this.format);
  final String title;
  final String format;
}

enum DistributionType { duration, distance }

class FlightFrequencyStatsScreen extends StatefulWidget {
  const FlightFrequencyStatsScreen({super.key});

  @override
  State<FlightFrequencyStatsScreen> createState() =>
      _FlightFrequencyStatsScreenState();
}

class _FlightFrequencyStatsScreenState
    extends State<FlightFrequencyStatsScreen> {
  StatSource _selectedStatSource = StatSource.flights;
  FrequencyChartType _selectedChartType = FrequencyChartType.year;
  TimeType _selectedTimeType = TimeType.departure;
  DistributionType _selectedDistributionType = DistributionType.duration;
  bool _isLoading = true;

  // Frequency Stats
  Map<String, int> _chartData = {};
  String _mostFrequent = 'N/A';
  int _count = 0;

  // Distribution Stats
  Map<String, int> _durationData = {};
  Map<String, int> _distanceData = {};

  // Scatter Plot Stats
  List<FlightScatterPlotPoint> _scatterPlotData = [];
  FlightLog? _touchedFlightLog;

  // Streaks Stats
  late Map<String, Future<Map<String, dynamic>>> _streakDetailFutures;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );
    final airportProvider = Provider.of<AirportProvider>(
      context,
      listen: false,
    );

    // Streaks 데이터 로드
    _streakDetailFutures = {
      'Monthly': airlineProvider.calculateLongestStreakByMonthWithPeriod(),
      'Yearly': airlineProvider.calculateLongestStreakByYearWithPeriod(),
    };

    Map<String, dynamic> stats;

    if (_selectedStatSource == StatSource.flights) {
      if (_selectedChartType == FrequencyChartType.hour) {
        stats = await airlineProvider.getHourlyFrequencyStats(
          timeType: _selectedTimeType,
        );
      } else {
        stats = await airlineProvider.getFrequencyStats(
          _selectedChartType.format,
        );
      }

      _durationData = await airlineProvider.getDurationDistributionStats();
      _distanceData = await airlineProvider.getDistanceDistributionStats(
        airportProvider: airportProvider,
      );
      _scatterPlotData = await airlineProvider.getScatterPlotData(
        airportProvider: airportProvider,
      );
    } else {
      // Airports
      final provider = Provider.of<AirportProvider>(context, listen: false);
      stats = await provider.getAirportFrequencyStats(
        _selectedChartType.format,
      );
      // Clear flight-only data
      _durationData = {};
      _distanceData = {};
      _scatterPlotData = [];
      _touchedFlightLog = null;
    }

    if (mounted) {
      setState(() {
        _chartData = Map<String, int>.from(stats['distribution']);
        _mostFrequent = stats['most_frequent'];
        _count = stats['count'];
        _isLoading = false;
        _touchedFlightLog = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final isFlights = _selectedStatSource == StatSource.flights;
    return StatsScaffold(
      title: tr('Frequency'),
      children: [
        if (_isLoading)
          const Center(
            heightFactor: 10,
            child: CircularProgressIndicator(color: StatsColors.frequency),
          )
        else ...[
          _buildSourceSelector(),
          _buildStatCard(),
          _buildStreakCards(),
          if (isFlights) ...[
            _buildDistributionCard(),
            _buildScatterPlotCard(),
            _buildScatterInfoPanel(),
            _MostFrequentRoutesCard(
              airlineProvider: Provider.of<AirlineProvider>(
                context,
                listen: false,
              ),
              airportProvider: Provider.of<AirportProvider>(
                context,
                listen: false,
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildSourceSelector() {
    return StatsTabs(
      labels: [tr('Flights'), tr('Airports')],
      selected: _selectedStatSource.index,
      onChanged: (index) {
        if (index == _selectedStatSource.index) return;
        setState(() {
          _selectedStatSource = StatSource.values[index];
          if (_selectedStatSource == StatSource.airports &&
              _selectedChartType == FrequencyChartType.hour) {
            _selectedChartType = FrequencyChartType.year;
          }
        });
        _loadData();
      },
    );
  }

  Widget _buildChartTypeSelector() {
    final availableTypes = _selectedStatSource == StatSource.airports
        ? FrequencyChartType.values.where((t) => t != FrequencyChartType.hour)
        : FrequencyChartType.values;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: StatsColors.line,
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<FrequencyChartType>(
          value: _selectedChartType,
          isExpanded: true,
          borderRadius: BorderRadius.circular(12),
          items: [
            for (final type in availableTypes)
              DropdownMenuItem(
                value: type,
                child: Text(
                  tr(type.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: StatsColors.ink,
                  ),
                ),
              ),
          ],
          onChanged: (FrequencyChartType? newValue) {
            if (newValue != null) {
              setState(() => _selectedChartType = newValue);
              _loadData();
            }
          },
        ),
      ),
    );
  }

  Widget _buildStatCard() {
    final unit = _selectedStatSource == StatSource.flights
        ? 'flights'
        : 'visits';
    final showTimeType =
        _selectedStatSource == StatSource.flights &&
        _selectedChartType == FrequencyChartType.hour;
    return StatsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildChartTypeSelector(),
          if (showTimeType) ...[
            const SizedBox(height: 8),
            StatsTabs(
              labels: [tr('Departure'), tr('Arrival'), tr('In-Flight')],
              selected: _selectedTimeType.index,
              onChanged: (index) {
                if (index == _selectedTimeType.index) return;
                setState(() => _selectedTimeType = TimeType.values[index]);
                _loadData();
              },
            ),
          ],
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: _count > 0
                ? Text.rich(
                    TextSpan(
                      text: tr(_mostFrequent),
                      children: [
                        TextSpan(
                          text: '  ${tr('$_count $unit')}',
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
                  )
                : Text(
                    tr("No data"),
                    style: const TextStyle(
                      color: StatsColors.grey,
                      fontSize: 18,
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          SizedBox(height: 150, child: _buildFrequencyBarChart()),
        ],
      ),
    );
  }

  Widget _buildStreakCards() {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _buildStreakCard(
              title: 'Monthly Streak',
              future: _streakDetailFutures['Monthly']!,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildStreakCard(
              title: 'Yearly Streak',
              future: _streakDetailFutures['Yearly']!,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreakCard({
    required String title,
    required Future<Map<String, dynamic>> future,
  }) {
    const captionStyle = TextStyle(fontSize: 11.5, color: StatsColors.grey);
    Widget figure(String text, Color color) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );

    return StatsCard(
      child: FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (context, snapshot) {
          Widget value = figure(tr('0'), StatsColors.grey);
          Widget? caption;

          if (snapshot.connectionState == ConnectionState.waiting) {
            value = const Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: StatsColors.frequency,
                ),
              ),
            );
          } else if (snapshot.hasError) {
            value = const Align(
              alignment: Alignment.centerLeft,
              child: Icon(Icons.error_outline, color: Colors.red),
            );
            caption = Text(
              tr('Error'),
              style: captionStyle.copyWith(color: Colors.red),
            );
          } else if (snapshot.hasData) {
            final count = snapshot.data!['count'] ?? 0;
            final period = snapshot.data!['period'] as String?;

            if (period != null && period.isNotEmpty && count > 0) {
              value = figure(tr('$count'), StatsColors.ink);
              caption = Text(tr('Longest: $period'), style: captionStyle);
            } else {
              caption = Text(tr('No record'), style: captionStyle);
            }
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr(title), style: captionStyle),
              const SizedBox(height: 4),
              value,
              ?caption,
            ],
          );
        },
      ),
    );
  }

  Widget _buildDistributionCard() {
    final isDuration = _selectedDistributionType == DistributionType.duration;
    final chartData = isDuration ? _durationData : _distanceData;
    final orderedKeys = isDuration
        ? ['~1h', '1–3h', '3–6h', '6–10h', '10–14h', '14h+']
        : [
            '~500km',
            '500-1,500km',
            '1,500-4,000km',
            '4,000-8,000km',
            '8,000-12,000km',
            '12,000km+',
          ];

    return StatsCard(
      title: tr(
        isDuration
            ? 'Flight Duration Distribution'
            : 'Flight Distance Distribution',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatsTabs(
            labels: [tr('Duration'), tr('Distance')],
            selected: _selectedDistributionType.index,
            onChanged: (index) => setState(
              () => _selectedDistributionType = DistributionType.values[index],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 120,
            child: _buildGenericBarChart(
              chartData: chartData,
              orderedKeys: orderedKeys,
              yAxisUnit: 'flights',
              getCategoryLabel: (index, key) {
                if (isDuration) {
                  return key.replaceAll('–', '-');
                } else {
                  String formattedKey = key
                      .replaceAll('km', '')
                      .replaceAll(',', '')
                      .trim();
                  if (formattedKey.startsWith('~')) {
                    return '~0.5k';
                  } else if (formattedKey.endsWith('+')) {
                    return '12k+';
                  } else if (formattedKey.contains('-')) {
                    final parts = formattedKey.split('-');
                    final start = (double.tryParse(parts[0]) ?? 0) / 1000;
                    final end = (double.tryParse(parts[1]) ?? 0) / 1000;
                    final startStr = start
                        .toStringAsFixed(1)
                        .replaceAll(RegExp(r'\.0$'), '');
                    final endStr = end
                        .toStringAsFixed(1)
                        .replaceAll(RegExp(r'\.0$'), '');
                    return '$startStr-${endStr}k';
                  }
                  return key;
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScatterPlotCard() {
    double? maxXValue;
    double? maxYValue;

    if (_scatterPlotData.isNotEmpty) {
      maxXValue = _scatterPlotData
          .map((p) => p.durationMinutes)
          .reduce((a, b) => a > b ? a : b);
      maxYValue = _scatterPlotData
          .map((p) => p.distanceKm)
          .reduce((a, b) => a > b ? a : b);
    }

    return StatsCard(
      title: tr('Duration vs Distance'),
      child: SizedBox(
        height: 260,
        child: _scatterPlotData.isEmpty
            ? Center(
                child: Text(
                  tr('No flight data for scatter plot.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: StatsColors.grey),
                ),
              )
            : ScatterChart(
                ScatterChartData(
                  scatterSpots: _scatterPlotData.map((point) {
                    return ScatterSpot(
                      point.durationMinutes,
                      point.distanceKm,
                      dotPainter: FlDotCirclePainter(
                        radius: 5,
                        color: point.color,
                      ),
                    );
                  }).toList(),
                  minX: 0,
                  minY: 0,
                  maxX: maxXValue != null ? maxXValue * 1.1 : 360, // 10% 여유
                  maxY: maxYValue != null ? maxYValue * 1.1 : 10000,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: true,
                    drawHorizontalLine: true,
                    getDrawingHorizontalLine: (value) =>
                        FlLine(color: StatsColors.line, strokeWidth: 1),
                    getDrawingVerticalLine: (value) =>
                        FlLine(color: StatsColors.line, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border.all(color: StatsColors.line),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      axisNameWidget: Text(
                        tr('Distance (km)'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          if (value.toInt() % (meta.max ~/ 4) != 0 ||
                              value == meta.max ||
                              value == meta.min)
                            return const SizedBox();
                          return Text(
                            tr((value / 1000).toStringAsFixed(0) + 'k'),
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      axisNameWidget: Text(
                        tr('Duration (hours)'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        interval: 120,
                        getTitlesWidget: (value, meta) {
                          if (value == meta.min || value == meta.max)
                            return const SizedBox();
                          return Text(
                            tr((value / 60).toStringAsFixed(0) + 'h'),
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  scatterTouchData: ScatterTouchData(
                    enabled: true,
                    handleBuiltInTouches: true,
                    touchSpotThreshold: 16.0,
                    touchCallback: (event, response) {
                      if (event is FlTapDownEvent) {
                        if (response?.touchedSpot != null) {
                          final spotIndex = response!.touchedSpot!.spotIndex;
                          setState(() {
                            _touchedFlightLog =
                                _scatterPlotData[spotIndex].flight;
                          });
                        } else {
                          setState(() {
                            _touchedFlightLog = null;
                          });
                        }
                      }
                    },
                    touchTooltipData: ScatterTouchTooltipData(
                      getTooltipItems: (touchedSpot) {
                        final foundPoint = _scatterPlotData.firstWhereOrNull(
                          (p) =>
                              p.durationMinutes == touchedSpot.x &&
                              p.distanceKm == touchedSpot.y,
                        );

                        if (foundPoint != null) {
                          return ScatterTooltipItem(
                            '${foundPoint.flight.airlineName ?? tr('Unknown')} ${foundPoint.flight.flightNumber}\n${(foundPoint.durationMinutes / 60).toStringAsFixed(1)}h / ${foundPoint.distanceKm.toStringAsFixed(0)}km',
                            textStyle: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildScatterInfoPanel() {
    if (_touchedFlightLog == null) {
      return const SizedBox.shrink();
    }
    final log = _touchedFlightLog!;
    return StatsCard(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                AddFlightLogScreen(initialLog: log, isEditing: true),
          ),
        );
      },
      child: Row(
        children: [
          const Icon(Icons.flight_takeoff, color: StatsColors.frequency),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('${log.airlineName ?? 'Unknown'} ${log.flightNumber}'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: StatsColors.ink,
                  ),
                ),
                Text(
                  tr(
                    '${log.date} / ${flagIata(log.departureIata)} → ${flagIata(log.arrivalIata)}',
                  ),
                  style: const TextStyle(fontSize: 12, color: StatsColors.grey),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: StatsColors.grey),
        ],
      ),
    );
  }

  Widget _buildFrequencyBarChart() {
    return _buildGenericBarChart(
      chartData: _chartData,
      orderedKeys: _getOrderedKeys(),
      isTimeChart: _selectedChartType == FrequencyChartType.hour,
      yAxisUnit: _selectedStatSource == StatSource.flights
          ? 'flights'
          : 'visits',
      getCategoryLabel: (index, key) {
        switch (_selectedChartType) {
          case FrequencyChartType.year:
            return key.length > 2 ? key.substring(2) : key;
          case FrequencyChartType.month:
            return key.substring(0, 3);
          case FrequencyChartType.hour:
            if (index % 3 != 0) return null;
            return index.toString();
          default:
            return key;
        }
      },
    );
  }

  /// Rounded bars with the tallest one solid; values are in the tooltip.
  Widget _buildGenericBarChart({
    required Map<String, int> chartData,
    List<String>? orderedKeys,
    bool isTimeChart = false,
    String? yAxisUnit,
    String? Function(int index, String key)? getCategoryLabel,
  }) {
    if (chartData.values.every((v) => v == 0)) {
      return Center(
        child: Text(
          tr('No data to display.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: StatsColors.grey),
        ),
      );
    }

    final keys = orderedKeys ?? chartData.keys.toList();
    final top = chartData.values.reduce(math.max);

    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = constraints.maxWidth / math.max(1, keys.length);
        // Hourly charts only label every third bar, so those get more room.
        final labelWidth = isTimeChart ? slot * 3 : slot;

        return BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: top.toDouble(),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipColor: (_) => StatsColors.ink,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  String key = keys[group.x.toInt()];
                  String displayValue = rod.toY.toInt().toString();
                  if (yAxisUnit != null) {
                    displayValue += ' $yAxisUnit';
                  }

                  if (isTimeChart) {
                    final hour = int.parse(key);
                    final nextHour = (hour + 1) % 24;
                    key =
                        '${hour.toString().padLeft(2, '0')}:00~${nextHour.toString().padLeft(2, '0')}:00';
                  }
                  return BarTooltipItem(
                    '${tr(key)}\n',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    children: <TextSpan>[
                      TextSpan(
                        text: tr(displayValue),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              leftTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  getTitlesWidget: (double value, TitleMeta meta) {
                    final index = value.toInt();
                    if (index < 0 || index >= keys.length) {
                      return const SizedBox();
                    }
                    final key = keys[index];
                    final text = getCategoryLabel != null
                        ? getCategoryLabel(index, key)
                        : key;
                    if (text == null) return const SizedBox();

                    return SideTitleWidget(
                      axisSide: meta.axisSide,
                      space: 6,
                      child: SizedBox(
                        width: labelWidth,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tr(text),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 10,
                              color: StatsColors.grey,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
            barGroups: [
              for (var i = 0; i < keys.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: (chartData[keys[i]] ?? 0).toDouble(),
                      color: (chartData[keys[i]] ?? 0) == top
                          ? StatsColors.frequency
                          : StatsColors.frequency.withValues(alpha: .35),
                      width: math.min(28, slot * .72),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  List<String> _getOrderedKeys() {
    switch (_selectedChartType) {
      case FrequencyChartType.year:
        if (_chartData.keys.isEmpty) return [];
        final years = _chartData.keys.map(int.parse).toList()..sort();
        return years.map((y) => y.toString()).toList();
      case FrequencyChartType.month:
        return const [
          'January',
          'February',
          'March',
          'April',
          'May',
          'June',
          'July',
          'August',
          'September',
          'October',
          'November',
          'December',
        ];
      case FrequencyChartType.dayOfWeek:
        return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      case FrequencyChartType.hour:
        return List.generate(24, (i) => i.toString());
    }
  }
}

// ⭐️ [신규] 가장 흔한 노선 랭킹 위젯
class _MostFrequentRoutesCard extends StatefulWidget {
  final AirlineProvider airlineProvider;
  final AirportProvider airportProvider;

  const _MostFrequentRoutesCard({
    required this.airlineProvider,
    required this.airportProvider,
  });

  @override
  State<_MostFrequentRoutesCard> createState() =>
      _MostFrequentRoutesCardState();
}

class _MostFrequentRoutesCardState extends State<_MostFrequentRoutesCard> {
  int _selectedSegment = 0; // 0: By Airport, 1: By Country
  List<MapEntry<String, int>> _rankedAirportRoutes = [];
  List<MapEntry<String, int>> _rankedCountryRoutes = [];
  bool _didPrepareRankings = false;
  final Color _wineColor = Colors.red.shade800;
  Map<String, String> _countryNameToContinentMap = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didPrepareRankings) {
      _prepareRouteRankings();
      _didPrepareRankings = true;
    }
  }

  @override
  void didUpdateWidget(covariant _MostFrequentRoutesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.airlineProvider != oldWidget.airlineProvider ||
        widget.airportProvider != oldWidget.airportProvider) {
      _prepareRouteRankings();
    }
  }

  void _prepareRouteRankings() {
    final allLogs = widget.airlineProvider.allFlightLogs;
    final iataToAirportMap = {
      for (var airport in widget.airportProvider.allAirports)
        airport.iataCode: airport,
    };
    final countryProvider = Provider.of<CountryProvider>(
      context,
      listen: false,
    );
    final countryCodeToNameMap = {
      for (var c in countryProvider.allCountries) c.isoA2: c.name,
    }..addAll({for (var c in countryProvider.allCountries) c.isoA3: c.name});

    _countryNameToContinentMap = {
      for (var c in countryProvider.allCountries)
        if (c.continent != null) c.name: c.continent!,
    };

    final Map<String, int> airportRouteCounts = {};
    final Map<String, int> countryRouteCounts = {};

    for (final log in allLogs) {
      if (log.departureIata == null ||
          log.arrivalIata == null ||
          log.isCanceled)
        continue;

      final depIata = log.departureIata!;
      final arrIata = log.arrivalIata!;

      if (depIata.isEmpty || arrIata.isEmpty || depIata == arrIata) continue;

      final depAirport = iataToAirportMap[depIata];
      final arrAirport = iataToAirportMap[arrIata];

      // Airport 랭킹에서 IATA 코드가 아닌 (예: 도시명) 항목 제외
      if (depIata.length == 3 &&
          arrIata.length == 3 &&
          depAirport != null &&
          arrAirport != null) {
        final airportPair = [depIata, arrIata]..sort();
        final airportRouteKey = airportPair.join('-');
        airportRouteCounts[airportRouteKey] =
            (airportRouteCounts[airportRouteKey] ?? 0) + 1;
      }

      if (depAirport != null && arrAirport != null) {
        final depCountryCode = depAirport.country;
        final arrCountryCode = arrAirport.country;

        final depCountry =
            countryCodeToNameMap[depCountryCode] ?? depCountryCode;
        final arrCountry =
            countryCodeToNameMap[arrCountryCode] ?? arrCountryCode;

        if (depCountry == arrCountry) continue; // 국내선 제외

        final countryPair = [depCountry, arrCountry]..sort();
        final countryRouteKey = countryPair.join('-');
        countryRouteCounts[countryRouteKey] =
            (countryRouteCounts[countryRouteKey] ?? 0) + 1;
      }
    }

    // setState를 호출하여 UI를 업데이트
    if (mounted) {
      setState(() {
        _rankedAirportRoutes = airportRouteCounts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        _rankedCountryRoutes = countryRouteCounts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final displayList = _selectedSegment == 0
        ? _rankedAirportRoutes
        : _rankedCountryRoutes;
    final iataToAirportMap = {
      for (var airport in widget.airportProvider.allAirports)
        airport.iataCode: airport,
    };
    final count = math.min(displayList.length, 20);

    return StatsCard(
      title: tr('Frequent Routes'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatsTabs(
            labels: [tr('Airport'), tr('Country')],
            selected: _selectedSegment,
            onChanged: (index) => setState(() => _selectedSegment = index),
          ),
          const SizedBox(height: 6),
          if (displayList.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                tr('No route data available.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: StatsColors.grey),
              ),
            )
          else
            for (var index = 0; index < count; index++)
              _buildRouteRow(
                index,
                displayList[index],
                displayList.first.value,
                iataToAirportMap,
              ),
        ],
      ),
    );
  }

  Widget _buildRouteRow(
    int index,
    MapEntry<String, int> entry,
    int top,
    Map<String, Airport> iataToAirportMap,
  ) {
    final codes = entry.key.split('-');
    const swapIcon = Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.0),
      child: Icon(Icons.swap_horiz, color: StatsColors.grey, size: 18),
    );

    Widget title;

    if (_selectedSegment == 0) {
      // Airport
      Widget buildTappableIata(String iata) {
        final airport = iataToAirportMap[iata];
        return InkWell(
          onTap: airport == null
              ? null
              : () {
                  _showAirportDetailsInModal(context, airport);
                },
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            child: Text(
              flagIata(iata),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: StatsColors.ink,
              ),
            ),
          ),
        );
      }

      title = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            buildTappableIata(codes[0]),
            swapIcon,
            buildTappableIata(codes[1]),
          ],
        ),
      );
    } else {
      // Country
      final continentColors = Provider.of<CountryProvider>(
        context,
        listen: false,
      ).continentColors;

      Widget countryName(String country) => Flexible(
        child: Text(
          tr(country),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color:
                continentColors[_countryNameToContinentMap[country] ?? ''] ??
                StatsColors.ink,
          ),
        ),
      );

      title = Row(
        children: [countryName(codes[0]), swapIcon, countryName(codes[1])],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '#${index + 1}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: StatsColors.frequency,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: 8),
                    Text(
                      tr('${entry.value}'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: StatsColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: top <= 0 ? 0 : entry.value / top,
                    minHeight: 6,
                    color: StatsColors.frequency,
                    backgroundColor: StatsColors.line,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Start: Methods copied from airports_screen.dart (Not modified for logic, only for potential UI/style consistency) ---

  void _showAirportDetailsInModal(BuildContext context, Airport airport) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (BuildContext sheetContext) {
        return Consumer<AirportProvider>(
          builder: (context, provider, child) {
            final useCount = provider.getVisitCount(airport.iataCode);
            final isHub = provider.isHub(airport.iataCode);

            return FractionallySizedBox(
              heightFactor: 0.8,
              child: Column(
                children: [
                  Container(
                    color: StatsColors.frequency,
                    padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top,
                      left: 16,
                      right: 8,
                      bottom: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(sheetContext),
                              child: Text(
                                tr('Cancel'),
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(sheetContext),
                              child: Text(
                                tr('Done'),
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: StatsColors.frequency,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr('${airport.name} (${flagIata(airport.iataCode)})'),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                        ),
                        Text(
                          tr(
                            '${airport.country} | Uses: $useCount | Hub: ${isHub ? 'Yes' : 'No'}',
                          ),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                      child: _buildUseDetails(context, airport, provider),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildUseDetails(
    BuildContext context,
    Airport airport,
    AirportProvider provider,
  ) {
    final uses = provider.getVisitEntries(airport.iataCode);
    final currentRating = provider.getRating(airport.iataCode);
    final isHub = provider.isHub(airport.iataCode);
    final loungeVisitCount = provider.getLoungeVisitCount(airport.iataCode);
    final averageLoungeRating = provider.getAverageLoungeRating(
      airport.iataCode,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.star, color: Colors.amber),
                  const SizedBox(width: 8),
                  Text(tr('My Hub')),
                  Checkbox(
                    value: isHub,
                    onChanged: (bool? value) {
                      provider.updateHubStatus(
                        airport.iataCode,
                        value ?? false,
                      );
                    },
                  ),
                ],
              ),
              const Divider(height: 10),
              Row(
                children: [
                  Icon(Icons.wine_bar, color: _wineColor),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      tr('Business Lounge: $loungeVisitCount Visits'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (loungeVisitCount > 0)
                Padding(
                  padding: const EdgeInsets.only(
                    left: 16.0,
                    right: 16.0,
                    top: 4.0,
                    bottom: 8.0,
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          tr('Average Rating: '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      Icon(Icons.wine_bar, color: _wineColor, size: 20),
                      Text(
                        tr(' (${averageLoungeRating.toStringAsFixed(1)})'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                tr('My Rating'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              IconButton(
                icon: const Icon(Icons.note_alt_outlined, color: Colors.grey),
                onPressed: () =>
                    _showMemoAndPhotoDialog(context, airport.iataCode),
                tooltip: tr('Add Memo and Photos'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RatingBar.builder(
            initialRating: currentRating,
            minRating: 0,
            direction: Axis.horizontal,
            allowHalfRating: true,
            itemCount: 5,
            itemSize: 28.0,
            itemPadding: const EdgeInsets.symmetric(horizontal: 4.0),
            itemBuilder: (context, _) =>
                Icon(Icons.airplanemode_active, color: StatsColors.frequency),
            onRatingUpdate: (rating) {
              provider.updateRating(airport.iataCode, rating);
            },
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  tr('History (${uses.length} uses)'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: Text(tr('Add Use')),
                onPressed: () {
                  provider.addVisitEntry(airport.iataCode);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (uses.isNotEmpty)
            ...uses.asMap().entries.map((entry) {
              final index = entry.key;
              final use = entry.value;
              final dateText =
                  (use.year?.toString() ?? '????') +
                  '/' +
                  (use.month?.toString().padLeft(2, '0') ?? '??') +
                  '/' +
                  (use.day?.toString().padLeft(2, '0') ?? '??');

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4.0),
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDateSection(context, use, index, provider),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                tr('#${index + 1}: '),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                tr(dateText),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.note_alt_outlined,
                                  color: Colors.grey,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => _showMemoAndPhotoDialog(
                                  context,
                                  airport.iataCode,
                                  useIndex: index + 1,
                                ),
                                tooltip: tr('Add Memo for this Use'),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_forever,
                                  color: Colors.red,
                                ),
                                tooltip: tr('Remove this use'),
                                onPressed: () {
                                  provider.removeVisitEntry(
                                    airport.iataCode,
                                    index,
                                  );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                      const Divider(),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 30,
                                  child: Transform.scale(
                                    scale: 0.8,
                                    alignment: Alignment.centerLeft,
                                    child: CheckboxListTile(
                                      title: Text(
                                        tr('Transfer'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      value: use.isTransfer,
                                      onChanged: (bool? value) {
                                        provider.updateVisitEntry(
                                          airport.iataCode,
                                          index,
                                          isTransfer: value,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 30,
                                  child: Transform.scale(
                                    scale: 0.8,
                                    alignment: Alignment.centerLeft,
                                    child: CheckboxListTile(
                                      title: Text(
                                        tr('Layover'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      value: use.isLayover,
                                      onChanged: (bool? value) {
                                        provider.updateVisitEntry(
                                          airport.iataCode,
                                          index,
                                          isLayover: value,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 30,
                                  child: Transform.scale(
                                    scale: 0.8,
                                    alignment: Alignment.centerLeft,
                                    child: CheckboxListTile(
                                      title: Text(
                                        tr('Stopover'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      value: use.isStopover,
                                      onChanged: (bool? value) {
                                        provider.updateVisitEntry(
                                          airport.iataCode,
                                          index,
                                          isStopover: value,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const VerticalDivider(),
                          Expanded(
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 30,
                                  child: Transform.scale(
                                    scale: 0.9,
                                    alignment: Alignment.centerLeft,
                                    child: CheckboxListTile(
                                      title: Text(
                                        tr('Lounge Use'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      secondary: Icon(
                                        Icons.wine_bar,
                                        color: _wineColor,
                                        size: 16,
                                      ),
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      value: use.isLoungeUsed,
                                      onChanged: (bool? value) {
                                        provider.updateVisitEntry(
                                          airport.iataCode,
                                          index,
                                          isLoungeUsed: value,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                if (use.isLoungeUsed)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 8.0,
                                      bottom: 8.0,
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              child: RatingBar.builder(
                                                initialRating:
                                                    use.loungeRating ?? 0.0,
                                                minRating: 0,
                                                direction: Axis.horizontal,
                                                allowHalfRating: true,
                                                itemCount: 5,
                                                itemSize: 20.0,
                                                itemPadding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 1.0,
                                                    ),
                                                itemBuilder: (context, _) =>
                                                    Icon(
                                                      Icons.wine_bar,
                                                      color: _wineColor,
                                                    ),
                                                onRatingUpdate: (rating) {
                                                  provider.updateVisitEntry(
                                                    airport.iataCode,
                                                    index,
                                                    loungeRating: rating,
                                                  );
                                                },
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.note_alt_outlined,
                                                color: Colors.grey,
                                                size: 20,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4.0,
                                                  ),
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed: () =>
                                                  _showMemoAndPhotoDialog(
                                                    context,
                                                    airport.iataCode,
                                                    useIndex: index + 1,
                                                    isForLounge: true,
                                                  ),
                                              tooltip: tr(
                                                'Add Lounge Memo & Photos for this visit',
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Builder(
                                          builder: (context) {
                                            final totalMinutes =
                                                use.loungeDurationInMinutes ??
                                                0;
                                            final hours = totalMinutes ~/ 60;
                                            final minutes = totalMinutes % 60;
                                            final hourController =
                                                TextEditingController(
                                                  text: hours == 0
                                                      ? ''
                                                      : hours.toString(),
                                                );
                                            final minuteController =
                                                TextEditingController(
                                                  text: minutes == 0
                                                      ? ''
                                                      : minutes.toString(),
                                                );
                                            hourController.selection =
                                                TextSelection.fromPosition(
                                                  TextPosition(
                                                    offset: hourController
                                                        .text
                                                        .length,
                                                  ),
                                                );
                                            minuteController.selection =
                                                TextSelection.fromPosition(
                                                  TextPosition(
                                                    offset: minuteController
                                                        .text
                                                        .length,
                                                  ),
                                                );
                                            void updateDuration() {
                                              final h =
                                                  int.tryParse(
                                                    hourController.text,
                                                  ) ??
                                                  0;
                                              final m =
                                                  int.tryParse(
                                                    minuteController.text,
                                                  ) ??
                                                  0;
                                              final newTotalMinutes =
                                                  (h * 60) + m;
                                              if (use.loungeDurationInMinutes !=
                                                  newTotalMinutes) {
                                                provider.updateVisitEntry(
                                                  airport.iataCode,
                                                  index,
                                                  loungeDurationInMinutes:
                                                      newTotalMinutes > 0
                                                      ? newTotalMinutes
                                                      : null,
                                                );
                                              }
                                            }

                                            return Row(
                                              children: [
                                                Expanded(
                                                  child: TextFormField(
                                                    controller: hourController,
                                                    textAlign: TextAlign.center,
                                                    keyboardType:
                                                        TextInputType.number,
                                                    inputFormatters: [
                                                      FilteringTextInputFormatter
                                                          .digitsOnly,
                                                    ],
                                                    decoration: InputDecoration(
                                                      labelText: tr('H'),
                                                      isDense: true,
                                                      border:
                                                          OutlineInputBorder(),
                                                    ),
                                                    onChanged: (_) =>
                                                        updateDuration(),
                                                  ),
                                                ),
                                                Padding(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal: 4.0,
                                                  ),
                                                  child: Text(
                                                    tr(':'),
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  child: TextFormField(
                                                    controller:
                                                        minuteController,
                                                    textAlign: TextAlign.center,
                                                    keyboardType:
                                                        TextInputType.number,
                                                    inputFormatters: [
                                                      FilteringTextInputFormatter
                                                          .digitsOnly,
                                                    ],
                                                    decoration: InputDecoration(
                                                      labelText: tr('M'),
                                                      isDense: true,
                                                      border:
                                                          OutlineInputBorder(),
                                                    ),
                                                    onChanged: (_) =>
                                                        updateDuration(),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          if (uses.isEmpty)
            Padding(
              padding: EdgeInsets.only(top: 8.0),
              child: Center(
                child: Text(
                  tr('No uses recorded yet. Press "Add Use" to start.'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showMemoAndPhotoDialog(
    BuildContext context,
    String iataCode, {
    int? useIndex,
    bool isForLounge = false,
  }) {
    final provider = Provider.of<AirportProvider>(context, listen: false);
    final isPerUseMemo = useIndex != null;
    String initialMemo = '';
    List<String> initialPhotos = [];
    if (isForLounge && isPerUseMemo) {
      final visitEntry = provider.getVisitEntries(iataCode)[useIndex - 1];
      initialMemo = visitEntry.loungeMemo ?? '';
      initialPhotos = visitEntry.loungePhotos;
    } else if (isPerUseMemo) {
      initialMemo = 'Memo for use #$useIndex (Placeholder)';
      initialPhotos = [];
    } else {
      initialMemo = provider.getMemo(iataCode);
      initialPhotos = provider.getPhotos(iataCode);
    }
    final TextEditingController memoController = TextEditingController(
      text: initialMemo,
    );
    List<String> currentPhotos = List.from(initialPhotos);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            void _pickImage(ImageSource source) async {
              final picker = ImagePicker();
              final pickedFile = await picker.pickImage(source: source);
              if (pickedFile != null) {
                setStateDialog(() {
                  currentPhotos.add(pickedFile.path);
                });
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text(tr('Photo selected and path saved.'))),
                );
              } else {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text(tr('Image selection cancelled.'))),
                );
              }
            }

            return AlertDialog(
              title: Text(
                tr(
                  isForLounge && isPerUseMemo
                      ? 'Lounge Memo & Photos for Visit #${useIndex}'
                      : (isPerUseMemo
                            ? 'Memo & Photos for Use #$useIndex'
                            : 'Memo & Photos for $iataCode'),
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Memo:'),
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: memoController,
                      maxLines: 5,
                      minLines: 3,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: tr('Write your thoughts here...'),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      tr('Photos:'),
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        GestureDetector(
                          onTap: () {
                            showModalBottomSheet(
                              context: context,
                              builder: (BuildContext modalContext) {
                                return SafeArea(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      ListTile(
                                        leading: const Icon(
                                          Icons.photo_library,
                                        ),
                                        title: Text(tr('Photo Library')),
                                        onTap: () {
                                          Navigator.pop(modalContext);
                                          _pickImage(ImageSource.gallery);
                                        },
                                      ),
                                      ListTile(
                                        leading: const Icon(Icons.photo_camera),
                                        title: Text(tr('Camera')),
                                        onTap: () {
                                          Navigator.pop(modalContext);
                                          _pickImage(ImageSource.camera);
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              border: Border.all(color: Colors.grey.shade400),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo, color: Colors.blue),
                                  Text(
                                    tr('Add Photo'),
                                    style: TextStyle(fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        ...currentPhotos.asMap().entries.map((entry) {
                          return _buildPhotoPreview(entry.value, entry.key, (
                            index,
                          ) {
                            setStateDialog(() {
                              currentPhotos.removeAt(index);
                            });
                          });
                        }).toList(),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child: Text(tr('Cancel')),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
                ElevatedButton(
                  child: Text(tr('Save')),
                  onPressed: () {
                    if (isForLounge && isPerUseMemo) {
                      provider.updateVisitEntry(
                        iataCode,
                        useIndex - 1,
                        loungeMemo: memoController.text,
                        loungePhotos: currentPhotos,
                      );
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            tr('Lounge memo and photos for this visit saved.'),
                          ),
                        ),
                      );
                    } else if (isPerUseMemo) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            tr(
                              'Memo and photos for use saved (Model update required).',
                            ),
                          ),
                        ),
                      );
                    } else {
                      provider.updateMemoAndPhotos(
                        iataCode,
                        memoController.text,
                        currentPhotos,
                      );
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: Text(tr('Memo and photos saved.'))),
                      );
                    }
                    Navigator.of(dialogContext).pop();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPhotoPreview(
    String photoPath,
    int index,
    Function(int) onRemove,
  ) {
    final file = File(photoPath);
    bool fileExists = file.existsSync();
    return Stack(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: fileExists
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(file, fit: BoxFit.cover),
                )
              : Center(
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Text(
                      tr(
                        'File Not Found: ${photoPath.substring(photoPath.length > 8 ? photoPath.length - 8 : 0)}',
                      ),
                      style: const TextStyle(fontSize: 8, color: Colors.red),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
        ),
        Positioned(
          top: -8,
          right: -8,
          child: IconButton(
            icon: const Icon(Icons.remove_circle, color: Colors.red, size: 20),
            onPressed: () => onRemove(index),
          ),
        ),
      ],
    );
  }

  Widget _buildDateSection(
    BuildContext context,
    AirportVisitEntry use,
    int index,
    AirportProvider provider,
  ) {
    int? year = use.year;
    int? month = use.month;
    int? day = use.day;
    final years = [null, ...List.generate(80, (i) => DateTime.now().year - i)];
    final months = [null, ...List.generate(12, (i) => i + 1)];
    final days = [null, ...List.generate(31, (i) => i + 1)];
    final iataCode = provider.allAirports
        .firstWhere((a) => provider.getVisitEntries(a.iataCode).contains(use))
        .iataCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              tr('Visit Date'),
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.clear, size: 20),
              onPressed: () {
                provider.updateVisitEntry(
                  iataCode,
                  index,
                  year: null,
                  month: null,
                  day: null,
                );
              },
              tooltip: tr('Clear Date'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildDropdown<int>(
                'Year',
                year,
                years.cast<int?>(),
                (val) => provider.updateVisitEntry(iataCode, index, year: val),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildDropdown<int>(
                'Month',
                month,
                months.cast<int?>(),
                (val) => provider.updateVisitEntry(iataCode, index, month: val),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildDropdown<int>(
                'Day',
                day,
                days.cast<int?>(),
                (val) => provider.updateVisitEntry(iataCode, index, day: val),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDropdown<T>(
    String hint,
    T? value,
    List<T?> items,
    ValueChanged<T?> onChanged,
  ) {
    return DropdownButtonFormField<T>(
      isExpanded: true,
      value: value,
      isDense: true,
      decoration: InputDecoration(
        labelText: tr(hint),
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 12,
        ),
      ),
      items: items
          .map(
            (item) => DropdownMenuItem<T>(
              value: item,
              child: Text(
                tr(item?.toString() ?? 'Unknown'),
                style: TextStyle(
                  fontSize: (item == null) ? 11.0 : 15.0,
                  color: (item == null) ? Colors.grey.shade600 : null,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }

  // --- End: Methods copied from airports_screen.dart ---
}
