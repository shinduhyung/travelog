// lib/screens/state_dex_screen.dart
//
// StateDex: 한 나라의 주/도/현 도감. 나라 상세 화면의 "Regions" 카드에서 이어지며
// 같은 밝은 카드·나라 테마색·스위치 행 형식을 쓴다.
// - 상단 카드: 지역 지도(탭 → 주 상세), 방문 진행률, 랜드마크/유네스코 합계
// - "States" 섹션: 검색, 방문 필터, 정렬, 주 목록(실루엣 + 정보 + 방문 스위치)
// 데이터: AdminRegionRepository(경계) + StateDexRepository(정보)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/screens/state_art_screen.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/services/country_region_access.dart';
import 'package:jidoapp/utils/point_in_polygon.dart';
import 'package:jidoapp/utils/state_units.dart';
import 'package:jidoapp/widgets/country_region_access_gate.dart';
import 'package:jidoapp/widgets/state_dex/state_detail_sheet.dart';
import 'package:jidoapp/widgets/state_dex/state_dex_theme.dart';
import 'package:latlong2/latlong.dart';
import 'package:jidoapp/widgets/state_dex/confirm_region_removal.dart';
import 'package:provider/provider.dart';

enum _DexFilter { all, visited, notYet }

enum _DexSort { name, population, area, landmarks, progress }

class _DexData {
  _DexData(this.regions, this.info);
  final List<AdminRegion> regions;
  final Map<String, StateInfo> info;
}

Color _themeOf(BuildContext context, Country c) => c.themeColor ?? Theme.of(context).primaryColor;

class StateDexScreen extends StatefulWidget {
  const StateDexScreen({super.key, required this.country});
  final Country country;

  static Future<void> open(BuildContext context, Country country) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => StateDexScreen(country: country)),
      );

  @override
  State<StateDexScreen> createState() => _StateDexScreenState();
}

class _StateDexScreenState extends State<StateDexScreen> {
  late final Future<_DexData> _future;
  _DexFilter _filter = _DexFilter.all;
  _DexSort _sort = _DexSort.name;
  String _query = '';

  @override
  void initState() {
    super.initState();
    StateArt.countries().then((v) {
      if (mounted) setState(() => _hasArt = v.contains(widget.country.isoA2.toUpperCase()));
    });
    _future = Future.wait([
      AdminRegionRepository.regionsFor(widget.country.isoA2),
      StateDexRepository.infoFor(widget.country.isoA2),
    ]).then((r) {
      final regions = List<AdminRegion>.from(r[0] as List<AdminRegion>);
      final info = r[1] as Map<String, StateInfo>;
      regions.sort((a, b) => _name(a, info).compareTo(_name(b, info)));
      return _DexData(regions, info);
    });
  }

  /// 그림 지도가 있는 나라인가.
  bool _hasArt = false;

  static String _name(AdminRegion r, Map<String, StateInfo> info) => info[r.stableKey]?.displayName ?? r.name;

  void _openState(_DexData data, AdminRegion region) {
    showStateDetailSheet(
      context,
      country: widget.country,
      region: region,
      info: data.info[region.stableKey],
      regionTotal: data.regions.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final themeColor = _themeOf(context, widget.country);
    return Scaffold(
      backgroundColor: kStateDexBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: themeColor),
        title: FutureBuilder<_DexData>(
          future: _future,
          builder: (context, snap) => Text(
            tr('${widget.country.name} · ${snap.hasData ? StateDexRepository.dexTitle(snap.data!.regions) : 'StateDex'}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.bold, color: themeColor),
          ),
        ),
      ),
      body: SafeArea(top: false, child: FutureBuilder<_DexData>(
        future: _future,
        builder: (context, snap) {
          if (!snap.hasData) return Center(child: CircularProgressIndicator(color: themeColor));
          final data = snap.data!;
          if (data.regions.isEmpty) return Center(child: Text(tr('No regions found')));
          return CountryRegionAccessGate(
            countryIsoA2: widget.country.isoA2,
            countryName: widget.country.name,
            builder: (context) => _buildBody(context, data, themeColor),
          );
        },
      )),
    );
  }

