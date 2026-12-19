// lib/screens/purchase_stats_screen.dart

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

class PurchaseStatsScreen extends StatefulWidget {
  const PurchaseStatsScreen({super.key});

  @override
  State<PurchaseStatsScreen> createState() => _PurchaseStatsScreenState();
}

class _PurchaseStatsScreenState extends State<PurchaseStatsScreen> {
  // --- 상태 변수 정의 ---
  static const _primaryColor = StatsColors.purchase;

  String _selectedPeriod = 'All Time';
  int _selectedYear = DateTime.now().year;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  String _selectedPurchaseType = 'Cash';
  bool _showRanking = false;

  String _mileageRankingMode = 'Amount';
  String _mileageRankingAttribution = 'Operating';
  bool _groupByItinerary = true;

  // 연간 트렌드 차트 상태 변수
  String _lineChartType = 'Cash';
  bool _lineChartIncludeVat = true;

  // 데이터 처리 결과 저장
  Map<String, int> _purchaseCounts = {};
  int _totalItemsInPeriod = 0;
  double _totalCashSpent = 0.0;
  double _totalMileageUsed = 0.0;
  double _totalMileageVat = 0.0;

  List<FlightLog> _filteredLogsForView = [];
  List<Map<String, dynamic>> _rankedAirlines = [];
  List<double> _trendValues = [];
  int _trendStartYear = DateTime.now().year - 9;

  static const Map<String, Color> _typeColors = {
    'Cash': StatsColors.purchase,
    'Mileage': StatsColors.frequency,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareData();
  }

  // --- 데이터 처리 로직 (기존 로직 유지) ---
  void _prepareData() {
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
      listen: false,
    );
    final allLogs = airlineProvider.allFlightLogs;

    DateTime? startDate;
    DateTime? endDate;
    final now = DateTime.now();

    switch (_selectedPeriod) {
      case 'Last 30 Days':
        startDate = now.subtract(const Duration(days: 30));
        endDate = now;
        break;
      case 'Last 365 Days':
        startDate = now.subtract(const Duration(days: 365));
        endDate = now;
        break;
      case 'Year':
        startDate = DateTime(_selectedYear, 1, 1);
        endDate = DateTime(_selectedYear, 12, 31, 23, 59, 59);
        break;
      case 'Custom':
        startDate = _customStartDate;
        endDate = _customEndDate;
        break;
      case 'All Time':
      default:
        break;
    }

    final logsInPeriod = allLogs.where((log) {
      if (log.isCanceled) return false;
      if (_selectedPeriod == 'All Time') return true;

      DateTime? logDate;
      final dateToFilter = log.bookingDate ?? log.date;
      if (dateToFilter != 'Unknown' && dateToFilter.isNotEmpty) {
        try {
          logDate = DateTime.parse(dateToFilter);
        } catch (e) {
          logDate = null;
        }
      }

      if (logDate == null) return false;

      if (startDate != null && logDate.isBefore(startDate)) return false;
      if (endDate != null && logDate.isAfter(endDate)) return false;

      return true;
    }).toList();

    final Set<String> processedItineraryIds = {};
    final Map<String, int> purchaseCounts = {'Cash': 0, 'Mileage': 0};

    if (_groupByItinerary) {
      for (var log in logsInPeriod) {
        if (log.itineraryId != null) {
          if (processedItineraryIds.contains(log.itineraryId!)) continue;
          processedItineraryIds.add(log.itineraryId!);
          purchaseCounts[log.isMileageTicket ? 'Mileage' : 'Cash'] =
              (purchaseCounts[log.isMileageTicket ? 'Mileage' : 'Cash'] ?? 0) +
              1;
        } else {
          purchaseCounts[log.isMileageTicket ? 'Mileage' : 'Cash'] =
              (purchaseCounts[log.isMileageTicket ? 'Mileage' : 'Cash'] ?? 0) +
              log.times;
        }
      }
    } else {
      for (var log in logsInPeriod) {
        purchaseCounts[log.isMileageTicket ? 'Mileage' : 'Cash'] =
            (purchaseCounts[log.isMileageTicket ? 'Mileage' : 'Cash'] ?? 0) +
            log.times;
      }
    }

    double totalCash = 0.0;
    double totalMileage = 0.0;
    double totalVatForMileage = 0.0;
    processedItineraryIds.clear();

