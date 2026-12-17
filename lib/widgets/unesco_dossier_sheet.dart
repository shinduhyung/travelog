import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/utils/point_in_polygon.dart';
import 'package:jidoapp/widgets/unesco_temple_art.dart';
import 'package:jidoapp/widgets/unesco_visit_editor_card.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

const _desk = Color(0xFF4A3F2F);
const _paper = Color(0xFFE9D5A8);
const _paperDim = Color(0xFFB79C6B);
const _card = Color(0xFFFFFDF4);
const _ink = Color(0xFF3B2F1E);
const _faded = Color(0xFF7C6A48);
const _red = Color(0xFFB91C1C);
const _green = Color(0xFF166534);
const _cream = Color(0xFFF4EAD8);
const _mono = 'monospace';

/// Above this many places the list gets a search box, and country folders.
const _longList = 10;

/// The one detail sheet of a World Heritage site: a field dossier with tabs.
Future<void> showUnescoDossier(BuildContext context, UnescoSite site) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _UnescoDossier(site: site),
  );
}

enum _Tab { overview, history, highlights, places }

class _UnescoDossier extends StatefulWidget {
  final UnescoSite site;

  const _UnescoDossier({required this.site});

  @override
  State<_UnescoDossier> createState() => _UnescoDossierState();
}

class _UnescoDossierState extends State<_UnescoDossier> {
  _Tab _tab = _Tab.overview;
  String _query = '';
  final Set<String> _openFolders = {};

  /// Location name to the country it lies in; worked out once, on first use.
  Map<String, String>? _countryOfPlace;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<UnescoProvider>();
    final countries = context.read<CountryProvider>();
    final site = provider.allSites.firstWhere((s) => s.name == widget.site.name);