  Widget _buildBody(BuildContext context, _DexData data, Color themeColor) {
    final sub = context.watch<SubregionProvider>();
    final landmarks = context.watch<LandmarksProvider>();
    final unesco = context.watch<UnescoProvider>();
    final cities = context.watch<CityProvider>();
    final iso3 = widget.country.isoA3;
    final typePlural = regionsWord(data.regions);

    bool visited(AdminRegion r) => sub.isRegionVisited(iso3, r);
    int lmTotal(AdminRegion r) => data.info[r.stableKey]?.landmarks.length ?? 0;
    int lmSeen(AdminRegion r) =>
        data.info[r.stableKey]?.landmarks.where(landmarks.visitedLandmarks.contains).length ?? 0;

    // 시·군·구 자료가 있는 나라는 랜드마크 대신 시·군·구를 센다.
    // 한 나라 안에서는 한 가지로만 센다.
    int units(AdminRegion r) => data.info[r.stableKey]?.unitCount ?? 0;
    final counted = data.regions.any((r) => units(r) > 0);
    int total(AdminRegion r) => counted ? units(r) : lmTotal(r);
    int seen(AdminRegion r) => !counted
        ? lmSeen(r)
        : units(r) == 0
            ? 0
            : visitedUnitCount(data.info[r.stableKey]!, r, cities, sub);
    final countLabel = !counted
        ? 'Landmarks'
        : data.info.values.where((i) => i.areas.isNotEmpty).firstOrNull?.areasLabel ?? 'Cities';

    final visitedCount = data.regions.where(visited).length;
    final all = data.regions.fold<int>(0, (s, r) => s + total(r));
    final allSeen = data.regions.fold<int>(0, (s, r) => s + seen(r));
    final allUnesco = <String>{for (final r in data.regions) ...?data.info[r.stableKey]?.unesco};
    final seenUnesco = allUnesco.where(unesco.visitedSites.contains).length;

    final q = _query.trim().toLowerCase();
    final shown = data.regions.where((r) {
      if (_filter == _DexFilter.visited && !visited(r)) return false;
      if (_filter == _DexFilter.notYet && visited(r)) return false;
      if (q.isEmpty) return true;
      final i = data.info[r.stableKey];
      return r.name.toLowerCase().contains(q) ||
          (i?.displayName.toLowerCase().contains(q) ?? false) ||
          (i?.capital?.toLowerCase().contains(q) ?? false) ||
          tr(i?.displayName ?? r.name).toLowerCase().contains(q);
    }).toList();
    int desc(int? a, int? b) => (b ?? -1).compareTo(a ?? -1);
    switch (_sort) {
      case _DexSort.name:
        break;
      case _DexSort.population:
        shown.sort((a, b) => desc(data.info[a.stableKey]?.population, data.info[b.stableKey]?.population));
      case _DexSort.area:
        shown.sort((a, b) => desc(data.info[a.stableKey]?.areaKm2, data.info[b.stableKey]?.areaKm2));
      case _DexSort.landmarks:
        shown.sort((a, b) => lmTotal(b).compareTo(lmTotal(a)));
      case _DexSort.progress:
        double p(AdminRegion r) => total(r) == 0 ? 0 : seen(r) / total(r);
        shown.sort((a, b) => p(b).compareTo(p(a)));
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        stateDexCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              _OverviewMap(
                country: widget.country,
                regions: data.regions,
                themeColor: themeColor,
                onTapRegion: (r) => _openState(data, r),
              ),
              // 나라별 그림·효과 화면. 원하는 사람만 열어 보게 지도 구석의 단추로만 둔다.
              if (_hasArt) PositionedDirectional(
                top: 6,
                end: 6,
                child: TextButton.icon(
                  onPressed: () => StateArtScreen.open(context, widget.country),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                  label: Text(tr('Art Map')),
                  style: TextButton.styleFrom(
                    foregroundColor: themeColor,
                    backgroundColor: Colors.white,
                    side: BorderSide(color: themeColor.withOpacity(0.25)),
                    shape: const StadiumBorder(),
                    minimumSize: const Size(48, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.touch_app_outlined, size: 14, color: Colors.grey.shade600),
              const SizedBox(width: 4),
              Expanded(
                child: Text(tr('Tap a region'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ),
            ]),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('$visitedCount',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: themeColor, height: 1.0)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 1),
                  child: Text(tr('/ ${data.regions.length} ${typePlural.toLowerCase()} visited'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade600)),
                ),
              ),
              Text('${(visitedCount * 100 / data.regions.length).round()}%',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.black87)),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: visitedCount / data.regions.length,
                minHeight: 6,
                backgroundColor: themeColor.withOpacity(0.12),
                valueColor: AlwaysStoppedAnimation<Color>(themeColor),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              _MiniStat(
                  icon: counted ? Icons.location_city : Icons.place_outlined,
                  value: '$allSeen / $all',
                  label: countLabel,
                  color: themeColor),
              const SizedBox(width: 8),
              _MiniStat(
                  icon: Icons.account_balance_outlined,
                  value: '$seenUnesco / ${allUnesco.length}',
                  label: 'UNESCO sites',
                  color: themeColor),
            ]),
          ]),
        ),
        stateDexSectionHeader(typePlural, Icons.map_outlined, themeColor,
            trailing: PopupMenuButton<_DexSort>(
              tooltip: tr('Sort'),
              icon: Icon(Icons.sort_rounded, color: themeColor),
              onSelected: (s) => setState(() => _sort = s),
              itemBuilder: (_) => [
                for (final e in const {
                  _DexSort.name: 'Name',
                  _DexSort.population: 'Population',
                  _DexSort.area: 'Area',
                  _DexSort.landmarks: 'Most landmarks',
                  _DexSort.progress: 'My progress',
                }.entries)
                  CheckedPopupMenuItem(value: e.key, checked: _sort == e.key, child: Text(tr(e.value))),
              ],
            )),
        TextField(
          decoration: InputDecoration(
            hintText: tr('Search'),
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            contentPadding: EdgeInsets.zero,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          for (final f in _DexFilter.values)
            ChoiceChip(
              label: Text(tr(switch (f) {
                _DexFilter.all => 'All',
                _DexFilter.visited => 'Visited',
                _DexFilter.notYet => 'Unvisited',
              })),
              selected: _filter == f,
              onSelected: (_) => setState(() => _filter = f),
              selectedColor: themeColor.withOpacity(0.15),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: _filter == f ? themeColor : Colors.grey.shade700,
              ),
              side: BorderSide(color: _filter == f ? themeColor : Colors.grey.shade300),
              showCheckmark: false,
            ),
        ]),
        const SizedBox(height: 10),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(tr('No matching regions.'), style: TextStyle(color: Colors.grey.shade600))),
          ),
        for (final r in shown)
          StateDexTile(
            region: r,
            info: data.info[r.stableKey],
            label: _name(r, data.info),
            visited: visited(r),
            seen: seen(r),
            total: total(r),
            themeColor: themeColor,
            onTap: () => _openState(data, r),
            onToggle: (v) async {
              if (!v && !await confirmRegionRemoval(context, r, tr(_name(r, data.info)))) return;
              HapticFeedback.selectionClick();
              sub.setRegionVisited(iso3, r, v);
            },
          ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.value, required this.label, required this.color});
  final IconData icon;
  final String value, label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(value,
                    maxLines: 1,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.black87)),
                Text(tr(label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ]),
            ),
          ]),
        ),
      );
}