    for (var log in logsInPeriod) {
      bool isStandalone = log.itineraryId == null;
      bool isFirstInItinerary = false;
      if (!isStandalone) {
        if (!processedItineraryIds.contains(log.itineraryId!)) {
          processedItineraryIds.add(log.itineraryId!);
          isFirstInItinerary = true;
        }
      }

      if (isStandalone || isFirstInItinerary) {
        if (log.isMileageTicket) {
          totalMileage += log.ticketPrice ?? 0.0;
          totalVatForMileage += log.vat ?? 0.0;
        } else {
          totalCash += (log.ticketPrice ?? 0.0);
        }

        if (log.upgradePrice != null) {
          if (log.isUpgradedWithMiles) {
            totalMileage += log.upgradePrice!;
            totalVatForMileage += log.upgradeVat ?? 0.0;
          } else {
            totalCash += (log.upgradePrice ?? 0.0);
          }
        }
      }
    }

    int totalItems = purchaseCounts.values.fold<int>(0, (a, b) => a + b);

    final logsForView = logsInPeriod.where((log) {
      final isMileage = log.isMileageTicket;
      if (_selectedPurchaseType == 'Mileage' ? !isMileage : isMileage) {
        return false;
      }
      if (log.airlineName == 'Unknown' || log.airlineName == null) return false;

      double price = log.ticketPrice ?? 0.0;
      if (log.upgradePrice != null) {
        if (_selectedPurchaseType == 'Cash' && !log.isUpgradedWithMiles) {
          price += log.upgradePrice!;
        } else if (_selectedPurchaseType == 'Mileage' &&
            log.isUpgradedWithMiles) {
          price += log.upgradePrice!;
        }
      }
      return price > 0;
    }).toList();

    final Map<String, Map<String, dynamic>> airlineStats = {};
    processedItineraryIds.clear();

    for (var log in logsForView) {
      String? airlineToAttribute;
      int flightCountInPurchase;
      double purchasePrice = 0;
      double purchaseVat = 0;

      bool isStandalone = log.itineraryId == null;
      bool isFirstInItinerary = false;
      if (!isStandalone) {
        if (!processedItineraryIds.contains(log.itineraryId!)) {
          processedItineraryIds.add(log.itineraryId!);
          isFirstInItinerary = true;
        }
      }

      if (isStandalone || isFirstInItinerary) {
        purchasePrice = log.ticketPrice ?? 0.0;
        purchaseVat = log.vat ?? 0.0;

        if (_groupByItinerary) {
          flightCountInPurchase = isStandalone ? log.times : 1;
        } else {
          final itineraryLogs = isStandalone
              ? [log]
              : allLogs.where((l) => l.itineraryId == log.itineraryId).toList();
          flightCountInPurchase = itineraryLogs.fold(
            0,
            (sum, l) => sum + l.times,
          );
        }

        if (_selectedPurchaseType == 'Mileage' &&
            _mileageRankingAttribution == 'Purchasing') {
          airlineToAttribute = log.mileageAirline ?? log.airlineName;
        } else {
          airlineToAttribute = log.airlineName;
        }

        if (log.upgradePrice != null) {
          purchasePrice += log.upgradePrice!;
          if (log.isUpgradedWithMiles) {
            purchaseVat += log.upgradeVat ?? 0.0;
            if (_mileageRankingAttribution == 'Purchasing') {
              airlineToAttribute =
                  log.upgradeMileageAirline ??
                  log.mileageAirline ??
                  log.airlineName;
            }
          }
        }
      } else {
        continue;
      }

      if (airlineToAttribute != null && airlineToAttribute != 'Unknown') {
        if (!airlineStats.containsKey(airlineToAttribute)) {
          airlineStats[airlineToAttribute] = {
            'totalAmount': 0.0,
            'flightCount': 0,
            'totalVat': 0.0,
          };
        }
        airlineStats[airlineToAttribute]!['totalAmount'] += purchasePrice;
        airlineStats[airlineToAttribute]!['flightCount'] +=
            flightCountInPurchase;
        if (log.isMileageTicket || log.isUpgradedWithMiles) {
          airlineStats[airlineToAttribute]!['totalVat'] += purchaseVat;
        }
      }
    }

    List<Map<String, dynamic>> ranked = airlineStats.entries.map((e) {
      return {
        'name': e.key,
        'totalAmount': e.value['totalAmount'],
        'flightCount': e.value['flightCount'],
        'totalVat': e.value['totalVat'],
      };
    }).toList();

    ranked.removeWhere((item) => (item['totalAmount'] as double) <= 0);

