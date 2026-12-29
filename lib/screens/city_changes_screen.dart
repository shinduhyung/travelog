import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/utils/city_changes.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/widgets/city_agree_dialog.dart';
import 'package:jidoapp/widgets/city_change_art.dart';
import 'package:provider/provider.dart';

const _orange = Color(0xFFF08A24);
const _ink = Color(0xFF16213E);
const _muted = Color(0xFF6B7385);

/// Whether any place is still combined with a bigger city.
bool cityChangesNeedConsent(CityChanges changes) =>
    changes.moves.values.any((m) => !m.samePlace && m.separate == null);

/// Asks for the go-ahead before places stay combined with a bigger city. True
/// when they agree, or when there is nothing to ask about.
Future<bool> agreeToCityChanges(BuildContext context, CityChanges changes) async {
  if (!cityChangesNeedConsent(changes)) return true;
  final cities = context.read<CityProvider>();
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => CityAgreeDialog(
          changes: changes,
          now: cities.totalVisitedCount,
          isoOf: (key) => cities.allCities.where((c) => c.name == key).firstOrNull?.countryIsoA2,
        ),
      ) ??
      false;
}

/// What the new city list changed in this traveller's own record, with a
/// choice for every place that now counts as part of a bigger city.
class CityChangesScreen extends StatefulWidget {
  const CityChangesScreen({super.key});

  @override
  State<CityChangesScreen> createState() => _CityChangesScreenState();
}

class _CityChangesScreenState extends State<CityChangesScreen> {
  CityChanges? _of;
  Map<String, String> _iso = const {};

  /// Countries of the cities on this page, read from the long list only once.
  void _readCountries(CityChanges changes, CityProvider provider) {
    if (identical(_of, changes)) return;
    _of = changes;
    final wanted = {for (final m in changes.moves.values) m.to, ...changes.renamed, ...changes.kept};
    _iso = {
      for (final c in provider.allCities)
        if (wanted.contains(c.name)) c.name: c.countryIsoA2,
    };
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<CityProvider>();
    final changes = provider.cityChanges;
    if (changes != null) _readCountries(changes, provider);
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _ink,
        title: Text(
          tr('City list update'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      body: changes == null
          ? Center(
              child: provider.isLoading
                  ? const CircularProgressIndicator(color: _orange)
                  : Text(tr('Nothing changed in your cities'), style: const TextStyle(color: _muted)),
            )
          : _list(changes, provider),
      bottomNavigationBar: changes == null
          ? null
          : Material(
              color: Colors.white,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: FilledButton(
                    onPressed: () => _finish(changes, provider),
                    style: FilledButton.styleFrom(
                      backgroundColor: _orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      changes.seen ? tr('Done') : tr('Confirm changes'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  /// Agreed once; after that the button only closes the page.
  Future<void> _finish(CityChanges changes, CityProvider provider) async {
    if (!changes.seen) {
      if (!await agreeToCityChanges(context, changes)) return;
      await provider.markCityChangesSeen();
    }
    if (mounted) Navigator.pop(context);
  }

  Widget _list(CityChanges changes, CityProvider provider) {
    final merged = changes.merged.entries.toList();
    final names = changes.names;
    final kept = changes.kept.toList()..sort();
    final rows = <Widget Function()>[
      () => _summary(changes, provider),
      if (merged.isNotEmpty) ...[
        () => _section(
          tr('Now part of a bigger city'),
          tr('Your visits, notes and photos moved with them. Turn on Keep separate to have a place back as its own city.'),
        ),
        () => CityChoices(changes: changes, provider: provider, isoOf: (k) => _iso[k]),
      ],
      if (names.isNotEmpty) ...[
        () => _section(tr('New names'), tr('Same city, same record. Only the name is different.')),
        for (final (i, n) in names.indexed) () => _renamed(n, first: i == 0, last: i == names.length - 1),
      ],
      if (kept.isNotEmpty) ...[
        () => _section(
          tr('Kept for you'),
          tr('No longer in the city list, but you have been there, so they stay on your map and in your count.'),
        ),
        for (final (i, k) in kept.indexed) () => _keptRow(k, first: i == 0, last: i == kept.length - 1),
      ],
    ];
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 24),
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i](),
    );
  }

  Widget _summary(CityChanges changes, CityProvider provider) {
    final now = provider.totalVisitedCount;
    Widget count(String label, int n, Color color) => Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _muted)),
        Text('$n', style: TextStyle(fontSize: 30, height: 1.2, fontWeight: FontWeight.w900, color: color)),
      ],
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          SizedBox(
            height: 160,
            width: double.infinity,
            child: CityChangeArt(changes: changes, isoOf: (k) => _iso[k]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              children: [
                if (changes.moves.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      count(tr('Before'), changes.before, _muted),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 22),
                        child: Icon(Icons.arrow_forward_rounded, color: Color(0xFFC3C9D4)),
                      ),
                      count(tr('Now'), now, _orange),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  tr('The city list now follows official city boundaries. Districts and suburbs that belong to a bigger city are counted with it.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, height: 1.45, color: Color(0xFF4A5264)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 4),
        Text(text, style: const TextStyle(fontSize: 13, height: 1.4, color: _muted)),
      ],
    ),
  );

  Widget _flag(String? iso, double height) => iso == null || iso.length != 2
      ? const SizedBox.shrink()
      : ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(width: height * 1.4, height: height, child: CountryFlag.fromCountryCode(iso)),
        );

  Widget _plainRow({required bool first, required bool last, required Widget child}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(first ? 18 : 0),
        bottom: Radius.circular(last ? 18 : 0),
      ),
    ),
    child: child,
  );

  Widget _renamed((String, String) names, {required bool first, required bool last}) => _plainRow(
    first: first,
    last: last,
    child: Row(
      children: [
        Expanded(child: Text(names.$1, style: const TextStyle(fontSize: 14, color: _muted))),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10),
          child: Icon(Icons.arrow_forward_rounded, size: 16, color: Color(0xFFB3BAC7)),
        ),
        Expanded(
          child: Text(
            names.$2,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: _ink),
          ),
        ),
      ],
    ),
  );

  Widget _keptRow(String key, {required bool first, required bool last}) => _plainRow(
    first: first,
    last: last,
    child: Row(
      children: [
        _flag(_iso[key], 16),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            cityLabel(key),
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _ink),
          ),
        ),
        const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF2E9E5B)),
      ],
    ),
  );
}

