// lib/screens/flights_lounge_stats_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/airport_stats_parts.dart';
import 'package:intl/intl.dart';
import '../models/airport_visit_entry.dart';

// 랭킹 정렬 기준을 위한 Enum 타입 정의
enum LoungeSortType { mostVisits, rate, duration, avgRating, highestRating }

class LoungeStatsScreen extends StatefulWidget {
  const LoungeStatsScreen({super.key});

  @override
  State<LoungeStatsScreen> createState() => _LoungeStatsScreenState();
}

class _LoungeStatsScreenState extends State<LoungeStatsScreen> {
  String _selectedPeriod = 'All Time';
  final List<String> _periods = ['30 Days', '365 Days', 'Year', 'All Time', 'Custom'];
  int _selectedYear = DateTime.now().year;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  LoungeSortType _sortType = LoungeSortType.mostVisits;

  List<Map<String, dynamic>> _processedData = [];
  List<Map<String, dynamic>> _loungeVisitsInPeriod = [];
  int _totalAirportVisitsInPeriod = 0;
  int _totalLoungeDurationInPeriod = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareData();
  }

  void _prepareData() {
    final airportProvider = Provider.of<AirportProvider>(context, listen: false);

    // 1. 기간에 해당하는 전체 공항 방문 기록 필터링
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final allVisitsInPeriod = airportProvider.allAirports.expand((airport) {
      return airportProvider.getVisitEntries(airport.iataCode)
          .map((entry) => {'airport': airport, 'entry': entry});
    }).where((visit) {
      final date = (visit['entry'] as AirportVisitEntry).date;
      if (date == null) return _selectedPeriod == 'All Time';

      DateTime? startDate, endDate;
      switch (_selectedPeriod) {
        case '30 Days':
          startDate = today.subtract(const Duration(days: 30));
          endDate = endOfToday;
          break;
        case '365 Days':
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
          return !date.isAfter(endOfToday);
      }
      if (startDate != null && date.isBefore(startDate)) return false;
      if (endDate != null && date.isAfter(endDate)) return false;
      return true;
    }).toList();

    // 2. 라운지 방문 기록만 필터링
    final loungeVisits = allVisitsInPeriod.where((v) => (v['entry'] as AirportVisitEntry).isLoungeUsed).toList();

    // 3. 로그 목록을 위해 시간순으로 정렬
    loungeVisits.sort((a, b) {
      final dateA = (a['entry'] as AirportVisitEntry).date;
      final dateB = (b['entry'] as AirportVisitEntry).date;
      if (dateA == null && dateB == null) return 0;
      if (dateA == null) return 1;
      if (dateB == null) return -1;
      return dateB.compareTo(dateA); // 최신순
    });

    // 4. 공항별로 방문 기록 집계
    final Map<String, Map<String, dynamic>> aggregation = {};
    for (var visit in allVisitsInPeriod) {
      final airport = visit['airport'] as Airport;
      final entry = visit['entry'] as AirportVisitEntry;
      final key = airport.iataCode;

      aggregation.putIfAbsent(key, () => {
        'airportObject': airport,
        'allVisits': <AirportVisitEntry>[],
      });
      aggregation[key]!['allVisits'].add(entry);
    }

    // 5. 집계된 데이터를 최종 통계용 리스트로 가공
    List<Map<String, dynamic>> processed = [];
    int globalTotalDuration = 0;

    aggregation.forEach((iata, data) {
      final airport = data['airportObject'] as Airport;
      final allVisits = data['allVisits'] as List<AirportVisitEntry>;
      final loungeVisitsForAirport = allVisits.where((v) => v.isLoungeUsed).toList();

      if (loungeVisitsForAirport.isEmpty) return;

      final visitCount = loungeVisitsForAirport.length;
      final totalVisits = allVisits.length;
      final rate = totalVisits > 0 ? (visitCount / totalVisits) : 0.0;

      final totalDuration = loungeVisitsForAirport.fold<int>(0, (sum, v) => sum + (v.loungeDurationInMinutes ?? 0));
      globalTotalDuration += totalDuration;

      final ratedVisits = loungeVisitsForAirport.where((v) => v.loungeRating != null && v.loungeRating! > 0).toList();
      final avgRating = ratedVisits.isEmpty ? 0.0 : ratedVisits.fold<double>(0.0, (sum, v) => sum + v.loungeRating!) / ratedVisits.length;

      AirportVisitEntry? highestRatedVisit;
      if (ratedVisits.isNotEmpty) {
        highestRatedVisit = ratedVisits.reduce((a, b) => (a.loungeRating ?? 0) > (b.loungeRating ?? 0) ? a : b);
      }

      processed.add({
        'name': airport.name,
        'iata': airport.iataCode,
        'country': airport.country,
        'visitCount': visitCount,
        'rate': rate,
        'totalDuration': totalDuration,
        'avgRating': avgRating,
        'highestRatedVisit': highestRatedVisit,
      });
    });

    // 6. 현재 선택된 기준으로 랭킹 정렬
    processed.sort((a, b) {
      switch (_sortType) {
        case LoungeSortType.rate:
          return (b['rate'] as double).compareTo(a['rate'] as double);
        case LoungeSortType.duration:
          return (b['totalDuration'] as int).compareTo(a['totalDuration'] as int);
        case LoungeSortType.avgRating:
          return (b['avgRating'] as double).compareTo(a['avgRating'] as double);
        case LoungeSortType.highestRating:
          final ratingA = (a['highestRatedVisit'] as AirportVisitEntry?)?.loungeRating ?? 0.0;
          final ratingB = (b['highestRatedVisit'] as AirportVisitEntry?)?.loungeRating ?? 0.0;
          return ratingB.compareTo(ratingA);
        case LoungeSortType.mostVisits:
          return (b['visitCount'] as int).compareTo(a['visitCount'] as int);
      }
    });

    setState(() {
      _totalAirportVisitsInPeriod = allVisitsInPeriod.length;
      _loungeVisitsInPeriod = loungeVisits;
      _processedData = processed;
      _totalLoungeDurationInPeriod = globalTotalDuration;
    });
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final totalLoungeVisits = _loungeVisitsInPeriod.length;
    // Visits without a rating are not zero-star visits.
    final ratings = [
      for (final visit in _loungeVisitsInPeriod)
        if (((visit['entry'] as AirportVisitEntry).loungeRating ?? 0) > 0)
          (visit['entry'] as AirportVisitEntry).loungeRating!,
    ];
    final averageRating = ratings.isEmpty
        ? 0.0
        : ratings.fold(0.0, (sum, r) => sum + r) / ratings.length;

    return SingleChildScrollView(
      key: const ValueKey('lounge-stats-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatsChoices<String>(
            color: loungeWine,
            options: [for (final p in _periods) (p, tr(p))],
            selected: _selectedPeriod,
            onSelected: (value) {
              if (value == 'Custom') {
                _showCustomDateRangePicker();
              } else {
                setState(() => _selectedPeriod = value);
                _prepareData();
              }
            },
          ),
          if (_selectedPeriod == 'Year')
            YearStepper(
              year: _selectedYear,
              onChanged: (year) {
                setState(() => _selectedYear = year);
                _prepareData();
              },
            ),
          const SizedBox(height: 8),
          _buildOverallStats(totalLoungeVisits, averageRating),
          _buildRanking(),
          _buildLoungeLog(),
          _buildYearlyTrend(),
        ],
      ),
    );
  }

  void _showCustomDateRangePicker() async {
    final picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 10, 12, 31),
      initialDateRange: _customStartDate != null && _customEndDate != null
          ? DateTimeRange(start: _customStartDate!, end: _customEndDate!)
          : null,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedPeriod = 'Custom';
        _customStartDate = picked.start;
        _customEndDate = picked.end;
      });
      _prepareData();
    }
  }

  static String _duration(num minutes) {
    final total = minutes.round();
    return '${total ~/ 60}h ${total % 60}m';
  }

  Widget _buildOverallStats(int visits, double averageRating) {
    final ratio = _totalAirportVisitsInPeriod > 0
        ? visits / _totalAirportVisitsInPeriod * 100
        : 0.0;
    final timedVisits = _loungeVisitsInPeriod
        .where(
          (v) =>
              ((v['entry'] as AirportVisitEntry).loungeDurationInMinutes ?? 0) >
              0,
        )
        .length;
    Widget item(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(
            tr(label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 10),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6D1B3B), loungeWine],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Total Visits'),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            NumberFormat.compact().format(visits),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 46,
              fontWeight: FontWeight.w900,
              height: 1.15,
            ),
          ),
          Row(
            children: [
              const Icon(Icons.wine_bar, color: Colors.white, size: 16),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  '${averageRating.toStringAsFixed(2)} · ${tr('Average Rating')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .13),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                item('Usage Rate', '${ratio.toStringAsFixed(1)}%'),
                item('Total Duration', _duration(_totalLoungeDurationInPeriod)),
                item(
                  'Average Duration',
                  _duration(
                    timedVisits > 0
                        ? _totalLoungeDurationInPeriod / timedVisits
                        : 0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _sortName(LoungeSortType type) => switch (type) {
    LoungeSortType.mostVisits => 'Most Visits',
    LoungeSortType.rate => 'Highest Rate',
    LoungeSortType.duration => 'Longest Duration',
    LoungeSortType.avgRating => 'Average Rating',
    LoungeSortType.highestRating => 'Highest Rating',
  };

  static String _date(AirportVisitEntry entry) {
    final year = entry.year?.toString() ?? '????';
    final month = entry.month?.toString().padLeft(2, '0') ?? '??';
    final day = entry.day?.toString().padLeft(2, '0') ?? '??';
    return '$year-$month-$day';
  }

  static const _figure = TextStyle(
    color: loungeWine,
    fontWeight: FontWeight.w900,
    fontSize: 14,
  );

  Widget _wine(String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.wine_bar, color: loungeWine, size: 15),
      const SizedBox(width: 2),
      Text(text, style: _figure),
    ],
  );

  Widget _buildRanking() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(
          tr('Most Used Lounges'),
          trailing: PopupMenuButton<LoungeSortType>(
            key: const ValueKey('lounge-sort'),
            initialValue: _sortType,
            onSelected: (type) {
              setState(() => _sortType = type);
              _prepareData();
            },
            itemBuilder: (context) => [
              for (final type in LoungeSortType.values)
                PopupMenuItem(value: type, child: Text(tr(_sortName(type)))),
            ],
            child: Container(
              constraints: const BoxConstraints(maxWidth: 170),
              padding: const EdgeInsets.fromLTRB(12, 5, 6, 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      tr(_sortName(_sortType)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, size: 18),
                ],
              ),
            ),
          ),
        ),
        WhiteCard(
          child: _processedData.isEmpty
              ? SizedBox(
                  height: 100,
                  child: Center(
                    child: Text(tr('No lounge visits in this period.')),
                  ),
                )
              : Column(
                  children: [
                    for (final (index, item) in _processedData.take(10).indexed)
                      _buildRankItem(index, item),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildRankItem(int index, Map<String, dynamic> item) {
    final Widget trailing;
    switch (_sortType) {
      case LoungeSortType.rate:
        trailing = Text(
          '${((item['rate'] as double) * 100).toStringAsFixed(1)}%',
          style: _figure,
        );
      case LoungeSortType.duration:
        trailing = Text(
          _duration(item['totalDuration'] as int),
          style: _figure,
        );
      case LoungeSortType.avgRating:
        trailing = _wine((item['avgRating'] as double).toStringAsFixed(2));
      case LoungeSortType.highestRating:
        final visit = item['highestRatedVisit'] as AirportVisitEntry?;
        trailing = Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _wine((visit?.loungeRating ?? 0).toStringAsFixed(1)),
            Text(
              visit == null ? 'N/A' : _date(visit),
              style: const TextStyle(fontSize: 10, color: statsGrey),
            ),
          ],
        );
      case LoungeSortType.mostVisits:
        trailing = Text(tr('${item['visitCount']} Visits'), style: _figure);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: statsGrey,
              ),
            ),
          ),
          ..._airportLead(item['iata'] as String, item['country'] as String),
          Expanded(
            child: Text(
              item['name'] as String,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }

  List<Widget> _airportLead(String iata, String country) => [
    Text(flagOf(country), style: const TextStyle(fontSize: 20)),
    const SizedBox(width: 8),
    SizedBox(
      width: 40,
      child: Text(
        iata,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
      ),
    ),
    const SizedBox(width: 6),
  ];

  Widget _buildLoungeLog() {
    if (_loungeVisitsInPeriod.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(tr('Lounge Log')),
        WhiteCard(
          child: Column(
            children: [
              for (final visit in _loungeVisitsInPeriod)
                _buildLogItem(
                  visit['airport'] as Airport,
                  visit['entry'] as AirportVisitEntry,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLogItem(Airport airport, AirportVisitEntry entry) {
    final minutes = entry.loungeDurationInMinutes ?? 0;
    final date = entry.date == null ? tr('Unknown Date') : _date(entry);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          ..._airportLead(airport.iataCode, airport.country),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  airport.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  '$date · ${minutes == 0 ? '-' : _duration(minutes)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: statsGrey),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _wine((entry.loungeRating ?? 0).toStringAsFixed(1)),
        ],
      ),
    );
  }

  Widget _buildYearlyTrend() {
    final airports = Provider.of<AirportProvider>(context, listen: false);
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final first = now.year - 9;
    final counts = List.filled(10, 0);
    for (final airport in airports.allAirports) {
      for (final entry in airports.getVisitEntries(airport.iataCode)) {
        final d = entry.date;
        if (!entry.isLoungeUsed || d == null || d.isAfter(endOfToday)) continue;
        final year = d.year;
        if (year >= first && year <= first + 9) counts[year - first]++;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(tr('Yearly Trend')),
        WhiteCard(
          child: TenYearChart(
            firstYear: first,
            series: [('Lounge', loungeWine, counts)],
          ),
        ),
      ],
    );
  }
}
