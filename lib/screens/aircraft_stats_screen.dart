// lib/screens/aircraft_stats_screen.dart

import 'package:jidoapp/models/airport_model.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:intl/intl.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/widgets/flight_design/stats_kit.dart';

// ⭐️ [신규 추가] 랭킹 유형을 정의하기 위한 Enum
enum RankingType { aircraft, airline }

class AircraftStatsScreen extends StatefulWidget {
  const AircraftStatsScreen({super.key});

  @override
  State<AircraftStatsScreen> createState() => _AircraftStatsScreenState();
}

class _AircraftStatsScreenState extends State<AircraftStatsScreen> {
  String _selectedPeriod = 'All Time';
  int _selectedYear = DateTime.now().year;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  String _selectedAircraftGroup = 'All';
  bool _showRanking = false;
  RankingType _selectedRankingType = RankingType.aircraft;

  int _totalFlightsInPeriod = 0;
  List<Map<String, dynamic>> _rankedAirlines = [];
  List<Map<String, dynamic>> _rankedAircrafts = [];
  Map<String, List<FlightLog>> _groupedLogs = {};
  // 10-year flight counts per series ('Total' and each manufacturer).
  Map<String, List<double>> _trendValues = {};
  String _trendSeries = 'Total';

  Map<String, int> _groupCounts = {};

  final Map<String, Map<String, dynamic>> _aircraftGroupInfo = {
    'All': {
      'color': StatsColors.aircraft,
      'name': 'All Manufacturers',
      'abbr': 'All',
    },
    'Airbus': {
      'color': StatsColors.aircraft,
      'name': 'Airbus',
      'abbr': 'Airbus',
    },
    'Boeing': {
      'color': StatsColors.overview,
      'name': 'Boeing',
      'abbr': 'Boeing',
    },
    'Others': {'color': StatsColors.grey, 'name': 'Others', 'abbr': 'Others'},
  };
  final List<String> _aircraftGroupOrder = [
    'All',
    'Airbus',
    'Boeing',
    'Others',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Flights edited on the screens opened from here must show on return.
    Provider.of<AirlineProvider>(context);
    _prepareData();
  }

  // --- 데이터 처리 로직 ---
  String _getAircraftGroup(String? aircraftModel) {
    if (aircraftModel == null ||
        aircraftModel.isEmpty ||
        aircraftModel.toLowerCase() == 'unknown') {
      return 'Others';
    }
    final model = aircraftModel
        .toLowerCase()
        .replaceAll('-', '')
        .replaceAll(' ', '');
    if (model.contains('airbus') ||
        model.startsWith('a3') ||
        model.startsWith('a2')) {
      return 'Airbus';
    }
    if (model.contains('boeing') ||
        model.startsWith('b7') ||
        model.startsWith('707') ||
        model.startsWith('717') ||
        model.startsWith('727') ||
        model.startsWith('737') ||
        model.startsWith('747') ||
        model.startsWith('757') ||
        model.startsWith('767') ||
        model.startsWith('777') ||
        model.startsWith('787')) {
      return 'Boeing';
    }
    return 'Others';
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

  void _prepareData() {
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );
    final allLogs = airlineProvider.allFlightLogs;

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
      default:
        break;
    }