// ── 상단 지도 (지역 카드와 같은 색: 방문 = 테마색, 미방문 = 회색, 흰 경계) ──

AdminRegion? _regionAt(LatLng p, List<AdminRegion> regions) {
  for (final r in regions) {
    if (isPointInRegion(p, r.polygonsData)) return r;
  }
  return null;
}

class _OverviewMap extends StatelessWidget {
  const _OverviewMap({
    required this.country,
    required this.regions,
    required this.themeColor,
    required this.onTapRegion,
  });

  final Country country;
  final List<AdminRegion> regions;
  final Color themeColor;
  final ValueChanged<AdminRegion> onTapRegion;

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubregionProvider>();
    final bounds = AdminRegionRepository.fitBoundsFor(country.isoA2, regions);
    final polys = <Polygon>[
      for (final r in regions)
        for (final piece in r.polygonsData)
          if (piece.isNotEmpty && piece.first.length >= 3)
            Polygon(
              points: piece.first,
              holePointsList: piece.length > 1 ? piece.sublist(1) : null,
              color: sub.isRegionVisited(country.isoA3, r) ? themeColor.withOpacity(0.85) : kStateDexUnvisited,
              borderColor: Colors.white,
              borderStrokeWidth: 0.8,
              isFilled: true,
            ),
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 250,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          border: Border.all(color: themeColor.withOpacity(0.15)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: FlutterMap(
            options: MapOptions(
              backgroundColor: const Color(0xFFF1F5F9),
              initialCameraFit: bounds == null ? null : CameraFit.bounds(
                      bounds: bounds,
                      padding: const EdgeInsets.fromLTRB(16, 44, 16, 14)), // 위쪽은 Art Map 단추 자리
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
              onTap: (_, p) {
                final r = _regionAt(p, regions);
                if (r != null) onTapRegion(r);
              },
            ),
            children: [PolygonLayer(polygons: polys)],
          ),
      ),
    );
  }
}

