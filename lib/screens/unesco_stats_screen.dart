// lib/screens/unesco_stats_screen.dart

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/widgets/landmark_info_card.dart';
import 'package:jidoapp/widgets/unesco_temple_art.dart';
import 'package:provider/provider.dart';

const Color _accent = Color(0xFFEF7D12);
const Color _accentDeep = Color(0xFFC85A08);
const Color _accentSoft = Color(0xFFFFF1E1);
const Color _ink = Color(0xFF1C1A17);
const Color _muted = Color(0xFF8B857C);
const Color _line = Color(0xFFEFE9E1);
const Color _cream = Color(0xFFF3F1EE);

const List<String> _continents = [
  'Europe',
  'Asia',
  'North America',
  'South America',
  'Africa',
  'Oceania',
];

bool _isVisited(UnescoProvider provider, UnescoSite site) =>
    provider.visitedSites.contains(site.name) ||
    provider.getVisitedSubLocationCount(site.name) > 0;

String _number(int value) => NumberFormat.decimalPattern('en_US').format(value);

class UnescoStatsScreen extends StatefulWidget {
  const UnescoStatsScreen({super.key});

  @override
  State<UnescoStatsScreen> createState() => _UnescoStatsScreenState();
}

class _CountryStat {
  _CountryStat(this.country, this.total, this.visited);
  final Country country;
  final int total;
  final int visited;
  double get ratio => visited / total;
}

enum _CountrySort { percent, count, sites }

class _UnescoStatsScreenState extends State<UnescoStatsScreen> {
  static const int _countryPreview = 4;
  static const int _sitePreview = 3;

  String? _openContinent;
  _CountrySort _sort = _CountrySort.percent;
  bool _visitedOnly = false;
  bool _allCountries = false;
  bool _allSites = false;
  bool? _byRating;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final unesco = context.watch<UnescoProvider>();
    final countries = context.watch<CountryProvider>();

