//lib/screens/flight_overview_stats_screen.dart

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/stats_kit.dart';

enum StatType { distance, duration, count }

enum LongestShortestPeriod { day, week, month, year, allTime }

enum MostFrequentPeriod { day, week, month, year }

class FlightOverviewStatsScreen extends StatefulWidget {
  const FlightOverviewStatsScreen({super.key});

  @override
  _FlightOverviewStatsScreenState createState() =>
      _FlightOverviewStatsScreenState();
}

class _FlightOverviewStatsScreenState extends State<FlightOverviewStatsScreen> {
  Map<String, Future<Map<String, double>>> _distanceStatsFutures = {};
  Map<String, Future<Map<String, double>>> _durationStatsFutures = {};
  Map<String, Future<Map<String, double>>> _countStatsFutures = {};
  Map<String, Future<Map<String, dynamic>>> _longestShortestDistanceFutures =
      {};
  Map<String, Future<Map<String, dynamic>>> _longestShortestDurationFutures =
      {};
  Map<MostFrequentPeriod, Future<Map<String, dynamic>>> _mostFrequentFutures =
      {};
  Future<Map<String, dynamic>>? _yearlyTrendFuture;

  bool _showAverageDistance = false;
  bool _showAverageDuration = false;

  StatType _selectedStatType = StatType.distance;
  LongestShortestPeriod _selectedLongestShortestPeriod =
      LongestShortestPeriod.allTime;
  MostFrequentPeriod _selectedMostFrequentPeriod = MostFrequentPeriod.month;
  int _interactiveYear = DateTime.now().year;
  int _longestShortestSelectedYear = DateTime.now().year;