// ── 주 목록 행 (CountryDex 카드 형식) ───────────────────────────────────────

class StateDexTile extends StatelessWidget {
  const StateDexTile({
    super.key,
    this.countryName,
    required this.region,
    required this.info,
    required this.label,
    required this.visited,
    required this.seen,
    required this.total,
    required this.themeColor,
    required this.onTap,
    required this.onToggle,
  });

  final AdminRegion region;
  final StateInfo? info;
  final String label;

  /// 여러 나라를 섞어 보여 줄 때만: 둘째 줄에 나라 이름을 쓴다.
  final String? countryName;
  final bool visited;
  final int seen, total;
  final Color themeColor;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final flagged = info?.flag != null;
    final shape = RepaintBoundary(
      child: RegionSilhouette(
        outlines: regionOutlines(region),
        fill: visited ? themeColor.withOpacity(0.85) : const Color(0xFFC5CDD8),
        padding: flagged ? 1 : 4,
      ),
    );
    final details = [
      if (countryName != null) tr(countryName!),
      if (info?.capital != null) info!.capital!,
      if (info?.population != null) _compact(info!.population!),
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: visited ? themeColor.withOpacity(0.3) : Colors.grey.shade200,
          width: visited ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: visited ? themeColor.withOpacity(0.12) : Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(children: [
              Container(
                width: 64,
                height: 52,
                alignment: Alignment.center,
                decoration: flagged
                    ? null
                    : BoxDecoration(
                        color: visited ? themeColor.withOpacity(0.08) : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                child: flagged ? StateFlag(info: info!, width: 60, height: 42, alignment: Alignment.center) : shape,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: visited ? Colors.black87 : Colors.grey.shade700,
                      )),
                  if (details.isNotEmpty)
                    Text(tr(details),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
                  const SizedBox(height: 5),
                  Row(children: [
                    _chip((info?.units.isNotEmpty ?? false) ? Icons.location_city : Icons.place_outlined, '$seen/$total',
                        active: seen > 0),
                    if ((info?.unesco.length ?? 0) > 0) ...[
                      const SizedBox(width: 6),
                      _chip(Icons.account_balance_outlined, '${info!.unesco.length}'),
                    ],
                  ]),
                ]),
              ),
              if (flagged) SizedBox(width: 38, height: 38, child: shape),
              Switch(value: visited, onChanged: onToggle, activeColor: themeColor),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text, {bool active = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: active ? themeColor.withOpacity(0.1) : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: active ? themeColor : Colors.grey.shade500),
        const SizedBox(width: 3),
        Text(text,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: active ? themeColor : Colors.grey.shade500)),
      ]),
    );
  }

  static String _compact(int n) =>
      n >= 1000000 ? '${(n / 1000000).toStringAsFixed(1)}M' : n >= 1000 ? '${(n / 1000).round()}K' : '$n';
}

/// 지역 카드 안 입구 버튼. 나라 상세 화면의 "Cultural Landmarks" 같은 카테고리 버튼 형식.
class StateDexEntryButton extends StatelessWidget {
  const StateDexEntryButton({super.key, required this.country, required this.regions, required this.themeColor});
  final Country country;
  final List<AdminRegion> regions;
  final Color themeColor;

  @override
  Widget build(BuildContext context) {
    final title = StateDexRepository.dexTitle(regions);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: themeColor.withOpacity(0.25)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => CountryRegionAccess.isUnlocked(country.isoA2)
              ? StateDexScreen.open(context, country)
              : showCountryRegionsPremiumDialog(context, country: country),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: themeColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.grid_view_rounded, color: themeColor, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.grey),
            ]),
          ),
        ),
      ),
    );
  }
}