    if (unesco.isLoading || countries.isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator(color: _accent)),
      );
    }

    final sites = unesco.allSites;
    final visited = sites.where((s) => _isVisited(unesco, s)).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            _buildTitle(context),
            const SizedBox(height: 14),
            _buildSummary(visited.length, sites.length),
            ..._buildContinents(context, sites, unesco, countries),
            ..._buildCountries(sites, unesco, countries),
            ..._buildTypes(sites, unesco),
            ..._buildTopSites(context, sites, countries),
          ],
        ),
      ),
    );
  }

  Widget _buildTitle(BuildContext context) {
    return Row(
      children: [
        Material(
          color: _cream,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.chevron_left, color: _ink),
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text('${tr('UNESCO')} ${tr('Stats')}',
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                    color: _ink)),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary(int visited, int total) {
    final ratio = total == 0 ? 0.0 : visited / total;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: _number(visited),
                        style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                            color: _accent)),
                    TextSpan(
                        text: ' / ${_number(total)} ${tr('sites')}',
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _muted)),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              Text('${(ratio * 100).toStringAsFixed(1)}%',
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: _accentDeep)),
            ],
          ),
          const SizedBox(height: 10),
          _Bar(ratio, height: 8),
        ],
      ),
    );
  }

  Widget _heading(String title, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(tr(title),
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                    color: _ink)),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }

  Widget _textToggle(String label, bool active, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(active ? Icons.check_box : Icons.check_box_outline_blank,
                size: 16, color: active ? _accent : _muted),
            const SizedBox(width: 4),
            Text(tr(label),
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _accentDeep)),
          ],
        ),
      ),
    );
  }

  // ── Continents ─────────────────────────────────────────────────────────

  List<Widget> _buildContinents(BuildContext context, List<UnescoSite> sites,
      UnescoProvider unesco, CountryProvider countries) {
    final continentOf = {
      for (final c in countries.allCountries) c.isoA3: c.continent
    };
    final rows = <Widget>[
      _heading('Continents',
          trailing: Text(tr('Details'),
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _accentDeep))),
    ];
    for (final continent in _continents) {
      final here = sites
          .where((s) =>
              s.countriesIsoA3.any((iso) => continentOf[iso] == continent))
          .toList();
      if (here.isEmpty) continue;
      final seen = here.where((s) => _isVisited(unesco, s)).toList();
      final open = _openContinent == continent;
      rows.add(InkWell(
        onTap: () =>
            setState(() => _openContinent = open ? null : continent),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              CustomPaint(
                size: const Size.square(30),
                painter:
                    _ContinentPainter(continent, countries.allCountries),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: _LabelledBar(
                  label: tr(continent),
                  value: '${seen.length} / ${here.length}',
                  ratio: seen.length / here.length,
                ),
              ),
            ],
          ),
        ),
      ));
      if (open) {
        rows.add(Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
              color: _accentSoft, borderRadius: BorderRadius.circular(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (seen.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(tr('No sites visited yet in this continent.'),
                      style: const TextStyle(fontSize: 13, color: _muted)),
                ),
              for (final site in seen.take(3))
                InkWell(
                  onTap: () => _showSiteModal(context, site),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(site.localizedName,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _ink)),
                  ),
                ),
            ],
          ),
        ));
      }
    }
    return rows;
  }

  // ── Countries ──────────────────────────────────────────────────────────

  List<Widget> _buildCountries(List<UnescoSite> sites, UnescoProvider unesco,
      CountryProvider countries) {
    final total = <String, int>{};
    final seen = <String, int>{};
    for (final site in sites) {
      final visited = _isVisited(unesco, site);
      for (final iso in site.countriesIsoA3) {
        total[iso] = (total[iso] ?? 0) + 1;
        if (visited) seen[iso] = (seen[iso] ?? 0) + 1;
      }
    }
    final list = [
      for (final c in countries.allCountries)
        if ((total[c.isoA3] ?? 0) > 0 &&
            (!_visitedOnly || countries.visitedCountries.contains(c.name)))
          _CountryStat(c, total[c.isoA3]!, seen[c.isoA3] ?? 0),
    ];
    list.sort((a, b) {
      final order = switch (_sort) {
        _CountrySort.percent => b.ratio.compareTo(a.ratio),
        _CountrySort.count => b.visited.compareTo(a.visited),
        _CountrySort.sites => b.total.compareTo(a.total),
      };
      if (order != 0) return order;
      // Among equals, the larger collection first.
      final size = b.total.compareTo(a.total);
      return size != 0 ? size : a.country.name.compareTo(b.country.name);
    });
    final maxTotal = list.fold(0, (m, s) => math.max(m, s.total));
    final maxSeen = list.fold(0, (m, s) => math.max(m, s.visited));
    final shown = _allCountries ? list : list.take(_countryPreview).toList();

    Widget chip(String label, _CountrySort sort) {
      final selected = _sort == sort;
      return ChoiceChip(
        label: Text(tr(label)),
        selected: selected,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? Colors.white : _ink),
        selectedColor: _accent,
        backgroundColor: Colors.white,
        shape: StadiumBorder(
            side: BorderSide(
                color: selected ? _accent : const Color(0xFFDDD6CC))),
        onSelected: (_) => setState(() => _sort = sort),
      );
    }

    return [
      _heading('Countries',
          trailing: _textToggle('Visited', _visitedOnly,
              () => setState(() => _visitedOnly = !_visitedOnly))),
      Wrap(spacing: 6, children: [
        chip('By Visit Percentage', _CountrySort.percent),
        chip('By Visit Count', _CountrySort.count),
        chip('By Number of Sites', _CountrySort.sites),
      ]),
      const SizedBox(height: 4),
      if (list.isEmpty) _empty('No data found.'),
      for (final (index, stat) in shown.indexed)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _line))),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${index + 1}',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: index < 3 ? _accentDeep : _muted)),
                ),
              ),
              const SizedBox(width: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                    width: 30,
                    height: 21,
                    child: CountryFlag.fromCountryCode(stat.country.isoA2)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _LabelledBar(
                  label: tr(stat.country.name),
                  value: '${stat.visited}',
                  suffix: '/${stat.total}',
                  ratio: switch (_sort) {
                    _CountrySort.percent => stat.ratio,
                    _CountrySort.count =>
                      maxSeen == 0 ? 0 : stat.visited / maxSeen,
                    _CountrySort.sites => stat.total / maxTotal,
                  },
                ),
              ),
            ],
          ),
        ),
      if (list.length > _countryPreview)
        _showMore(_allCountries,
            () => setState(() => _allCountries = !_allCountries)),
    ];
  }

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(
            child: Text(tr(text),
                style: const TextStyle(fontSize: 13, color: _muted))),
      );

  Widget _showMore(bool open, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: _accentDeep,
          backgroundColor: _accentSoft,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(tr(open ? 'Show less' : 'Show all'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
      ),
    );
  }

  // ── Types ──────────────────────────────────────────────────────────────

  List<Widget> _buildTypes(List<UnescoSite> sites, UnescoProvider unesco) {
    return [
      _heading('By type'),
      for (final (type, color) in const [
        ('Cultural', _accent),
        ('Natural', Color(0xFF2E9E5B)),
        ('Mixed', Color(0xFF12998E)),
      ])
        Builder(builder: (context) {
          final here = sites.where((s) => s.type == type).toList();
          final seen = here.where((s) => _isVisited(unesco, s)).length;
          final ratio = here.isEmpty ? 0.0 : seen / here.length;
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 5),
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _LabelledBar(
                    label: tr(type),
                    value: '',
                    suffix:
                        '$seen / ${here.length} · ${(ratio * 100).toStringAsFixed(1)}%',
                    ratio: ratio,
                    color: color,
                    height: 7,
                  ),
                ),
              ],
            ),
          );
        }),
    ];
  }

  // ── Top sites ──────────────────────────────────────────────────────────

  List<Widget> _buildTopSites(BuildContext context, List<UnescoSite> sites,
      CountryProvider countries) {
    final rated = sites.where((s) => (s.rating ?? 0) > 0).toList()
      ..sort((a, b) => b.rating!.compareTo(a.rating!));
    final logged = sites.where((s) => s.visitDates.isNotEmpty).toList()
      ..sort((a, b) => b.visitDates.length.compareTo(a.visitDates.length));
    final byRating = _byRating ?? (rated.isNotEmpty || logged.isEmpty);
    final list = byRating ? rated : logged;
    final shown = _allSites ? list : list.take(_sitePreview).toList();
    final names = countries.isoToCountryNameMap;

    return [
      _heading('UNESCO Sites',
          trailing: InkWell(
            onTap: () => setState(() => _byRating = !byRating),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(tr(byRating ? 'By Ratings' : 'By Number of Visits'),
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _accentDeep)),
                  const Icon(Icons.swap_vert, size: 16, color: _accentDeep),
                ],
              ),
            ),
          )),
      if (list.isEmpty) _empty('No data available.'),
      for (final site in shown)
        InkWell(
          onTap: () => _showSiteModal(context, site),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _line))),
            child: Row(
              children: [
                _SiteThumb(site),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(site.localizedName,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: _ink)),
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (site.countriesIsoA3.isNotEmpty &&
                              names[site.countriesIsoA3.first] != null)
                            tr(names[site.countriesIsoA3.first]!),
                          if (site.inscription != null) site.inscription!,
                        ].join(' · '),
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (byRating) ...[
                  const Icon(Icons.star, size: 15, color: _accent),
                  const SizedBox(width: 2),
                ],
                Text(
                  byRating
                      ? site.rating!.toStringAsFixed(1)
                      : tr('${site.visitDates.length} visits'),
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: _accent),
                ),
              ],
            ),
          ),
        ),
      if (list.length > _sitePreview)
        _showMore(
            _allSites, () => setState(() => _allSites = !_allSites)),
    ];
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.ratio, {this.height = 5, this.color = _accent});
  final double ratio;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
            value: ratio,
            minHeight: height,
            color: color,
            backgroundColor: _line),
      );
}

