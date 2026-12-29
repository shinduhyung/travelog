// lib/screens/airlines_list_screen.dart

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/screens/airline_detail_screen.dart';
import 'package:jidoapp/screens/airline_stats_screen.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/screens/login_prompt_screen.dart';
import 'package:jidoapp/widgets/flight_design/airline_banner.dart';
import 'package:jidoapp/widgets/flight_design/airport_stats_parts.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart' show FlownFlights;
import 'package:provider/provider.dart';

enum SortOption {
  alphabetical,
  byCounts,
  lastFlightDate,
  byRatings,
  favorites,
}

enum AllianceFilter { all, star, skyteam, oneworld, other }

const _green = Color(0xFF2E7D32);

class AirlinesListScreen extends StatefulWidget {
  const AirlinesListScreen({super.key});

  @override
  State<AirlinesListScreen> createState() => _AirlinesListScreenState();
}

class _AirlinesListScreenState extends State<AirlinesListScreen> {
  final TextEditingController _search = TextEditingController();
  SortOption _sort = SortOption.byCounts;
  AllianceFilter _alliance = AllianceFilter.all;
  bool _flownOnly = false;

  /// The airlines whose country we know (the world top 100).
  List<({String name, String code, String country})> _ranked = const [];

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _loadCountries();
  }

  Future<void> _loadCountries() async {
    final raw = await rootBundle.loadString('assets/top_airlines.json');
    final records = jsonDecode(raw)['tables'][0]['records'] as List;
    if (!mounted) return;
    setState(() {
      _ranked = [
        for (final record in records)
          (
            name: record['dimensions']['name'] as String,
            code: record['values']['code'] as String,
            country: record['dimensions']['country_code'] as String,
          ),
      ];
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openStatistics() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (auth.user == null) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const LoginPromptScreen(),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AirlineStatsScreen()),
    );
  }

  List<Airline> _visible(List<Airline> airlines) {
    final query = _search.text.toLowerCase();
    final list = airlines.where((airline) {
      final alliance = allianceOf(airline);
      final matchesAlliance = switch (_alliance) {
        AllianceFilter.all => true,
        AllianceFilter.star => alliance == 'Star Alliance',
        AllianceFilter.skyteam => alliance == 'SkyTeam',
        AllianceFilter.oneworld => alliance == 'OneWorld',
        AllianceFilter.other => alliance == null,
      };
      return matchesAlliance &&
          (query.isEmpty ||
              airline.name.toLowerCase().contains(query) ||
              airline.code.toLowerCase().contains(query)) &&
          (!_flownOnly || airline.flownTimes > 0) &&
          (_sort != SortOption.favorites || airline.isFavorite);
    }).toList();
    switch (_sort) {
      case SortOption.alphabetical:
      case SortOption.favorites:
        list.sort((a, b) => a.name.compareTo(b.name));
      case SortOption.byCounts:
        list.sort((a, b) => b.flownTimes.compareTo(a.flownTimes));
      case SortOption.byRatings:
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case SortOption.lastFlightDate:
        DateTime? date(Airline airline) => airline.logs.isEmpty
            ? null
            : DateTime.tryParse(airline.lastFlightDate);
        list.sort((a, b) {
          final first = date(a);
          final second = date(b);
          if (first == null) return second == null ? 0 : 1;
          if (second == null) return -1;
          return second.compareTo(first);
        });
    }
    return list;
  }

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
          tr('Airlines'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              key: const ValueKey('airline-statistics'),
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _openStatistics,
              child: Text(tr('Statistics')),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: tr('Search airlines'),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                prefixIcon: const Icon(Icons.search, color: statsGrey),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, color: statsGrey),
                        onPressed: _search.clear,
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          _chips([
            for (final (option, label) in [
              (SortOption.byCounts, 'Most Flown'),
              (SortOption.alphabetical, 'A-Z'),
              (SortOption.lastFlightDate, 'Recent'),
              (SortOption.byRatings, 'Top Rated'),
              (SortOption.favorites, 'Favorites'),
            ])
              _chip(
                'sort-${option.name}',
                tr(label),
                _sort == option,
                () => setState(() => _sort = option),
              ),
            _chip(
              'flown-only',
              tr('Flown Only'),
              _flownOnly,
              () => setState(() => _flownOnly = !_flownOnly),
            ),
          ]),
          _chips([
            for (final (filter, label) in [
              (AllianceFilter.all, 'ALL'),
              (AllianceFilter.star, '★ STAR'),
              (AllianceFilter.skyteam, '☁ SKYTEAM'),
              (AllianceFilter.oneworld, '🌍 ONEWORLD'),
              (AllianceFilter.other, '✈ OTHER'),
            ])
              _chip(
                'alliance-${filter.name}',
                tr(label),
                _alliance == filter,
                () => setState(() => _alliance = filter),
                color: statsInk,
              ),
          ]),
          Expanded(
            child: Consumer<AirlineProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(color: _green),
                  );
                }
                final list = _visible(provider.airlines);
                if (list.isEmpty) return _empty();
                final ranking = RankedAirlines(provider.airlines);
                final countries = {
                  for (final r in _ranked)
                    ?ranking.find(r.name, r.code)?.name: r.country,
                };
                return ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    6,
                    16,
                    16 + MediaQuery.of(context).padding.bottom,
                  ),
                  itemCount: list.length,
                  itemBuilder: (context, index) =>
                      _row(list[index], provider, countries),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _chips(List<Widget> children) => SizedBox(
    height: 40,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: children),
    ),
  );

  Widget _chip(
    String id,
    String label,
    bool selected,
    VoidCallback onTap, {
    Color color = _green,
  }) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ChoiceChip(
      key: ValueKey(id),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selectedColor: color,
      backgroundColor: Colors.white,
      shape: const StadiumBorder(),
      side: BorderSide(color: selected ? color : const Color(0xFFDDE0E8)),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: selected ? Colors.white : statsInk,
      ),
      onSelected: (_) => onTap(),
    ),
  );

  Widget _empty() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.flight_takeoff, size: 56, color: Colors.grey[400]),
          const SizedBox(height: 12),
          Text(
            tr('No airlines found'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            tr('Try adjusting your filters'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: statsGrey),
          ),
        ],
      ),
    ),
  );

  Widget _row(
    Airline airline,
    AirlineProvider provider,
    Map<String, String> countries,
  ) {
    final country = countries[airline.name];
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: ValueKey('airline-${airline.code3}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AirlineDetailScreen(airlineName: airline.name),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  height: 36,
                  child: Image.asset(
                    airlineBannerPath(airline),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.flight, color: Color(0xFFCBD3E1)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        country == null
                            ? airline.name
                            : '${flagOf(country)} ${airline.name}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: statsInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          text: '${airline.code} · ',
                          children: [
                            airline.rating > 0
                                ? TextSpan(
                                    text:
                                        '★ ${airline.rating.toStringAsFixed(1)}',
                                    style: const TextStyle(
                                      color: Color(0xFFC98A00),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  )
                                : TextSpan(text: tr('No Rating')),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: statsGrey),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: ValueKey('favorite-${airline.code3}'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => provider.toggleFavoriteStatus(airline.name),
                  icon: Icon(
                    airline.isFavorite ? Icons.favorite : Icons.favorite_border,
                    size: 20,
                    color: airline.isFavorite
                        ? const Color(0xFFE5487F)
                        : const Color(0xFFD5D9E2),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: airline.flownTimes == 0
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${airline.flownTimes}',
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  color: statsInk,
                                ),
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                tr('flights'),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: statsGrey,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
