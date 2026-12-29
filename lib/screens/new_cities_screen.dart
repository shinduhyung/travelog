import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/widgets/city_detail_modal.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

const _orange = Color(0xFFF08A24);
const _ink = Color(0xFF16213E);
const _muted = Color(0xFF6B7385);

/// Cities added in the December 2026 update (small famous towns such as
/// Hallstatt or Zermatt), as `[name, ISO alpha-2]` pairs.
class NewCities {
  NewCities._();
  static const asset = 'assets/new_cities_2026_12.json';

  static Future<List<(String, String)>> entries() async =>
      (jsonDecode(await rootBundle.loadString(asset)) as List)
          .map((e) => ((e as List)[0] as String, e[1] as String))
          .toList();

  /// The matching cities that the app has loaded.
  static List<City> match(List<(String, String)> entries, List<City> all) {
    final wanted = {for (final (n, iso) in entries) '$n|$iso'};
    // 동명 도시는 앱에서 "Jasper(1)"처럼 번호가 붙으므로 번호를 뗀 이름으로 찾는다.
    final suffix = RegExp(r'\(\d+\)$');
    return all
        .where((c) => wanted.contains('${c.name.replaceFirst(suffix, '')}|${c.countryIsoA2}'))
        .toList();
  }
}

class NewCitiesScreen extends StatefulWidget {
  const NewCitiesScreen({super.key});

  @override
  State<NewCitiesScreen> createState() => _NewCitiesScreenState();
}

class _NewCitiesScreenState extends State<NewCitiesScreen> {
  final _search = TextEditingController();
  List<(String, String)>? _entries;
  RegionFilter _region = const RegionFilter();

  RegionPlace _placeOf(String iso, CountryProvider countries) =>
      (countries: [?countries.countriesByIso[iso]], city: '');

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    NewCities.entries().then((e) {
      if (mounted) setState(() => _entries = e);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final cityProvider = context.watch<CityProvider>();
    final countryProvider = context.watch<CountryProvider>();
    final entries = _entries;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _ink,
        title: Text(
          tr('New cities'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(children: [
              Expanded(child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: tr('Search country or city'),
                hintStyle: const TextStyle(color: _muted, fontSize: 14),
                prefixIcon: const Icon(Icons.search_rounded, color: _muted),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: tr('Clear'),
                        onPressed: _search.clear,
                        icon: const Icon(Icons.close_rounded, color: _muted),
                      ),
                filled: true,
                fillColor: const Color(0xFFF0F2F5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              )),
              const SizedBox(width: 8),
              RegionFilterButton(
                filter: _region,
                accent: _orange,
                showCity: false,
                places: () => (_entries ?? const []).map((e) => _placeOf(e.$2, countryProvider)),
                onChanged: (value) => setState(() => _region = value),
              ),
            ]),
          ),
        ),
      ),
      body: entries == null || cityProvider.allCities.isEmpty
          ? const Center(child: CircularProgressIndicator(color: _orange))
          : _list(entries, cityProvider, countryProvider),
    );
  }

  Widget _list(
    List<(String, String)> entries,
    CityProvider cityProvider,
    CountryProvider countryProvider,
  ) {
    final countries = {
      for (final c in countryProvider.allCountries)
        if (c.isoA2.length == 2) c.isoA2: c,
    };
    String label(String iso) =>
        AppLocale.instance.countryName(countries[iso]?.name ?? iso);
    final query = _search.text.trim().toLowerCase();
    final groups = <String, List<City>>{};
    for (final city in NewCities.match(entries, cityProvider.allCities)) {
      final iso = city.countryIsoA2;
      if (!_region.matches(_placeOf(iso, countryProvider))) continue;
      if (query.isNotEmpty &&
          !cityNameContains(city.name, query) &&
          !AppLocale.instance.matchesCountry(countries[iso]?.name ?? iso, query)) {
        continue;
      }
      groups.putIfAbsent(iso, () => []).add(city);
    }
    if (groups.isEmpty) {
      return Center(
        child: Text(tr('No results found'), style: const TextStyle(color: _muted)),
      );
    }
    final ordered = groups.keys.sorted((a, b) => label(a).compareTo(label(b)));
    bool visited(String iso) =>
        countryProvider.visitedCountries.contains(countries[iso]?.name);
    final mine = ordered.where(visited).toList();
    final others = ordered.whereNot(visited).toList();
    final rows = <Widget Function()>[
      if (mine.isNotEmpty) ...[
        () => _section(tr('Countries you have visited')),
        for (final iso in mine)
          () => _group(label(iso), countries[iso], groups[iso]!, cityProvider),
        if (others.isNotEmpty) () => _section(tr('Other countries')),
      ],
      for (final iso in others)
        () => _group(label(iso), countries[iso], groups[iso]!, cityProvider),
    ];
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 24 + MediaQuery.paddingOf(context).bottom),
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i](),
    );
  }

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _muted),
    ),
  );

  Widget _group(String name, Country? country, List<City> cities, CityProvider provider) =>
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 29,
                      clipBehavior: Clip.antiAlias,
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0x1F000000)),
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: const Color(0xFFE7EAEF),
                      ),
                      child: country == null
                          ? const Icon(Icons.public_rounded, size: 18, color: _muted)
                          : CountryFlag.fromCountryCode(country.isoA2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '+${cities.length}',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _orange),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final city in cities.sortedBy((c) => c.name)) _row(city, provider),
              ],
            ),
          ),
        ),
      );

  Future<void> _toggleVisited(City city, CityProvider provider) async {
    if (!provider.isVisited(city.name)) {
      provider.setVisitedStatus(city.name, true);
      return;
    }
    final recordCount = provider.getCityVisitDetail(city.name)?.visitDateRanges.length ?? 0;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(tr('Confirm Removal')),
        content: Text(tr(
            'Are you sure you want to remove all $recordCount visit records for ${cityLabel(city.name)}?',
            entities: [cityLabel(city.name)])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Cancel'), style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Yes, Remove'),
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirm == true) provider.setVisitedStatus(city.name, false);
  }

  Widget _row(City city, CityProvider provider) {
    final visited = provider.isVisited(city.name);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showCityDetailModal(context, city),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Text(
                cityLabel(city.name),
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _ink),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: tr('Visited'),
          isSelected: visited,
          onPressed: () => _toggleVisited(city, provider),
          icon: Icon(
            visited ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            color: visited ? _orange : const Color(0xFFC3C9D4),
          ),
        ),
      ],
    );
  }
}
