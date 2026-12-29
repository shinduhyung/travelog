// lib/screens/seat_class_stats_screen.dart

import 'package:jidoapp/models/airport_model.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/widgets/flight_design/stats_kit.dart';

class SeatClassStatsScreen extends StatefulWidget {
  const SeatClassStatsScreen({super.key});

  @override
  State<SeatClassStatsScreen> createState() => _SeatClassStatsScreenState();
}

class _SeatClassStatsScreenState extends State<SeatClassStatsScreen> {
  // --- 상태 변수 정의 ---
  final List<String> _periods = [
    'Last 30 Days',
    'Last 365 Days',
    'Year',
    'All Time',
    'Custom',
  ];
  String _selectedPeriod = 'All Time';
  int _selectedYear = DateTime.now().year;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  // 좌석 등급 및 뷰 선택
  String _selectedSeatClass = 'Economy';
  bool _showRanking = false; // Log <-> Ranking 스위치

  // 데이터 처리 결과 저장
  Map<String, int> _classCounts = {};
  int _totalFlightsInPeriod = 0;
  List<FlightLog> _filteredLogsForView = [];
  List<Map<String, dynamic>> _rankedAirlines = [];

  // 연도별 추이: 좌석 등급(및 'Total') -> 최근 10년 값
  Map<String, List<double>> _yearlyTrend = {};
  String _trendSeries = 'Total';

  static const Map<String, Color> _seatClassColors = {
    'Economy': Color(0xFFB7BDCE),
    'Premium Economy': StatsColors.overview,
    'Business': StatsColors.cabins,
    'First': StatsColors.purchase,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Flights edited on the screens opened from here must show on return.
    Provider.of<AirlineProvider>(context);
    _prepareData(); // 데이터 로드 및 처리
  }

  static DateTime? _parseLogDate(String? raw) {
    if (raw == null) return null;
    final s = raw.trim();
    if (s.isEmpty || s.toLowerCase() == 'unknown' || s == 'N/A') return null;
    final full = DateTime.tryParse(s);
    if (full != null) return DateTime(full.year, full.month, full.day);
    final parts = s.split('-');
    final year = int.tryParse(parts[0]);
    if (year == null) return null;
    final month = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
    final day = parts.length > 2 ? (int.tryParse(parts[2]) ?? 1) : 1;
    return DateTime(year, month.clamp(1, 12), day.clamp(1, 31));
  }

  // --- 데이터 처리 로직 ---
  void _prepareData() {
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );
    final allLogs = airlineProvider.allFlightLogs;

