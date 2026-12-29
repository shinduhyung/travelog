// lib/screens/flight_transfer_stats_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/widgets/flight_design/stats_kit.dart';
import 'flight_connection_screen.dart';
import 'add_flight_log_screen.dart';

class FlightTransferStatsScreen extends StatefulWidget {
  const FlightTransferStatsScreen({super.key});

  @override
  State<FlightTransferStatsScreen> createState() =>
      _FlightTransferStatsScreenState();
}

class _FlightTransferStatsScreenState extends State<FlightTransferStatsScreen> {
  static const Color _primaryColor = StatsColors.transfer;
  final List<String> _periods = ['Last 365 Days', 'Year', 'All Time', 'Custom'];
  String _selectedPeriod = 'All Time';
  int _selectedYear = DateTime.now().year;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  String _selectedView = 'Airports';
  String _selectedVisitType = 'Normal';
  bool _showRanking = true;
  bool _countItineraryAsOne = true;

  int _totalItemsInPeriod = 0;
  List<dynamic> _filteredItemsForView = [];
  List<Map<String, dynamic>> _rankedItems = [];
  Map<String, int> _pieChartCounts = {};
  int _interlineConnectionsCount = 0;
  // Ten years of yearly counts, oldest first, per visit type and 'Total'.
  Map<String, List<int>> _trendData = {};

  // 🚨 [색상 정의]
  final Map<String, Map<String, dynamic>> _visitTypeInfo = {
    'Normal': {
      'color': StatsColors.overview,
      'name': 'Normal',
      'abbr': 'Normal',
    },
    'Transfer': {
      'color': StatsColors.transfer,
      'name': 'Transfer',
      'abbr': 'Transfer',
    },
    'Layover': {
      'color': StatsColors.cabins,
      'name': 'Layover',
      'abbr': 'Layover',
    },
    'Stopover': {
      'color': StatsColors.frequency,
      'name': 'Stopover',
      'abbr': 'Stopover',
    },
    'Mixed': {'color': StatsColors.aircraft, 'name': 'Mixed', 'abbr': 'Mixed'},
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Flights edited on the screens opened from here must show on return.
    Provider.of<AirlineProvider>(context);
    Provider.of<AirportProvider>(context);
    _prepareData();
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

  static String _formatLogDate(String? raw) {
    if (raw == null) return 'Unknown';
    final s = raw.trim();
    if (s.isEmpty || s == 'Unknown') return 'Unknown';
    final locale = AppLocale.instance.locale.languageCode;
    final full = DateTime.tryParse(s);
    if (full != null) {
      try {
        return DateFormat.yMMMd(locale).format(full);
      } catch (_) {
        return s;
      }
    }
    final ym = RegExp(r'^(\d{4})[-/.](\d{1,2})$').firstMatch(s);
    if (ym != null) {
      final y = int.parse(ym[1]!), m = int.parse(ym[2]!);
      if (m >= 1 && m <= 12) {
        try {
          return DateFormat.yMMM(locale).format(DateTime(y, m, 1));
        } catch (_) {
          return s;
        }
      }
    }
    return s;
  }

  void _prepareData() {
    dynamic allItems;
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );

    DateTime? startDate;
    DateTime? endDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);

    switch (_selectedPeriod) {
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

    if (_selectedView == 'Airports') {
      final airportProvider = Provider.of<AirportProvider>(
        context,
        listen: false,
      );
      final allAirportVisits = [];
      airportProvider.visitedAirports.forEach((iata) {
        final airport = airportProvider.allAirports.firstWhere(
          (a) => a.iataCode == iata,
          orElse: () => Airport(
            iataCode: iata,
            name: 'Unknown',
            country: 'Unknown',
            latitude: 0,
            longitude: 0,
          ),
        );
        airportProvider.getVisitEntries(iata).forEach((entry) {
          allAirportVisits.add({'airport': airport, 'entry': entry});
        });
      });
      allItems = allAirportVisits.where((item) {
        final itemDate = (item['entry'] as AirportVisitEntry).date;
        if (_selectedPeriod == 'All Time') {
          return itemDate == null || !itemDate.isAfter(endOfToday);
        }
        if (itemDate == null) return false;
        if (startDate != null && itemDate.isBefore(startDate)) return false;
        if (endDate != null && itemDate.isAfter(endDate)) return false;
        return true;
      }).toList();
    } else {
      allItems = airlineProvider.allFlightLogs.where((log) {
        if (log.isCanceled) return false;
        final itemDate = _parseLogDate(log.date);
        if (_selectedPeriod == 'All Time') {
          return itemDate == null || !itemDate.isAfter(endOfToday);
        }
        if (itemDate == null) return false;
        if (startDate != null && itemDate.isBefore(startDate)) return false;
        if (endDate != null && itemDate.isAfter(endDate)) return false;
        return true;
      }).toList();
    }

    _updateStateWithStats(allItemsInPeriod: allItems);
  }

