// lib/screens/city_economy_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/screens/cities_screen.dart';
import 'package:jidoapp/widgets/city_rank_widgets.dart';

void _showCityModal(BuildContext context, City city) {
  final provider = Provider.of<CityProvider>(context, listen: false);
  final fullCity = provider.allCities.firstWhere(
        (c) => c.name == city.name && c.countryIsoA2.isNotEmpty,
    orElse: () => city,
  );
  showExternalCityDetailsModal(context, fullCity);
}

class RankingInfo {
  final String title;
  final IconData icon;
  final Color themeColor;
  final String metricKey;
  final num Function(dynamic) valueAccessor;
  final String unit;

  const RankingInfo({
    required this.title,
    required this.icon,
    required this.themeColor,
    required this.metricKey,
    required this.valueAccessor,
    this.unit = '',
  });
}

class CityEconomyScreen extends StatefulWidget {
  const CityEconomyScreen({super.key});

  static final Map<String, Color> continentColors = {
    'Asia': Colors.pink.shade400,
    'Europe': Colors.amber.shade600,
    'Africa': Colors.brown.shade400,
    'North America': Colors.blue.shade400,
    'South America': Colors.green.shade500,
    'Oceania': Colors.purple.shade400,
  };

  @override
  State<CityEconomyScreen> createState() => _CityEconomyScreenState();
}

