// lib/screens/unesco_stats_screen.dart

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/widgets/unesco_temple_art.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/widgets/unesco_dossier_sheet.dart';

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
                    child: Text(site.displayName,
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
                      Text(site.displayName,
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
  showUnescoDossier(context, site);
}

// ─── UNESCO Visit Editor Card ─────────────────────────────────────────────────

