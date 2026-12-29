// lib/screens/airline_stats_screen.dart

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/screens/airline_detail_screen.dart';
import 'package:jidoapp/services/statistics_repository.dart';
import 'package:jidoapp/utils/airline_merge.dart';
import 'package:jidoapp/widgets/flight_design/airline_banner.dart';
import 'package:jidoapp/widgets/flight_design/airport_stats_parts.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart' show FlownFlights;
import 'package:jidoapp/widgets/flight_design/alliance_icon.dart';
import 'package:provider/provider.dart';

const _green = Color(0xFF2E7D32);
const _darkGreen = Color(0xFF1B5E20);
const _lowCost = Color(0xFFA5D6A7);
const _flownTint = Color(0xFFF3FAF3);

/// Matches the world ranking to the airlines in the app.
class RankedAirlines {
  RankedAirlines(this._airlines)
    : _byName = {for (final a in _airlines) a.name: a},
      _byCode = airlinesByCode(_airlines);

  final List<Airline> _airlines;
  final Map<String, Airline> _byName, _byCode;

  /// Ranked under another name while sharing the code with other airlines.
  static const _names = {
    'Qantas Airways': 'Qantas',
    'Peach': 'Peach Aviation',
    'Air Canada rouge': 'Air Canada Rouge',
    'LEVEL': 'Level',
    'American Eagle': 'American Eagle Airlines',
  };

  Airline? find(String name, String code) {
    if (name == 'LATAM') {
      // One ranking entry for the whole group: any member flown counts.
      final group = _airlines.where((a) => a.name.startsWith('LATAM '));
      for (final a in group) {
        if (a.flownTimes > 0) return a;
      }
      return _byName['LATAM Chile'];
    }
    final known = _names[name];
    return _byName[known ?? name] ?? (known == null ? _byCode[code] : null);
  }
}

class AirlineStatsScreen extends StatelessWidget {
  const AirlineStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Scaffold(
      backgroundColor: statsBackground,
      appBar: AppBar(
        backgroundColor: statsBackground,
        surfaceTintColor: Colors.transparent,
        foregroundColor: statsInk,
        title: Text(
          tr('Airline Statistics'),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
        ),
      ),
      body: Consumer<AirlineProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(
              child: CircularProgressIndicator(color: _green),
            );
          }
          final airlines = provider.airlines;
          return SingleChildScrollView(
            key: const ValueKey('airline-stats-list'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 60),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TopAirlines(airlines: airlines),
                _MostFlown(
                  allAirlines: airlines,
                  allFlightLogs: provider.allFlightLogs,
                ),
                _Alliances(airlines: airlines),
                const _AirlineTypeStatsCard(),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A logo in a white box of one size, so wide and square logos line up.
class _Logo extends StatelessWidget {
  const _Logo(this.airline, this.code, {this.width = 76, this.height = 30});

  final Airline? airline;
  final String code;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final name = Center(
      child: Text(
        code,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
      ),
    );
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: const Color(0xFFE6E9F0)),
      ),
      child: airline?.code3 == null
          ? name
          : Image.asset(
              airlineBannerPath(airline),
              fit: BoxFit.contain,
              errorBuilder: (context, error, stack) => name,
            ),
    );
  }
}

Widget _check(bool flown, {double size = 22}) => Icon(
  flown ? Icons.check_circle : Icons.radio_button_unchecked,
  size: size,
  color: flown ? _green : const Color(0xFFCBD3E1),
);

class _Ranked {
  _Ranked(Map<String, dynamic> json, this.airline)
    : rank = json['rank'] as int,
      name = json['name'] as String,
      code = json['code'] as String,
      country = json['country_code'] as String;

  final int rank;
  final String name;
  final String code;
  final String country;
  final Airline? airline;

  bool get flown => (airline?.flownTimes ?? 0) > 0;
}

class _TopAirlines extends StatefulWidget {
  const _TopAirlines({required this.airlines});

  final List<Airline> airlines;

  @override
  State<_TopAirlines> createState() => _TopAirlinesState();
}

