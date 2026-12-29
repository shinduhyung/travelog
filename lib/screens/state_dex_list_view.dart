// lib/screens/state_dex_list_view.dart
//
// CountryDex에서 StateDex로 전환했을 때의 목록: 나라들의 주·도를 한 화면에 쭉 보여 준다.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/screens/countries_map_screen.dart';
import 'package:jidoapp/screens/state_art_screen.dart';
import 'package:jidoapp/screens/state_dex_screen.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/services/country_region_access.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/utils/state_units.dart';
import 'package:jidoapp/widgets/country_region_access_gate.dart';
import 'package:jidoapp/widgets/state_dex/state_detail_sheet.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:jidoapp/widgets/state_dex/confirm_region_removal.dart';
import 'package:provider/provider.dart';

enum StateDexListSort { country, name, population, landmarks }

enum _Show { all, visited }

class _Entry {
  _Entry(this.country, this.region, this.info);
  final Country country;
  final AdminRegion region;
  final StateInfo? info;
  String get name => info?.displayName ?? region.name;
}

/// 비구독자에게 보이는 잠긴 나라 한 줄. 지역의 이름이나 내용은 담지 않는다.
class _Locked {
  _Locked(this.country);
  final Country country;
  final List<AdminRegion> regions = [];
  int saved = 0;
  bool matches = false;
}

enum _Line { freeTitle, premiumTitle, premiumBand }

class StateDexListView extends StatefulWidget {
  const StateDexListView({super.key, required this.sort, required this.accent});
  final StateDexListSort sort;
  final Color accent;

  @override
  State<StateDexListView> createState() => _StateDexListViewState();
}

class _StateDexListViewState extends State<StateDexListView> {
  final _search = TextEditingController();
  /// 펼친 나라. 처음에는 모두 접혀 있다.
  final Set<String> _open = {};
  List<_Entry>? _entries;
  _Show _show = _Show.all;