/// A name and its figure above a progress bar.
class _LabelledBar extends StatelessWidget {
  const _LabelledBar({
    required this.label,
    required this.value,
    required this.ratio,
    this.suffix,
    this.color = _accent,
    this.height = 5,
  });

  final String label;
  final String value;
  final String? suffix;
  final double ratio;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 14,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: _ink)),
            ),
            const SizedBox(width: 8),
            Text.rich(TextSpan(
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w900, color: _ink),
              children: [
                TextSpan(text: value),
                if (suffix != null)
                  TextSpan(
                      text: suffix,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _muted)),
              ],
            )),
          ],
        ),
        const SizedBox(height: 6),
        _Bar(ratio, height: height, color: color),
      ],
    );
  }
}

class _SiteThumb extends StatelessWidget {
  const _SiteThumb(this.site);
  final UnescoSite site;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (site.type) {
      'Natural' => (const Color(0xFF2E9E5B), Icons.landscape),
      'Mixed' => (const Color(0xFF12998E), Icons.auto_awesome),
      _ => (_accent, Icons.account_balance),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: UnescoArt(site,
          size: 50,
          fallback: ColoredBox(
            color: color.withValues(alpha: .14),
            child: Icon(icon, color: color, size: 22),
          )),
    );
  }
}

/// The silhouette of a continent, drawn from the country outlines.
class _ContinentPainter extends CustomPainter {
  _ContinentPainter(this.continent, this.countries);

