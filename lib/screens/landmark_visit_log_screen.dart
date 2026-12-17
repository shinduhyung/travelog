// lib/screens/landmark_visit_log_screen.dart

import 'package:flutter/material.dart';
import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:provider/provider.dart';

import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/landmarks_list_screen.dart'
    show DiagonalClipper;
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';

enum LogGroupOption { year, country }

const _ink = Color(0xFF1C1A17);
const _muted = Color(0xFF857F76);
const _note = Color(0xFF5B564E);
const _line = Color(0xFFEDEAE4);
const _soft = Color(0xFFF2F0EC);
const _navy = Color(0xFF1D2A57);
const _rust = Color(0xFFC9501F);

class LandmarkVisitLogScreen extends StatefulWidget {
  const LandmarkVisitLogScreen({super.key});

  @override
  State<LandmarkVisitLogScreen> createState() => _LandmarkVisitLogScreenState();
}

class _LandmarkVisitLogScreenState extends State<LandmarkVisitLogScreen> {
  LogGroupOption _group = LogGroupOption.year;

  /// Countries the user has opened or closed; the first two start open.
  final Map<String, bool> _open = {};

  // ── Dates ──────────────────────────────────────────────────────────────
  // An unknown part of a visit date is stored as null or -9999.
  static int? _known(int? part) => part == null || part <= 0 ? null : part;

  static DateTime _sortDate(VisitDate v) => DateTime(
      _known(v.year) ?? 0, _known(v.month) ?? 1, _known(v.day) ?? 1);

  /// The date under an entry. The year view already says the year.
  String? _dateLabel(VisitDate v, {required bool withYear}) {
    final texts = MaterialLocalizations.of(context);
    final year = _known(v.year);
    final month = _known(v.month);
    final day = _known(v.day);
    if (month == null) return withYear && year != null ? '$year' : null;
    final date = DateTime(year ?? 2000, month, day ?? 1);
    if (day == null) return texts.formatMonthYear(date);
    return withYear && year != null
        ? texts.formatShortDate(date)
        : texts.formatShortMonthDay(date);
  }

  // ── Flags ──────────────────────────────────────────────────────────────
  String? _displayIsoA2(Landmark site, CountryProvider cp) {
    if (site.city.contains('Macao') || site.countriesIsoA3.contains('MAC')) {
      return 'MO';
    }
    if (site.city.contains('Hong Kong') ||
        site.countriesIsoA3.contains('HKG')) {
      return 'HK';
    }
    const territories = {
      'GRL': 'GL',
      'PYF': 'PF',
      'PRI': 'PR',
      'BMU': 'BM',
      'GIB': 'GI',
      'PCN': 'PN',
    };
    for (final e in territories.entries) {
      if (site.countriesIsoA3.contains(e.key)) return e.value;
    }
    if (site.countriesIsoA3.length == 1) {
      return _isoA2(site.countriesIsoA3.first, cp);
    }
    return null;
  }

  String? _isoA2(String isoA3, CountryProvider cp) =>
      cp.allCountries.firstWhereOrNull((c) => c.isoA3 == isoA3)?.isoA2;