class _TopAirlinesState extends State<_TopAirlines> {
  late final Future<String> _ranking = StatisticsRepository.instance
      .loadLegacyString('assets/top_airlines.json');
  int _filter = 0; // 0: all, 1: flown, 2: not yet

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _ranking,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Padding(
          padding: const EdgeInsets.all(40),
          child: Center(child: Text(tr('Failed to load top airline data.'))),
        );
      }
      if (!snapshot.hasData) {
        return const SizedBox(
          height: 300,
          child: Center(child: CircularProgressIndicator(color: _green)),
        );
      }
      final airlines = RankedAirlines(widget.airlines);
      final all = [
        for (final item in json.decode(snapshot.data!) as List<dynamic>)
          _Ranked(
            item as Map<String, dynamic>,
            airlines.find(item['name'] as String, item['code'] as String),
          ),
      ];
      final flown = all.where((a) => a.flown).length;
      final shown = switch (_filter) {
        1 => all.where((a) => a.flown).toList(),
        2 => all.where((a) => !a.flown).toList(),
        _ => all,
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatsHeading(tr('🏆 Top 100 Airlines')),
          WhiteCard(
            padding: 14,
            child: Row(
              children: [
                Text.rich(
                  TextSpan(
                    text: '$flown',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: _green,
                    ),
                    children: [
                      TextSpan(
                        text: ' / ${all.length}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: statsGrey,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: LinearProgressIndicator(
                    value: all.isEmpty ? 0 : flown / all.length,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(5),
                    color: _green,
                    backgroundColor: const Color(0xFFEEF0F5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          StatsChoices<int>(
            color: _green,
            options: [(0, tr('All')), (1, tr('Flown')), (2, tr('Not yet'))],
            selected: _filter,
            onSelected: (value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 8),
          if (_filter == 0) ...[
            for (var i = 0; i < math.min(10, shown.length); i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _card(shown[i])),
                      const SizedBox(width: 8),
                      Expanded(
                        child: i + 1 < shown.length
                            ? _card(shown[i + 1])
                            : const SizedBox(),
                      ),
                    ],
                  ),
                ),
              ),
            StatsHeading('11 – ${all.length}'),
            _list(shown.skip(10).toList()),
          ] else
            _list(shown),
        ],
      );
    },
  );

  Widget _card(_Ranked item) => Container(
    key: ValueKey('rank-${item.rank}'),
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: item.flown ? _green : const Color(0xFFE6E9F0),
        width: item.flown ? 1.8 : 1,
      ),
    ),
    child: Column(
      children: [
        Row(
          children: [
            Text(
              '${item.rank}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: statsInk,
              ),
            ),
            const Spacer(),
            _check(item.flown, size: 20),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 44,
          width: double.infinity,
          child: Image.asset(
            airlineBannerPath(item.airline),
            fit: BoxFit.contain,
            errorBuilder: (context, error, stack) => Center(
              child: Text(
                item.code,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${flagOf(item.country)} ${item.name}',
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: statsInk,
          ),
        ),
      ],
    ),
  );

  Widget _list(List<_Ranked> items) {
    if (items.isEmpty) {
      return WhiteCard(
        padding: 24,
        child: Center(child: Text(tr('No data to display.'))),
      );
    }
    return WhiteCard(
      padding: 0,
      child: SizedBox(
        height: math.min(items.length * 48.0, 336),
        child: ListView.builder(
          key: const ValueKey('rank-list'),
          padding: EdgeInsets.zero,
          itemExtent: 48,
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return Container(
              key: ValueKey('rank-${item.rank}'),
              color: item.flown ? _flownTint : null,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${item.rank}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: statsGrey,
                      ),
                    ),
                  ),
                  _Logo(item.airline, item.code, width: 68, height: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${flagOf(item.country)} ${item.name}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: statsInk,
                      ),
                    ),
                  ),
                  _check(item.flown, size: 19),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MostFlown extends StatefulWidget {
  const _MostFlown({required this.allAirlines, required this.allFlightLogs});

  final List<Airline> allAirlines;
  final List<FlightLog> allFlightLogs;

  @override
  State<_MostFlown> createState() => _MostFlownState();
}

class _MostFlownState extends State<_MostFlown> {
  static const _periods = ['30 Days', '365 Days', 'Year', 'All Time', 'Custom'];
  String _period = 'All Time';
  DateTimeRange? _range;
  int _year = DateTime.now().year;
  bool _low = false;

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10, 12, 31),
      initialDateRange:
          _range ??
          DateTimeRange(
            start: DateTime(now.year, now.month, now.day).subtract(
              const Duration(days: 365),
            ),
            end: DateTime(now.year, now.month, now.day),
          ),
    );
    if (picked != null) {
      setState(() {
        _period = 'Custom';
        _range = picked;
      });
    }
  }

  static DateTime? _parseLogDate(String date) {
    final s = date.trim();
    if (s.isEmpty || s.toLowerCase() == 'unknown' || s == 'N/A') return null;
    final full = DateTime.tryParse(s);
    if (full != null) return DateTime(full.year, full.month, full.day);
    final parts = s.split('-');
    final year = int.tryParse(parts[0]);
    if (year == null) return null;
    final month = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
    final dayNum = parts.length > 2 ? (int.tryParse(parts[2]) ?? 1) : 1;
    return DateTime(year, month.clamp(1, 12), dayNum.clamp(1, 31));
  }

  bool _inPeriod(String date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final day = _parseLogDate(date);
    if (_period == 'All Time') {
      return day == null || !day.isAfter(endOfToday);
    }
    if (day == null) return false;
    return switch (_period) {
      'Year' => day.year == _year && !day.isAfter(endOfToday),
      '30 Days' || '365 Days' =>
        !day.isBefore(
              today.subtract(Duration(days: _period == '30 Days' ? 30 : 365)),
            ) &&
            !day.isAfter(endOfToday),
      _ =>
        _range == null ||
            (!day.isBefore(
                  DateTime(
                    _range!.start.year,
                    _range!.start.month,
                    _range!.start.day,
                  ),
                ) &&
                !day.isAfter(
                  DateTime(
                    _range!.end.year,
                    _range!.end.month,
                    _range!.end.day,
                    23,
                    59,
                    59,
                  ),
                )),
    };
  }

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final log in widget.allFlightLogs) {
      final name = log.airlineName;
      if (log.isCanceled) continue;
      if (name == null || name == 'Unknown' || !_inPeriod(log.date)) continue;
      counts[name] = (counts[name] ?? 0) + log.times;
    }
    final ranked = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final shown = _low ? ranked.reversed.toList() : ranked;
    final most = ranked.isEmpty ? 1 : ranked.first.value;
    final average = ranked.isEmpty
        ? 0
        : (counts.values.fold(0, (a, b) => a + b) / ranked.length).round();
    final byName = {for (final a in widget.allAirlines) a.name: a};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(tr('Most Flown Airlines')),
        StatsChoices<String>(
          color: _green,
          options: [for (final p in _periods) (p, tr(p))],
          selected: _period,
          onSelected: (value) => value == 'Custom'
              ? _pickRange()
              : setState(() => _period = value),
        ),
        if (_period == 'Year')
          YearStepper(
            year: _year,
            onChanged: (year) => setState(() => _year = year),
          ),
        const SizedBox(height: 8),
        WhiteCard(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: StatsChoices<bool>(
                  color: _green,
                  options: [(false, tr('High')), (true, tr('Low'))],
                  selected: _low,
                  onSelected: (value) => setState(() => _low = value),
                ),
              ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    tr('No flight records available for this period.'),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                SizedBox(
                  height: math.min(shown.length * 46.0, 322),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemExtent: 46,
                    itemCount: shown.length,
                    itemBuilder: (context, index) => _row(
                      context,
                      shown[index],
                      byName[shown[index].key],
                      _low ? shown.length - index : index + 1,
                      most,
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  tr('Average Flights: $average'),
                  style: const TextStyle(fontSize: 11, color: statsGrey),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    MapEntry<String, int> entry,
    Airline? airline,
    int rank,
    int most,
  ) {
    final colour = int.tryParse(
      (airline?.themeColorHex ?? '').replaceFirst('#', ''),
      radix: 16,
    );
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AirlineDetailScreen(airlineName: entry.key),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '$rank',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: statsGrey,
              ),
            ),
          ),
          _Logo(airline, airline?.code ?? '?', width: 68, height: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: statsInk,
                  ),
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: entry.value / most,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                  color: colour == null ? _green : Color(0xFF000000 | colour),
                  backgroundColor: const Color(0xFFEEF0F5),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 38,
            child: Text(
              '${entry.value}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: statsInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The three alliances, with how many of their members have been flown.
class _Alliances extends StatelessWidget {
  const _Alliances({required this.airlines});

  final List<Airline> airlines;

  static const _all = [
    ('SkyTeam', 'SkyTeam', 'skyteam', AllianceMark.skyTeam),
    ('Star Alliance', 'Star Alliance', 'staralliance', AllianceMark.star),
    ('OneWorld', 'Oneworld', 'oneworld', AllianceMark.oneworld),
  ];

  static const _grey = ColorFilter.matrix(<double>[
    0.21, 0.72, 0.07, 0, 0, //
    0.21, 0.72, 0.07, 0, 0, //
    0.21, 0.72, 0.07, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final byCode3 = {
      for (final a in airlines)
        if (allianceOf(a) != null) a.code3!: a,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(tr('Airline Alliances')),
        for (final (key, name, id, mark) in _all)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _card(context, key, name, id, mark, byCode3),
          ),
      ],
    );
  }

  Widget _card(
    BuildContext context,
    String key,
    String name,
    String id,
    AllianceMark mark,
    Map<String, Airline> byCode3,
  ) {
    bool isFlown(Airline? airline) => (airline?.flownTimes ?? 0) > 0;
    final all = [
      for (final entry in airlineAlliances.entries)
        if (entry.value == key) (entry.key, byCode3[entry.key]),
    ];
    final members = [
      ...all.where((m) => isFlown(m.$2)),
      ...all.where((m) => !isFlown(m.$2)),
    ];
    final flown = all.where((m) => isFlown(m.$2)).length;
    return Material(
      key: ValueKey('alliance-$id'),
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showMembers(context, name, members),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Row(
                children: [
                  AllianceIcon(mark, size: 46),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: statsInk,
                      ),
                    ),
                  ),
                  Text(
                    '$flown / ${all.length}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: _darkGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                mainAxisSpacing: 5,
                crossAxisSpacing: 5,
                childAspectRatio: 2.3,
                children: [
                  for (final (code, airline) in members)
                    _memberLogo(code, isFlown(airline)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _memberLogo(String code, bool flown) {
    final logo = Image.asset(
      'assets/avcodes_banners/$code.png',
      fit: BoxFit.contain,
      errorBuilder: (context, error, stack) => Center(
        child: Text(
          code,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: flown ? _green : const Color(0xFFE6E9F0),
          width: flown ? 1.8 : 1,
        ),
      ),
      child: flown
          ? logo
          : Opacity(
              opacity: .4,
              child: ColorFiltered(colorFilter: _grey, child: logo),
            ),
    );
  }

  void _showMembers(
    BuildContext context,
    String name,
    List<(String, Airline?)> members,
  ) {
    final sorted = [...members]
      ..sort(
        (a, b) => (b.$2?.flownTimes ?? 0).compareTo(a.$2?.flownTimes ?? 0),
      );
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
          for (final (code, airline) in sorted)
            ListTile(
              dense: true,
              leading: _Logo(airline, code),
              title: Text(airline?.name ?? code),
              trailing: _check((airline?.flownTimes ?? 0) > 0),
            ),
        ],
      ),
    );
  }
}

// FSC vs LCC 통계 카드 (Unknown 제외 버전)
class _AirlineTypeStatsCard extends StatefulWidget {
  const _AirlineTypeStatsCard();

  @override
  State<_AirlineTypeStatsCard> createState() => _AirlineTypeStatsCardState();
}

class _AirlineTypeStatsCardState extends State<_AirlineTypeStatsCard> {
  final List<String> _periods = ['Last 365 Days', 'Year', 'All Time', 'Custom'];
  String _selectedPeriod = 'All Time';
  int _selectedYear = DateTime.now().year;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  int _totalItemsInPeriod = 0;
  // [수정] Unknown 제거
  Map<String, int> _pieChartCounts = {'FSC': 0, 'LCC': 0};
  Map<String, List<int>> _trend = {};


  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Edits made on the screens opened from here must show on return.
    Provider.of<AirlineProvider>(context);
    _prepareData();
  }

  void _prepareData() {
    final airlineProvider = Provider.of<AirlineProvider>(context, listen: false);
    final allLogs = airlineProvider.allFlightLogs;
    final allAirlines = airlineProvider.airlines;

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
        break;
    }

    _pieChartCounts = {'FSC': 0, 'LCC': 0};
    int totalCount = 0;

    for (var log in allLogs) {
      if (log.isCanceled) continue;

      final logDate = _MostFlownState._parseLogDate(log.date);
      bool isWithinRange = true;
      if (_selectedPeriod == 'All Time') {
        if (logDate != null && logDate.isAfter(endOfToday)) {
          isWithinRange = false;
        }
      } else {
        if (logDate == null) isWithinRange = false;
        if (startDate != null && logDate != null && logDate.isBefore(startDate)) isWithinRange = false;
        if (endDate != null && logDate != null && logDate.isAfter(endDate)) isWithinRange = false;
      }

      if (isWithinRange) {
        final airline = allAirlines.firstWhere(
                (a) => a.name == log.airlineName,
            orElse: () => Airline(name: 'Unknown', code: 'N/A')
        );
        final type = airline.airlineType;

        // [수정] Unknown이거나 null이면 모수에서 아예 제외
        if (type == null || type == 'Unknown' || !_pieChartCounts.containsKey(type)) {
          continue;
        }

        _pieChartCounts[type] = (_pieChartCounts[type] ?? 0) + log.times;
        totalCount += log.times;
      }
    }

    _totalItemsInPeriod = totalCount;
    _prepareLineChartData(allLogs, allAirlines);

    if (mounted) setState(() {});
  }

  void _prepareLineChartData(List<FlightLog> allLogs, List<Airline> allAirlines) {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final first = now.year - 9;
    final trend = {
      for (final type in ['Total', 'FSC', 'LCC']) type: List<int>.filled(10, 0),
    };
    final types = {for (final a in allAirlines) a.name: a.airlineType};
    for (final log in allLogs) {
      if (log.isCanceled) continue;
      final d = _MostFlownState._parseLogDate(log.date);
      if (d == null || d.isAfter(endOfToday)) continue;
      final year = d.year;
      final type = types[log.airlineName];
      if (year < first || year > first + 9) continue;
      if (type != 'FSC' && type != 'LCC') continue;
      trend[type]![year - first] += log.times;
      trend['Total']![year - first] += log.times;
    }
    _trend = trend;
  }

  Future<void> _pickRange() async {
    final picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 10, 12, 31),
      initialDateRange: _customStartDate != null && _customEndDate != null
          ? DateTimeRange(start: _customStartDate!, end: _customEndDate!)
          : null,
    );
    if (picked == null) return;
    _selectedPeriod = 'Custom';
    _customStartDate = picked.start;
    _customEndDate = picked.end;
    _prepareData();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final full = _totalItemsInPeriod == 0
        ? 0.0
        : _pieChartCounts['FSC']! / _totalItemsInPeriod;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(tr('Carrier Type Distribution')),
        StatsChoices<String>(
          color: _green,
          options: [for (final p in _periods) (p, tr(p))],
          selected: _selectedPeriod,
          onSelected: (value) {
            if (value == 'Custom') {
              _pickRange();
              return;
            }
            _selectedPeriod = value;
            _prepareData();
          },
        ),
        if (_selectedPeriod == 'Year')
          YearStepper(
            year: _selectedYear,
            onChanged: (year) {
              _selectedYear = year;
              _prepareData();
            },
          ),
        const SizedBox(height: 8),
        WhiteCard(
          padding: 16,
          child: Row(
            children: [
              SizedBox(
                width: 116,
                height: 116,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: full,
                      strokeWidth: 14,
                      strokeAlign: BorderSide.strokeAlignInside,
                      color: _darkGreen,
                      backgroundColor: _totalItemsInPeriod == 0
                          ? const Color(0xFFEEF0F5)
                          : _lowCost,
                    ),
                    Center(
                      child: Text(
                        '$_totalItemsInPeriod',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: statsInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: [
                    for (final (type, color) in [
                      ('FSC', _darkGreen),
                      ('LCC', _lowCost),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Icon(Icons.circle, size: 11, color: color),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                type,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            Text(
                              _totalItemsInPeriod == 0
                                  ? '0%'
                                  : '${(_pieChartCounts[type]! * 100 / _totalItemsInPeriod).round()}%',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        StatsHeading(tr('Yearly Trend (10 Years)')),
        WhiteCard(
          child: TenYearChart(
            firstYear: DateTime.now().year - 9,
            series: [
              ('Total', _darkGreen, _trend['Total'] ?? List.filled(10, 0)),
              (
                'FSC',
                const Color(0xFF1E88E5),
                _trend['FSC'] ?? List.filled(10, 0),
              ),
              (
                'LCC',
                const Color(0xFFFB8C00),
                _trend['LCC'] ?? List.filled(10, 0),
              ),
            ],
          ),
        ),
      ],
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
    final hslLight = hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0));
    return hslLight.toColor();
  }
}