  final String continent;
  final List<Country> countries;

  static final Map<String, ui.Path> _cache = {};

  /// West, east, south and north limits that leave out far-off territories.
  static const Map<String, (double, double, double, double)> _limits = {
    'Europe': (-25, 45, 34, 72),
    'Asia': (25, 150, -11, 75),
    'North America': (-170, -50, 7, 75),
    'Oceania': (110, 180, -48, 0),
  };

  static double _mercator(double latitude) {
    final rad = latitude.clamp(-70.0, 76.0) * math.pi / 180;
    return -math.log(math.tan(math.pi / 4 + rad / 2)) * 180 / math.pi;
  }

  ui.Path _build(Size size) {
    final limit = _limits[continent];
    final rings = <List<Offset>>[];
    for (final country in countries) {
      if (country.continent != continent) continue;
      for (final polygon in country.polygonsData) {
        if (polygon.isEmpty || polygon.first.length < 3) continue;
        final ring = polygon.first;
        if (limit != null) {
          final x = ring.map((p) => p.longitude).average;
          final y = ring.map((p) => p.latitude).average;
          if (x < limit.$1 || x > limit.$2 || y < limit.$3 || y > limit.$4) {
            continue;
          }
        }
        rings.add([
          for (final p in ring)
            Offset(
              // Russia would otherwise stretch Europe across Asia.
              continent == 'Europe'
                  ? p.longitude.clamp(-25.0, 45.0)
                  : p.longitude,
              _mercator(continent == 'Europe'
                  ? math.min(p.latitude, 72)
                  : p.latitude),
            ),
        ]);
      }
    }
    final path = ui.Path();
    if (rings.isEmpty) return path;
    final points = rings.expand((r) => r);
    final left = points.map((p) => p.dx).reduce(math.min);
    final right = points.map((p) => p.dx).reduce(math.max);
    final top = points.map((p) => p.dy).reduce(math.min);
    final bottom = points.map((p) => p.dy).reduce(math.max);
    final scale = size.width / math.max(right - left, bottom - top);
    final shift = Offset((size.width - (right - left) * scale) / 2,
        (size.height - (bottom - top) * scale) / 2);
    for (final ring in rings) {
      path.addPolygon([
        for (final p in ring)
          Offset((p.dx - left) * scale, (p.dy - top) * scale) + shift,
      ], true);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (countries.isEmpty) return;
    final path = _cache[continent] ??= _build(size);
    canvas.drawPath(path, Paint()..color = _accent);
    canvas.drawPath(
        path,
        Paint()
          ..color = _accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_ContinentPainter old) => old.continent != continent;
}

// ─── Site details ──────────────────────────────────────────────────────

void _showSiteModal(BuildContext context, UnescoSite site) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) {
      final provider = sheetContext.watch<UnescoProvider>();
      final countryProvider = sheetContext.read<CountryProvider>();
      final freshSite = provider.allSites.firstWhere((l) => l.name == site.name);
      final isVisited = provider.visitedSites.contains(freshSite.name);
      // wishlistedLandmarks를 wishlistedSites로 수정
      final isWishlisted = provider.wishlistedSites.contains(freshSite.name);
      final visitedSubCount = provider.getVisitedSubLocationCount(freshSite.name);
      final totalSubCount = freshSite.locations.length;

      final themeColor = (freshSite.type == 'Natural') ? Colors.green : (freshSite.type == 'Mixed' ? Colors.teal : Colors.orange);
      const headerTextColor = Colors.white;

      List<String> displayIsos = [];
      final List<String> sortedIsoA3 = List.from(freshSite.countriesIsoA3)
        ..sort((a, b) => a == 'CHN' ? -1 : (b == 'CHN' ? 1 : 0));

      for (var isoA3 in sortedIsoA3) {
        final c = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == isoA3);
        if (c != null) displayIsos.add(c.isoA2);
      }