  final _scroll = ScrollController();
  final _premiumKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
    SubscriptionService.instance.addListener(_onSubscription);
    StateArt.countries().then((v) {
      if (mounted) setState(() => _withArt = v);
    });
  }

  /// 그림 지도가 있는 나라에만 그 단추를 띄운다.
  Set<String> _withArt = const {};

  Future<void> _load() async {
    final countries = {
      for (final c in context.read<CountryProvider>().allCountries)
        if (StateDexRepository.supports(c.isoA2)) c.isoA2: c,
    };
    final visits = context.read<SubregionProvider>();
    final all = await AdminRegionRepository.loadAll();
    final groups = <List<_Entry>>[];
    for (final c in countries.values) {
      final info = await StateDexRepository.infoFor(c.isoA2);
      groups.add([for (final r in all[c.isoA2] ?? const <AdminRegion>[]) _Entry(c, r, info[r.stableKey])]
        ..sort((a, b) => a.name.compareTo(b.name)));
    }
    // 많이 가 본 나라부터. 스위치를 누를 때 순서가 튀지 않게 들어올 때 한 번만 정한다.
    int seen(List<_Entry> g) => g.where((e) => visits.isRegionVisited(e.country.isoA3, e.region)).length;
    final order = {for (final g in groups) g: seen(g)};
    groups.sort((a, b) {
      final d = order[b]!.compareTo(order[a]!);
      return d != 0 || a.isEmpty || b.isEmpty ? d : a.first.country.name.compareTo(b.first.country.name);
    });
    if (mounted) setState(() => _entries = [for (final g in groups) ...g]);
  }

  void _onSubscription() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SubscriptionService.instance.removeListener(_onSubscription);
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  bool _matches(_Entry e, String q) => [
        e.name,
        tr(e.name),
        e.region.name,
        e.country.name,
        tr(e.country.name),
        e.info?.capital ?? '',
      ].any((s) => s.toLowerCase().contains(q));

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final all = _entries;
    if (all == null) return Center(child: CircularProgressIndicator(color: widget.accent));
    // 잠긴 나라의 지역은 찾기·거르기·정렬 어디에도 나오지 않게 여기서 뺀다. 나라 한 줄로만 아래에 모은다.
    final entries = [for (final e in all) if (CountryRegionAccess.isUnlocked(e.country.isoA2)) e];
    final visits = context.watch<SubregionProvider>();
    final landmarks = context.watch<LandmarksProvider>().visitedLandmarks;
    final cities = context.watch<CityProvider>();
    final seen = {for (final e in entries) if (visits.isRegionVisited(e.country.isoA3, e.region)) e};

    final q = _search.text.trim().toLowerCase();
    final shown = [
      for (final e in entries)
        if ((_show == _Show.all || seen.contains(e)) && (q.isEmpty || _matches(e, q))) e,
    ];
    final grouped = widget.sort == StateDexListSort.country;
    final locked = entries.length == all.length ? const <_Locked>[] : _lockedCountries(all, visits, q);
    switch (widget.sort) {
      case StateDexListSort.country:
        break;
      case StateDexListSort.name:
        shown.sort((a, b) => a.name.compareTo(b.name));
      case StateDexListSort.population:
        shown.sort((a, b) => (b.info?.population ?? -1).compareTo(a.info?.population ?? -1));
      case StateDexListSort.landmarks:
        shown.sort((a, b) => (b.info?.landmarks.length ?? 0).compareTo(a.info?.landmarks.length ?? 0));
    }

    // 나라 머리줄(Country)과 지역(_Entry)을 한 줄로 이어 화면에 보이는 것만 그린다.
    // 찾거나 방문한 곳만 볼 때는 결과가 바로 보이게 펼친다.
    final forced = q.isNotEmpty || _show == _Show.visited;
    final rows = <Object>[];
    if (locked.isNotEmpty && shown.isNotEmpty) rows.add(_Line.freeTitle);
    Country? last;
    for (final e in shown) {
      if (grouped && !identical(e.country, last)) {
        rows.add(last = e.country);
      }
      if (!grouped || forced || _open.contains(e.country.isoA2)) rows.add(e);
    }
    if (locked.isNotEmpty) rows..add(forced ? _Line.premiumTitle : _Line.premiumBand)..addAll(locked);

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: tr('Search'),
            hintStyle: TextStyle(color: Colors.grey.shade500),
            prefixIcon: Icon(Icons.search, color: widget.accent),
            suffixIcon: q.isEmpty
                ? null
                : IconButton(
                    icon: Icon(Icons.clear, color: Colors.grey.shade500),
                    onPressed: () => setState(_search.clear),
                  ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 26, 6),
        child: Row(children: [
          for (final s in _Show.values)
            Padding(padding: const EdgeInsets.only(right: 6), child: _filterChip(s)),
          Expanded(
            // 네 자리 수에도 두 줄로 꺾이지 않게 줄여서 한 줄로.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text('${seen.length} / ${entries.length}',
                  maxLines: 1,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: widget.accent)),
            ),
          ),
          // 전 세계 주·도 지도 (나라 화면에서 지역 보기로 바꿨을 때의 그 지도).
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CountriesMapScreen(initialShowRegions: true)),
            ),
            icon: Icon(Icons.public_rounded, size: 22, color: widget.accent),
            tooltip: tr('World map'),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
        ]),
      ),
      Expanded(
        child: rows.isEmpty
            ? Center(child: Text(tr('No matching regions.'), style: TextStyle(color: Colors.grey.shade600)))
            : ListView.builder(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(12, 4, 12, 24 + MediaQuery.paddingOf(context).bottom),
                itemCount: rows.length,
                itemBuilder: (context, i) => switch (rows[i]) {
                  final _Entry e => _tile(e, seen.contains(e), landmarks, visits, cities, grouped),
                  final Country c => _header(c, entries, seen, forced),
                  final _Locked l => _lockedRow(l),
                  _Line.freeTitle => _title(tr('Free'), jump: forced ? null : locked.length),
                  _Line.premiumTitle => _title(tr('Premium')),
                  _Line.premiumBand => _premiumBand(locked),
                  _ => const SizedBox.shrink(),
                },
              ),
      ),
    ]);
  }

  /// 구독해야 열리는 나라면 안내를 띄우고 true. (목록에는 잠긴 나라의 지역이 나오지 않지만 한 번 더 막는다)
  bool _locked(Country c) {
    if (CountryRegionAccess.isUnlocked(c.isoA2)) return false;
    showCountryRegionsPremiumDialog(context, country: c);
    return true;
  }

  /// 잠긴 나라들: 기록이 남아 있는 나라, 가 본 나라, 나머지 순서. 찾을 때는 지역 이름이 맞아도 나라만 나온다.
  List<_Locked> _lockedCountries(List<_Entry> all, SubregionProvider visits, String q) {
    final by = <String, _Locked>{};
    for (final e in all) {
      if (CountryRegionAccess.isUnlocked(e.country.isoA2)) continue;
      final l = by[e.country.isoA2] ??= _Locked(e.country);
      l.regions.add(e.region);
      if (visits.isRegionVisited(e.country.isoA3, e.region)) l.saved++;
      if (!l.matches && (q.isEmpty || _matches(e, q))) l.matches = true;
    }
    final been = context.read<CountryProvider>().visitedCountries;
    int rank(_Locked l) => l.saved > 0 ? 0 : been.contains(l.country.name) ? 1 : 2;
    return [
      for (final l in by.values)
        if (l.matches && (_show == _Show.all || l.saved > 0)) l,
    ]..sort((a, b) {
        final d = rank(a).compareTo(rank(b));
        return d != 0 ? d : a.country.name.compareTo(b.country.name);
      });
  }

  /// 잠긴 나라가 시작되는 곳까지 내려간다. 목록은 보이는 만큼만 그려지므로 나타날 때까지 한 화면씩 내린다.
  Future<void> _toPremium() async {
    for (var i = 0; i < 300 && mounted && _scroll.hasClients && _premiumKey.currentContext == null; i++) {
      final p = _scroll.position;
      if (p.pixels >= p.maxScrollExtent) break;
      _scroll.jumpTo((p.pixels + p.viewportDimension).clamp(0, p.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
    final target = _premiumKey.currentContext;
    if (target != null && target.mounted) {
      await Scrollable.ensureVisible(target, alignment: 0.1, duration: const Duration(milliseconds: 250));
    }
  }

  Widget _title(String text, {int? jump}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 0, 0),
        child: SizedBox(
          height: 40,
          child: Row(children: [
            Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.black87)),
            const SizedBox(width: 12),
            Expanded(
              child: jump == null
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _toPremium,
                        style: TextButton.styleFrom(
                          foregroundColor: kRegionLockColor,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(
                            child: Text(tr('$jump more with Premium'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(width: 2),
                          const Icon(Icons.arrow_downward_rounded, size: 16),
                        ]),
                      ),
                    ),
            ),
          ]),
        ),
      );

  Widget _premiumBand(List<_Locked> locked) {
    final regions = NumberFormat.decimalPattern('en_US').format(locked.fold<int>(0, (s, l) => s + l.regions.length));
    final art = locked.where((l) => _withArt.contains(l.country.isoA2.toUpperCase())).length;
    return Padding(
      key: _premiumKey,
      padding: const EdgeInsets.only(top: 14, bottom: 10),
      child: Material(
        color: kRegionLockColor,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showCountryRegionsPremiumDialog(context),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration:
                    BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.lock_open_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('${locked.length} more countries'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                  Text(art == 0 ? tr('$regions regions') : tr('$regions regions · $art Art Maps'),
                      style: const TextStyle(fontSize: 13, color: Colors.white)),
                ]),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                child: Text(tr('Premium'),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: kRegionLockColor)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _lockedRow(_Locked l) {
    final c = l.country;
    final details = [
      tr(regionCountLabel(l.regions)),
      if (_withArt.contains(c.isoA2.toUpperCase())) tr('Art Map'),
      if (l.saved > 0) tr('${l.saved} saved'),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE4EAED)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showCountryRegionsPremiumDialog(context, country: c),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 16, 9),
            child: Row(children: [
              _flag(c, Colors.grey),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(c.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Colors.black87)),
                  Text(details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                ]),
              ),
              const SizedBox(width: 10),
              Icon(Icons.lock_rounded, size: 18, color: Colors.grey.shade500, semanticLabel: tr('Premium')),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _flag(Country c, Color color) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: CachedNetworkImage(
          imageUrl: 'https://flagcdn.com/w160/${c.isoA2.toLowerCase()}.png',
          width: 34,
          height: 23,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => Icon(Icons.flag_outlined, color: color),
        ),
      );

  Widget _filterChip(_Show s) {
    final on = _show == s;
    return ChoiceChip(
      label: Text(tr(switch (s) { _Show.all => 'All', _Show.visited => 'Visited' })),
      selected: on,
      onSelected: (_) => setState(() => _show = s),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      backgroundColor: Colors.white,
      selectedColor: widget.accent.withOpacity(0.15),
      labelStyle: TextStyle(fontWeight: FontWeight.w600, color: on ? widget.accent : Colors.grey.shade700),
      side: BorderSide(color: on ? widget.accent : Colors.grey.shade300),
    );
  }

  Widget _tile(_Entry e, bool visited, Set<String> landmarks, SubregionProvider visits,
      CityProvider cities, bool grouped) {
    final names = e.info?.landmarks ?? const <String>[];
    final units = e.info?.unitCount ?? 0;
    return StateDexTile(
      key: ValueKey(e.region.stableKey),
      region: e.region,
      info: e.info,
      label: e.name,
      countryName: grouped ? null : e.country.name,
      visited: visited,
      seen: units == 0 ? names.where(landmarks.contains).length : visitedUnitCount(e.info!, e.region, cities, visits),
      total: units == 0 ? names.length : units,
      themeColor: e.country.themeColor ?? widget.accent,
      onTap: () {
        if (_locked(e.country)) return;
        showStateDetailSheet(
          context,
          country: e.country,
          region: e.region,
          info: e.info,
          regionTotal: _entries!.where((x) => identical(x.country, e.country)).length,
        );
      },
      onToggle: (v) async {
        if (_locked(e.country)) return;
        if (!v && !await confirmRegionRemoval(context, e.region, tr(e.name))) return;
        HapticFeedback.selectionClick();
        visits.setRegionVisited(e.country.isoA3, e.region, v);
      },
    );
  }

  /// 나라 머리줄: 누르면 펼치고 접는다. 오른쪽 숫자를 누르면 그 나라의 지도 화면.
  Widget _header(Country c, List<_Entry> entries, Set<_Entry> seen, bool forced) {
    final total = entries.where((e) => identical(e.country, c)).length;
    final count = seen.where((e) => identical(e.country, c)).length;
    final color = c.themeColor ?? widget.accent;
    final open = forced || _open.contains(c.isoA2);
    return Padding(
      padding: EdgeInsets.only(top: 4, bottom: open ? 8 : 4),
      child: Material(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: forced
              ? null
              : () {
                  if (!open && _locked(c)) return;
                  setState(() => open ? _open.remove(c.isoA2) : _open.add(c.isoA2));
                },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(children: [
              _flag(c, color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(tr(c.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.black87)),
              ),
              // 그림 지도로 바로 가는 단추. 지도 단추와 똑같이 같은 세로줄에 선다.
              if (_withArt.contains(c.isoA2.toUpperCase())) IconButton(
                onPressed: () => _locked(c) ? null : StateArtScreen.open(context, c),
                icon: Icon(Icons.auto_awesome_rounded, size: 18, color: color),
                tooltip: tr('Art Map'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
              ),
              TextButton(
                onPressed: () => _locked(c) ? null : StateDexScreen.open(context, c),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey.shade800,
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.map_outlined, size: 17, color: color),
                  const SizedBox(width: 5),
                  // 자릿수가 달라도 지도 아이콘이 한 줄로 서게 숫자 칸 너비를 고정한다.
                  SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(46),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text('$count/$total', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ]),
              ),
              if (!forced)
                Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600),
            ]),
          ),
        ),
      ),
    );
  }
}