    final logsInPeriod = allLogs.where((log) {
      if (log.aircraft == null ||
          log.aircraft!.isEmpty ||
          log.aircraft == 'Unknown' ||
          log.isCanceled) {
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

    final Map<String, int> groupCounts = {};
    for (var log in logsInPeriod) {
      final group = _getAircraftGroup(log.aircraft);
      groupCounts[group] = (groupCounts[group] ?? 0) + log.times;
    }

    int totalFlights = groupCounts.values.fold(0, (a, b) => a + b);

    final logsForView = logsInPeriod.where((log) {
      if (_selectedAircraftGroup == 'All') return true;
      return _getAircraftGroup(log.aircraft) == _selectedAircraftGroup;
    }).toList();

    final Map<String, int> airlineCounts = {};
    for (var log in logsForView) {
      if (log.airlineName != null && log.airlineName != 'Unknown') {
        airlineCounts[log.airlineName!] =
            (airlineCounts[log.airlineName!] ?? 0) + log.times;
      }
    }

    final rankedAirlines = airlineCounts.entries
        .map((e) => {'name': e.key, 'count': e.value})
        .toList();
    rankedAirlines.sort(
      (a, b) => (b['count'] as int).compareTo(a['count'] as int),
    );

    final Map<String, int> aircraftCounts = {};
    for (var log in logsForView) {
      final model = log.aircraft ?? 'Unknown';
      if (model != 'Unknown') {
        aircraftCounts[model] = (aircraftCounts[model] ?? 0) + log.times;
      }
    }
    final rankedAircrafts = aircraftCounts.entries
        .map((e) => {'name': e.key, 'count': e.value})
        .toList();
    rankedAircrafts.sort(
      (a, b) => (b['count'] as int).compareTo(a['count'] as int),
    );

    final Map<String, List<FlightLog>> groupedLogs = {};
    for (var log in logsForView) {
      final model = log.aircraft ?? 'Unknown';
      if (!groupedLogs.containsKey(model)) {
        groupedLogs[model] = [];
      }
      groupedLogs[model]!.add(log);
    }
    groupedLogs.forEach((key, value) {
      value.sort((a, b) {
        final dateA = DateTime.tryParse(a.date);
        final dateB = DateTime.tryParse(b.date);
        if (dateA == null && dateB == null) return 0;
        if (dateA == null) return 1;
        if (dateB == null) return -1;
        return dateB.compareTo(dateA);
      });
    });
    final sortedGroupedLogs = Map.fromEntries(
      groupedLogs.entries.toList()..sort((e1, e2) => e1.key.compareTo(e2.key)),
    );

    _prepareLineChartData(allLogs);

    setState(() {
      _totalFlightsInPeriod = totalFlights;
      _groupCounts = groupCounts;
      _groupedLogs = sortedGroupedLogs;
      _rankedAirlines = rankedAirlines;
      _rankedAircrafts = rankedAircrafts;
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
      if (log.aircraft == null ||
          log.aircraft!.isEmpty ||
          log.aircraft == 'Unknown' ||
          log.isCanceled ||
          log.date == 'Unknown')
        continue;
      final d = _parseLogDate(log.date);
      if (d == null || d.isAfter(endOfToday)) continue;
      final year = d.year;
      if (year >= startYear && year <= currentYear) {
        final group = _getAircraftGroup(log.aircraft);
        yearlyCounts[year]![group] =
            (yearlyCounts[year]![group] ?? 0) + log.times;
      }
    }

    final values = <String, List<double>>{
      'Total': [],
      for (final group in _aircraftGroupOrder.skip(1)) group: [],
    };
    for (int year = startYear; year <= currentYear; year++) {
      int yearlyTotal = 0;
      for (final group in _aircraftGroupOrder.skip(1)) {
        final count = yearlyCounts[year]![group] ?? 0;
        values[group]!.add(count.toDouble());
        yearlyTotal += count;
      }
      values['Total']!.add(yearlyTotal.toDouble());
    }

    if (mounted) {
      setState(() {
        _trendValues = values;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return StatsScaffold(
      title: tr('Aircraft'),
      children: [
        ..._buildPeriodSelector(),
        _buildTrendCard(),
        _buildShareCard(),
        const SizedBox(height: 16),
        StatsTabs(
          labels: [tr('Flight Logs'), tr('Ranking')],
          selected: _showRanking ? 1 : 0,
          onChanged: (i) => setState(() => _showRanking = i == 1),
        ),
        if (_showRanking) ...[
          const SizedBox(height: 8),
          StatsTabs(
            labels: [tr('By Aircraft Type'), tr('By Airline')],
            selected: _selectedRankingType.index,
            onChanged: (i) =>
                setState(() => _selectedRankingType = RankingType.values[i]),
          ),
        ],
        const SizedBox(height: 10),
        _buildAircraftGroupDropdown(),
        if (_showRanking)
          _selectedRankingType == RankingType.aircraft
              ? _buildRankingList(_rankedAircrafts, 20, 'No aircraft to rank.')
              : _buildRankingList(_rankedAirlines, 10, 'No airlines to rank.')
        else
          ..._buildGroupedFlightLogList(),
      ],
    );
  }

  void _selectPeriod(String period) {
    if (period == 'Custom') {
      _showCustomDateRangePicker();
      return;
    }
    setState(() {
      _selectedPeriod = period;
    });
    _prepareData();
  }

  Widget _buildPeriodTabs(List<String> periods) => StatsTabs(
    labels: [
      for (final period in periods)
        period == 'Year' && _selectedPeriod == 'Year'
            ? '$_selectedYear'
            : tr(period),
    ],
    selected: periods.indexOf(_selectedPeriod),
    onChanged: (i) => _selectPeriod(periods[i]),
  );

  List<Widget> _buildPeriodSelector() {
    Widget yearButton(IconData icon, int step) => IconButton(
      icon: Icon(icon, color: StatsColors.aircraft),
      onPressed: () {
        setState(() => _selectedYear += step);
        _prepareData();
      },
    );

    return [
      _buildPeriodTabs(const ['All Time', 'Year', 'Custom']),
      const SizedBox(height: 6),
      _buildPeriodTabs(const ['Last 30 Days', 'Last 365 Days']),
      if (_selectedPeriod == 'Year')
        StatsCard(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              yearButton(Icons.chevron_left, -1),
              Expanded(
                child: Text(
                  '$_selectedYear',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: StatsColors.ink,
                  ),
                ),
              ),
              yearButton(Icons.chevron_right, 1),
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
          color: StatsColors.aircraft,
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
              primary: StatsColors.aircraft,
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

  Widget _buildTrendCard() {
    final values = _trendValues[_trendSeries] ?? const <double>[];
    final firstYear = DateTime.now().year - 9;
    return StatsTrendCard(
      label: '${tr('Total Flights')} · ${tr('Yearly Trend (10 Years)')}',
      value: '$_totalFlightsInPeriod',
      unit: tr('Flights'),
      color: StatsColors.aircraft,
      values: values,
      bottomLabels: [
        for (var i = 0; i < values.length; i++) '${firstYear + i}'.substring(2),
      ],
      tooltipOf: (i) => [
        '${firstYear + i}',
        for (final entry in _trendValues.entries)
          '${tr(entry.key)}: ${entry.value[i].toInt()}',
      ].join('\n'),
      trailing: PopupMenuButton<String>(
        initialValue: _trendSeries,
        onSelected: (series) => setState(() => _trendSeries = series),
        itemBuilder: (_) => [
          for (final series in _trendValues.keys)
            PopupMenuItem(value: series, child: Text(tr(series))),
        ],
        child: StatsPill(label: tr(_trendSeries), icon: Icons.arrow_drop_down),
      ),
    );
  }

  Widget _buildShareCard() {
    return StatsShareCard(
      title: tr('Aircraft Type'),
      emptyText: tr('No data for this period.'),
      shares: [
        for (final key in _aircraftGroupOrder.skip(1))
          StatsShare(
            tr(_aircraftGroupInfo[key]!['abbr']),
            _groupCounts[key] ?? 0,
            _aircraftGroupInfo[key]!['color'] as Color,
          ),
      ],
    );
  }

  Widget _buildAircraftGroupDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            tr('Aircraft Manufacturer'),
            style: const TextStyle(fontSize: 12, color: StatsColors.grey),
          ),
        ),
        const SizedBox(height: 4),
        StatsDropdown<String>(
          value: _selectedAircraftGroup,
          items: _aircraftGroupOrder,
          labelOf: (key) => tr(_aircraftGroupInfo[key]!['name']),
          onChanged: (String? newValue) {
            if (newValue != null) {
              setState(() {
                _selectedAircraftGroup = newValue;
              });
              _prepareData();
            }
          },
        ),
      ],
    );
  }

  List<Widget> _buildGroupedFlightLogList() {
    if (_groupedLogs.isEmpty) {
      return [
        StatsCard(
          padding: const EdgeInsets.all(36),
          child: Column(
            children: [
              const Icon(
                Icons.airplanemode_inactive,
                size: 48,
                color: Color(0xFFB7BDCE),
              ),
              const SizedBox(height: 16),
              Text(
                tr('No flights found'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: StatsColors.grey,
                ),
              ),
            ],
          ),
        ),
      ];
    }
    return [
      for (final entry in _groupedLogs.entries) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 0),
          child: Text(
            tr(entry.key),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color:
                  _aircraftGroupInfo[_getAircraftGroup(entry.key)]!['color']
                      as Color,
            ),
          ),
        ),
        for (final log in entry.value) _buildLogCard(log),
      ],
    ];
  }

  Widget _buildRankingList(
    List<Map<String, dynamic>> ranked,
    int limit,
    String emptyText,
  ) {
    return StatsRankList(
      color: StatsColors.aircraft,
      emptyText: tr(emptyText),
      rows: [
        for (final item in ranked.take(limit))
          StatsRank(
            title: tr(item['name']),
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
        displayDate = DateFormat.yMMMd(
          AppLocale.instance.locale.languageCode,
        ).format(DateTime.parse(displayDate));
      } catch (e) {}
    }

    final aircraftUpper = log.aircraft?.toUpperCase() ?? '-';
    final displayAircraft =
        (aircraftUpper == 'UNKNOWN' || aircraftUpper.isEmpty)
        ? '-'
        : aircraftUpper;
    final group = _getAircraftGroup(log.aircraft);
    final color = _aircraftGroupInfo[group]!['color'] as Color;

    return StatsCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              AddFlightLogScreen(initialLog: log, isEditing: true),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  log.airlineName ?? tr('Unknown'),
                  maxLines: 1,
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
                tr(displayDate),
                style: const TextStyle(fontSize: 11.5, color: StatsColors.grey),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr(displayAircraft),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(
                    '${flagIata(log.departureIata, 'N/A')} → ${flagIata(log.arrivalIata, 'N/A')}',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: StatsColors.ink,
                  ),
                ),
              ),
              if (log.rating > 0) ...[
                const SizedBox(width: 8),
                RatingBar.builder(
                  initialRating: log.rating,
                  itemCount: 5,
                  itemSize: 15.0,
                  itemBuilder: (context, _) =>
                      Icon(Icons.star, color: Colors.amber.shade700),
                  onRatingUpdate: (rating) {},
                  ignoreGestures: true,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

extension ColorUtils on Color {
  Color darken([double amount = .1]) {
    assert(amount >= 0 && amount <= 1);
    final hsl = HSLColor.fromColor(this);
    final hslDark = hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0));
    return hslDark.toColor();
  }

  Color lighten([double amount = .1]) {
    assert(amount >= 0 && amount <= 1);
    final hsl = HSLColor.fromColor(this);
    final hslLight = hsl.withLightness(
      (hsl.lightness + amount).clamp(0.0, 1.0),
    );
    return hslLight.toColor();
  }
}