/// The places that now count as part of a bigger city, each with its own
/// choice to be kept separate.
class CityChoices extends StatelessWidget {
  const CityChoices({super.key, required this.changes, required this.provider, required this.isoOf});

  final CityChanges changes;
  final CityProvider provider;

  /// The country of a city, for its picture.
  final String? Function(String key) isoOf;

  @override
  Widget build(BuildContext context) {
    final merged = changes.merged.entries.toList();
    final all = [for (final g in merged) ...g.value];
    return Column(
      children: [
        if (all.length > 1) _everything(all),
        for (final g in merged) _group(g.key, g.value),
      ],
    );
  }

  Widget _switch(bool value, String label, ValueChanged<bool> onChanged) => Semantics(
    label: label,
    child: Switch(
      value: value,
      activeThumbColor: Colors.white,
      activeTrackColor: _orange,
      onChanged: onChanged,
    ),
  );

  Widget _everything(List<CityMove> all) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
    child: Row(
      children: [
        Expanded(
          child: Text(
            tr('Keep all ${all.length} places separate'),
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: _ink),
          ),
        ),
        _switch(
          all.every((m) => m.separate != null),
          tr('Keep separate'),
          (on) => provider.setCitiesSeparate([for (final m in all) m.from], on),
        ),
      ],
    ),
  );

  Widget _group(String key, List<CityMove> moves) {
    final iso = isoOf(key);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 48,
                  child: ArtImage([?TripArt.painting(key, iso: iso, thumb: true)], flag: iso),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  cityLabel(key),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 90),
                child: Text(
                  tr('Keep separate'),
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _muted),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
          const SizedBox(height: 6),
          for (final m in moves) _place(m),
        ],
      ),
    );
  }

  Widget _place(CityMove move) {
    final separate = move.separate != null;
    final dated = move.datedVisits.length, photos = move.photoCount;
    final has = [
      if (dated > 0) dated == 1 ? tr('1 dated visit') : tr('$dated dated visits'),
      if (move.hasMemo) tr('Notes'),
      if (photos > 0) photos == 1 ? tr('1 photo') : tr('$photos photos'),
    ];
    return Row(
      children: [
        const SizedBox(width: 4),
        Icon(
          separate ? Icons.place_rounded : Icons.subdirectory_arrow_right_rounded,
          size: 18,
          color: separate ? _orange : const Color(0xFFB3BAC7),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                plainCityName(move.from),
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _ink),
              ),
              if (has.isNotEmpty)
                Text(has.join(' · '), style: const TextStyle(fontSize: 12, color: _muted)),
            ],
          ),
        ),
        _switch(
          separate,
          '${plainCityName(move.from)}, ${tr('Keep separate')}',
          (on) => provider.setCitiesSeparate([move.from], on),
        ),
      ],
    );
  }
}