class _CityEconomyScreenState extends State<CityEconomyScreen> {
  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Scaffold(
      body: Consumer<CityProvider>(
        builder: (context, cityProvider, child) {
          if (cityProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CombinedRankingCard(cityProvider: cityProvider),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EcoOpt {
  final String title;
  final int ranking; // index into _rankings
  final int sub; // GDP: 0 nominal / 1 PPP, Wealth: 0 millionaires / 1 billionaires
  const _EcoOpt(this.title, this.ranking, this.sub);
}

const List<_EcoOpt> _ecoOpts = [
  _EcoOpt('GDP (Nominal)', 0, 0),
  _EcoOpt('GDP (PPP)', 0, 1),
  _EcoOpt('Millionaires', 1, 0),
  _EcoOpt('Billionaires', 1, 1),
  _EcoOpt('Financial', 2, 0),
];

class _CombinedRankingCard extends StatefulWidget {
  final CityProvider cityProvider;

  const _CombinedRankingCard({required this.cityProvider});

  @override
  State<_CombinedRankingCard> createState() => _CombinedRankingCardState();
}

class _CombinedRankingCardState extends State<_CombinedRankingCard> {
  late final List<RankingInfo> _rankings;
  late RankingInfo _selectedRanking;

  int _gdpTypeSegment = 0;
  int _wealthTypeSegment = 0;

  String _selectedContinent = 'World';
  List<dynamic> _rankedList = [];

  final List<String> _continents = [
    'World',
    'Asia',
    'Europe',
    'Africa',
    'North America',
    'South America',
    'Oceania'
  ];

  @override
  void initState() {
    super.initState();
    _rankings = [
      RankingInfo(
          title: 'GDP Ranking',
          icon: Icons.monetization_on,
          themeColor: Colors.teal,
          metricKey: 'gdp',
          valueAccessor: (c) => c.gdpNominal,
          unit: '\$'),
      RankingInfo(
          title: 'Wealthiest',
          icon: Icons.diamond,
          themeColor: Colors.blue,
          metricKey: 'wealth',
          valueAccessor: (c) => c.millionaires),
      RankingInfo(
          title: 'Financial',
          icon: Icons.account_balance,
          themeColor: Colors.purple,
          metricKey: 'financial_index',
          valueAccessor: (c) => int.parse(c['financial_index']),
          unit: ''),
    ];
    _selectedRanking = _rankings.first;
    _prepareList();
  }

  void _prepareList() {
    dynamic listToRank;

    switch (_selectedRanking.metricKey) {
      case 'gdp':
        listToRank = widget.cityProvider.allCities
            .where((c) => c.gdpNominal != 0.0)
            .toList();
        if (_selectedContinent != 'World') {
          listToRank = (listToRank as List<City>)
              .where((c) => c.continent == _selectedContinent)
              .toList();
        }
        (listToRank as List<City>).sort((a, b) =>
            (_gdpTypeSegment == 0 ? b.gdpNominal : b.gdpPpp)
                .compareTo(_gdpTypeSegment == 0 ? a.gdpNominal : a.gdpPpp));
        break;
      case 'wealth':
        listToRank = widget.cityProvider.millionaireCities;
        if (_selectedContinent != 'World') {
          listToRank = (listToRank as List<City>)
              .where((c) => c.continent == _selectedContinent)
              .toList();
        }
        (listToRank as List<City>).sort((a, b) =>
            (_wealthTypeSegment == 0 ? b.millionaires : b.billionaires)
                .compareTo(_wealthTypeSegment == 0 ? a.millionaires : a.billionaires));
        break;
      case 'financial_index':
        listToRank = widget.cityProvider.financialIndexRawData;
        if (_selectedContinent != 'World') {
          listToRank = (listToRank as List<Map<String, dynamic>>)
              .where((c) => c['continent'] == _selectedContinent)
              .toList();
        }
        (listToRank as List<Map<String, dynamic>>).sort((a, b) =>
            int.parse(b['financial_index'])
                .compareTo(int.parse(a['financial_index'])));
        break;
      default:
        listToRank = [];
    }

    setState(() {
      _rankedList =
          listToRank.take(_selectedContinent == 'World' ? 100 : 30).toList();
    });
  }

  _EcoOpt get _currentOpt {
    final ri = _rankings.indexOf(_selectedRanking);
    final sub = ri == 0 ? _gdpTypeSegment : (ri == 1 ? _wealthTypeSegment : 0);
    return _ecoOpts.firstWhere((o) => o.ranking == ri && o.sub == sub);
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final compactFormatter = NumberFormat.compact(locale: 'en_US');
    final topValue = _rankedList.isNotEmpty
        ? _selectedRanking.valueAccessor(_rankedList.first)
        : 1;
    final useDefaultColor = widget.cityProvider.useDefaultCityRankingBarColor;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8E8E4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFE8E8E4))),
            ),
            child: Column(
              children: [
                RankMetricDropdown<_EcoOpt>(
                  items: _ecoOpts,
                  value: _currentOpt,
                  label: (o) => o.title,
                  icon: (o) => _rankings[o.ranking].icon,
                  onChanged: (o) => setState(() {
                    _selectedRanking = _rankings[o.ranking];
                    if (o.ranking == 0) _gdpTypeSegment = o.sub;
                    if (o.ranking == 1) _wealthTypeSegment = o.sub;
                    _prepareList();
                  }),
                ),
                // ── 대륙 드롭다운
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F7F5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE8E8E4)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedContinent,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Color(0xFF5C5C5C)),
                        style: const TextStyle(fontSize: 12, color: Color(0xFF141414), fontWeight: FontWeight.w600),
                        items: _continents.map((v) => DropdownMenuItem(value: v, child: Text(tr(v), maxLines: 1, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) { if (v != null) setState(() { _selectedContinent = v; _prepareList(); }); },
                      ),
                    ),
                  ),
                ]),
              ],
            ),
          ),
          SizedBox(
            height: 600,
            child: _rankedList.isEmpty
                ?  Center(child: Text(tr('No data to display.')))
                : ListView.builder(
              padding: const EdgeInsets.all(8.0),
              itemCount: _rankedList.length,
              itemBuilder: (context, index) {
                final item = _rankedList[index];
                final rank = index + 1;

                final String name = item is City ? item.name : item['name'];
                final String continent =
                item is City ? item.continent : item['continent'];

                num value;
                if (_selectedRanking.metricKey == 'gdp') {
                  value = _gdpTypeSegment == 0
                      ? (item as City).gdpNominal
                      : (item as City).gdpPpp;
                } else if (_selectedRanking.metricKey == 'wealth') {
                  value = _wealthTypeSegment == 0
                      ? (item as City).millionaires
                      : (item as City).billionaires;
                } else {
                  value = _selectedRanking.valueAccessor(item);
                }

                final isVisited =
                widget.cityProvider.visitedCities.contains(name);
                final barColor = useDefaultColor
                    ? _selectedRanking.themeColor
                    : (CityEconomyScreen.continentColors[continent] ??
                    _selectedRanking.themeColor);

                final City city = item is City
                    ? item
                    : widget.cityProvider.allCities.firstWhere(
                        (c) => c.name == name,
                        orElse: () => City(
                          name: name,
                          country: (item as Map<String, dynamic>)['country'] ?? '',
                          countryIsoA2: '',
                          continent: continent,
                          population: 0,
                          latitude: 0,
                          longitude: 0,
                        ),
                      );

                return CityRankRow(
                  rank: rank,
                  city: city,
                  valueText: '${_selectedRanking.unit}${compactFormatter.format(value)}',
                  barFraction: topValue == 0 ? 0 : (value / topValue).clamp(0.0, 1.0).toDouble(),
                  visited: isVisited,
                  barColor: barColor,
                  onTap: item is City ? () => _showCityModal(context, item) : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}