// lib/screens/airport_stats_screen.dart

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/services/screen_tracking.dart';
import 'package:jidoapp/services/statistics_repository.dart';
import 'package:jidoapp/widgets/flight_design/airport_stats_parts.dart';
import 'package:provider/provider.dart';

import 'flights_lounge_stats_screen.dart';

// Continent colors
const Map<String, Color> _continentColors = {
  'Asia': Color(0xFFE91E63),
  'Europe': Color(0xFF3F51B5),
  'Africa': Color(0xFF795548),
  'North America': Color(0xFFF59E0B),
  'South America': Color(0xFF10B981),
  'Oceania': Color(0xFF8B5CF6),
};

class AirportStatsScreen extends StatefulWidget {
  const AirportStatsScreen({super.key});

  @override
  State<AirportStatsScreen> createState() => _AirportStatsScreenState();
}

class _AirportStatsScreenState extends State<AirportStatsScreen> {
  int _selectedIndex = 0; // 0: Airport, 1: Lounge

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Scaffold(
      backgroundColor: statsBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
              child: Row(
                children: [
                  const BackButton(color: statsInk),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        tr('Airport Statistics'),
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: statsInk,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3E8F5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    _tab(0, Icons.flight, tr('Airport'), airportBlue),
                    _tab(1, Icons.wine_bar, tr('Lounge'), loungeWine),
                  ],
                ),
              ),
            ),
            Expanded(
              child: AnalyticsScreen(
                name: _selectedIndex == 0
                    ? 'airport_stats'
                    : 'flights_lounge_stats',
                priority: 20,
                child: _selectedIndex == 0
                    ? const _AirportStatsBody()
                    : const LoungeStatsScreen(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(int index, IconData icon, String label, Color color) {
    final on = _selectedIndex == index;
    final ink = on ? color : statsGrey;
    return Expanded(
      child: GestureDetector(
        key: ValueKey('stats-tab-$index'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selectedIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: ink),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: ink,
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

/// One airport of the world ranking.
typedef _Ranked = ({
  int rank,
  String iata,
  String name,
  String iso,
  String country,
});

enum _Flown { all, flown, notYet }

class _AirportStatsBody extends StatefulWidget {
  const _AirportStatsBody();

  @override
  State<_AirportStatsBody> createState() => _AirportStatsBodyState();
}

class _AirportStatsBodyState extends State<_AirportStatsBody> {
  Future<List<_Ranked>>? _ranking;
  final _rankScroll = ScrollController();
  _Flown _filter = _Flown.all;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ranking ??= _loadRanking(DefaultAssetBundle.of(context));
  }

  Future<List<_Ranked>> _loadRanking(AssetBundle assets) async {
    final ranking =
        json.decode(
              await StatisticsRepository.instance.loadLegacyString(
                'assets/top_airports.json',
              ),
            )
            as List<dynamic>;
    final airports =
        json.decode(await assets.loadString('assets/airports.json'))
            as Map<String, dynamic>;
    final names = <String, String>{
      for (final a in airports.values)
        if ((a['iata'] as String? ?? '').isNotEmpty)
          a['iata'] as String: a['name'] as String? ?? '',
    };
    return [
      for (final item in ranking)
        (
          rank: item['rank'] as int,
          iata: item['iata_code'] as String,
          name: names[item['iata_code']] ?? 'Unknown Airport',
          iso: item['iso_a2'] as String? ?? '',
          country: item['country_name'] as String? ?? 'Unknown',
        ),
    ];
  }

  @override
  void dispose() {
    _rankScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Consumer2<AirportProvider, CountryProvider>(
      builder: (context, airports, countries, _) {
        if (airports.isLoading || countries.allCountries.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        return SingleChildScrollView(
          key: const ValueKey('airport-stats-list'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FutureBuilder<List<_Ranked>>(
                future: _ranking,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(tr('Failed to load ranking data.')),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const SizedBox(
                      height: 200,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return _top100(snapshot.data!, airports.visitedAirports);
                },
              ),
              _MostVisited(airports: airports),
              _Trend(airports: airports, countries: countries),
            ],
          ),
        );
      },
    );
  }

  Widget _top100(List<_Ranked> all, Set<String> visited) {
    final flown = all.where((a) => visited.contains(a.iata)).length;
    // The ten best get tiles of their own only while nothing is filtered out.
    final podium = _filter == _Flown.all && all.length >= 10;
    final rows = [
      for (final a in all.skip(podium ? 10 : 0))
        if (_filter == _Flown.all ||
            visited.contains(a.iata) == (_filter == _Flown.flown))
          a,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(tr('Top 100 Airports')),
        WhiteCard(
          child: Row(
            children: [
              Text.rich(
                TextSpan(
                  text: '$flown',
                  children: [
                    TextSpan(
                      text: ' / ${all.length}',
                      style: const TextStyle(fontSize: 14, color: statsGrey),
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: airportBlue,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: all.isEmpty ? 0 : flown / all.length,
                    minHeight: 9,
                    backgroundColor: const Color(0xFFEEF0F5),
                    color: airportBlue,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        StatsChoices<_Flown>(
          options: [
            (_Flown.all, tr('All')),
            (_Flown.flown, tr('Flown')),
            (_Flown.notYet, tr('Not yet')),
          ],
          selected: _filter,
          onSelected: (value) => setState(() {
            _filter = value;
            if (_rankScroll.hasClients) _rankScroll.jumpTo(0);
          }),
        ),
        const SizedBox(height: 8),
        if (podium) ...[
          _champion(all.first, visited.contains(all.first.iata)),
          const SizedBox(height: 6),
          for (var row = 0; row < 3; row++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _tile(
                        all[1 + row * 3 + i],
                        visited.contains(all[1 + row * 3 + i].iata),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          StatsHeading('11 – ${all.length}'),
        ],
        if (rows.isEmpty)
          WhiteCard(child: Center(child: Text(tr('No data to display.'))))
        else
          SizedBox(
            height: math.min(rows.length * 52.0, 364.0),
            child: WhiteCard(
              padding: 0,
              child: Scrollbar(
                controller: _rankScroll,
                child: ListView.builder(
                  key: const ValueKey('rank-list'),
                  controller: _rankScroll,
                  padding: EdgeInsets.zero,
                  itemExtent: 52,
                  itemCount: rows.length,
                  itemBuilder: (context, index) => _row(
                    rows[index],
                    visited.contains(rows[index].iata),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _check(bool on, {bool inverted = false, double size = 18}) =>
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on
              ? (inverted ? Colors.white : airportBlue)
              : Colors.transparent,
          border: on
              ? null
              : Border.all(
                  color: inverted ? Colors.white54 : const Color(0xFFCBD3E1),
                  width: 2,
                ),
        ),
        child: on
            ? Icon(
                Icons.check,
                size: size * .68,
                color: inverted ? airportBlue : Colors.white,
              )
            : null,
      );

  Widget _champion(_Ranked a, bool visited) => Container(
    key: ValueKey('rank-${a.rank}'),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [airportNavy, Color(0xFF1E88E5)]),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('#1 IN THE WORLD'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        Row(
          children: [
            Text(flagOf(a.iso), style: const TextStyle(fontSize: 34)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                a.iata,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            _check(visited, inverted: true, size: 30),
          ],
        ),
        Text(
          '${a.name} · ${tr(a.country)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ],
    ),
  );

  Widget _tile(_Ranked a, bool visited) => Container(
    key: ValueKey('rank-${a.rank}'),
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
    decoration: BoxDecoration(
      color: visited ? const Color(0xFFE3F2FD) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: visited ? airportBlue : const Color(0xFFDCE6F5),
        width: 2,
      ),
    ),
    child: Column(
      children: [
        Row(
          children: [
            SizedBox(
              width: 22,
              child: Text(
                '${a.rank}',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: airportBlue,
                ),
              ),
            ),
            Expanded(
              child: Text(
                flagOf(a.iso),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 21),
              ),
            ),
            SizedBox(width: 22, child: Center(child: _check(visited))),
          ],
        ),
        Text(
          a.iata,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: statsInk,
          ),
        ),
      ],
    ),
  );

  Widget _row(_Ranked a, bool visited) => Container(
    key: ValueKey('rank-${a.rank}'),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: visited ? const Color(0xFFEEF6FF) : Colors.white,
      border: const Border(bottom: BorderSide(color: Color(0xFFE8ECF3))),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 28,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${a.rank}',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: statsGrey,
              ),
            ),
          ),
        ),
        Text(flagOf(a.iso), style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          child: Text(
            a.iata,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: statsInk,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                a.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: statsInk),
              ),
              Text(
                tr(a.country),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: statsGrey),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _check(visited),
      ],
    ),
  );
}

class _MostVisited extends StatefulWidget {
  const _MostVisited({required this.airports});

  final AirportProvider airports;

  @override
  State<_MostVisited> createState() => _MostVisitedState();
}

class _MostVisitedState extends State<_MostVisited> {
  static const _periods = ['30 Days', '365 Days', 'Year', 'All Time', 'Custom'];
  final _scroll = ScrollController();
  String _period = 'All Time';
  int _year = DateTime.now().year;
  DateTimeRange? _custom;
  bool _high = true;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10, 12, 31),
      initialDateRange:
          _custom ??
          DateTimeRange(
            start: DateTime(now.year, now.month, now.day).subtract(
              const Duration(days: 365),
            ),
            end: DateTime(now.year, now.month, now.day),
          ),
    );
    if (picked != null && mounted) {
      setState(() {
        _period = 'Custom';
        _custom = picked;
      });
    }
  }

  List<(Airport, int)> _ranked() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final (DateTime? start, DateTime? end) = switch (_period) {
      'Year' => (
        DateTime(_year),
        DateTime(_year, 12, 31, 23, 59, 59).isAfter(endOfToday)
            ? endOfToday
            : DateTime(_year, 12, 31, 23, 59, 59),
      ),
      '365 Days' => (today.subtract(const Duration(days: 365)), endOfToday),
      '30 Days' => (today.subtract(const Duration(days: 30)), endOfToday),
      'Custom' => (
        _custom == null
            ? null
            : DateTime(
                _custom!.start.year,
                _custom!.start.month,
                _custom!.start.day,
              ),
        _custom == null
            ? null
            : DateTime(
                _custom!.end.year,
                _custom!.end.month,
                _custom!.end.day,
                23,
                59,
                59,
              ),
      ),
      _ => (null, null),
    };
    final byCode = {for (final a in widget.airports.allAirports) a.iataCode: a};
    final ranked = <(Airport, int)>[];
    for (final iata in widget.airports.visitedAirports) {
      final airport = byCode[iata];
      if (airport == null) continue;
      var uses = 0;
      for (final entry in widget.airports.getVisitEntries(iata)) {
        final date = entry.date;
        if (_period == 'All Time' && date != null && date.isAfter(endOfToday)) {
          continue;
        }
        // Visits without a date count only towards all time.
        if (start != null && (date == null || date.isBefore(start))) continue;
        if (end != null && (date == null || date.isAfter(end))) continue;
        uses++;
      }
      if (uses > 0) ranked.add((airport, uses));
    }
    ranked.sort((a, b) => _high ? b.$2.compareTo(a.$2) : a.$2.compareTo(b.$2));
    return ranked;
  }

  @override
  Widget build(BuildContext context) {
    final ranked = _ranked();
    final top = ranked.fold<int>(1, (m, e) => math.max(m, e.$2));
    final average = ranked.isEmpty
        ? 0
        : (ranked.fold<int>(0, (s, e) => s + e.$2) / ranked.length).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(tr('Most Visited Airports')),
        StatsChoices<String>(
          options: [for (final p in _periods) (p, tr(p))],
          selected: _period,
          onSelected: (value) {
            if (value == 'Custom') {
              _pickRange();
            } else {
              setState(() => _period = value);
            }
          },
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
                  options: [(true, tr('High')), (false, tr('Low'))],
                  selected: _high,
                  onSelected: (value) => setState(() => _high = value),
                ),
              ),
              if (ranked.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(tr('No valid airport records available.')),
                )
              else ...[
                SizedBox(
                  height: math.min(ranked.length * 38.0, 304.0),
                  child: Scrollbar(
                    controller: _scroll,
                    child: ListView.builder(
                      controller: _scroll,
                      padding: EdgeInsets.zero,
                      itemExtent: 38,
                      itemCount: ranked.length,
                      itemBuilder: (context, index) {
                        final (airport, uses) = ranked[index];
                        final rank = _high ? index + 1 : ranked.length - index;
                        return Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text(
                                '$rank',
                                maxLines: 1,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: statsGrey,
                                ),
                              ),
                            ),
                            Text(
                              flagOf(airport.country),
                              style: const TextStyle(fontSize: 20),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 44,
                              child: Text(
                                airport.iataCode,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: math.max(.04, uses / top),
                                child: Container(
                                  height: 8,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF42A5F5), airportNavy],
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 40,
                              child: Text(
                                '$uses',
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    tr('Average Uses: $average'),
                    style: const TextStyle(fontSize: 11, color: statsGrey),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Trend extends StatelessWidget {
  const _Trend({required this.airports, required this.countries});

  final AirportProvider airports;
  final CountryProvider countries;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final first = now.year - 9;
    final continents = {
      for (final c in countries.allCountries)
        c.isoA2.toUpperCase(): c.continent,
    };
    final byCode = {for (final a in airports.allAirports) a.iataCode: a};
    final total = List.filled(10, 0);
    final lines = {
      for (final name in _continentColors.keys) name: List.filled(10, 0),
    };
    for (final iata in airports.visitedAirports) {
      final line = lines[continents[byCode[iata]?.country.toUpperCase()]];
      for (final entry in airports.getVisitEntries(iata)) {
        final d = entry.date;
        if (d == null || d.isAfter(endOfToday)) continue;
        final year = d.year;
        if (year < first || year > first + 9) continue;
        if (line != null) line[year - first]++;
        total[year - first]++;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsHeading(tr('Yearly Trend (10 Years)')),
        WhiteCard(
          child: total.every((v) => v == 0)
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text(tr('No data in the last 10 years.')),
                  ),
                )
              : TenYearChart(
                  firstYear: first,
                  series: [
                    ('Total', airportBlue, total),
                    for (final entry in lines.entries)
                      if (entry.value.any((v) => v > 0))
                        (entry.key, _continentColors[entry.key]!, entry.value),
                  ],
                ),
        ),
      ],
    );
  }
}