    // 1. 기간에 따른 startDate, endDate 계산
    DateTime? startDate;
    DateTime? endDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);

    switch (_selectedPeriod) {
      case 'Last 30 Days':
        startDate = today.subtract(const Duration(days: 30));
        endDate = endOfToday;
        break;
      case 'Last 365 Days':
        startDate = today.subtract(const Duration(days: 365));
        endDate = endOfToday;
        break;
      case 'Year':
        startDate = DateTime(_selectedYear, 1, 1);
        final yEnd = DateTime(_selectedYear, 12, 31, 23, 59, 59);
        endDate = yEnd.isAfter(endOfToday) ? endOfToday : yEnd;
        break;
      case 'Custom':
        startDate = _customStartDate == null
            ? null
            : DateTime(
                _customStartDate!.year,
                _customStartDate!.month,
                _customStartDate!.day,
              );
        endDate = _customEndDate == null
            ? null
            : DateTime(
                _customEndDate!.year,
                _customEndDate!.month,
                _customEndDate!.day,
                23,
                59,
                59,
              );
        break;
      case 'All Time':
      default:
        break;
    }

    // 2. 기간 및 'Unknown' 좌석 등급 제외 필터링
    final logsInPeriod = allLogs.where((log) {
      if ((log.seatClass ?? 'Unknown') == 'Unknown' || log.isCanceled) {
        return false;
      }

      final logDate = _parseLogDate(log.date);

      if (_selectedPeriod == 'All Time') {
        return logDate == null || !logDate.isAfter(endOfToday);
      }

      if (logDate == null) return false;
      if (startDate != null && logDate.isBefore(startDate)) return false;
      if (endDate != null && logDate.isAfter(endDate)) return false;
      return true;
    }).toList();

    // 3. 파이 차트 데이터 생성을 위한 카운트
    final Map<String, int> classCounts = {};
    for (var log in logsInPeriod) {
      if (log.seatClass != null) {
        classCounts[log.seatClass!] =
            (classCounts[log.seatClass!] ?? 0) + log.times;
      }
    }

    int totalFlights = classCounts.values.fold(0, (a, b) => a + b);

    // 4. 하단 뷰를 위한 데이터 필터링 (선택된 좌석 등급 기준)
    final logsForView = logsInPeriod
        .where((log) => log.seatClass == _selectedSeatClass)
        .toList();

    // 5. 항공사 랭킹 데이터 생성
    final Map<String, int> airlineCounts = {};
    for (var log in logsForView) {
      if (log.airlineName != null && log.airlineName != 'Unknown') {
        airlineCounts[log.airlineName!] =
            (airlineCounts[log.airlineName!] ?? 0) + log.times;
      }
    }

    final ranked = airlineCounts.entries
        .map((e) => {'name': e.key, 'count': e.value})
        .toList();
    ranked.sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

    // 6. 라인 그래프 데이터 생성 (최근 10년)
    _prepareLineChartData(allLogs);

    // 7. 상태 업데이트
    setState(() {
      _totalFlightsInPeriod = totalFlights;
      _classCounts = classCounts;
      _filteredLogsForView = logsForView;
      _rankedAirlines = ranked;
    });
  }

  void _prepareLineChartData(List<FlightLog> allLogs) {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final int currentYear = now.year;
    final int startYear = currentYear - 9;
    final Map<int, Map<String, int>> yearlyCounts = {
      for (var i = startYear; i <= currentYear; i++) i: {},
    };

    for (var log in allLogs) {
      if ((log.seatClass ?? 'Unknown') == 'Unknown' ||
          log.isCanceled ||
          log.date == 'Unknown')
        continue;
      final d = _parseLogDate(log.date);
      if (d == null || d.isAfter(endOfToday)) continue;
      final year = d.year;
      if (year >= startYear && year <= currentYear) {
        final seatClass = log.seatClass!;
        yearlyCounts[year]![seatClass] =
            (yearlyCounts[year]![seatClass] ?? 0) + log.times;
      }
    }

    final Map<String, List<double>> trend = {
      for (final sc in _seatClassColors.keys) sc: <double>[],
      'Total': <double>[],
    };

    for (int year = startYear; year <= currentYear; year++) {
      int yearlyTotal = 0;
      for (final sc in _seatClassColors.keys) {
        final count = yearlyCounts[year]![sc] ?? 0;
        trend[sc]!.add(count.toDouble());
        yearlyTotal += count;
      }
      trend['Total']!.add(yearlyTotal.toDouble());
    }

    if (mounted) {
      setState(() {
        _yearlyTrend = trend;
      });
    }
  }

  // --- 위젯 빌드 메서드 ---
  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return StatsScaffold(
      title: tr('Premium Cabins'),
      children: [
        ..._buildPeriodSelector(),
        _buildTrendCard(),
        _buildShareCard(),
        const SizedBox(height: 12),
        StatsTabs(
          labels: [tr('Flight Logs'), tr('Ranking')],
          selected: _showRanking ? 1 : 0,
          onChanged: (i) => setState(() => _showRanking = i == 1),
        ),
        const SizedBox(height: 10),
        _buildSeatClassDropdown(),
        if (_showRanking) _buildRankingList() else ..._buildFlightLogList(),
      ],
    );
  }

  void _selectPeriod(String period) {
    if (period == 'Custom') {
      _showCustomDateRangePicker();
      return;
    }
    setState(() => _selectedPeriod = period);
    _prepareData();
  }

  void _shiftYear(int delta) {
    setState(() => _selectedYear += delta);
    _prepareData();
  }

  /// Two rows of tabs, so five periods stay readable on narrow phones.
  List<Widget> _buildPeriodSelector() {
    Widget tabs(List<String> periods) => StatsTabs(
      labels: [
        for (final p in periods)
          p == 'Year' && _selectedPeriod == 'Year'
              ? tr('$_selectedYear')
              : tr(p),
      ],
      selected: periods.indexOf(_selectedPeriod),
      onChanged: (i) => _selectPeriod(periods[i]),
    );

    return [
      tabs(_periods.sublist(0, 2)),
      const SizedBox(height: 6),
      tabs(_periods.sublist(2)),
      if (_selectedPeriod == 'Year')
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, color: StatsColors.ink),
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftYear(-1),
              ),
              StatsPill(label: tr('$_selectedYear')),
              IconButton(
                icon: const Icon(Icons.chevron_right, color: StatsColors.ink),
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftYear(1),
              ),
            ],
          ),
        ),
      if (_selectedPeriod == 'Custom' &&
          _customStartDate != null &&
          _customEndDate != null)
        StatsDashedButton(
          label: tr(
            '${DateFormat('yyyy-MM-dd').format(_customStartDate!)} ~ ${DateFormat('yyyy-MM-dd').format(_customEndDate!)}',
          ),
          color: StatsColors.cabins,
          onTap: _showCustomDateRangePicker,
        ),
    ];
  }

  void _showCustomDateRangePicker() async {
    final picked = await showAppDateRangePicker(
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
              primary: StatsColors.cabins,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedPeriod = 'Custom';
        _customStartDate = picked.start;
        _customEndDate = picked.end;
      });
      _prepareData();
    }
  }

  String _seriesLabel(String series) =>
      series == 'Total' ? tr('Total') : trSeatClass(series);

  Widget _buildTrendCard() {
    final startYear = DateTime.now().year - 9;
    final values = _yearlyTrend[_trendSeries] ?? const <double>[];
    final headlineCount = _trendSeries == 'Total'
        ? _totalFlightsInPeriod
        : (_classCounts[_trendSeries] ?? 0);

    return StatsTrendCard(
      label: '${tr('Total Flights')} · ${tr('Yearly Trend (10 Years)')}',
      value: '$headlineCount',
      unit: tr('Flights'),
      color: StatsColors.cabins,
      values: values,
      bottomLabels: [
        for (var i = 0; i < values.length; i++) '${startYear + i}'.substring(2),
      ],
      tooltipOf: (i) => '${startYear + i} · ${values[i].toInt()}',
      trailing: PopupMenuButton<String>(
        initialValue: _trendSeries,
        onSelected: (series) => setState(() => _trendSeries = series),
        itemBuilder: (context) => [
          for (final series in ['Total', ..._seatClassColors.keys])
            PopupMenuItem(value: series, child: Text(_seriesLabel(series))),
        ],
        child: StatsPill(
          label: _seriesLabel(_trendSeries),
          icon: Icons.arrow_drop_down,
        ),
      ),
    );
  }

  Widget _buildShareCard() {
    return StatsShareCard(
      title: tr('Seat Class'),
      trailing: _totalFlightsInPeriod == 0
          ? null
          : Text(
              '${tr('Total Flights')} $_totalFlightsInPeriod',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: StatsColors.grey,
              ),
            ),
      emptyText: tr('No data for this period'),
      shares: [
        for (final entry in _seatClassColors.entries)
          StatsShare(
            trSeatClass(entry.key),
            _classCounts[entry.key] ?? 0,
            entry.value,
          ),
      ],
    );
  }

  Widget _buildSeatClassDropdown() {
    return StatsDropdown<String>(
      value: _selectedSeatClass,
      items: _seatClassColors.keys.toList(),
      labelOf: (sc) => '${tr('Seat Class')}: ${trSeatClass(sc)}',
      onChanged: (String? newValue) {
        if (newValue != null) {
          setState(() {
            _selectedSeatClass = newValue;
          });
          _prepareData();
        }
      },
    );
  }

  List<Widget> _buildFlightLogList() {
    if (_filteredLogsForView.isEmpty) {
      return [_buildEmptyState('flights')];
    }
    _filteredLogsForView.sort((a, b) {
      final da = _parseLogDate(a.date);
      final db = _parseLogDate(b.date);
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    return [for (final log in _filteredLogsForView) _buildLogCard(log)];
  }

  Widget _buildEmptyState(String type) {
    return StatsCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      child: Column(
        children: [
          const Icon(
            Icons.airplanemode_inactive,
            size: 40,
            color: StatsColors.grey,
          ),
          const SizedBox(height: 12),
          Text(
            tr('No $type found'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: StatsColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr('for this type in the selected period'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: StatsColors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildRankingList() {
    if (_rankedAirlines.isEmpty) {
      return _buildEmptyState('airlines');
    }
    return StatsRankList(
      color: StatsColors.cabins,
      rows: [
        for (final item in _rankedAirlines.take(10))
          StatsRank(
            title: tr(item['name'] as String),
            value: tr('${item['count']} Flights'),
            weight: item['count'] as int,
          ),
      ],
    );
  }

  Widget _buildLogCard(FlightLog log) {
    String displayDate = log.date;
    if (displayDate != 'Unknown') {
      try {
        final dateTime = DateTime.parse(displayDate);
        displayDate = DateFormat.yMMMd(
          AppLocale.instance.locale.languageCode,
        ).format(dateTime);
      } catch (e) {
        /* Use original date string */
      }
    }

    final flightNumberUpper = log.flightNumber.toUpperCase();
    final displayFlightNumber =
        (flightNumberUpper == 'UNKNOWN' || flightNumberUpper.isEmpty)
        ? '-'
        : flightNumberUpper;
    final rating = log.rating == log.rating.roundToDouble()
        ? log.rating.toStringAsFixed(0)
        : log.rating.toStringAsFixed(1);

    return StatsPass(
      tag: trSeatClass(log.seatClass),
      color: StatsColors.cabins,
      date: tr(displayDate),
      from: flagIata(log.departureIata, 'N/A'),
      to: flagIata(log.arrivalIata, 'N/A'),
      footer: [
        tr(displayFlightNumber),
        if (log.rating > 0) '★ $rating',
        log.airlineName ?? tr('Unknown'),
      ].join(' · '),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              AddFlightLogScreen(initialLog: log, isEditing: true),
        ),
      ),
    );
  }
}
