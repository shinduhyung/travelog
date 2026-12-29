// lib/screens/unesco_sites_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';
import 'package:provider/provider.dart';
import 'dart:ui'; // BackdropFilter, ImageFilter 사용을 위해 추가
import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/widgets/unesco_temple_art.dart';
import 'package:jidoapp/widgets/unesco_dossier_sheet.dart';

const Color _accent = Color(0xFFEF7D12);
const Color _accentDeep = Color(0xFFC85A08);
const Color _accentSoft = Color(0xFFFFF1E1);
const Color _ink = Color(0xFF1C1A17);
const Color _muted = Color(0xFF8B857C);
const Color _line = Color(0xFFEFE9E1);

enum LogSortOption { newest, oldest }
enum LogGroupOption { year, country }

class UnescoSitesScreen extends StatefulWidget {
  const UnescoSitesScreen({super.key});

  @override
  State<UnescoSitesScreen> createState() => _UnescoSitesScreenState();
}

class _UnescoSitesScreenState extends State<UnescoSitesScreen> {
  final TextEditingController _searchController = TextEditingController();

  // Filter States
  String? _typeFilter; // null shows every type
  bool _visitedOnly = false;
  bool _wishlistOnly = false;
  RegionFilter _region = const RegionFilter();

  RegionPlace _placeOf(UnescoSite site, CountryProvider countries) => (
        countries: [
          for (final iso in site.countriesIsoA3) ?countries.countriesByIso[iso],
        ],
        city: site.city,
      );

  // Visit Log States
  bool _isLogExpanded = false;
  LogSortOption _logSortOption = LogSortOption.newest;
  LogGroupOption _logGroupOption = LogGroupOption.country; // Default 변경됨