      return Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: FractionallySizedBox(
          heightFactor: 0.85,
          child: Column(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [themeColor, themeColor.withOpacity(0.9)],
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.black.withOpacity(0.3), Colors.black.withOpacity(0.8)],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: () => Navigator.pop(sheetContext),
                                child:  Text(tr('Cancel'), style: TextStyle(color: headerTextColor, fontWeight: FontWeight.w600)),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(sheetContext),
                                style: ElevatedButton.styleFrom(backgroundColor: headerTextColor),
                                child: Text(tr('Done'), style: TextStyle(fontWeight: FontWeight.w600, color: themeColor)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  freshSite.name,
                                  style: Theme.of(sheetContext).textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: headerTextColor,
                                  ),
                                ),
                              ),
                              if (isVisited || visitedSubCount > 0)
                                const Icon(Icons.check_circle, color: headerTextColor, size: 24),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (displayIsos.isNotEmpty)
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: displayIsos.map((isoA2) => Padding(
                                  padding: const EdgeInsets.only(right: 12.0),
                                  child: Container(
                                    height: 24,
                                    width: 32,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: headerTextColor.withOpacity(0.3), width: 1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: CountryFlag.fromCountryCode(isoA2),
                                    ),
                                  ),
                                )).toList(),
                              ),
                            ),
                          if (totalSubCount > 1)
                            Padding(
                              padding: const EdgeInsets.only(top: 12.0),
                              child: Text(
                                tr("$visitedSubCount / $totalSubCount visited"),
                                style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                                  color: headerTextColor.withOpacity(0.9),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                               Text(tr('Wishlist: ')),
                              IconButton(
                                icon: Icon(isWishlisted ? Icons.favorite : Icons.favorite_border, color: isWishlisted ? Colors.red : Colors.grey),
                                onPressed: () => provider.toggleWishlistStatus(freshSite.name),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                               Text(tr('My Rating: ')),
                              RatingBar.builder(
                                initialRating: freshSite.rating ?? 0.0,
                                minRating: 0,
                                direction: Axis.horizontal,
                                allowHalfRating: true,
                                itemCount: 5,
                                itemSize: 20.0,
                                itemBuilder: (context, _) => const Icon(Icons.star, color: Colors.amber),
                                onRatingUpdate: (rating) => provider.updateLandmarkRating(freshSite.name, rating),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const Divider(),
                      if (totalSubCount > 1) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(tr("Components / Locations"), style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
                          child: Column(
                            children: freshSite.locations.map((loc) {
                              final isLocVisited = provider.isSubLocationVisited(freshSite.name, loc.name);
                              return CheckboxListTile(
                                title: Text(loc.name, style: const TextStyle(fontSize: 14)),
                                value: isLocVisited,
                                activeColor: themeColor,
                                dense: true,
                                controlAffinity: ListTileControlAffinity.leading,
                                onChanged: (val) {
                                  provider.toggleSubLocation(freshSite.name, loc.name);
                                },
                              );
                            }).toList(),
                          ),
                        ),
                        const Divider(height: 24),
                      ],
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Flexible(child: Text(tr('History (${freshSite.visitDates.length} entries)'),
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: Theme.of(sheetContext).textTheme.titleSmall)),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.add),
                          label:  Text(tr('Add Visit')),
                          onPressed: () => provider.addVisitDate(freshSite.name),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      if (freshSite.visitDates.isNotEmpty)
                        ...freshSite.visitDates.asMap().entries.map((entry) => _UnescoVisitEditorCard(
                          key: ValueKey('${freshSite.name}_${entry.key}'),
                          siteName: freshSite.name,
                          visitDate: entry.value,
                          index: entry.key,
                          onDelete: () => provider.removeVisitDate(freshSite.name, entry.key),
                          availableLocations: freshSite.locations,
                        ))
                      else  Center(child: Text(tr('No visits recorded.'))),
                      const SizedBox(height: 16),
                      LandmarkInfoCard(
                        overview: freshSite.overview,
                        // history_significance 대신 historySignificance로 수정
                        historySignificance: freshSite.history_significance,
                        highlights: freshSite.highlights,
                        themeColor: themeColor,
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              )
            ],
          ),
        ),
      );
    },
  );
}