  DateTime? _customStartDate;
  DateTime? _customEndDate;
  Future<Map<String, double>>? _customDistanceStatsFuture;
  Future<Map<String, double>>? _customDurationStatsFuture;
  Future<Map<String, double>>? _customCountStatsFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Flights also change on the screens opened from here.
    Provider.of<AirlineProvider>(context);
    _fetchStats();
    _fetchLongestShortestStatsForPeriod(_selectedLongestShortestPeriod);
    _fetchMostFrequentStats();
    _fetchYearlyTrendData();
  }

  Color _getStatTypeColor() {
    switch (_selectedStatType) {
      case StatType.distance:
        return StatsColors.overview;
      case StatType.duration:
        return StatsColors.purple;
      case StatType.count:
        return StatsColors.transfer;
    }
  }

  // ---------------------------------------------------------------------------
  // 🚨 추가: 대형 숫자를 B/M/k 단위로 포맷팅하는 헬퍼 함수
  // ---------------------------------------------------------------------------
  String _formatLargeNumber(double value, {int precision = 0}) {
    if (value >= 1000000000) {
      return (value / 1000000000).toStringAsFixed(precision) + 'B';
    } else if (value >= 1000000) {
      return (value / 1000000).toStringAsFixed(precision) + 'M';
    } else if (value >= 1000) {
      return (value / 1000).toStringAsFixed(precision) + 'k';
    } else {
      return value.toStringAsFixed(precision);
    }
  }

  // 거리 파싱 헬퍼
  double _getDistanceValue(FlightLog flight, AirportProvider airportProvider) {
    try {
      final dep = airportProvider.allAirports.firstWhere(
        (e) => e.iataCode == flight.departureIata,
        orElse: () => Airport(
          iataCode: '',
          name: '',
          country: '',
          latitude: 0,
          longitude: 0,
        ),
      );
      final arr = airportProvider.allAirports.firstWhere(
        (e) => e.iataCode == flight.arrivalIata,
        orElse: () => Airport(
          iataCode: '',
          name: '',
          country: '',
          latitude: 0,
          longitude: 0,
        ),
      );

      if (dep.iataCode.isEmpty || arr.iataCode.isEmpty) return -1;
      if (dep.latitude == 0 && dep.longitude == 0) return -1;
      if (arr.latitude == 0 && arr.longitude == 0) return -1;

      return _haversineDistance(
        dep.latitude,
        dep.longitude,
        arr.latitude,
        arr.longitude,
      );
    } catch (e) {
      return -1;
    }
  }

  // 시간 파싱 헬퍼 (다양한 포맷 지원 강화)
  int _getDurationValue(FlightLog flight) {
    if (flight.duration == null || flight.duration!.isEmpty) return -1;

    String d = flight.duration!.trim();

    try {
      // 1. "HH:MM" 형식
      if (d.contains(':')) {
        final parts = d.split(':');
        if (parts.length >= 2) {
          final h = int.tryParse(parts[0].trim()) ?? 0;
          final m = int.tryParse(parts[1].trim()) ?? 0;
          final total = h * 60 + m;
          return total > 0 ? total : -1;
        }
      }

      // 2. "Xh Ym" 형식
      if (d.toLowerCase().contains('h') || d.toLowerCase().contains('m')) {
        int h = 0;
        int m = 0;

        final hMatch = RegExp(r'(\d+)\s*h', caseSensitive: false).firstMatch(d);
        if (hMatch != null) {
          h = int.parse(hMatch.group(1)!);
        }

        final mMatch = RegExp(r'(\d+)\s*m', caseSensitive: false).firstMatch(d);
        if (mMatch != null) {
          m = int.parse(mMatch.group(1)!);
        }

        final total = h * 60 + m;
        return total > 0 ? total : -1;
      }

      // 3. 숫자만 있는 경우 (분 단위로 간주)
      final val = int.tryParse(d);
      if (val != null && val > 0) return val;
    } catch (e) {
      return -1;
    }

    return -1;
  }

  static DateTime? _parseLogDate(String? raw) {
    if (raw == null) return null;
    final s = raw.trim();
    if (s.isEmpty || s.toLowerCase() == 'unknown' || s == 'N/A') return null;
    final full = DateTime.tryParse(s);
    if (full != null) return DateTime(full.year, full.month, full.day);
    final ym = RegExp(r'^(\d{4})[-/.](\d{1,2})$').firstMatch(s);
    if (ym != null) {
      final y = int.parse(ym[1]!), m = int.parse(ym[2]!);
      if (m >= 1 && m <= 12) return DateTime(y, m, 1);
    }
    final yOnly = RegExp(r'^(\d{4})$').firstMatch(s);
    if (yOnly != null) return DateTime(int.parse(yOnly[1]!), 1, 1);
    return null;
  }

  /// Whether [log] was flown in the period. By default future flights after
  /// today are excluded unless [allowFuture] is true (Custom calendar range).
  static bool _isFlownBetween(
    FlightLog log,
    DateTime? start,
    DateTime? end, {
    bool allowFuture = false,
  }) {
    if (log.isCanceled) return false;
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final date = _parseLogDate(log.date);
    if (start == null && end == null) {
      return date == null || allowFuture || !date.isAfter(endOfToday);
    }
    if (date == null) return false;
    final effectiveStart = start == null
        ? null
        : DateTime(start.year, start.month, start.day);
    var effectiveEnd = end == null
        ? (allowFuture ? null : endOfToday)
        : DateTime(end.year, end.month, end.day, 23, 59, 59);
    if (!allowFuture &&
        (effectiveEnd == null || effectiveEnd.isAfter(endOfToday))) {
      effectiveEnd = endOfToday;
    }
    return (effectiveStart == null || !date.isBefore(effectiveStart)) &&
        (effectiveEnd == null || !date.isAfter(effectiveEnd));
  }

  Future<Map<String, double>> _calculateCountStatsLocally({
    DateTime? startDate,
    DateTime? endDate,
    required AirlineProvider airlineProvider,
    bool allowFuture = false,
  }) async {
    var total = 0;
    for (final log in airlineProvider.allFlightLogs) {
      if (_isFlownBetween(
        log,
        startDate,
        endDate,
        allowFuture: allowFuture,
      )) {
        total += log.times;
      }
    }
    return {'total': total.toDouble()};
  }

  /// The busiest and the quietest period with flights, as MapEntry(key, count).
  Future<Map<String, dynamic>> _findMostFrequentLocally(
    MostFrequentPeriod period,
    AirlineProvider airlineProvider,
  ) async {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final counts = <String, int>{};
    for (final log in airlineProvider.allFlightLogs) {
      final date = period == MostFrequentPeriod.year
          ? _parseLogDate(log.date)
          : DateTime.tryParse(log.date);
      if (log.isCanceled || date == null || date.isAfter(endOfToday)) continue;
      final key = _periodKey(period, date);
      counts[key] = (counts[key] ?? 0) + log.times;
    }
    if (counts.isEmpty) return {};
    // The latest period wins a tie.
    final entries = counts.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    final most = entries.reduce((a, b) => b.value > a.value ? b : a);
    final least = entries.reduce((a, b) => b.value < a.value ? b : a);
    return {'most': most, 'least': least.key == most.key ? null : least};
  }

  static String _periodKey(MostFrequentPeriod period, DateTime date) {
    String two(int n) => n.toString().padLeft(2, '0');
    switch (period) {
      case MostFrequentPeriod.day:
        return '${date.year}-${two(date.month)}-${two(date.day)}';
      case MostFrequentPeriod.week:
        // ISO week: it belongs to the year its Thursday is in.
        final thursday = DateTime.utc(
          date.year,
          date.month,
          date.day + 4 - date.weekday,
        );
        final days = thursday.difference(DateTime.utc(thursday.year)).inDays;
        return '${thursday.year}-W${two(days ~/ 7 + 1)}';
      case MostFrequentPeriod.month:
        return '${date.year}-${two(date.month)}';
      case MostFrequentPeriod.year:
        return '${date.year}';
    }
  }

  // 로컬 거리 통계 계산 (N/A 제외)
  Future<Map<String, double>> _calculateDistanceStatsLocally({
    DateTime? startDate,
    DateTime? endDate,
    required AirportProvider airportProvider,
    required AirlineProvider airlineProvider,
    bool allowFuture = false,
  }) async {
    double totalDistance = 0;
    int validCount = 0;

    for (var log in airlineProvider.allFlightLogs) {
      if (!_isFlownBetween(
        log,
        startDate,
        endDate,
        allowFuture: allowFuture,
      )) {
        continue;
      }

      final distance = _getDistanceValue(log, airportProvider);
      if (distance > 0) {
        totalDistance += distance * log.times;
        validCount += log.times;
      }
    }

    double average = validCount > 0 ? totalDistance / validCount : 0;
    return {'total': totalDistance, 'average': average};
  }

  // 로컬 시간 통계 계산 (N/A 제외)
  Future<Map<String, double>> _calculateDurationStatsLocally({
    DateTime? startDate,
    DateTime? endDate,
    required AirlineProvider airlineProvider,
    bool allowFuture = false,
  }) async {
    double totalMinutes = 0;
    int validCount = 0;

    for (var log in airlineProvider.allFlightLogs) {
      if (!_isFlownBetween(
        log,
        startDate,
        endDate,
        allowFuture: allowFuture,
      )) {
        continue;
      }

      final minutes = _getDurationValue(log);
      if (minutes > 0) {
        totalMinutes += minutes * log.times;
        validCount += log.times;
      }
    }

    double average = validCount > 0 ? totalMinutes / validCount : 0;
    return {'total': totalMinutes / 60.0, 'average': (average / 60.0)};
  }

  // 로컬 Longest/Shortest Distance (N/A 제외)
  Future<Map<String, dynamic>> _findLongestShortestDistanceLocally({
    DateTime? startDate,
    DateTime? endDate,
    required AirportProvider airportProvider,
    required AirlineProvider airlineProvider,
  }) async {
    FlightLog? longest;
    FlightLog? shortest;
    double maxDist = -1;
    double minDist = double.infinity;

    for (var log in airlineProvider.allFlightLogs) {
      if (!_isFlownBetween(log, startDate, endDate)) continue;

      final dist = _getDistanceValue(log, airportProvider);
      if (dist <= 0) continue;

      if (dist > maxDist) {
        maxDist = dist;
        longest = log;
      }
      if (dist < minDist) {
        minDist = dist;
        shortest = log;
      }
    }

    if (minDist == double.infinity) shortest = null;

    return {'longest': longest, 'shortest': shortest};
  }

  // 로컬 Longest/Shortest Duration (N/A 제외)
  Future<Map<String, dynamic>> _findLongestShortestDurationLocally({
    DateTime? startDate,
    DateTime? endDate,
    required AirlineProvider airlineProvider,
  }) async {
    FlightLog? longest;
    FlightLog? shortest;
    int maxMin = -1;
    int minMin = 999999;

    for (var log in airlineProvider.allFlightLogs) {
      if (!_isFlownBetween(log, startDate, endDate)) continue;

      final mins = _getDurationValue(log);
      if (mins <= 0) continue;

      if (mins > maxMin) {
        maxMin = mins;
        longest = log;
      }
      if (mins < minMin) {
        minMin = mins;
        shortest = log;
      }
    }

    if (minMin == 999999) shortest = null;

    return {'longest': longest, 'shortest': shortest};
  }

  // ---------------------------------------------------------------------------

  void _fetchMostFrequentStats() {
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );
    setState(() {
      _mostFrequentFutures = {
        for (final period in MostFrequentPeriod.values)
          period: _findMostFrequentLocally(period, airlineProvider),
      };
    });
  }

  void _fetchStats() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final startOfLast7Days = today.subtract(const Duration(days: 7));
    final startOfLast30Days = today.subtract(const Duration(days: 30));
    final startOfLast365Days = today.subtract(const Duration(days: 365));
    final startOfYear = DateTime(_interactiveYear, 1, 1);
    final endOfYear = DateTime(_interactiveYear, 12, 31, 23, 59, 59);

    final airportProvider = Provider.of<AirportProvider>(
      context,
      listen: false,
    );
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );

    setState(() {
      _distanceStatsFutures = {
        'Last 7 Days': _calculateDistanceStatsLocally(
          startDate: startOfLast7Days,
          endDate: endOfToday,
          airportProvider: airportProvider,
          airlineProvider: airlineProvider,
        ),
        'Last 30 Days': _calculateDistanceStatsLocally(
          startDate: startOfLast30Days,
          endDate: endOfToday,
          airportProvider: airportProvider,
          airlineProvider: airlineProvider,
        ),
        'Last 365 Days': _calculateDistanceStatsLocally(
          startDate: startOfLast365Days,
          endDate: endOfToday,
          airportProvider: airportProvider,
          airlineProvider: airlineProvider,
        ),
        '$_interactiveYear': _calculateDistanceStatsLocally(
          startDate: startOfYear,
          endDate: endOfYear,
          airportProvider: airportProvider,
          airlineProvider: airlineProvider,
        ),
        'All Time': _calculateDistanceStatsLocally(
          airportProvider: airportProvider,
          airlineProvider: airlineProvider,
        ),
      };

      _durationStatsFutures = {
        'Last 7 Days': _calculateDurationStatsLocally(
          startDate: startOfLast7Days,
          endDate: endOfToday,
          airlineProvider: airlineProvider,
        ),
        'Last 30 Days': _calculateDurationStatsLocally(
          startDate: startOfLast30Days,
          endDate: endOfToday,
          airlineProvider: airlineProvider,
        ),
        'Last 365 Days': _calculateDurationStatsLocally(
          startDate: startOfLast365Days,
          endDate: endOfToday,
          airlineProvider: airlineProvider,
        ),
        '$_interactiveYear': _calculateDurationStatsLocally(
          startDate: startOfYear,
          endDate: endOfYear,
          airlineProvider: airlineProvider,
        ),
        'All Time': _calculateDurationStatsLocally(
          airlineProvider: airlineProvider,
        ),
      };

      _countStatsFutures = {
        'Last 7 Days': _calculateCountStatsLocally(
          airlineProvider: airlineProvider,
          startDate: startOfLast7Days,
          endDate: endOfToday,
        ),
        'Last 30 Days': _calculateCountStatsLocally(
          airlineProvider: airlineProvider,
          startDate: startOfLast30Days,
          endDate: endOfToday,
        ),
        'Last 365 Days': _calculateCountStatsLocally(
          airlineProvider: airlineProvider,
          startDate: startOfLast365Days,
          endDate: endOfToday,
        ),
        '$_interactiveYear': _calculateCountStatsLocally(
          airlineProvider: airlineProvider,
          startDate: startOfYear,
          endDate: endOfYear,
        ),
        'All Time': _calculateCountStatsLocally(
          airlineProvider: airlineProvider,
        ),
      };
    });
  }

  void _fetchLongestShortestStatsForPeriod(LongestShortestPeriod period) {
    final now = DateTime.now();
    DateTime? startDate;
    DateTime? endDate = now;

    switch (period) {
      case LongestShortestPeriod.day:
        startDate = DateTime(now.year, now.month, now.day);
        break;
      case LongestShortestPeriod.week:
        startDate = DateTime(
          now.year,
          now.month,
          now.day - (now.weekday - 1),
        );
        break;
      case LongestShortestPeriod.month:
        startDate = DateTime(now.year, now.month, 1);
        break;
      case LongestShortestPeriod.year:
        startDate = DateTime(_longestShortestSelectedYear, 1, 1);
        endDate = DateTime(_longestShortestSelectedYear, 12, 31, 23, 59, 59);
        break;
      case LongestShortestPeriod.allTime:
        startDate = null;
        endDate = null;
        break;
    }

    final airportProvider = Provider.of<AirportProvider>(
      context,
      listen: false,
    );
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );

    setState(() {
      _longestShortestDistanceFutures = {
        'All Time': _findLongestShortestDistanceLocally(
          startDate: startDate,
          endDate: endDate,
          airportProvider: airportProvider,
          airlineProvider: airlineProvider,
        ),
      };
      _longestShortestDurationFutures = {
        'All Time': _findLongestShortestDurationLocally(
          startDate: startDate,
          endDate: endDate,
          airlineProvider: airlineProvider,
        ),
      };
    });
  }

  void _fetchYearlyTrendData() {
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );
    final airportProvider = Provider.of<AirportProvider>(
      context,
      listen: false,
    );
    setState(() {
      _yearlyTrendFuture = _calculateYearlyTrendData(
        airlineProvider: airlineProvider,
        airportProvider: airportProvider,
      );
    });
  }

  Future<Map<String, dynamic>> _calculateYearlyTrendData({
    required AirlineProvider airlineProvider,
    required AirportProvider airportProvider,
  }) async {
    final allLogs = airlineProvider.allFlightLogs;
    final currentYear = DateTime.now().year;
    final startYear = currentYear - 9; // 최근 10년

    // 초기화 맵
    final Map<int, double> yearlyDistance = {};
    final Map<int, double> yearlyDuration = {}; // Minutes
    final Map<int, int> yearlyCount = {};
    // Flights with a known distance or duration, for the averages.
    final Map<int, int> withDistance = {};
    final Map<int, int> withDuration = {};

    for (int year = startYear; year <= currentYear; year++) {
      yearlyDistance[year] = 0.0;
      yearlyDuration[year] = 0.0;
      yearlyCount[year] = 0;
    }

    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    for (var log in allLogs) {
      if (log.isCanceled || log.date == 'Unknown') continue;

      final logDate = _parseLogDate(log.date);
      if (logDate == null || logDate.isAfter(endOfToday)) continue;
      final year = logDate.year;

      if (year >= startYear && year <= currentYear) {
        // 1. Distance Calculation (N/A excluded)
        final distance = _getDistanceValue(log, airportProvider);
        if (distance > 0) {
          yearlyDistance[year] =
              (yearlyDistance[year] ?? 0.0) + distance * log.times;
          withDistance[year] = (withDistance[year] ?? 0) + log.times;
        }

        // 2. Duration Calculation (N/A excluded)
        final minutes = _getDurationValue(log);
        if (minutes > 0) {
          yearlyDuration[year] =
              (yearlyDuration[year] ?? 0.0) + minutes * log.times;
          withDuration[year] = (withDuration[year] ?? 0) + log.times;
        }

        // 3. Count Calculation
        yearlyCount[year] = (yearlyCount[year] ?? 0) + log.times;
      }
    }

    final List<Map<String, dynamic>> yearData = [];
    for (int year = startYear; year <= currentYear; year++) {
      yearData.add({
        'year': year,
        'count': yearlyCount[year] ?? 0,
        'distance': yearlyDistance[year] ?? 0.0,
        'duration': (yearlyDuration[year] ?? 0.0) / 60.0, // Minutes to Hours
        'distanceAverage':
            (yearlyDistance[year] ?? 0.0) / (withDistance[year] ?? 1),
        'durationAverage':
            (yearlyDuration[year] ?? 0.0) / 60.0 / (withDuration[year] ?? 1),
      });
    }

    return {'yearData': yearData};
  }

  Map<String, Future<Map<String, double>>> get _currentStatsFutures {
    switch (_selectedStatType) {
      case StatType.distance:
        return _distanceStatsFutures;
      case StatType.duration:
        return _durationStatsFutures;
      case StatType.count:
        return _countStatsFutures;
    }
  }

  bool get _showAverage {
    switch (_selectedStatType) {
      case StatType.distance:
        return _showAverageDistance;
      case StatType.duration:
        return _showAverageDuration;
      case StatType.count:
        // A flight count has no average per flight.
        return false;
    }
  }

  void _setShowAverage(bool value) {
    setState(() {
      if (_selectedStatType == StatType.distance) {
        _showAverageDistance = value;
      } else if (_selectedStatType == StatType.duration) {
        _showAverageDuration = value;
      }
    });
  }

  /// A total or average of the selected stat type, with its unit.
  String _formatStat(double value) {
    switch (_selectedStatType) {
      case StatType.distance:
        return tr('${_formatDistance(value)} km');
      case StatType.duration:
        return tr(_formatDuration(value));
      case StatType.count:
        return tr(_formatCount(value, isAverage: _showAverage));
    }
  }

  String _statText(AsyncSnapshot<Map<String, double>> snapshot) {
    if (snapshot.hasError) return tr('Error');
    final data = snapshot.data;
    if (data == null) {
      return snapshot.connectionState == ConnectionState.waiting
          ? '…'
          : tr('No data');
    }
    return _formatStat(data[_showAverage ? 'average' : 'total']!);
  }

  Widget _buildYearlyTrendCard() {
    final String valueKey;
    final String yAxisUnit;
    switch (_selectedStatType) {
      case StatType.distance:
        valueKey = 'distance';
        yAxisUnit = 'km';
      case StatType.duration:
        valueKey = 'duration';
        yAxisUnit = 'hours';
      case StatType.count:
        valueKey = 'count';
        yAxisUnit = 'flights';
    }

    return FutureBuilder<Map<String, dynamic>>(
      future: _yearlyTrendFuture,
      builder: (context, trend) {
        final yearData =
            trend.data?['yearData'] as List<Map<String, dynamic>>? ?? const [];
        final values = [
          for (final y in yearData)
            (y[_showAverage ? '${valueKey}Average' : valueKey] as num)
                .toDouble(),
        ];

        String emptyText = tr('No data available.');
        if (trend.hasError) {
          emptyText = tr('Error loading trend data.');
        } else if (trend.connectionState == ConnectionState.waiting) {
          emptyText = '…';
        } else if (yearData.isNotEmpty) {
          emptyText = tr('No ${valueKey} data in the last 10 years');
        }

        return FutureBuilder<Map<String, double>>(
          future: _currentStatsFutures['$_interactiveYear'],
          builder: (context, year) => StatsTrendCard(
            label: [
              tr('Yearly Trend (${valueKey})'),
              tr('Last 10 Years'),
              if (_showAverage) tr('Average'),
            ].join(' · '),
            value: _statText(year),
            unit: _selectedStatType == StatType.count && year.hasData
                ? tr('flights')
                : '',
            color: _getStatTypeColor(),
            values: trend.hasError ? const [] : values,
            bottomLabels: [for (final y in yearData) '${y['year']}'],
            emptyText: emptyText,
            trailing: _YearSelector(
              year: _interactiveYear,
              firstYear: _firstFlightYear(),
              onChanged: _selectYear,
            ),
            tooltipOf: (index) {
              final value = values[index];
              final formatted = _selectedStatType == StatType.duration
                  ? value.toStringAsFixed(_showAverage ? 1 : 0)
                  : _formatLargeNumber(value, precision: 1);
              return '${yearData[index]['year']}\n'
                  '${tr('$formatted $yAxisUnit')}';
            },
          ),
        );
      },
    );
  }

  /// The earliest year the year selector can go back to.
  int _firstFlightYear() {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    var first = now.year;
    final logs = Provider.of<AirlineProvider>(
      context,
      listen: false,
    ).allFlightLogs;
    for (final log in logs) {
      if (log.isCanceled) continue;
      final d = _parseLogDate(log.date);
      if (d != null && !d.isAfter(endOfToday) && d.year < first) first = d.year;
    }
    return first;
  }

  Widget _buildPeriodChips() {
    const periods = [
      'Last 7 Days',
      'Last 30 Days',
      'Last 365 Days',
      'All Time',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Two per row on narrow phones, four otherwise.
          final columns = constraints.maxWidth < 320 ? 2 : 4;
          return Column(
            children: [
              for (var row = 0; row < periods.length; row += columns) ...[
                if (row > 0) const SizedBox(height: 7),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = row; i < row + columns; i++) ...[
                        if (i > row) const SizedBox(width: 7),
                        Expanded(child: _buildPeriodChip(periods[i])),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildPeriodChip(String period) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            tr(period),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: StatsColors.grey),
          ),
          const SizedBox(height: 3),
          FutureBuilder<Map<String, double>>(
            future: _currentStatsFutures[period],
            builder: (context, snapshot) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _statText(snapshot),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: StatsColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomRangeCard() {
    final future = switch (_selectedStatType) {
      StatType.distance => _customDistanceStatsFuture,
      StatType.duration => _customDurationStatsFuture,
      StatType.count => _customCountStatsFuture,
    };
    final format = DateFormat.yMMMd();

    return StatsCard(
      title: tr(
        '${format.format(_customStartDate!)} - ${format.format(_customEndDate!)}',
      ),
      child: FutureBuilder<Map<String, double>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return _buildMessage(tr('Error loading data.'));
          } else if (!snapshot.hasData) {
            return _buildMessage(tr('No data for this date range.'));
          }
          final value = snapshot.data![_showAverage ? 'average' : 'total']!;
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _selectedStatType == StatType.count
                  ? tr(
                      '${_formatCount(value, isAverage: _showAverage)} flights',
                    )
                  : _formatStat(value),
              maxLines: 1,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: _getStatTypeColor(),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMessage(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(color: StatsColors.grey),
  );

  List<Widget> _buildLongestShortest() {
    final future = _selectedStatType == StatType.distance
        ? _longestShortestDistanceFutures['All Time']
        : _longestShortestDurationFutures['All Time'];
    if (future == null) return const [];

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Text(
          tr('Longest & Shortest Flights'),
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: StatsColors.ink,
          ),
        ),
      ),
      StatsTabs(
        labels: [tr('Day'), tr('Week'), tr('Month'), tr('Year'), tr('All')],
        selected: _selectedLongestShortestPeriod.index,
        onChanged: (i) {
          final period = LongestShortestPeriod.values[i];
          setState(() => _selectedLongestShortestPeriod = period);
          _fetchLongestShortestStatsForPeriod(period);
        },
      ),
      FutureBuilder<Map<String, dynamic>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const StatsCard(
              child: Center(child: CircularProgressIndicator()),
            );
          } else if (snapshot.hasError) {
            return StatsCard(child: _buildMessage(tr('Error loading data.')));
          } else if (!snapshot.hasData) {
            return StatsCard(child: _buildMessage(tr('No data available.')));
          }
          final longest = snapshot.data!['longest'] as FlightLog?;
          final shortest = snapshot.data!['shortest'] as FlightLog?;
          if (longest == null && shortest == null) {
            return StatsCard(
              child: _buildMessage(tr('No flights in this period.')),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (longest != null)
                _buildFlightPass('Longest', longest, _getStatTypeColor()),
              if (shortest != null)
                _buildFlightPass('Shortest', shortest, StatsColors.transfer),
            ],
          );
        },
      ),
    ];
  }

  Widget _buildFlightPass(String label, FlightLog flight, Color color) {
    final airportProvider = Provider.of<AirportProvider>(
      context,
      listen: false,
    );
    final String value;
    if (_selectedStatType == StatType.distance) {
      value = _calculateFlightDistance(flight, airportProvider);
    } else {
      value = flight.duration != null && flight.duration!.isNotEmpty
          ? _formatDurationFromString(flight.duration!)
          : 'N/A';
    }

    return StatsPass(
      tag: tr(label),
      color: color,
      from: flagIata(flight.departureIata, 'N/A'),
      to: flagIata(flight.arrivalIata, 'N/A'),
      date: tr(
        DateTime.tryParse(flight.date) != null
            ? DateFormat.yMMMd().format(DateTime.parse(flight.date))
            : 'Unknown',
      ),
      footer: tr(value),
    );
  }

  Widget _buildMostFrequentPeriodCard() {
    return StatsCard(
      title: tr('Most Frequent Period'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatsTabs(
            labels: [tr('Day'), tr('Week'), tr('Month'), tr('Year')],
            selected: _selectedMostFrequentPeriod.index,
            onChanged: (i) => setState(
              () => _selectedMostFrequentPeriod = MostFrequentPeriod.values[i],
            ),
          ),
          const SizedBox(height: 10),
          FutureBuilder<Map<String, dynamic>>(
            future: _mostFrequentFutures[_selectedMostFrequentPeriod],
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              } else if (snapshot.hasError) {
                return _buildMessage(tr('Error loading data.'));
              }
              final most = snapshot.data?['most'] as MapEntry<String, int>?;
              final least = snapshot.data?['least'] as MapEntry<String, int>?;
              if (most == null && least == null) {
                return _buildMessage(tr('No data available.'));
              }
              return Column(
                children: [
                  if (most != null)
                    _buildFrequencyRow(
                      label: 'Most Frequent',
                      icon: Icons.trending_up,
                      entry: most,
                      color: StatsColors.transfer,
                    ),
                  if (most != null && least != null)
                    const Divider(height: 1, color: StatsColors.line),
                  if (least != null)
                    _buildFrequencyRow(
                      label: 'Least Frequent',
                      icon: Icons.trending_down,
                      entry: least,
                      color: StatsColors.grey,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFrequencyRow({
    required String label,
    required IconData icon,
    required MapEntry<String, int> entry,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(label),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tr(_formatPeriodLabel(entry.key)),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: StatsColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    tr('${entry.value}'),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: StatsColors.ink,
                    ),
                  ),
                  Text(
                    tr('flights'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: StatsColors.grey,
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

  String _formatPeriodLabel(String period) {
    try {
      if (period.contains('-') && period.length == 10) {
        final date = DateTime.parse(period);
        return DateFormat.yMMMd().format(date);
      } else if (period.contains('-W')) {
        final parts = period.split('-W');
        return 'Week ${int.parse(parts[1])}, ${parts[0]}';
      } else if (period.contains('-') && period.length == 7) {
        final parts = period.split('-');
        final year = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        return DateFormat.yMMM().format(DateTime(year, month));
      }
    } catch (e) {
      return period;
    }
    return period;
  }

  String _formatDistance(double distance) {
    return distance
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        );
  }

  String _formatDuration(double duration) {
    final minutes = (duration * 60).round();
    return '${minutes ~/ 60}h ${minutes % 60}m';
  }

  String _formatCount(double count, {required bool isAverage}) {
    if (isAverage) {
      return count.toStringAsFixed(1);
    } else {
      return count.toInt().toString();
    }
  }

  String _formatDurationFromString(String duration) {
    try {
      if (duration.contains(':')) {
        final parts = duration.split(':');
        if (parts.length >= 2) {
          final hours = int.tryParse(parts[0]) ?? 0;
          final minutes = int.tryParse(parts[1]) ?? 0;
          return '${hours}h ${minutes}m';
        }
      }
      return duration;
    } catch (e) {
      return duration;
    }
  }

  String _calculateFlightDistance(
    FlightLog flight,
    AirportProvider airportProvider,
  ) {
    try {
      final departureAirport = airportProvider.allAirports.firstWhere(
        (e) => e.iataCode == (flight.departureIata ?? ''),
        orElse: () => Airport(
          iataCode: '',
          name: '',
          country: '',
          latitude: 0,
          longitude: 0,
        ),
      );
      final arrivalAirport = airportProvider.allAirports.firstWhere(
        (e) => e.iataCode == (flight.arrivalIata ?? ''),
        orElse: () => Airport(
          iataCode: '',
          name: '',
          country: '',
          latitude: 0,
          longitude: 0,
        ),
      );

      if (departureAirport.iataCode.isEmpty ||
          arrivalAirport.iataCode.isEmpty) {
        return 'N/A';
      }

      final distance = _haversineDistance(
        departureAirport.latitude,
        departureAirport.longitude,
        arrivalAirport.latitude,
        arrivalAirport.longitude,
      );

      return '${_formatDistance(distance)} km';
    } catch (e) {
      return 'N/A';
    }
  }

  double _haversineDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadius = 6371.0;
    final dLat = _degreesToRadians(lat2 - lat1);
    final dLon = _degreesToRadians(lon2 - lon1);

    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_degreesToRadians(lat1)) *
            cos(_degreesToRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _degreesToRadians(double degrees) {
    return degrees * pi / 180;
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 10, 12, 31),
      initialDateRange: _customStartDate != null && _customEndDate != null
          ? DateTimeRange(start: _customStartDate!, end: _customEndDate!)
          : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _customStartDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        _customEndDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
        );

        final airportProvider = Provider.of<AirportProvider>(
          context,
          listen: false,
        );
        final airlineProvider = Provider.of<AirlineProvider>(
          context,
          listen: false,
        );

        _customDistanceStatsFuture = _calculateDistanceStatsLocally(
          startDate: _customStartDate,
          endDate: _customEndDate,
          airportProvider: airportProvider,
          airlineProvider: airlineProvider,
          allowFuture: true,
        );

        _customDurationStatsFuture = _calculateDurationStatsLocally(
          startDate: _customStartDate,
          endDate: _customEndDate,
          airlineProvider: airlineProvider,
          allowFuture: true,
        );

        _customCountStatsFuture = _calculateCountStatsLocally(
          airlineProvider: airlineProvider,
          startDate: _customStartDate,
          endDate: _customEndDate,
          allowFuture: true,
        );
      });
    }
  }

  void _selectStatType(StatType type) {
    setState(() => _selectedStatType = type);
    _fetchYearlyTrendData();
  }

  void _selectYear(int year) {
    setState(() => _interactiveYear = year);
    _fetchStats();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return StatsScaffold(
      title: tr('Flight Overview'),
      children: [
        StatsTabs(
          labels: [tr('Distance'), tr('Duration'), tr('Count')],
          selected: _selectedStatType.index,
          onChanged: (i) => _selectStatType(StatType.values[i]),
        ),
        _buildYearlyTrendCard(),
        const SizedBox(height: 10),
        if (_selectedStatType != StatType.count)
          Align(
            alignment: Alignment.centerRight,
            child: StatsTabs(
              compact: true,
              labels: [tr('Total'), tr('Average')],
              selected: _showAverage ? 1 : 0,
              onChanged: (i) => _setShowAverage(i == 1),
            ),
          ),
        _buildPeriodChips(),
        StatsDashedButton(
          label: tr('Custom Date Range'),
          color: _getStatTypeColor(),
          onTap: _selectDateRange,
        ),
        if (_customStartDate != null && _customEndDate != null)
          _buildCustomRangeCard(),
        if (_selectedStatType == StatType.count)
          _buildMostFrequentPeriodCard()
        else
          ..._buildLongestShortest(),
      ],
    );
  }
}

/// ‹ year › stepper, limited to the years that have flights.
class _YearSelector extends StatelessWidget {
  const _YearSelector({
    required this.year,
    required this.firstYear,
    required this.onChanged,
  });

  final int year, firstYear;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, int target, bool enabled) => InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: enabled ? () => onChanged(target) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Icon(
          icon,
          size: 20,
          color: enabled ? StatsColors.ink : const Color(0xFFC4C7D0),
        ),
      ),
    );
    return Align(
      alignment: Alignment.centerRight,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Material(
          color: StatsColors.line,
          borderRadius: BorderRadius.circular(10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              arrow(Icons.chevron_left_rounded, year - 1, year > firstYear),
              Text(
                '$year',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: StatsColors.ink,
                ),
              ),
              arrow(
                Icons.chevron_right_rounded,
                year + 1,
                year < DateTime.now().year,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