  String _getVisitType(AirportVisitEntry? entry) {
    if (entry == null) return 'Normal';
    if (entry.isTransfer) return 'Transfer';
    if (entry.isLayover) return 'Layover';
    if (entry.isStopover) return 'Stopover';
    return 'Normal';
  }

  void _updateStateWithStats({required List<dynamic> allItemsInPeriod}) {
    _pieChartCounts = {for (var key in _visitTypeInfo.keys) key: 0};
    List<dynamic> itemsForView = [];
    Map<String, int> rankCounts = {};
    _interlineConnectionsCount = 0;
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );

    if (_selectedView == 'Airports') {
      _totalItemsInPeriod = allItemsInPeriod.length;
      for (var item in allItemsInPeriod) {
        final mapItem = item as Map<String, dynamic>;
        final entry = mapItem['entry'] as AirportVisitEntry;
        final type = _getVisitType(entry);
        _pieChartCounts[type] = (_pieChartCounts[type] ?? 0) + 1;

        if (type == _selectedVisitType) {
          itemsForView.add(mapItem);
          final iata = (mapItem['airport'] as Airport).iataCode;
          rankCounts[iata] = (rankCounts[iata] ?? 0) + 1;
        }
      }
    } else {
      final logsInPeriod = allItemsInPeriod.cast<FlightLog>();
      final Map<String, String> logIdToConnectionId = {};
      for (final connection in airlineProvider.flightConnections) {
        for (final logId in connection.flightLogIds) {
          logIdToConnectionId[logId] = connection.id;
        }
      }

      if (_countItineraryAsOne) {
        final Set<String> processedConnectionIds = {};
        int totalCount = 0;
        for (final log in logsInPeriod) {
          final connectionId = logIdToConnectionId[log.id];
          if (connectionId != null) {
            if (processedConnectionIds.contains(connectionId)) continue;

            totalCount++;
            processedConnectionIds.add(connectionId);

            final connection = airlineProvider.flightConnections.firstWhere(
              (c) => c.id == connectionId,
            );
            final connectionTypes = connection.connections
                .map((c) => c.type)
                .toSet();
            String type =
                (connection.flightLogIds.length >= 3 &&
                    connectionTypes.length > 1)
                ? 'Mixed'
                : (connectionTypes.firstOrNull ?? 'Transfer');

            _pieChartCounts[type] = (_pieChartCounts[type] ?? 0) + 1;

            if (type == _selectedVisitType) {
              itemsForView.add(connection);
              final logs = connection.flightLogIds
                  .map((id) => airlineProvider.getFlightLogById(id))
                  .whereType<FlightLog>()
                  .toList();
              if (logs.isNotEmpty) {
                final firstAirline = logs.first.airlineName;
                if (logs.any((l) => l.airlineName != firstAirline)) {
                  _interlineConnectionsCount++;
                } else if (firstAirline != null && firstAirline != 'Unknown') {
                  rankCounts[firstAirline] =
                      (rankCounts[firstAirline] ?? 0) + 1;
                }
              }
            }
          } else {
            totalCount += log.times;
            _pieChartCounts['Normal'] =
                (_pieChartCounts['Normal'] ?? 0) + log.times;
            if (_selectedVisitType == 'Normal') {
              itemsForView.add(log);
              final airlineName = log.airlineName;
              if (airlineName != null && airlineName != 'Unknown') {
                rankCounts[airlineName] =
                    (rankCounts[airlineName] ?? 0) + log.times;
              }
            }
          }
        }
        _totalItemsInPeriod = totalCount;
      } else {
        _totalItemsInPeriod = logsInPeriod.fold<int>(
          0,
          (sum, log) => sum + log.times,
        );
        final Map<String, String> flightIdToCategoryType = {};
        for (final connection in airlineProvider.flightConnections) {
          for (int i = 0; i < connection.flightLogIds.length; i++) {
            flightIdToCategoryType[connection.flightLogIds[i]] =
                (i < connection.connections.length)
                ? connection.connections[i].type
                : 'Normal';
          }
        }
        for (final log in logsInPeriod) {
          final type = flightIdToCategoryType[log.id] ?? 'Normal';
          _pieChartCounts[type] = (_pieChartCounts[type] ?? 0) + log.times;
          if (type == _selectedVisitType) {
            itemsForView.add(log);
            final airlineName = log.airlineName;
            if (airlineName != null && airlineName != 'Unknown') {
              rankCounts[airlineName] =
                  (rankCounts[airlineName] ?? 0) + log.times;
            }
          }
        }
      }
    }