  Widget _flagBox(Widget child, double width, double height) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(width: width, height: height, child: child),
      );

  /// A shared site shows two flags split diagonally, China first.
  Widget? _siteFlag(Landmark item, CountryProvider cp) {
    final sorted = List<String>.from(item.countriesIsoA3)
      ..sort((a, b) => a == 'CHN' ? -1 : (b == 'CHN' ? 1 : 0));

    if (sorted.length >= 2) {
      final first = _isoA2(sorted[0], cp);
      final second = _isoA2(sorted[1], cp);
      if (first != null && second != null) {
        return _flagBox(
          Stack(fit: StackFit.expand, children: [
            CountryFlag.fromCountryCode(first),
            ClipPath(
                clipper: const DiagonalClipper(),
                child: CountryFlag.fromCountryCode(second)),
          ]),
          18,
          13,
        );
      }
    }
    final iso = _displayIsoA2(item, cp);
    if (iso == null) return null;
    return _flagBox(CountryFlag.fromCountryCode(iso), 18, 13);
  }

  // ── Screen ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<LandmarksProvider>();
    final countries = context.watch<CountryProvider>();

    final logs = <_Visit>[
      for (final site in provider.allLandmarks)
        for (final visit in site.visitDates) _Visit(site, visit),
    ]..sort((a, b) => _sortDate(b.visit).compareTo(_sortDate(a.visit)));

    String countryOf(_Visit log) {
      final iso = log.site.countriesIsoA3.firstOrNull ?? 'Other';
      return countries.isoToCountryNameMap[iso] ?? iso;
    }

    final byCountry = groupBy(logs, countryOf);
    final entries = <Widget>[];

    if (_group == LogGroupOption.year) {
      // Newest year first; visits without a year go last.
      final byYear = groupBy(logs, (log) => _known(log.visit.year) ?? 0);
      final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
      for (final year in years) {
        entries.add(Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 4),
          child: Text(year == 0 ? tr('Unknown') : '$year',
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w900, color: _navy)),
        ));
        for (final log in byYear[year]!) {
          entries.add(_timelineEntry(log, countries));
        }
      }
    } else {
      final names = byCountry.keys.toList()
        ..sort((a, b) => tr(a).compareTo(tr(b)));
      for (final (i, name) in names.indexed) {
        final visits = byCountry[name]!;
        final open = _open[name] ?? i < 2;
        entries.add(_countryHeader(name, visits, open, countries));
        if (open) {
          for (final log in visits) {
            entries.add(_countryEntry(log));
          }
        }
      }
    }

    final count = logs.length == 1 ? '1 visit' : '${logs.length} visits';
    final countryCount = byCountry.length == 1
        ? '1 country'
        : '${byCountry.length} countries';

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          itemCount: entries.length + 1,
          itemBuilder: (context, index) {
            if (index > 0) return entries[index - 1];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(_group == LogGroupOption.year || logs.isEmpty
                    ? tr(count)
                    : '${tr(count)} · ${tr(countryCount)}'),
                const SizedBox(height: 14),
                _toggle(),
                if (logs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 80),
                    child: Column(children: [
                      const Icon(Icons.history_edu_rounded,
                          size: 52, color: _line),
                      const SizedBox(height: 12),
                      Text(tr('No visits recorded yet'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _muted, fontSize: 14)),
                    ]),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(String subtitle) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: tr('Back'),
            child: Material(
              color: _soft,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.maybePop(context),
                child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(Icons.arrow_back_ios_new_rounded,
                        size: 20, color: _ink)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr('Visit Log'),
                      maxLines: 1,
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: _navy,
                          letterSpacing: -0.8)),
                ),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: _navy, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(height: 5),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _muted)),
              ],
            ),
          ),
        ],
      );

  Widget _toggle() => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: _soft, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (final (option, label) in const [
            (LogGroupOption.year, 'Year'),
            (LogGroupOption.country, 'Country'),
          ])
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _group = option),
                child: Container(
                  alignment: Alignment.center,
                  padding:
                      const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                  decoration: BoxDecoration(
                      color: _group == option ? _navy : null,
                      borderRadius: BorderRadius.circular(9)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tr(label),
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _group == option ? Colors.white : _muted)),
                  ),
                ),
              ),
            ),
        ]),
      );

  void _openDetails(Landmark site) =>
      showLandmarkDetailSheet(context, site, _navy);

  Widget _thumb(Landmark site, double size) {
    Widget blank(BuildContext _) => const ColoredBox(
        color: _soft, child: Icon(Icons.place_rounded, color: _muted));
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: LandmarkFallbackImage(
          urls: landmarkImageUrlCandidates(site),
          placeholderBuilder: blank,
          emptyBuilder: blank,
        ),
      ),
    );
  }

  Widget _name(Landmark site) => Text(site.name,
      style: const TextStyle(
          fontSize: 15, fontWeight: FontWeight.w800, color: _ink));

  /// One visit on the year view's thin line.
  Widget _timelineEntry(_Visit log, CountryProvider cp) {
    final site = log.site;
    final flag = _siteFlag(site, cp);
    final city = site.city.startsWith('Unknown') ? '' : site.city;
    final meta = [
      _dateLabel(log.visit, withYear: false),
      if (city.isNotEmpty) tr(city),
    ].nonNulls.join(' · ');
    // The visit's own title, or else the start of its memo.
    final words = log.visit.title.isNotEmpty
        ? log.visit.title
        : (log.visit.memo ?? '');

    return InkWell(
      onTap: () => _openDetails(site),
      child: Stack(
        children: [
          Positioned(
            left: 5,
            top: 0,
            bottom: 0,
            child: Container(width: 2, color: _line),
          ),
          Positioned(
            left: 1,
            top: 0,
            bottom: 0,
            child: Center(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _rust, width: 2)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 11, bottom: 11),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _name(site),
                    if (flag != null || meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(children: [
                        if (flag != null) ...[flag, const SizedBox(width: 6)],
                        Expanded(
                          child: Text(meta,
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _muted)),
                        ),
                      ]),
                    ],
                    if (words.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(words,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: _note)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _thumb(site, 62),
            ]),
          ),
        ],
      ),
    );
  }

  /// A country that opens and closes on the country view.
  Widget _countryHeader(
      String name, List<_Visit> visits, bool open, CountryProvider cp) {
    final isoA2 =
        _isoA2(visits.first.site.countriesIsoA3.firstOrNull ?? '', cp);
    return InkWell(
      onTap: () => setState(() => _open[name] = !open),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: _line))),
        child: Row(children: [
          _flagBox(
              isoA2 == null
                  ? const ColoredBox(
                      color: _soft,
                      child: Icon(Icons.place, size: 16, color: _muted))
                  : CountryFlag.fromCountryCode(isoA2),
              34,
              24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(name),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: _ink)),
                const SizedBox(height: 2),
                Text(
                    tr(visits.length == 1
                        ? '1 visit'
                        : '${visits.length} visits'),
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _muted)),
              ],
            ),
          ),
          Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              color: _muted),
        ]),
      ),
    );
  }

  Widget _countryEntry(_Visit log) {
    final site = log.site;
    final date = _dateLabel(log.visit, withYear: true);
    final rating = site.rating ?? 0;
    return InkWell(
      onTap: () => _openDetails(site),
      child: Container(
        margin: const EdgeInsets.only(left: 46),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: _line))),
        child: Row(children: [
          _thumb(site, 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _name(site),
                if (date != null) ...[
                  const SizedBox(height: 3),
                  Text(date,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _muted)),
                ],
              ],
            ),
          ),
          if (rating > 0) ...[
            const SizedBox(width: 8),
            const Icon(Icons.star_rounded, size: 16, color: Color(0xFFE9A300)),
            Text(rating.toStringAsFixed(1),
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: _navy)),
          ],
        ]),
      ),
    );
  }
}

class _Visit {
  const _Visit(this.site, this.visit);

  final Landmark site;
  final VisitDate visit;
}