    if (_selectedPurchaseType == 'Cash') {
      ranked.sort(
        (a, b) =>
            (b['totalAmount'] as double).compareTo(a['totalAmount'] as double),
      );
    } else {
      if (_mileageRankingMode == 'Amount') {
        ranked.sort(
          (a, b) => (b['totalAmount'] as double).compareTo(
            a['totalAmount'] as double,
          ),
        );
      } else {
        ranked.sort(
          (a, b) =>
              (b['flightCount'] as int).compareTo(a['flightCount'] as int),
        );
      }
    }

    _prepareLineChartData(allLogs);

    if (mounted) {
      setState(() {
        _totalItemsInPeriod = totalItems;
        _purchaseCounts = purchaseCounts;
        _filteredLogsForView = logsForView;
        _rankedAirlines = ranked;
        _totalCashSpent = totalCash;
        _totalMileageUsed = totalMileage;
        _totalMileageVat = totalVatForMileage;
      });
    }
  }

  void _prepareLineChartData(List<FlightLog> allLogs) {
    final int currentYear = DateTime.now().year;
    final int startYear = currentYear - 9;

    final Map<int, double> yearlyCash = {
      for (var i = startYear; i <= currentYear; i++) i: 0.0,
    };
    final Map<int, double> yearlyMileage = {
      for (var i = startYear; i <= currentYear; i++) i: 0.0,
    };
    final Map<int, double> yearlyVat = {
      for (var i = startYear; i <= currentYear; i++) i: 0.0,
    };
    final Set<String> processedItineraryIds = {};

    for (var log in allLogs) {
      if (log.isCanceled) continue;

      final dateToFilter = log.bookingDate ?? log.date;
      if (dateToFilter == 'Unknown' || dateToFilter.isEmpty) continue;

      final year = int.tryParse(dateToFilter.split('-')[0]);
      if (year == null || year < startYear || year > currentYear) continue;

      bool isStandalone = log.itineraryId == null;
      bool isFirstInItinerary = false;
      if (!isStandalone) {
        if (!processedItineraryIds.contains(log.itineraryId!)) {
          processedItineraryIds.add(log.itineraryId!);
          isFirstInItinerary = true;
        }
      }

      if (isStandalone || isFirstInItinerary) {
        if (log.isMileageTicket) {
          yearlyMileage[year] =
              (yearlyMileage[year] ?? 0.0) + (log.ticketPrice ?? 0.0);
          yearlyVat[year] = (yearlyVat[year] ?? 0.0) + (log.vat ?? 0.0);
        } else {
          yearlyCash[year] =
              (yearlyCash[year] ?? 0.0) + (log.ticketPrice ?? 0.0);
        }
      }
      if (log.upgradePrice != null) {
        if (log.isUpgradedWithMiles) {
          yearlyMileage[year] =
              (yearlyMileage[year] ?? 0.0) + log.upgradePrice!;
          yearlyVat[year] = (yearlyVat[year] ?? 0.0) + (log.upgradeVat ?? 0.0);
        } else {
          yearlyCash[year] = (yearlyCash[year] ?? 0.0) + log.upgradePrice!;
        }
      }
    }

    _trendStartYear = startYear;
    _trendValues = [
      for (int year = startYear; year <= currentYear; year++)
        if (_lineChartType == 'Cash')
          yearlyCash[year]! + (_lineChartIncludeVat ? yearlyVat[year]! : 0.0)
        else
          yearlyMileage[year]!,
    ];
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return StatsScaffold(
      title: tr('Purchase'),
      children: [
        ..._buildPeriodSelector(),
        _buildTrendCard(),
        _buildTotalsCards(),
        StatsSwitch(
          title: tr('Group by Itinerary'),
          subtitle: tr('Through-ticket as one purchase'),
          value: _groupByItinerary,
          onChanged: (value) {
            setState(() {
              _groupByItinerary = value;
              _prepareData();
            });
          },
        ),
        _buildVatSwitch(),
        _buildShareCard(),
        const SizedBox(height: 16),
        StatsTabs(
          labels: [tr('Flight Logs'), tr('Ranking')],
          selected: _showRanking ? 1 : 0,
          onChanged: (i) => setState(() => _showRanking = i == 1),
        ),
        ..._buildFilters(),
        if (_showRanking) _buildRankingList() else ..._buildFlightLogList(),
      ],
    );
  }

  void _selectPeriod(String period) {
    if (period == 'Custom') {
      _showCustomDateRangePicker();
    } else {
      setState(() => _selectedPeriod = period);
      _prepareData();
    }
  }

  Widget _buildPeriodTabs(List<String> periods) {
    return StatsTabs(
      labels: [for (final period in periods) tr(period)],
      selected: periods.indexOf(_selectedPeriod),
      onChanged: (i) => _selectPeriod(periods[i]),
    );
  }

  List<Widget> _buildPeriodSelector() {
    return [
      _buildPeriodTabs(const ['All Time', 'Last 365 Days', 'Last 30 Days']),
      const SizedBox(height: 6),
      _buildPeriodTabs(const ['Year', 'Custom']),
      if (_selectedPeriod == 'Year') _buildYearStepper(),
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

  Widget _buildYearStepper() {
    Widget arrow(IconData icon, int delta) => IconButton(
      icon: Icon(icon, color: StatsColors.ink),
      onPressed: () => setState(() {
        _selectedYear += delta;
        _prepareData();
      }),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          arrow(Icons.chevron_left, -1),
          Flexible(child: StatsPill(label: tr('$_selectedYear'))),
          arrow(Icons.chevron_right, 1),
        ],
      ),
    );
  }

  void _showCustomDateRangePicker() async {
    final picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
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

  Widget _buildTrendCard() {
    final isCash = _lineChartType == 'Cash';
    String format(double value) => isCash
        ? NumberFormat.currency(symbol: '\$', decimalDigits: 0).format(value)
        : NumberFormat('#,##0').format(value);
    final years = [
      for (var i = 0; i < _trendValues.length; i++) '${_trendStartYear + i}',
    ];
    const types = ['Cash', 'Mileage'];

    return StatsTrendCard(
      label: tr('Yearly Trend (10 Years)'),
      value: format(_trendValues.fold(0.0, (a, b) => a + b)),
      unit: isCash ? '' : 'mi',
      color: _typeColors[_lineChartType]!,
      values: _trendValues,
      bottomLabels: [for (final year in years) tr(year.substring(2))],
      tooltipOf: (i) =>
          '${years[i]}  ${format(_trendValues[i])}${isCash ? '' : ' mi'}',
      trailing: StatsTabs(
        compact: true,
        labels: [for (final type in types) tr(type)],
        selected: types.indexOf(_lineChartType),
        onChanged: (i) {
          setState(() {
            _lineChartType = types[i];
            _prepareLineChartData(
              context.read<AirlineProvider>().allFlightLogs,
            );
          });
        },
      ),
    );
  }

  /// VAT only applies to the cash trend, so it is greyed out for mileage.
  Widget _buildVatSwitch() {
    final isCash = _lineChartType == 'Cash';
    return IgnorePointer(
      ignoring: !isCash,
      child: Opacity(
        opacity: isCash ? 1 : 0.45,
        child: StatsSwitch(
          title: tr('Include VAT'),
          subtitle: tr('Yearly Trend (10 Years)'),
          value: _lineChartIncludeVat,
          onChanged: (value) {
            if (_lineChartType != 'Cash') return;
            setState(() {
              _lineChartIncludeVat = value;
              _prepareLineChartData(
                context.read<AirlineProvider>().allFlightLogs,
              );
            });
          },
        ),
      ),
    );
  }

  Widget _buildTotalsCards() {
    final cashFormatter = NumberFormat.currency(symbol: '\$', decimalDigits: 0);
    final numberFormatter = NumberFormat('#,##0');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _buildTotalCard(
              tr('Total Spent'),
              tr(cashFormatter.format(_totalCashSpent)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildTotalCard(
              tr('Total Mileage'),
              tr('${numberFormatter.format(_totalMileageUsed)} mi'),
              note: _totalMileageVat > 0
                  ? tr('(+ ${cashFormatter.format(_totalMileageVat)})')
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalCard(String label, String value, {String? note}) {
    return StatsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: StatsColors.grey),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: StatsColors.ink,
              ),
            ),
          ),
          if (note != null)
            Text(
              note,
              style: const TextStyle(fontSize: 12, color: StatsColors.grey),
            ),
        ],
      ),
    );
  }

  Widget _buildShareCard() {
    return StatsShareCard(
      title: tr('Purchase Type'),
      trailing: Text(
        '$_totalItemsInPeriod ${tr('Tickets')}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
        style: const TextStyle(fontSize: 12, color: StatsColors.grey),
      ),
      emptyText: tr('No data for this period'),
      shares: [
        for (final entry in _typeColors.entries)
          StatsShare(
            tr(entry.key),
            _purchaseCounts[entry.key] ?? 0,
            entry.value,
          ),
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: StatsColors.grey,
        ),
      ),
    );
  }

  /// Sorting and grouping (mileage ranking only), then the purchase type.
  List<Widget> _buildFilters() {
    const modes = ['Amount', 'Count'];
    const types = ['Cash', 'Mileage'];
    return [
      if (_showRanking && _selectedPurchaseType == 'Mileage') ...[
        _buildLabel(tr('Sort By')),
        StatsTabs(
          labels: [for (final mode in modes) tr(mode)],
          selected: modes.indexOf(_mileageRankingMode),
          onChanged: (i) {
            setState(() {
              _mileageRankingMode = modes[i];
              _prepareData();
            });
          },
        ),
        _buildLabel(tr('Group By')),
        StatsDropdown<String>(
          value: _mileageRankingAttribution,
          items: const ['Operating', 'Purchasing'],
          labelOf: (item) => item == 'Operating'
              ? tr('Operating Airline')
              : tr('Mileage Program'),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _mileageRankingAttribution = value;
                _prepareData();
              });
            }
          },
        ),
      ],
      _buildLabel(tr('Purchase Type')),
      StatsTabs(
        labels: [for (final type in types) tr(type)],
        selected: types.indexOf(_selectedPurchaseType),
        onChanged: (i) {
          setState(() => _selectedPurchaseType = types[i]);
          _prepareData();
        },
      ),
    ];
  }

  List<Widget> _buildFlightLogList() {
    if (_filteredLogsForView.isEmpty) {
      return [_buildEmptyState('flights')];
    }
    return [for (final log in _filteredLogsForView) _buildLogCard(log)];
  }

  Widget _buildEmptyState(String type) {
    return StatsCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        children: [
          Icon(Icons.airplanemode_inactive, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            tr('No $type found'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: StatsColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr('for this type in the selected period'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: StatsColors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildRankingList() {
    if (_rankedAirlines.isEmpty) {
      return _buildEmptyState('airlines');
    }

    final numberFormatter = NumberFormat('#,##0');
    final unit = _groupByItinerary ? 'Purchases' : 'Flights';

    StatsRank row(Map<String, dynamic> item) {
      final name = item['name'] as String;
      final totalAmount = item['totalAmount'] as double;
      final flightCount = item['flightCount'] as int;
      final totalVat = item['totalVat'] as double;
      final count = tr('$flightCount $unit');

      if (_selectedPurchaseType == 'Cash') {
        return StatsRank(
          title: tr(name),
          value: tr('\$${numberFormatter.format(totalAmount)}'),
          subtitle: count,
          weight: totalAmount,
        );
      }

      final miles = tr('${numberFormatter.format(totalAmount)} mi');
      final vat = totalVat > 0
          ? tr(' + \$${numberFormatter.format(totalVat)}')
          : '';
      final byAmount = _mileageRankingMode == 'Amount';
      return StatsRank(
        title: tr(name),
        value: byAmount ? miles : count,
        subtitle: byAmount ? '$count$vat' : '$miles$vat',
        weight: byAmount ? totalAmount : flightCount,
      );
    }

    return StatsRankList(
      color: _typeColors[_selectedPurchaseType]!,
      rows: [for (final item in _rankedAirlines.take(15)) row(item)],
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
    final purchaseColor =
        _typeColors[log.isMileageTicket ? 'Mileage' : 'Cash']!;

    return StatsCard(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                AddFlightLogScreen(initialLog: log, isEditing: true),
          ),
        );
        _prepareData();
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: purchaseColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.flight, color: purchaseColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.airlineName ?? tr('Unknown'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: StatsColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(displayFlightNumber),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: purchaseColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    '${flagIata(log.departureIata, 'N/A')} → ${flagIata(log.arrivalIata, 'N/A')}',
                  ),
                  style: const TextStyle(fontSize: 13, color: StatsColors.grey),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                tr(displayDate),
                style: const TextStyle(
                  fontSize: 12,
                  color: StatsColors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (log.rating > 0) ...[
                const SizedBox(height: 8),
                RatingBar.builder(
                  initialRating: log.rating,
                  itemCount: 5,
                  itemSize: 14.0,
                  itemBuilder: (context, _) =>
                      const Icon(Icons.star, color: Colors.amber),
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