// ─── UNESCO Visit Editor Card ─────────────────────────────────────────────────

class _UnescoVisitEditorCard extends StatefulWidget {
  final String siteName;
  final VisitDate visitDate;
  final int index;
  final VoidCallback onDelete;
  final List<UnescoSubLocation> availableLocations;

  const _UnescoVisitEditorCard({
    super.key,
    required this.siteName,
    required this.visitDate,
    required this.index,
    required this.onDelete,
    required this.availableLocations,
  });

  @override
  State<_UnescoVisitEditorCard> createState() => _UnescoVisitEditorCardState();
}

class _UnescoVisitEditorCardState extends State<_UnescoVisitEditorCard> {
  late final TextEditingController _titleController;
  late final TextEditingController _memoController;
  late List<String> _currentPhotos;
  int? _year, _month, _day;
  late String _displayTitle, _displayMemo;
  bool _isEditing = false;
  final ExpansionTileController _expansionTileController = ExpansionTileController();

  @override
  void initState() {
    super.initState();
    _displayTitle = widget.visitDate.title;
    _displayMemo  = widget.visitDate.memo ?? '';
    _titleController = TextEditingController(text: _displayTitle);
    _memoController  = TextEditingController(text: _displayMemo);
    _currentPhotos   = List.from(widget.visitDate.photos);
    _year = widget.visitDate.year; _month = widget.visitDate.month; _day = widget.visitDate.day;
    if (_displayTitle.isEmpty && _displayMemo.isEmpty && _currentPhotos.isEmpty) _isEditing = true;
  }

  @override void dispose() { _titleController.dispose(); _memoController.dispose(); super.dispose(); }

  void _saveChanges() {
    context.read<UnescoProvider>().updateLandmarkVisit(
      widget.siteName, widget.index,
      title: _titleController.text, memo: _memoController.text,
      year: _year ?? -9999, month: _month ?? -9999, day: _day ?? -9999,
      photos: _currentPhotos,
    );
    setState(() { _displayTitle = _titleController.text; _displayMemo = _memoController.text; _isEditing = false; });
  }

  void _cancelEditing() {
    setState(() {
      _titleController.text = _displayTitle; _memoController.text = _displayMemo;
      _year = widget.visitDate.year; _month = widget.visitDate.month; _day = widget.visitDate.day;
      _currentPhotos = List.from(widget.visitDate.photos); _isEditing = false;
    });
  }

  Future<void> _selectDate(BuildContext context) async {
    final p = await showAppDatePicker(context: context,
        initialDate: DateTime(_year ?? DateTime.now().year, _month ?? 1, _day ?? 1),
        firstDate: DateTime(1900), lastDate: DateTime(2100));
    if (p != null && mounted) setState(() { _year = p.year; _month = p.month; _day = p.day; });
  }

  void _pickImage(ImageSource source) async {
    final f = await ImagePicker().pickImage(source: source);
    if (f != null && mounted) setState(() => _currentPhotos.add(f.path));
  }

  void _toggleLocationInVisit(String locName, bool isSelected) {
    final provider = context.read<UnescoProvider>();
    final currentDetails = List<String>.from(widget.visitDate.visitedDetails);
    if (isSelected) {
      if (!currentDetails.contains(locName)) {
        currentDetails.add(locName);
        if (!provider.isSubLocationVisited(widget.siteName, locName)) {
          provider.toggleSubLocation(widget.siteName, locName);
        }
      }
    } else {
      currentDetails.remove(locName);
    }
    provider.updateLandmarkVisit(widget.siteName, widget.index, visitedDetails: currentDetails);
    setState(() {});
  }