    final ranked = rankCounts.entries.where((e) => e.key != 'Unknown').map((e) {
      if (_selectedView == 'Airports') {
        final airport = Provider.of<AirportProvider>(context, listen: false)
            .allAirports
            .firstWhere(
              (a) => a.iataCode == e.key,
              orElse: () => Airport(
                iataCode: e.key,
                name: 'Unknown',
                country: 'Unknown',
                latitude: 0,
                longitude: 0,
              ),
            );
        return {'name': airport.name, 'code': e.key, 'count': e.value};
      } else {
        return {'name': e.key, 'count': e.value};
      }
    }).toList();
    ranked.sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

    _prepareLineChartData();

    if (mounted) {
      setState(() {
        _filteredItemsForView = itemsForView;
        _rankedItems = ranked;
      });
    }
  }

  void _prepareLineChartData() {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final int currentYear = now.year;
    final int startYear = currentYear - 9;
    final Map<int, Map<String, int>> yearlyCounts = {
      for (var i = startYear; i <= currentYear; i++)
        i: {for (var key in _visitTypeInfo.keys) key: 0},
    };
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );
    final allLogs = airlineProvider.allFlightLogs
        .where((log) => !log.isCanceled)
        .toList();

    if (_selectedView == 'Airports') {
      final airportProvider = Provider.of<AirportProvider>(
        context,
        listen: false,
      );
      airportProvider.visitedAirports.forEach((iata) {
        airportProvider.getVisitEntries(iata).forEach((entry) {
          final d = entry.date;
          if (d != null && !d.isAfter(endOfToday)) {
            final year = d.year;
            if (year >= startYear && year <= currentYear) {
              final type = _getVisitType(entry);
              yearlyCounts[year]![type] = (yearlyCounts[year]![type] ?? 0) + 1;
            }
          }
        });
      });
    } else {
      final Map<String, String> logIdToConnectionId = {};
      for (final connection in airlineProvider.flightConnections) {
        for (final logId in connection.flightLogIds) {
          logIdToConnectionId[logId] = connection.id;
        }
      }

      if (_countItineraryAsOne) {
        final Set<String> processedConnectionIds = {};
        for (final log in allLogs) {
          final d = _parseLogDate(log.date);
          if (d == null || d.isAfter(endOfToday)) continue;
          final year = d.year;
          if (year < startYear || year > currentYear) continue;

          final connectionId = logIdToConnectionId[log.id];
          if (connectionId != null) {
            if (processedConnectionIds.contains(connectionId)) continue;
            processedConnectionIds.add(connectionId);

            final connection = airlineProvider.flightConnections.firstWhere(
              (c) => c.id == connectionId,
            );
            final connectionTypes = connection.connections
                .map((c) => c.type)
                .toSet();
            String type =
                (connection.flightLogIds.length >= 3 &&
                    connectionTypes.length > 1)
                ? 'Mixed'
                : (connectionTypes.firstOrNull ?? 'Transfer');
            yearlyCounts[year]![type] = (yearlyCounts[year]![type] ?? 0) + 1;
          } else {
            yearlyCounts[year]!['Normal'] =
                (yearlyCounts[year]!['Normal'] ?? 0) + log.times;
          }
        }
      } else {
        final Map<String, String> flightIdToCategoryType = {};
        for (final connection in airlineProvider.flightConnections) {
          for (int i = 0; i < connection.flightLogIds.length; i++) {
            flightIdToCategoryType[connection.flightLogIds[i]] =
                (i < connection.connections.length)
                ? connection.connections[i].type
                : 'Normal';
          }
        }
        for (final log in allLogs) {
          final d = _parseLogDate(log.date);
          if (d == null || d.isAfter(endOfToday)) continue;
          final year = d.year;
          if (year < startYear || year > currentYear) continue;
          final type = flightIdToCategoryType[log.id] ?? 'Normal';
          yearlyCounts[year]![type] =
              (yearlyCounts[year]![type] ?? 0) + log.times;
        }
      }
    }

    final Map<String, List<int>> trend = {
      for (var key in _visitTypeInfo.keys) key: [],
      'Total': [],
    };

    for (int year = startYear; year <= currentYear; year++) {
      int yearlyTotal = 0;
      for (final type in _visitTypeInfo.keys) {
        final count = yearlyCounts[year]![type] ?? 0;
        trend[type]!.add(count);
        yearlyTotal += count;
      }
      trend['Total']!.add(yearlyTotal);
    }

    if (mounted) {
      setState(() {
        _trendData = trend;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return StatsScaffold(
      title: tr('Transfer'),
      children: [
        StatsTabs(
          labels: [tr('Airports'), tr('Flights')],
          selected: _selectedView == 'Airports' ? 0 : 1,
          onChanged: (index) {
            setState(() {
              _selectedView = index == 0 ? 'Airports' : 'Flights';
              if (_selectedVisitType == 'Mixed' && !_hasMixed) {
                _selectedVisitType = 'Normal';
              }
              _prepareData();
            });
          },
        ),
        const SizedBox(height: 8),
        ..._buildPeriodSelector(),
        _buildTrendCard(),
        _buildShareCard(),
        const SizedBox(height: 10),
        _buildConnectFlightsButton(context),
        if (_selectedView == 'Flights') _buildGroupByItinerarySwitch(),
        const SizedBox(height: 16),
        StatsTabs(
          labels: [tr('Logs'), tr('Ranking')],
          selected: _showRanking ? 1 : 0,
          onChanged: (index) {
            setState(() {
              _showRanking = index == 1;
            });
          },
        ),
        _buildTypeDropdown(),
        if (_showRanking) _buildRankingList() else ..._buildLogList(),
      ],
    );
  }

  // Period tabs, followed by the year stepper or the picked custom range.
  List<Widget> _buildPeriodSelector() {
    return [
      StatsTabs(
        labels: [for (final period in _periods) tr(period)],
        selected: _periods.indexOf(_selectedPeriod),
        onChanged: (index) {
          final period = _periods[index];
          if (period == 'Custom') {
            _showCustomDateRangePicker();
          } else {
            setState(() {
              _selectedPeriod = period;
            });
            _prepareData();
          }
        },
      ),
      if (_selectedPeriod == 'Year')
        StatsCard(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, color: _primaryColor),
                onPressed: () => setState(() {
                  _selectedYear--;
                  _prepareData();
                }),
              ),
              Flexible(
                child: Text(
                  tr('$_selectedYear'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: StatsColors.ink,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, color: _primaryColor),
                onPressed: () => setState(() {
                  _selectedYear++;
                  _prepareData();
                }),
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
          color: _primaryColor,
          onTap: _showCustomDateRangePicker,
        ),
    ];
  }

  // The figure is the count for the chosen period; the line is the yearly total
  // of the last ten years, with the split by visit type in the tooltip.
  Widget _buildTrendCard() {
    final title = _selectedView == 'Airports'
        ? 'Total Visits'
        : (_countItineraryAsOne ? 'Total Itineraries' : 'Total Flights');
    final startYear = DateTime.now().year - 9;
    final totals = _trendData['Total'] ?? const <int>[];

    return StatsTrendCard(
      label: '${tr(title)} · ${tr("Yearly Trend (10 Years)")}',
      value: '$_totalItemsInPeriod',
      color: _primaryColor,
      values: [for (final total in totals) total.toDouble()],
      bottomLabels: [
        for (var i = 0; i < totals.length; i++) '${startYear + i}'.substring(2),
      ],
      tooltipOf: (index) => [
        '${startYear + index}',
        '${tr('Total')}: ${totals[index]}',
        for (final entry in _visitTypeInfo.entries)
          if ((_trendData[entry.key]?[index] ?? 0) > 0)
            '${tr(entry.value['abbr'])}: ${_trendData[entry.key]![index]}',
      ].join('\n'),
      trailing: _interlineConnectionsCount > 0 ? _buildInterlinePill() : null,
    );
  }

  Widget _buildInterlinePill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: StatsColors.line,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        tr('Interline Connections: $_interlineConnectionsCount'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: StatsColors.ink,
        ),
      ),
    );
  }

  Widget _buildShareCard() {
    return StatsShareCard(
      title: tr('Connection Type'),
      emptyText: tr('No data for this period'),
      shares: [
        if (_totalItemsInPeriod > 0)
          for (final entry in _visitTypeInfo.entries)
            StatsShare(
              tr(entry.value['abbr']),
              _pieChartCounts[entry.key] ?? 0,
              entry.value['color'] as Color,
            ),
      ],
    );
  }

  // Connect Flights 버튼
  Widget _buildConnectFlightsButton(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const FlightConnectionScreen()),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.connecting_airports, size: 22),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              tr('Connect Flights'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupByItinerarySwitch() {
    return StatsSwitch(
      title: tr('Group by Itinerary'),
      subtitle: tr('Connected flights as a single item'),
      value: _countItineraryAsOne,
      onChanged: (value) {
        setState(() {
          _countItineraryAsOne = value;
          if (!_countItineraryAsOne && _selectedVisitType == 'Mixed') {
            _selectedVisitType = 'Normal';
          }
          _prepareData();
        });
      },
    );
  }

  /// Only a whole itinerary can mix transfer types.
  bool get _hasMixed => _selectedView == 'Flights' && _countItineraryAsOne;

  Widget _buildTypeDropdown() {
    final visitTypes = Map.of(_visitTypeInfo);
    if (!_hasMixed) {
      visitTypes.remove('Mixed');
    }

    return StatsCard(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('Visit Type'),
            style: const TextStyle(fontSize: 11.5, color: StatsColors.grey),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedVisitType,
              isExpanded: true,
              borderRadius: BorderRadius.circular(12),
              items: visitTypes.entries.map((entry) {
                final String name = entry.value['name'];
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: entry.value['color'],
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          tr(name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: StatsColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedVisitType = newValue;
                  });
                  _prepareData();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildLogList() {
    if (_filteredItemsForView.isEmpty) {
      return [_buildEmptyState()];
    }

    return [
      for (final item in _filteredItemsForView)
        if (item is Map<String, dynamic>)
          _buildAirportVisitLogItem(item)
        else if (item is FlightConnection)
          _buildItineraryLogItem(item)
        else if (item is FlightLog)
          _buildAirlineLogItem(item),
    ];
  }

  Widget _buildEmptyState() {
    final type = _selectedView == 'Airports' ? 'visits' : 'items';
    return StatsCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Column(
        children: [
          Icon(
            _selectedView == 'Airports'
                ? Icons.connecting_airports
                : Icons.flight,
            size: 40,
            color: _primaryColor.withValues(alpha: .5),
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
            style: const TextStyle(fontSize: 12.5, color: StatsColors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildRankingList() {
    if (_rankedItems.isEmpty) {
      // With only interline connections there is nothing to rank; their
      // count is already shown on the trend card.
      return _interlineConnectionsCount == 0
          ? _buildEmptyState()
          : const SizedBox.shrink();
    }

    final unit = _selectedView == 'Airports'
        ? 'Visits'
        : (_countItineraryAsOne ? 'Itineraries' : 'Flights');

    return StatsRankList(
      color: _primaryColor,
      rows: [
        for (final item in _rankedItems.take(15))
          StatsRank(
            title: tr(item['name'] as String),
            subtitle: item['code'] == null
                ? null
                : flagIata(item['code'] as String),
            value: tr('${item['count']} $unit'),
            weight: item['count'] as int,
          ),
      ],
    );
  }

  Widget _buildAirportVisitLogItem(Map<String, dynamic> visit) {
    final airport = visit['airport'] as Airport;
    final entry = visit['entry'] as AirportVisitEntry;
    final date = entry.date;
    final displayDate = date != null
        ? DateFormat.yMMMd(AppLocale.instance.locale.languageCode).format(date)
        : 'Unknown Date';

    return StatsCard(
      child: Row(
        children: [
          Container(
            width: 64,
            height: 44,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: StatsColors.line,
              borderRadius: BorderRadius.circular(12),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                flagIata(airport.iataCode),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: StatsColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  airport.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: StatsColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr(airport.country),
                  style: const TextStyle(fontSize: 12, color: StatsColors.grey),
                ),
                const SizedBox(height: 2),
                Text(
                  tr(displayDate),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: StatsColors.grey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAirlineLogItem(FlightLog log) {
    final displayDate = _formatLogDate(log.date);

    return StatsCard(
      onTap: () => _editLog(log),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _primaryColor.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.flight, color: _primaryColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('${log.airlineName} ${log.flightNumber}'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: StatsColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr(
                    '${flagIata(log.departureIata)} → ${flagIata(log.arrivalIata)}',
                  ),
                  style: const TextStyle(fontSize: 13, color: StatsColors.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  tr(displayDate),
                  style: const TextStyle(fontSize: 12, color: StatsColors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _editLog(FlightLog log) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            AddFlightLogScreen(initialLog: log, isEditing: true),
      ),
    );
  }

  Widget _buildItineraryLogItem(FlightConnection itinerary) {
    final provider = context.read<AirlineProvider>();
    final List<Widget> itineraryItems = [];
    final logMap = {for (var log in provider.allFlightLogs) log.id: log};

    for (int i = 0; i < itinerary.flightLogIds.length; i++) {
      final logId = itinerary.flightLogIds[i];
      final log = logMap[logId];
      if (log != null) {
        itineraryItems.add(_buildLogCardContent(log));
        if (i < itinerary.connections.length) {
          itineraryItems.add(
            _buildConnectionInfoWidget(itinerary.connections[i]),
          );
        }
      }
    }

    if (itineraryItems.isEmpty) return const SizedBox.shrink();

    return StatsCard(
      padding: EdgeInsets.zero,
      child: Column(children: itineraryItems),
    );
  }

  // 🚨 [수정] 연결 타입(Transfer/Layover/Stopover)에 맞는 색상과 시간을 표시하도록 수정
  Widget _buildConnectionInfoWidget(ConnectionInfo info) {
    // 타입 이름의 첫 글자를 대문자로 변환하여 키로 사용 (혹시 모를 대소문자 문제 방지)
    final typeKey = info.type.isEmpty
        ? 'Transfer'
        : info.type[0].toUpperCase() + info.type.substring(1).toLowerCase();
    // 해당 타입의 색상을 가져옴. 없으면 기본값 사용
    final Color typeColor =
        _visitTypeInfo[typeKey]?['color'] as Color? ?? _primaryColor;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 14),
      color: typeColor.withValues(alpha: .1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.arrow_downward, color: typeColor, size: 16),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              tr(info.type.toUpperCase()),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: typeColor,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                fontSize: 12,
              ),
            ),
          ),
          // 🚨 [수정] 시간(Duration) 표시
          if (info.duration != null && info.duration!.trim().isNotEmpty) ...[
            const SizedBox(width: 10),
            Icon(Icons.access_time, size: 12, color: typeColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                tr(info.duration!),
                style: const TextStyle(
                  color: StatsColors.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLogCardContent(FlightLog log) {
    final displayDate = _formatLogDate(log.date);

    final flightNumberUpper = log.flightNumber.toUpperCase();
    final displayFlightNumber =
        (flightNumberUpper == 'UNKNOWN' || flightNumberUpper.isEmpty)
        ? '-'
        : flightNumberUpper;

    const codeStyle = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w900,
      color: StatsColors.ink,
    );

    return InkWell(
      onTap: () => _editLog(log),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    log.airlineName ?? 'Unknown',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: StatsColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  tr(displayDate),
                  style: const TextStyle(fontSize: 12, color: StatsColors.grey),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tr(displayFlightNumber),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      children: [
                        Text(
                          flagIata(log.departureIata, 'N/A'),
                          style: codeStyle,
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(
                            Icons.arrow_forward,
                            size: 16,
                            color: StatsColors.grey,
                          ),
                        ),
                        Text(
                          flagIata(log.arrivalIata, 'N/A'),
                          style: codeStyle,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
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
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: _primaryColor,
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
}