    final hasPlaces = site.locations.length > 1;
    final tabs = [
      _Tab.overview,
      if (_has(site.history_significance)) _Tab.history,
      if (hasPlaces) _Tab.places,
    ];
    final hasHighlights = _has(site.highlights);
    final tab = tabs.contains(_tab) || (hasHighlights && _tab == _Tab.highlights) ? _tab : _Tab.overview;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return FractionallySizedBox(
      heightFactor: 0.92,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Material(
          color: _desk,
          child: Padding(
            padding: EdgeInsets.fromLTRB(14, 8, 14, keyboard > 0 ? keyboard : 12 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _bar(provider, site),
                const SizedBox(height: 6),
                _tabs(provider, site, tabs, tab),
                Expanded(
                  child: Material(
                    color: _paper,
                    clipBehavior: Clip.antiAlias,
                    borderRadius: BorderRadius.only(
                      topLeft: tab == tabs.first ? Radius.zero : const Radius.circular(12),
                      topRight: const Radius.circular(12),
                      bottomLeft: const Radius.circular(12),
                      bottomRight: const Radius.circular(12),
                    ),
                    child: ListView(
                      key: ValueKey(tab),
                      padding: const EdgeInsets.all(16),
                      children: switch (tab) {
                        _Tab.overview => _overview(provider, countries, site),
                        _Tab.history => _text(site, tr('History'), site.history_significance!),
                        _Tab.highlights => _text(site, tr('Highlights'), site.highlights!),
                        _Tab.places => _places(provider, countries, site),
                      },
                    ),
                  ),
                ),
                if (keyboard == 0) ...[
                  const SizedBox(height: 12),
                  _footer(provider, site, tab),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _has(String? text) => text != null && text.trim().isNotEmpty;

  Widget _bar(UnescoProvider provider, UnescoSite site) {
    final wishlisted = provider.wishlistedSites.contains(site.name);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: tr('Close'),
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded, color: _cream),
        ),
        IconButton(
          tooltip: tr('Wishlist'),
          onPressed: () => provider.toggleWishlistStatus(site.name),
          icon: Icon(
            wishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: wishlisted ? const Color(0xFFF87171) : _cream,
          ),
        ),
      ],
    );
  }

  Widget _tabs(UnescoProvider provider, UnescoSite site, List<_Tab> tabs, _Tab selected) {
    String label(_Tab tab) => switch (tab) {
          _Tab.overview => tr('Overview'),
          _Tab.history => tr('History'),
          _Tab.highlights => tr('Highlights'),
          _Tab.places => '${tr('Places')} ${provider.getVisitedSubLocationCount(site.name)}/${site.locations.length}',
        };

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: Row(
        children: [
          for (final tab in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Material(
                color: tab == selected ? _paper : _paperDim,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _tab = tab),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                    child: Text(
                      label(tab),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _ink),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _title(UnescoSite site, {double size = 28}) {
    return Text(
      site.localizedName,
      style: TextStyle(fontFamily: _mono, fontSize: size, fontWeight: FontWeight.w700, color: _ink, height: 1.2),
    );
  }

  List<String> _flagCodes(CountryProvider countries, UnescoSite site) {
    // China first, as on the map.
    final isoA3s = [...site.countriesIsoA3]..sort((a, b) => a == 'CHN' ? -1 : (b == 'CHN' ? 1 : 0));
    return [
      for (final a3 in isoA3s) ?countries.allCountries.firstWhereOrNull((c) => c.isoA3 == a3)?.isoA2,
    ];
  }

  Widget _flag(String isoA2) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(width: 24, height: 16, child: CountryFlag.fromCountryCode(isoA2)),
    );
  }

  /// One country is named beside its flag; several show their flags only.
  Widget _countries(CountryProvider countries, UnescoSite site) {
    final codes = _flagCodes(countries, site);
    if (site.countriesIsoA3.length > 1) {
      return Wrap(spacing: 6, runSpacing: 6, children: [for (final code in codes) _flag(code)]);
    }
    final country = countries.allCountries.firstWhereOrNull((c) => c.isoA3 == site.countriesIsoA3.firstOrNull);
    return Row(
      children: [
        if (codes.isNotEmpty) ...[_flag(codes.first), const SizedBox(width: 8)],
        Expanded(child: Text(country == null ? '' : tr(country.name), style: _value)),
      ],
    );
  }

  static const _value = TextStyle(fontFamily: _mono, fontSize: 13.5, color: _ink, height: 1.35);
  static const _body = TextStyle(fontSize: 14.5, height: 1.6, color: _ink);
  static const _caps = TextStyle(fontFamily: _mono, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: _faded);

  Widget _tableRow(String label, Widget value) {
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _paperDim))),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Text(label, style: _value.copyWith(color: _faded)),
          ),
          Expanded(child: value),
        ],
      ),
    );
  }

  List<Widget> _overview(UnescoProvider provider, CountryProvider countries, UnescoSite site) {
    final visited = provider.visitedSites.contains(site.name);
    final stamped = provider.getVisitedSubLocationCount(site.name);
    final status = site.locations.length > 1 && stamped > 0
        ? '$stamped / ${site.locations.length} ${tr('Visited')}'
        : tr(visited ? 'Visited' : 'Not yet visited');

    return [
      if (site.imageKey != null) ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Transform.rotate(
            angle: 0.025,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 5))],
              ),
              child: AspectRatio(
                  aspectRatio: 1,
                  child: UnescoArt(site,
                      thumb: false,
                      fallback: const ColoredBox(color: Color(0xFFF1F5F9)))),
            ),
          ),
        ),
        const SizedBox(height: 18),
      ],
      _title(site),
      const SizedBox(height: 10),
      _tableRow(tr(site.countriesIsoA3.length > 1 ? 'Countries' : 'Country'), _countries(countries, site)),
      _tableRow(tr('Type'), Text(tr(site.type), style: _value)),
      if (_has(site.inscription)) _tableRow(tr('Inscribed'), Text(site.inscription!, style: _value)),
      _tableRow(
        tr('My rating'),
        Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RatingBar.builder(
              initialRating: site.rating ?? 0.0,
              minRating: 0,
              allowHalfRating: true,
              itemCount: 5,
              itemSize: 26,
              unratedColor: _paperDim,
              itemBuilder: (context, _) => const Icon(Icons.star_rounded, color: Color(0xFFB45309)),
              onRatingUpdate: (rating) => provider.updateLandmarkRating(site.name, rating),
            ),
          ),
        ),
      ),
      _tableRow(
        tr('Status'),
        Text(
          status.toUpperCase(),
          style: _value.copyWith(fontWeight: FontWeight.w700, color: visited ? _green : _red),
        ),
      ),
      if (site.visitDates.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('${tr('Field notes')} (${site.visitDates.length})'.toUpperCase(), style: _caps),
        const SizedBox(height: 4),
        for (final (index, visit) in site.visitDates.indexed)
          UnescoVisitEditorCard(
            key: ValueKey('${site.name}_$index'),
            siteName: site.name,
            visitDate: visit,
            index: index,
            onDelete: () => provider.removeVisitDate(site.name, index),
            availableLocations: site.locations,
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => provider.addVisitDate(site.name),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(tr('Add date')),
            style: TextButton.styleFrom(foregroundColor: _ink),
          ),
        ),
      ],
      if (_has(site.overview)) ...[
        const SizedBox(height: 14),
        Text(tr(site.overview!), style: _body),
      ],
    ];
  }

  List<Widget> _text(UnescoSite site, String heading, String text) {
    return [
      _title(site, size: 22),
      const SizedBox(height: 14),
      Text(heading.toUpperCase(), style: _caps),
      const SizedBox(height: 8),
      Text(tr(text), style: _body),
    ];
  }

  List<Widget> _places(UnescoProvider provider, CountryProvider countries, UnescoSite site) {
    final total = site.locations.length;
    final done = provider.getVisitedSubLocationCount(site.name);
    final isLong = total > _longList;
    final numbered = [for (final (i, place) in site.locations.indexed) (number: i + 1, place: place)];
    final shown = _query.isEmpty
        ? numbered
        : numbered.where((e) => tr(e.place.name).toLowerCase().contains(_query)).toList();
    final codes = _flagCodes(countries, site);

    return [
      _title(site, size: isLong ? 19 : 26),
      const SizedBox(height: 10),
      if (site.countriesIsoA3.length > 1)
        Wrap(spacing: 6, runSpacing: 6, children: [for (final code in codes) _flag(code)])
      else
        Row(
          children: [
            if (codes.isNotEmpty) ...[_flag(codes.first), const SizedBox(width: 8)],
            Expanded(child: Text('${tr('Site register')} · $total'.toUpperCase(), style: _caps)),
          ],
        ),
      if (isLong) ...[
        const SizedBox(height: 10),
        TextField(
          onChanged: (text) => setState(() => _query = text.trim().toLowerCase()),
          style: _value,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: _card,
            prefixIcon: const Icon(Icons.search_rounded, color: _faded, size: 20),
            hintText: tr('Search $total sites'),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _paperDim)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _paperDim)),
          ),
        ),
      ],
      const SizedBox(height: 12),
      LinearProgressIndicator(
        value: total == 0 ? 0 : done / total,
        minHeight: 6,
        color: _green,
        backgroundColor: const Color(0xFFD3BD8C),
      ),
      const SizedBox(height: 6),
      if (isLong && site.countriesIsoA3.length > 1)
        ..._folders(provider, countries, site, shown)
      else
        for (final entry in shown) _ledgerLine(provider, site, entry.number, entry.place),
      const SizedBox(height: 14),
      Center(child: Text(tr('Tap a line to stamp it.'), style: _value.copyWith(color: _faded))),
    ];
  }

  Widget _ledgerLine(UnescoProvider provider, UnescoSite site, int number, UnescoSubLocation place) {
    final visited = provider.isSubLocationVisited(site.name, place.name);
    return Semantics(
      checked: visited,
      child: InkWell(
        onTap: () => provider.toggleSubLocation(site.name, place.name),
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _paperDim))),
          child: Row(
            children: [
              Text(number.toString().padLeft(2, '0'), style: _value.copyWith(color: _faded)),
              const SizedBox(width: 10),
              Expanded(child: Text(tr(place.name), style: _value.copyWith(fontWeight: FontWeight.w700))),
              const SizedBox(width: 8),
              if (visited)
                Transform.rotate(
                  angle: -0.12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: _red, width: 2.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      tr('Checked').toUpperCase(),
                      style: const TextStyle(fontFamily: _mono, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: _red),
                    ),
                  ),
                )
              else
                Container(
                  width: 70,
                  height: 26,
                  decoration: BoxDecoration(border: Border.all(color: _paperDim, width: 1.5), borderRadius: BorderRadius.circular(4)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The country of each place, from the map outlines of the site's countries.
  /// A place just off a coastline goes to the country with the nearest outline.
  Map<String, String> _locate(CountryProvider countries, UnescoSite site) {
    final candidates = [
      for (final a3 in site.countriesIsoA3) ?countries.allCountries.firstWhereOrNull((c) => c.isoA3 == a3),
    ];
    final result = <String, String>{};
    for (final place in site.locations) {
      final point = LatLng(place.latitude, place.longitude);
      var found = candidates.firstWhereOrNull(
        (c) => c.polygonsData.any((polygon) => polygon.isNotEmpty && isPointInPolygon(point, polygon.first)),
      );
      if (found == null) {
        var best = double.infinity;
        for (final country in candidates) {
          for (final polygon in country.polygonsData) {
            for (final ring in polygon) {
              for (final v in ring) {
                final dy = v.latitude - point.latitude, dx = v.longitude - point.longitude;
                final distance = dx * dx + dy * dy;
                if (distance < best) {
                  best = distance;
                  found = country;
                }
              }
            }
          }
        }
      }
      result[place.name] = found?.isoA3 ?? '';
    }
    return result;
  }

  List<Widget> _folders(
    UnescoProvider provider,
    CountryProvider countries,
    UnescoSite site,
    List<({int number, UnescoSubLocation place})> shown,
  ) {
    final countryOf = _countryOfPlace ??= _locate(countries, site);
    final groups = groupBy(shown, (e) => countryOf[e.place.name] ?? '');
    final names = {
      for (final code in groups.keys)
        code: tr(countries.allCountries.firstWhereOrNull((c) => c.isoA3 == code)?.name ?? 'Other'),
    };

    return [
      for (final code in groups.keys.sortedBy((code) => names[code]!))
        _folder(provider, site, code, names[code]!, groups[code]!),
    ];
  }

  Widget _folder(
    UnescoProvider provider,
    UnescoSite site,
    String code,
    String name,
    List<({int number, UnescoSubLocation place})> places,
  ) {
    // A search opens every folder, so that matches are not hidden.
    final open = _query.isNotEmpty || _openFolders.contains(code);
    final done = places.where((e) => provider.isSubLocationVisited(site.name, e.place.name)).length;

    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Material(
        color: open ? const Color(0xFFF5E8C4) : const Color(0xFFDCC48F),
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              onTap: () => setState(() => _openFolders.contains(code) ? _openFolders.remove(code) : _openFolders.add(code)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                child: Row(
                  children: [
                    Icon(open ? Icons.expand_more_rounded : Icons.chevron_right_rounded, size: 20, color: _ink),
                    const SizedBox(width: 6),
                    Expanded(child: Text(name, style: _value.copyWith(fontWeight: FontWeight.w700))),
                    Text('$done/${places.length}', style: _value),
                  ],
                ),
              ),
            ),
            if (open)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  children: [for (final e in places) _ledgerLine(provider, site, e.number, e.place)],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _footer(UnescoProvider provider, UnescoSite site, _Tab tab) {
    final visited = provider.visitedSites.contains(site.name);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () => _toggleVisited(provider, site),
            icon: Icon(visited ? Icons.check_rounded : Icons.approval_rounded, size: 18),
            label: FittedBox(child: Text(tr(visited ? 'Visited' : 'Mark visited'))),
            style: FilledButton.styleFrom(
              backgroundColor: visited ? _green : _red,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(46),
              shape: shape,
            ),
          ),
        ),
        if (_has(site.highlights)) ...[
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              // A second tap goes back to the overview.
              onPressed: () => setState(() => _tab = tab == _Tab.highlights ? _Tab.overview : _Tab.highlights),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: FittedBox(child: Text(tr('Highlights'))),
              style: OutlinedButton.styleFrom(
                foregroundColor: tab == _Tab.highlights ? _ink : _paper,
                backgroundColor: tab == _Tab.highlights ? _paper : Colors.transparent,
                side: const BorderSide(color: _paper, width: 1.5),
                minimumSize: const Size.fromHeight(46),
                shape: shape,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Unmarking erases notes and stamps, so ask first if there are any.
  Future<void> _toggleVisited(UnescoProvider provider, UnescoSite site) async {
    final losesRecords = provider.visitedSites.contains(site.name) &&
        (site.visitDates.isNotEmpty || provider.getVisitedSubLocationCount(site.name) > 0);
    if (losesRecords) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(tr('Remove visit?')),
          content: Text(tr('This also deletes your visit records for this place.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(tr('Cancel'))),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(tr('Delete'), style: const TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    provider.toggleVisitedStatus(site.name);
  }
}