  // Only one country is open at a time.
  String? _expandedCountry;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() => _expandedCountry = null);
  }

  // --- Theme Helpers ---

  Color _getTypeColor(String type) {
    switch (type) {
      case 'Natural': return const Color(0xFF2E7D32);
      case 'Mixed': return const Color(0xFF00798C);
      case 'Cultural': default: return _accent;
    }
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'Natural': return Icons.landscape;
      case 'Mixed': return Icons.auto_awesome;
      case 'Cultural': default: return Icons.account_balance;
    }
  }

  // --- Filtering and Grouping ---

  Map<String, List<UnescoSite>> _groupByCountry(
      UnescoProvider provider, CountryProvider countryProvider) {
    final query = _searchController.text.trim().toLowerCase();
    final names = countryProvider.isoToCountryNameMap;

    final filtered = provider.allSites.where((item) {
      if (query.isNotEmpty) {
        final matches = item.name.toLowerCase().contains(query) ||
            item.displayName.toLowerCase().contains(query) ||
            item.city.toLowerCase().contains(query) ||
            item.locations.any((loc) => loc.name.toLowerCase().contains(query)) ||
            item.countriesIsoA3.any((iso) =>
                (names[iso]?.toLowerCase().contains(query) ?? false) ||
                iso.toLowerCase().contains(query));
        if (!matches) return false;
      }
      if (!_region.isEmpty && !_region.matches(_placeOf(item, countryProvider))) return false;
      if (_visitedOnly && !_isAnyVisited(provider, item)) return false;
      if (_wishlistOnly && !provider.wishlistedSites.contains(item.name)) return false;
      return _typeFilter == null || item.type == _typeFilter;
    }).toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));

    final grouped = <String, List<UnescoSite>>{};
    for (final item in filtered) {
      // A shared site is listed under each of its countries, as the statistics
      // count it, or only under those being filtered for.
      final isos = _region.country != null
          ? [_region.country!]
          : [
              for (final iso in item.countriesIsoA3)
                if (_region.continent == null ||
                    countryProvider.countriesByIso[iso]?.continent == _region.continent)
                  iso,
            ];
      if (isos.isEmpty) isos.add('Other');
      for (final iso in isos) {
        grouped.putIfAbsent(names[iso] ?? iso, () => []).add(item);
      }
    }
    return {for (final key in grouped.keys.toList()..sort()) key: grouped[key]!};
  }

  bool _isAnyVisited(UnescoProvider provider, UnescoSite item) =>
      provider.visitedSites.contains(item.name) ||
      provider.getVisitedSubLocationCount(item.name) > 0;


  void _navigateToDetailsModal(BuildContext context, UnescoSite selectedSite) {
    _showUnescoSiteDetailsModal(context, selectedSite);
  }

  void _showUnescoSiteDetailsModal(BuildContext context, UnescoSite site) {
    showUnescoDossier(context, site).then((_) {
      if (mounted) setState(() {});
    });
  }

  // --- UI Build Methods ---

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final countryProvider = context.read<CountryProvider>();

    return Consumer<UnescoProvider>(
      builder: (context, provider, child) {
        final isLoading = provider.isLoading;
        final groupedItems = _groupByCountry(provider, countryProvider);

        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : (provider.allSites.isEmpty
                ?  Center(child: Text(tr('No UNESCO Sites Loaded')))
                : _buildBody(context, provider, groupedItems)),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, UnescoProvider provider,
      Map<String, List<UnescoSite>> groupedItems) {
    final visitedCount = provider.allSites
        .where((item) => provider.visitedSites.contains(item.name))
        .length;

    // Country headers and the open country's sites, flattened so rows build lazily.
    final entries = <Object>[];
    for (final group in groupedItems.entries) {
      entries.add(group);
      if (_expandedCountry == group.key) entries.addAll(group.value);
    }

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, visitedCount, provider.allSites.length),
                const SizedBox(height: 12),
                if (provider.allSites.any((site) => site.visitDates.any(
                    (visit) => visit.year != null && visit.year != -9999))) ...[
                  _buildLogCard(context, provider),
                  const SizedBox(height: 10),
                ],
                Row(children: [
                  Expanded(child: _buildSearchField()),
                  const SizedBox(width: 8),
                  Builder(builder: (context) {
                    final countries = context.read<CountryProvider>();
                    return RegionFilterButton(
                      filter: _region,
                      accent: _accentDeep,
                      places: () => provider.allSites
                          .map((site) => _placeOf(site, countries)),
                      onChanged: (value) => setState(() {
                        _region = value;
                        // One country left: show its sites straight away.
                        _expandedCountry =
                            countries.isoToCountryNameMap[value.country];
                      }),
                    );
                  }),
                ]),
                const SizedBox(height: 10),
                _buildTypeFilters(),
                const SizedBox(height: 4),
                _buildSwitches(),
              ],
            ),
          ),
        ),
        if (entries.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Text(tr('No sites match these filters'),
                  textAlign: TextAlign.center, style: const TextStyle(color: _muted)),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final entry = entries[index];
                if (entry is UnescoSite) {
                  return _buildSiteRow(context, provider, entry);
                }
                final group = entry as MapEntry<String, List<UnescoSite>>;
                return _buildCountryRow(context, provider, group.key, group.value);
              },
              childCount: entries.length,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, int visitedCount, int totalCount) {
    // A two-word title stacks beside the arch, one word per line.
    final words = tr('World Heritage').split(' ');
    final title = words.join(words.length == 2 ? '\n' : ' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: const Color(0xFFF3F1EE),
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.chevron_left, color: _ink),
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('UNESCO'),
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 4,
                          color: _accentDeep)),
                  const SizedBox(height: 4),
                  LayoutBuilder(builder: (context, constraints) {
                    const style = TextStyle(
                        fontSize: 34,
                        height: 1.04,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                        color: _ink);
                    // Shrink so that the longest word never breaks in two.
                    final painter = TextPainter(
                      text: TextSpan(
                          text: title.split(RegExp(r'\s')).join('\n'),
                          style: DefaultTextStyle.of(context).style.merge(style)),
                      textDirection: Directionality.of(context),
                      textScaler: MediaQuery.textScalerOf(context),
                    )..layout();
                    final fit = painter.width > constraints.maxWidth
                        ? constraints.maxWidth / painter.width
                        : 1.0;
                    painter.dispose();
                    return Text(title, style: style.copyWith(fontSize: 34 * fit));
                  }),
                  const SizedBox(height: 6),
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: '$visitedCount',
                        style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: _accent)),
                    TextSpan(
                        text: ' / $totalCount',
                        style: const TextStyle(fontSize: 14, color: _muted)),
                  ])),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const UnescoTempleArch(),
          ],
        ),
      ],
    );
  }

  Widget _buildLogCard(BuildContext context, UnescoProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: _line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _isLogExpanded = !_isLogExpanded),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.history_edu, size: 18, color: _accentDeep),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(tr('Visit Log'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                  Icon(_isLogExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 18, color: _muted),
                ],
              ),
            ),
          ),
        ),
        if (_isLogExpanded) ...[
          const SizedBox(height: 10),
          _buildVisitLogSection(context, provider, _accent),
        ],
      ],
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: tr('Search sites or countries...'),
        hintStyle: const TextStyle(color: _muted, fontSize: 14),
        prefixIcon: const Icon(Icons.search, color: _muted, size: 20),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: _muted, size: 18),
                onPressed: () => _searchController.clear())
            : null,
        filled: true,
        fillColor: const Color(0xFFF3F1EE),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildTypeFilters() {
    Widget chip(String label, String? type) {
      final selected = _typeFilter == type;
      final color = type == null ? _ink : _getTypeColor(type);
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(tr(label)),
          selected: selected,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? Colors.white : color),
          selectedColor: color,
          backgroundColor: Colors.white,
          shape: StadiumBorder(
              side: BorderSide(
                  color: selected ? color : color.withValues(alpha: 0.35))),
          onSelected: (_) => setState(() {
            _typeFilter = type;
            _expandedCountry = null;
          }),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        chip('All', null),
        chip('Cultural', 'Cultural'),
        chip('Natural', 'Natural'),
        chip('Mixed', 'Mixed'),
      ]),
    );
  }

  /// What to show, apart from the site type above.
  Widget _buildSwitches() {
    Widget toggle(IconData icon, String label, bool value, ValueChanged<bool> onChanged) {
      return Expanded(
        child: MergeSemantics(
          child: InkWell(
            onTap: () => onChanged(!value),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                Icon(icon,
                    size: 18,
                    color: !value ? _muted : icon == Icons.favorite ? Colors.red : _ink),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(tr(label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: value ? _ink : _muted)),
                ),
                SizedBox(
                  width: 42,
                  child: FittedBox(child: Switch(value: value, activeTrackColor: _ink, onChanged: onChanged)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    void set(VoidCallback change) => setState(() {
          change();
          _expandedCountry = null;
        });

    return Row(
      children: [
        toggle(Icons.check_circle_outline_rounded, 'Visited', _visitedOnly, (v) => set(() => _visitedOnly = v)),
        const SizedBox(width: 12),
        toggle(_wishlistOnly ? Icons.favorite : Icons.favorite_border, 'Wishlist', _wishlistOnly, (v) => set(() => _wishlistOnly = v)),
      ],
    );
  }

  Widget _buildCountryRow(BuildContext context, UnescoProvider provider,
      String country, List<UnescoSite> sites) {
    final isOpen = _expandedCountry == country;
    final visited = sites.where((item) => _isAnyVisited(provider, item)).length;
    final isoA2 = context
        .read<CountryProvider>()
        .allCountries
        .firstWhereOrNull((c) => c.name == country)
        ?.isoA2;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: isOpen ? 4 : 0),
      child: Material(
        color: isOpen ? _accentSoft : Colors.white,
        borderRadius: BorderRadius.circular(isOpen ? 14 : 0),
        child: InkWell(
          onTap: () => setState(
              () => _expandedCountry = isOpen ? null : country),
          borderRadius: BorderRadius.circular(isOpen ? 14 : 0),
          child: Container(
            padding: EdgeInsets.symmetric(
                horizontal: isOpen ? 12 : 4, vertical: 14),
            decoration: isOpen
                ? null
                : const BoxDecoration(
                    border: Border(bottom: BorderSide(color: _line))),
            child: Row(
              children: [
                if (isoA2 != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                        width: 30,
                        height: 21,
                        child: CountryFlag.fromCountryCode(isoA2)),
                  )
                else
                  const SizedBox(
                      width: 30, child: Icon(Icons.public, color: _muted)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(tr(country),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 8),
                Text('$visited/${sites.length}',
                    style: const TextStyle(fontSize: 12, color: _muted)),
                if (!isOpen) ...[
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 44,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                          value: visited / sites.length,
                          minHeight: 4,
                          color: _accent,
                          backgroundColor: _line),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right,
                      size: 20, color: Color(0xFFB4ADA3)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVisitLogSection(BuildContext context, UnescoProvider provider, Color themeColor) {
    if (provider.visitedSites.isEmpty) return const SizedBox.shrink();

    List<_VisitLogItem> logs = [];
    for (var site in provider.allSites) {
      int totalVisits = site.visitDates.length;
      for (int i = 0; i < totalVisits; i++) {
        final visit = site.visitDates[i];
        if (visit.year != null && visit.year != -9999) {
          logs.add(_VisitLogItem(site: site, visit: visit, nthVisit: totalVisits - i));
        }
      }
    }
    if (logs.isEmpty) return const SizedBox.shrink();

    logs.sort((a, b) {
      final dateA = DateTime(a.visit.year ?? 0, a.visit.month ?? 1, a.visit.day ?? 1);
      final dateB = DateTime(b.visit.year ?? 0, b.visit.month ?? 1, b.visit.day ?? 1);
      return dateB.compareTo(dateA);
    });

    Map<String, List<_VisitLogItem>> groupedLogs = {};
    if (_logGroupOption == LogGroupOption.year) {
      for (var log in logs) {
        groupedLogs.putIfAbsent(log.visit.year.toString(), () => []).add(log);
      }
    } else if (_logGroupOption == LogGroupOption.country) {
      final countryProvider = context.read<CountryProvider>();
      for (var log in logs) {
        final iso = log.site.countriesIsoA3.isNotEmpty ? log.site.countriesIsoA3.first : 'Other';
        final name = countryProvider.isoToCountryNameMap[iso] ?? iso;
        groupedLogs.putIfAbsent(name, () => []).add(log);
      }
    }

    final sortedLogKeys = groupedLogs.keys.toList();
    if (_logGroupOption == LogGroupOption.year) {
      sortedLogKeys.sort((a, b) => b.compareTo(a));
    } else {
      sortedLogKeys.sort();
    }

    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: DropdownButtonHideUnderline(
            child: DropdownButton<LogGroupOption>(
              borderRadius: BorderRadius.circular(16),
              value: _logGroupOption,
              isDense: true,
              icon: Icon(Icons.keyboard_arrow_down, size: 18, color: themeColor),
              style: TextStyle(color: Colors.grey[800], fontSize: 13, fontWeight: FontWeight.w600),
              onChanged: (LogGroupOption? newValue) {
                if (newValue != null) setState(() => _logGroupOption = newValue);
              },
              items: [
                DropdownMenuItem(value: LogGroupOption.year, child: Text(tr('By Year'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: LogGroupOption.country, child: Text(tr('By Country'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
        ),
        if (_isLogExpanded) ...[
          const SizedBox(height: 8),
          if (_logGroupOption == LogGroupOption.country)
            ...sortedLogKeys.map((key) => _buildCountryLogGroup(context, key, groupedLogs[key]!)).toList()
          else
            Container(
              constraints: const BoxConstraints(maxHeight: 400),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
              child: ListView.builder(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                itemCount: sortedLogKeys.length,
                itemBuilder: (ctx, index) {
                  final key = sortedLogKeys[index];
                  final items = groupedLogs[key]!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(tr(key), style: TextStyle(fontWeight: FontWeight.bold, color: themeColor)),
                      ),
                      ...items.map((log) => _buildLogItem(log, themeColor)).toList(),
                      if (index < sortedLogKeys.length - 1) const Divider(height: 1),
                    ],
                  );
                },
              ),
            ),
        ]
      ],
    );
  }

  Widget _buildCountryLogGroup(BuildContext context, String countryName, List<_VisitLogItem> items) {
    final countryProvider = context.read<CountryProvider>();
    Color themeColor = Colors.blueGrey;
    String? isoA2;

    try {
      final country = countryProvider.allCountries.firstWhere((c) => c.name == countryName);
      if (country.themeColor != null) themeColor = country.themeColor!;
      isoA2 = country.isoA2;
    } catch(e) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: themeColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: themeColor.withOpacity(0.2), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: themeColor.withOpacity(0.1),
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: themeColor, borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isoA2 != null) ...[
                            SizedBox(width: 16, height: 12, child: CountryFlag.fromCountryCode(isoA2)),
                            const SizedBox(width: 6),
                          ],
                          Flexible(child: Text(tr(countryName), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white))),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(tr("${items.length} visits"), style: TextStyle(color: themeColor, fontWeight: FontWeight.bold, fontSize: 12)),
              ],
            ),
          ),
          ...items.map((log) => _buildLogItem(log, themeColor)).toList(),
        ],
      ),
    );
  }

  Widget _buildLogItem(_VisitLogItem item, Color themeColor) {
    String dateStr = "${item.visit.year}";
    if (item.visit.month != null && item.visit.month != -9999) {
      dateStr += "-${item.visit.month.toString().padLeft(2, '0')}";
      if (item.visit.day != null && item.visit.day != -9999) {
        dateStr += "-${item.visit.day.toString().padLeft(2, '0')}";
      }
    }
    String ordinal = "th";
    if (item.nthVisit % 10 == 1 && item.nthVisit != 11) ordinal = "st";
    else if (item.nthVisit % 10 == 2 && item.nthVisit != 12) ordinal = "nd";
    else if (item.nthVisit % 10 == 3 && item.nthVisit != 13) ordinal = "rd";

    Color typeColor = _getTypeColor(item.site.type);

    // Its own Material so that taps ripple above the tinted group box.
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        leading: Container(
          width: 10, height: 10,
          margin: const EdgeInsets.only(left: 4, right: 4),
          decoration: BoxDecoration(color: typeColor, shape: BoxShape.circle),
        ),
        title: Text(item.site.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Row(
          children: [
            Text(tr(dateStr), style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 8),
            Container(width: 1, height: 10, color: Colors.grey),
            const SizedBox(width: 8),
            Flexible(child: Text(tr("${item.nthVisit}$ordinal visit"), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.blueGrey))),
          ],
        ),
        trailing: item.site.rating != null && item.site.rating! > 0
            ? Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.star, size: 14, color: Colors.amber), Text(tr(item.site.rating!.toStringAsFixed(1)), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))])
            : null,
        onTap: () => _navigateToDetailsModal(context, item.site),
      ),
    );
  }

  Future<void> _handleSiteToggle(BuildContext context, UnescoSite item, bool isVisited, UnescoProvider provider) async {
    if (isVisited) {
      if (item.visitDates.isNotEmpty) {
        final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title:  Text(tr('Confirm Removal')), content: Text(tr('Are you sure you want to remove all visit records for ${item.displayName}?', entities: [item.displayName])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child:  Text(tr('Cancel'))), TextButton(onPressed: () => Navigator.pop(context, true), child:  Text(tr('Yes, Remove'), style: TextStyle(color: Colors.red)))]));
        if (confirm == true) provider.toggleVisitedStatus(item.name);
      } else {
        provider.toggleVisitedStatus(item.name);
      }
    } else {
      provider.toggleVisitedStatus(item.name);
    }
  }

  Widget _buildSiteRow(
      BuildContext context, UnescoProvider provider, UnescoSite item) {
    final isVisited = provider.visitedSites.contains(item.name);
    final isPartly =
        !isVisited && provider.getVisitedSubLocationCount(item.name) > 0;
    final isWishlisted = provider.wishlistedSites.contains(item.name);
    final names = context.read<CountryProvider>().isoToCountryNameMap;
    final iso = item.countriesIsoA3.isNotEmpty ? item.countriesIsoA3.first : '';
    final subtitle = [
      if (names[iso] != null) tr(names[iso]!),
      if (item.inscription != null) item.inscription!,
    ].join(' · ');
    final typeColor = _getTypeColor(item.type);

    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => _navigateToDetailsModal(context, item),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _line))),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: UnescoArt(item,
                    size: 50,
                    fallback: ColoredBox(
                      color: typeColor.withOpacity(0.14),
                      child: Icon(_getTypeIcon(item.type),
                          color: typeColor, size: 22),
                    )),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.2,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                              color: typeColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12, color: _muted)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                    isWishlisted ? Icons.favorite : Icons.favorite_border,
                    size: 20,
                    color: isWishlisted ? Colors.red : const Color(0xFFCFC7BC)),
                onPressed: () => provider.toggleWishlistStatus(item.name),
              ),
              Semantics(
                checked: isVisited,
                label: tr('Visited'),
                child: InkResponse(
                  radius: 22,
                  onTap: () =>
                      _handleSiteToggle(context, item, isVisited, provider),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isVisited ? _accent : Colors.white,
                        border: Border.all(
                            width: 2,
                            color: isVisited || isPartly
                                ? _accent
                                : const Color(0xFFCFC7BC)),
                      ),
                      child: isVisited
                          ? const Icon(Icons.check,
                              size: 16, color: Colors.white)
                          : null,
                    ),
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

class _VisitLogItem {
  final UnescoSite site;
  final VisitDate visit;
  final int nthVisit;
  _VisitLogItem({required this.site, required this.visit, required this.nthVisit});
}

class DiagonalClipper extends CustomClipper<Path> {
  const DiagonalClipper();
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(size.width, 0.0);
    path.lineTo(size.width, size.height);
    path.lineTo(0.0, size.height);
    path.close();
    return path;
  }
  @override bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