  Widget _buildPhotoPreview(String path, int i) {
    return Stack(clipBehavior: Clip.none, children: [
      Container(width: 60, height: 60, margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4, offset: const Offset(0, 2))]),
          child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(path), fit: BoxFit.cover))),
      if (_isEditing) Positioned(top: -6, right: 6,
          child: GestureDetector(onTap: () => setState(() => _currentPhotos.removeAt(i)),
              child: Container(decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.cancel, color: Colors.red, size: 22)))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final themeColor = Theme.of(context).primaryColor;
    return Card(
      elevation: 1, margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        controller: _expansionTileController, initiallyExpanded: _isEditing,
        title: Text(tr(_displayTitle.isNotEmpty ? _displayTitle : 'Visit Record'),
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        subtitle: Text(tr('Date: $_year-$_month-$_day'), style: TextStyle(color: Colors.grey[600], fontSize: 13)),
        trailing: IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 22),
            onPressed: () => showDialog(context: context, builder: (ctx) => AlertDialog(
                title:  Text(tr('Delete Visit Record')),
                content:  Text(tr('Are you sure you want to delete this visit record?')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child:  Text(tr('Cancel'))),
                  TextButton(onPressed: () { Navigator.pop(ctx); widget.onDelete(); },
                      child:  Text(tr('Delete'), style: TextStyle(color: Colors.red))),
                ]))),
        children: [Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.grey[50],
              borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(12), bottomRight: Radius.circular(12))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_isEditing) ...[
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Flexible(child: Text(tr('Visit Date: $_year-$_month-$_day'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
                TextButton.icon(icon: const Icon(Icons.edit_calendar, size: 18), label:  Text(tr('Edit Date')),
                    onPressed: () => _selectDate(context),
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact)),
              ]),
              const SizedBox(height: 12),
              TextField(controller: _titleController,
                  decoration: InputDecoration(labelText: tr('Title'), isDense: true, filled: true, fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none))),
              const SizedBox(height: 12),
              TextField(controller: _memoController, maxLines: 3, minLines: 1,
                  decoration: InputDecoration(labelText: tr('Memo'), isDense: true, filled: true, fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none))),
            ] else if (_displayMemo.isNotEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 12),
                  child: Text(tr(_displayMemo), style: TextStyle(fontSize: 14, color: Colors.grey[800], height: 1.4))),
            const SizedBox(height: 12),
            if (widget.availableLocations.isNotEmpty) ...[
               Text(tr('Locations included in this visit:'),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 4),
              IgnorePointer(ignoring: !_isEditing,
                  child: Wrap(spacing: 8.0, runSpacing: 4.0,
                      children: widget.availableLocations.map((loc) {
                        final isChecked = widget.visitDate.visitedDetails.contains(loc.name);
                        return FilterChip(
                          label: Text(loc.name, style: const TextStyle(fontSize: 11)),
                          selected: isChecked,
                          selectedColor: themeColor.withOpacity(0.2),
                          checkmarkColor: themeColor,
                          onSelected: (bool selected) => _toggleLocationInVisit(loc.name, selected),
                        );
                      }).toList())),
              const SizedBox(height: 16),
            ],
            if (_currentPhotos.isNotEmpty || _isEditing)
              Padding(padding: const EdgeInsets.only(top: 8),
                  child: SingleChildScrollView(scrollDirection: Axis.horizontal, clipBehavior: Clip.none,
                      child: Row(children: [
                        if (_isEditing) Container(margin: const EdgeInsets.only(right: 12),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300)),
                            child: IconButton(icon: const Icon(Icons.add_photo_alternate, color: Colors.grey),
                                onPressed: () => _pickImage(ImageSource.gallery))),
                        ..._currentPhotos.asMap().entries.map((e) => _buildPhotoPreview(e.value, e.key)).toList(),
                      ]))),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (_isEditing) ...[
                TextButton(onPressed: _cancelEditing,
                    child: Text(tr('Cancel'), style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.w600))),
                const SizedBox(width: 8),
                ElevatedButton.icon(onPressed: _saveChanges,
                    icon: const Icon(Icons.save, size: 18), label:  Text(tr('Save')),
                    style: ElevatedButton.styleFrom(backgroundColor: themeColor, foregroundColor: Colors.white, elevation: 0)),
              ] else
                OutlinedButton.icon(onPressed: () => setState(() => _isEditing = true),
                    icon: const Icon(Icons.edit, size: 16), label:  Text(tr('Edit Record')),
                    style: OutlinedButton.styleFrom(foregroundColor: themeColor,
                        side: BorderSide(color: themeColor.withOpacity(0.5)))),
            ]),
          ]),
        )],
      ),
    );
  }
}