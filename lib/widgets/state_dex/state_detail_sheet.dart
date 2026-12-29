// lib/widgets/state_dex/state_detail_sheet.dart
//
// 주/도 상세 모달. CountryDetailScreen과 같은 형식을 따른다:
// 흰 카드, 왼쪽 테마색 막대 섹션 헤더, 키-값 정보 줄, 스위치 줄,
// "Explore"의 펼치는 카테고리 버튼(Cultural/Natural/Activities/UNESCO).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/screens/cities_screen.dart' show showExternalCityDetailsModal;
import 'package:jidoapp/screens/country_detail_screen.dart' show CountryVisitDetailEditorTile;
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/point_in_polygon.dart';
import 'package:jidoapp/utils/state_units.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/landmark_photo.dart';
import 'package:jidoapp/widgets/country_region_access_gate.dart';
import 'package:jidoapp/widgets/state_dex/state_areas.dart';
import 'package:jidoapp/widgets/state_dex/state_dex_theme.dart';
import 'package:jidoapp/widgets/unesco_dossier_sheet.dart';
import 'package:jidoapp/widgets/unesco_temple_art.dart';
import 'package:latlong2/latlong.dart';
import 'package:jidoapp/widgets/state_dex/confirm_region_removal.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> showStateDetailSheet(
  BuildContext context, {
  required Country country,
  required AdminRegion region,
  required StateInfo? info,
  required int regionTotal,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: kStateDexBackground,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    // 열어 둔 채 구독이 끝나면 내용을 치우고 안내를 보여 준다.
    builder: (_) => CountryRegionAccessGate(
      countryIsoA2: country.isoA2,
      countryName: country.name,
      builder: (_) => _StateDetailSheet(country: country, region: region, info: info, regionTotal: regionTotal),
    ),
  );
}

// CountryDetailScreen과 같은 분류 기준.
const _naturalAttributes = {
  'Mountain', 'Volcano', 'Desert', 'River', 'Lake', 'Sea', 'Beach', 'Waterfall', 'Falls', 'Cave',
  'Island', 'Unique Landscape', 'Glacier', 'Canyon', 'Geothermal', 'Jungle',
};
const _activityAttributes = {
  'Painting', 'Artwork', 'Library', 'Bookstore', 'Filming Location', 'Theater', 'Performing Art',
  'Food', 'Restaurant', 'Brewery', 'Winery', 'Cafe', 'Fast Food', 'Festival', 'Event',
  'Amusement Park', 'Football Stadium', 'Zoo', 'Aquarium', 'Cruise Tour', 'Cable Car',
};

enum _LmGroup { cultural, natural, activities }

_LmGroup _groupOf(Landmark l) {
  if (l.attributes.isEmpty) return _LmGroup.cultural;
  if (l.attributes.any((a) => !_naturalAttributes.contains(a) && !_activityAttributes.contains(a))) {
    return _LmGroup.cultural;
  }
  if (l.attributes.any(_naturalAttributes.contains)) return _LmGroup.natural;
  return _LmGroup.activities;
}

final _num = NumberFormat.decimalPattern('en_US');

class _StateDetailSheet extends StatefulWidget {
  const _StateDetailSheet({required this.country, required this.region, required this.info, required this.regionTotal});

  /// 그림 화면에서 연 창에는 그림 카드를 넣지 않는다.
  final Country country;
  final AdminRegion region;
  final StateInfo? info;
  final int regionTotal;

  @override
  State<_StateDetailSheet> createState() => _StateDetailSheetState();
}

class _StateDetailSheetState extends State<_StateDetailSheet> {
  final Set<String> _expanded = {};
  bool _showAllCities = false;

  /// 나라 상세처럼 처음에는 큰 도시(구를 세는 지역은 구) 몇 곳만 보이고, 나머지는 눌러서 펼친다. 지도에는 늘 모두 찍힌다.
  static const _cityLimit = 8;
  List<City>? _cities;

  /// 도시 안의 구 (도시 키 → 구 이름들)와, 구를 펼쳐 둔 도시.
  Map<String, List<String>> _districts = const {};
  final Set<String> _districtsOpen = {};
  LatLngBounds? _bounds;

  StateInfo? get info => widget.info;
  String get name => info?.displayName ?? widget.region.name;
  Color get themeColor => widget.country.themeColor ?? Theme.of(context).primaryColor;


  @override
  void initState() {
    super.initState();
    _bounds = regionBounds(widget.region);
    _cityVisits.addListener(_onCityVisits);
    WidgetsBinding.instance.addPostFrameCallback((_) => _findCities());
  }

  @override
  void dispose() {
    _cityVisits.removeListener(_onCityVisits);
    super.dispose();
  }

  late final CityProvider _cityVisits = context.read<CityProvider>();
  Set<String>? _seenCities;

  /// 이 창에서 연 도시 창에 기록을 더해도, 도시에 갔으면 그 지역에도 간 것이다.
  void _onCityVisits() {
    final before = _seenCities, cities = _cities;
    if (before == null || cities == null || !mounted) return;
    final now = {for (final c in cities) if (_cityVisits.isVisited(c.name)) c.name};
    _seenCities = now;
    if (now.difference(before).isEmpty) return;
    final sub = context.read<SubregionProvider>();
    if (!sub.isRegionVisited(widget.country.isoA3, widget.region)) {
      sub.setRegionVisited(widget.country.isoA3, widget.region, true);
    }
  }

  // 이 주 안의 도시: 같은 나라 도시 중 경계 상자 → 폴리곤 판정, 인구순.
  // 경계에 걸친 도시는 원본 경계로 미리 정한 지역(cityFix)을 따른다.
  Future<void> _findCities() async {
    final fix = await StateDexRepository.cityFixFor(widget.region.countryIsoA2);
    final districts = await StateDexRepository.districtsFor(widget.region.countryIsoA2);
    if (!mounted) return;
    final b = _bounds;
    final seen = <String>{};
    final inside = <City>[];
    for (final c in context.read<CityProvider>().allCities) {
      final cityRegionIso = StateDexRepository.regionCountryOfCityIso[c.countryIsoA2] ?? c.countryIsoA2;
      if (cityRegionIso != widget.region.countryIsoA2) continue;
      final fixed = fix[c.name];
      if (fixed != null) {
        if (fixed == widget.region.stableKey && seen.add(c.name)) inside.add(c);
        continue;
      }
      if (b != null &&
          (c.latitude < b.south || c.latitude > b.north || c.longitude < b.west || c.longitude > b.east)) {
        continue;
      }
      if (!isPointInRegion(LatLng(c.latitude, c.longitude), widget.region.polygonsData)) continue;
      if (seen.add(c.name)) inside.add(c);
    }
    inside.sort((a, b) => b.population.compareTo(a.population));
    if (mounted) {
      setState(() {
        _cities = inside;
        _seenCities = {for (final c in inside) if (_cityVisits.isVisited(c.name)) c.name};
        _districts = districts;
      });
    }
  }

  List<Landmark> _landmarks(LandmarksProvider p) {
    final names = info?.landmarks.toSet() ?? const <String>{};
    if (names.isEmpty) return const [];
    final list = p.allLandmarks.where((l) => names.contains(l.name) && !l.hideFromCountryDetail).toList();
    final iso3 = widget.country.isoA3;
    list.sort((a, b) {
      final ra = a.getRankForCountry(iso3), rb = b.getRankForCountry(iso3);
      if ((ra > 0) != (rb > 0)) return ra > 0 ? -1 : 1;
      if (ra > 0 && rb > 0 && ra != rb) return ra.compareTo(rb);
      final ga = a.global_rank, gb = b.global_rank;
      if ((ga > 0) != (gb > 0)) return ga > 0 ? -1 : 1;
      if (ga > 0 && gb > 0 && ga != gb) return ga.compareTo(gb);
      return a.name.compareTo(b.name);
    });
    return list;
  }

  Future<bool> _confirmRemove(String label, int count) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Confirm Removal')),
          content: Text(tr('Are you sure you want to remove all $count visit records for $label?', entities: [label])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Yes, Remove'), style: const TextStyle(color: Colors.red)),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scroll) => Column(children: [
        Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(top: 12, bottom: 8),
          decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            children: [
              _headerCard(context),
              _recordsCard(context),
              stateDexCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ..._overview(),
                  ..._about(),
                  ..._mapSection(context),
                  ..._citySection(context),
                  ..._areaSection(context),
                ]),
              ),
              ..._topLandmarks(context),
              ..._explore(context),
              _credits(),
            ],
          ),
        ),
        // 하단 버튼 줄 뒤로 내용이 들어가지 않게 한다.
        SizedBox(height: MediaQuery.paddingOf(context).bottom),
      ]),
    );
  }

  // ── 상단 카드 (나라 상세의 방문 카드 형식) ──────────────────────────────

  Widget _headerCard(BuildContext context) {
    final sub = context.watch<SubregionProvider>();
    final lp = context.watch<LandmarksProvider>();
    final visited = sub.isRegionVisited(widget.country.isoA3, widget.region);
    final lms = _landmarks(lp);
    final units = info?.unitCount ?? 0;
    final total = units == 0 ? lms.length : units;
    final seen = units == 0
        ? lms.where((l) => lp.visitedLandmarks.contains(l.name)).length
        : visitedUnitCount(info!, widget.region, context.watch<CityProvider>(), sub);
    final type = info?.type ?? widget.region.typeLabel;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: themeColor.withOpacity(0.2), width: 1.5),
        boxShadow: [BoxShadow(color: themeColor.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 4))],
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (info?.flag != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StateFlag(info: info!, width: 60, height: 40),
                ),
              Text(tr(name),
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: themeColor, height: 1.15)),
              const SizedBox(height: 4),
              Text(
                  AppLocale.instance.isEnglish
                      ? '${type.isEmpty ? 'Region' : type} of ${widget.country.name}'
                      : tr(widget.country.name),
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
              if (info?.nickname != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('"${info!.nickname!}"',
                      style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Colors.grey.shade600)),
                ),
            ]),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 84,
            height: 72,
            child: RegionSilhouette(
              outlines: regionOutlines(widget.region),
              fill: visited ? themeColor.withOpacity(0.85) : const Color(0xFFC5CDD8),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Divider(height: 1, color: Colors.grey.shade200),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Icon(visited ? Icons.check_circle : Icons.radio_button_unchecked,
                color: visited ? themeColor : Colors.grey.shade400, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(tr(visited ? 'Visited' : 'Not visited yet'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
            Switch(
              value: visited,
              activeColor: themeColor,
              onChanged: (v) async {
                if (!v && !await confirmRegionRemoval(context, widget.region, tr(name))) return;
                HapticFeedback.selectionClick();
                sub.setRegionVisited(widget.country.isoA3, widget.region, v);
              },
            ),
          ]),
        ),
        if (total > 0) ...[
          const SizedBox(height: 4),
          Row(children: [
            Text(tr(units == 0
                ? 'Landmarks'
                : info!.areas.isNotEmpty
                    ? info!.areasLabel
                    : _countsDistricts
                        ? 'Districts'
                        : 'Cities'), style: TextStyle(fontSize: 13, color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('$seen / $total',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: themeColor)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: seen / total,
              minHeight: 6,
              backgroundColor: themeColor.withOpacity(0.12),
              valueColor: AlwaysStoppedAnimation<Color>(themeColor),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ]),
    );
  }

  // ── 방문 기록 (나라 상세와 같은 편집 타일: 날짜·사진·메모·도시) ─────────

  Widget _recordsCard(BuildContext context) {
    final sub = context.watch<SubregionProvider>();
    final records = sub.regionRecords(widget.region);
    final fg = stateDexOnColor(themeColor);
    return stateDexCard(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => sub.addRegionRecord(widget.country.isoA3, widget.region),
            icon: const Icon(Icons.add_circle_outline, size: 20),
            label: Text(tr('Add Visit Record')),
            style: ElevatedButton.styleFrom(
              backgroundColor: themeColor,
              foregroundColor: fg,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (records.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(child: Text(tr('No visits recorded.'), style: TextStyle(color: Colors.grey.shade600))),
          )
        else
          for (final (index, r) in records.indexed)
            CountryVisitDetailEditorTile(
              key: ValueKey('${widget.region.stableKey}_visit_${index}_${records.length}'),
              title: r.title.isNotEmpty ? r.title : '#${index + 1}',
              subtitle: _rangeText(r),
              range: r,
              themeColor: themeColor,
              country: widget.country,
              onSave: (updated) => sub.saveRegionRecord(widget.region, index, updated),
              onDelete: () => sub.removeRegionRecord(widget.country.isoA3, widget.region, index),
            ),
      ]),
    );
  }

  static String? _rangeText(DateRange r) {
    final f = DateFormat('yyyy-MM-dd');
    if (r.arrival != null && r.departure != null) return '${f.format(r.arrival!)} - ${f.format(r.departure!)}';
    if (r.arrival != null) return 'From ${f.format(r.arrival!)}';
    if (r.departure != null) return 'Until ${f.format(r.departure!)}';
    return null;
  }

  // ── 기본 정보 (나라 상세의 키-값 줄) ───────────────────────────────────

  Widget _infoRow(String key, String value, {String? note}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 2,
            child: Text(tr(key),
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.grey.shade700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: value),
                if (note != null && note.isNotEmpty)
                  TextSpan(text: '  $note', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
              ]),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black87),
            ),
          ),
        ]),
      );

  List<Widget> _overview() {
    final i = info;
    if (i == null) return const [];
    final total = widget.regionTotal;
    final cityLike = i.type == 'City' || i.type.contains('Municipality') || i.type.contains('Metropolitan');
    final density = (i.population != null && (i.areaKm2 ?? 0) > 0) ? (i.population! / i.areaKm2!).round() : null;
    return [
      stateDexSectionHeader('Overview', Icons.info_outline, themeColor),
      if (i.capital != null) _infoRow(cityLike ? 'Seat of government' : 'Capital', i.capital!),
      if (i.population != null)
        _infoRow('Population', _num.format(i.population),
            note: [
              if (i.populationRank != null) '#${i.populationRank}/$total',
              if (i.populationYear != null) '${i.populationYear}',
            ].join(' · ')),
      if (i.areaKm2 != null)
        _infoRow('Area', '${_num.format(i.areaKm2)} km²', note: i.areaRank == null ? null : '#${i.areaRank}/$total'),
      if (density != null) _infoRow('Density', '${_num.format(density)} /km²'),
      if (i.established != null)
        _infoRow(widget.country.isoA2 == 'US' ? 'Statehood' : 'Established', i.established!),
      if (i.highestPoint != null) _infoRow('Highest point', i.highestPoint!),
      if (i.timezones.isNotEmpty) _infoRow('Time zone', i.timezones.join(', ')),
      if (i.languages.isNotEmpty) _infoRow('Language', i.languages.join(', ')),
      if (i.motto != null) _infoRow('Motto', i.motto!),
    ];
  }

  List<Widget> _about() {
    final text = info?.summary;
    if (text == null || text.isEmpty) return const [];
    return [
      stateDexSectionHeader('About', Icons.menu_book_outlined, themeColor),
      Text(text, style: const TextStyle(fontSize: 14, height: 1.55, color: Colors.black87)),
      if (info?.wikipedia != null && !info!.ownAbout)
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Colors.grey.shade700, padding: EdgeInsets.zero),
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const Text('Wikipedia'),
          onPressed: () => launchUrl(Uri.parse(info!.wikipedia!), mode: LaunchMode.externalApplication),
        ),
    ];
  }

  // ── 지도 ───────────────────────────────────────────────────────────────

  List<Widget> _mapSection(BuildContext context) {
    final cities = _cities ?? const <City>[];
    void openFull() => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => _StateMapPage(
              title: name,
              region: widget.region,
              bounds: _bounds,
              cities: cities,
              themeColor: themeColor,
              capital: info?.capital,
            ),
          ),
        );
    return [
      stateDexSectionHeader('Map', Icons.map_outlined, themeColor,
          trailing: IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.open_in_full_rounded, color: themeColor, size: 20),
            tooltip: tr('Full screen'),
            onPressed: openFull,
          )),
      GestureDetector(
        onTap: openFull,
        child: Container(
          height: 220,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: themeColor.withOpacity(0.15)),
          ),
          clipBehavior: Clip.antiAlias,
          child: AbsorbPointer(
            child: _StateMap(
              region: widget.region,
              bounds: _bounds,
              cities: cities,
              themeColor: themeColor,
              capital: info?.capital,
              interactive: false,
            ),
          ),
        ),
      ),
    ];
  }

  // ── 주요 도시 (나라 상세와 같은 스위치 줄) ─────────────────────────────

  /// 서울·부산처럼 시·군 대신 구·군을 세는 지역.
  bool get _countsDistricts => info?.units.any((u) => u.contains('/')) ?? false;

  /// 도시 이름을 눌러 펼친 구마다의 방문 스위치. 서울·부산처럼 구·군을 세는 지역은 늘 보인다.
  List<Widget> _districtRows(String city, CityProvider cp, SubregionProvider sub) {
    final names = _districts[city] ?? const <String>[];
    if (names.isEmpty || !(_countsDistricts || _districtsOpen.contains(city))) return const [];
    return [
      Container(
        margin: const EdgeInsets.only(left: 8, bottom: 8),
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(border: Border(left: BorderSide(color: themeColor.withOpacity(0.25), width: 2))),
        child: Column(children: [
          for (final (i, d) in names.indexed)
            if (!_countsDistricts || _showAllCities || i < _cityLimit || cp.isDistrictVisited(city, d))
            Row(children: [
              Expanded(child: Text(d, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
              Switch(
                value: isStateUnitVisited(districtKey(city, d), cp),
                activeColor: themeColor,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  setDistrictVisited(city, d, v,
                      countryIsoA3: widget.country.isoA3, region: widget.region, cities: cp, regions: sub);
                },
              ),
              const SizedBox(width: 4),
            ]),
        ]),
      ),
    ];
  }

  List<Widget> _citySection(BuildContext context) {
    final cp = context.watch<CityProvider>();
    final sub = context.watch<SubregionProvider>();
    final units = info?.units ?? const <String>[];
    final cities = _cities;
    final out = <Widget>[
      stateDexSectionHeader(_countsDistricts ? 'Districts' : 'Cities', Icons.location_city, themeColor,
          trailing: cities == null
              ? null
              : Text(
                  units.isEmpty
                      ? '${cities.where((c) => cp.isVisited(c.name)).length} / ${cities.length}'
                      : '${visitedStateUnits(units, cp)} / ${units.length}',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: themeColor))),
    ];
    if (cities == null) {
      out.add(Padding(
        padding: const EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator(color: themeColor, strokeWidth: 2)),
      ));
      return out;
    }
    if (cities.isEmpty) {
      out.add(Text(tr('No cities here yet.'), style: TextStyle(color: Colors.grey.shade600)));
      return out;
    }
    bool capital(City c) => info?.capital != null && cityLabel(c.name) == info!.capital;
    // 주도와 이미 간 도시는 접혀 있어도 보인다.
    final shown = [
      for (final (i, c) in cities.indexed)
        if (_showAllCities || i < _cityLimit || capital(c) || cp.isVisited(c.name)) c,
    ];
    final total = _countsDistricts ? units.length : cities.length;
    for (final c in shown) {
      final isCapital = capital(c);
      out.add(_switchRow(
        title: '${cityLabel(c.name)} (${_compact(c.population)})',
        open: _countsDistricts || !_districts.containsKey(c.name) ? null : _districtsOpen.contains(c.name),
        onExpand: () => setState(
            () => _districtsOpen.contains(c.name) ? _districtsOpen.remove(c.name) : _districtsOpen.add(c.name)),
        star: isCapital,
        isVisited: cp.isVisited(c.name),
        onToggle: (v) async {
          if (!v) {
            final d = cp.visitDetails[c.name];
            if (d != null && d.visitDateRanges.isNotEmpty) {
              if (!await _confirmRemove(cityLabel(c.name), d.visitDateRanges.length)) return;
            }
          }
          cp.setVisitedStatus(c.name, v);
          // 도시에 갔으면 그 지역에도 간 것이다.
          if (v && !sub.isRegionVisited(widget.country.isoA3, widget.region)) {
            sub.setRegionVisited(widget.country.isoA3, widget.region, true);
          }
        },
        onDetail: () => showExternalCityDetailsModal(context, c),
      ));
      out.addAll(_districtRows(c.name, cp, sub));
    }
    if (total > _cityLimit) {
      out.add(InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _showAllCities = !_showAllCities),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(children: [
            Icon(Icons.checklist_rounded, size: 20, color: themeColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${tr(_countsDistricts ? 'See all districts' : 'See all cities')} ($total)',
                  style: TextStyle(fontWeight: FontWeight.w700, color: themeColor)),
            ),
            Icon(_showAllCities ? Icons.expand_less : Icons.expand_more, color: themeColor),
          ]),
        ),
      ));
    }
    return out;
  }

  // ── 시·군·구 (한국 밖) ─────────────────────────────────────────────────

  /// 앱 도시가 있는 곳이 먼저 온다. 이미 간 곳은 접혀 있어도 보이고, 많으면 찾기가 있는 화면에서 모두 본다.
  List<Widget> _areaSection(BuildContext context) {
    final areas = info?.areas ?? const <StateArea>[];
    if (areas.isEmpty) return const [];
    final cp = context.watch<CityProvider>();
    final sub = context.watch<SubregionProvider>();
    final label = info!.areasLabel;
    return [
      const SizedBox(height: 8),
      stateDexSectionHeader(label, Icons.holiday_village_outlined, themeColor,
          trailing: Text('${visitedUnitCount(info!, widget.region, cp, sub)} / ${areas.length}',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: themeColor))),
      for (final (i, a) in areas.indexed)
        if (i < _cityLimit || isAreaVisited(a, widget.region, cp, sub))
          StateAreaRow(area: a, country: widget.country, region: widget.region, color: themeColor),
      if (areas.length > _cityLimit)
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StateAreasPage(
                title: name,
                label: label,
                areas: areas,
                country: widget.country,
                region: widget.region,
                color: themeColor,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Row(children: [
              Icon(Icons.checklist_rounded, size: 20, color: themeColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${tr('See all')} (${areas.length})',
                    style: TextStyle(fontWeight: FontWeight.w700, color: themeColor)),
              ),
              Icon(Icons.chevron_right, color: themeColor),
            ]),
          ),
        ),
    ];
  }

  static String _compact(int n) =>
      n >= 1000000 ? '${(n / 1000000).toStringAsFixed(1)}M' : n >= 1000 ? '${(n / 1000).round()}K' : '$n';

  Widget _switchRow({
    required String title,
    required bool isVisited,
    required ValueChanged<bool> onToggle,
    required VoidCallback onDetail,
    Widget? leading,
    // Top Landmarks에 든 명소.
    bool highlighted = false,
    // 주도(도청 소재지)는 이름 뒤에 별.
    bool star = false,
    // 안에 구가 있는 도시: 이름을 누르면 펼친다. null이면 화살표가 없다.
    bool? open,
    VoidCallback? onExpand,
  }) {
    return Container(
      margin: highlighted ? const EdgeInsets.symmetric(vertical: 2) : null,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: highlighted
          ? BoxDecoration(
              color: themeColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: themeColor.withOpacity(0.25)),
            )
          : null,
      child: Row(children: [
        if (leading != null) ...[leading, const SizedBox(width: 12)],
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: open == null ? null : onExpand,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: open == null ? 0 : 44),
              child: Row(children: [
                Flexible(
                  child: Text(tr(title),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          height: 1.25,
                          fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
                          color: highlighted ? themeColor.withOpacity(0.9) : null)),
                ),
                if (star) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.star_rounded, size: 18, color: themeColor, semanticLabel: tr('Capital')),
                ],
                if (open != null)
                  Icon(open ? Icons.expand_less : Icons.expand_more,
                      size: 22, color: themeColor, semanticLabel: tr('Districts')),
              ]),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          color: themeColor,
          padding: const EdgeInsets.all(8),
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: onDetail,
          tooltip: tr('Details'),
        ),
        const SizedBox(width: 4),
        Switch(value: isVisited, onChanged: onToggle, activeColor: themeColor),
      ]),
    );
  }

  // ── 상위 랜드마크 가로 카드 ────────────────────────────────────────────

  List<Widget> _topLandmarks(BuildContext context) {
    final lp = context.watch<LandmarksProvider>();
    final byName = {for (final l in lp.allLandmarks) l.name: l};
    final top = [for (final n in info?.top ?? const <String>[]) if (byName[n] != null) byName[n]!];
    if (top.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        child: Text(tr('Top Landmarks'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
      ),
      SizedBox(
        height: 190,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          itemCount: top.length,
          itemBuilder: (context, i) {
            final l = top[i];
            final v = lp.visitedLandmarks.contains(l.name);
            return GestureDetector(
              onTap: () => showLandmarkDetailSheet(context, l, themeColor),
              child: Container(
                width: 150,
                margin: const EdgeInsets.only(right: 10, bottom: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: v ? themeColor : Colors.grey.shade200, width: v ? 2 : 1),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    height: 126,
                    child: Stack(fit: StackFit.expand, children: [
                      LandmarkPhoto(
                        urls: landmarkImageUrlCandidates(l),
                        placeholder: Container(color: Colors.grey.shade100),
                        fallback: Container(
                          color: themeColor.withOpacity(0.12),
                          child: Icon(Icons.landscape_rounded, color: themeColor, size: 32),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: themeColor, borderRadius: BorderRadius.circular(8)),
                          child: Text('${i + 1}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: stateDexOnColor(themeColor))),
                        ),
                      ),
                      if (v)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: CircleAvatar(
                            radius: 11,
                            backgroundColor: themeColor,
                            child: Icon(Icons.check, size: 14, color: stateDexOnColor(themeColor)),
                          ),
                        ),
                    ]),
                  ),
                  Container(
                    height: 50,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(l.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 16),
    ];
  }

  // ── Explore: 나라 상세와 같은 펼치는 카테고리 버튼 ────────────────────────

  List<Widget> _explore(BuildContext context) {
    final lp = context.watch<LandmarksProvider>();
    final up = context.watch<UnescoProvider>();
    final all = _landmarks(lp);
    final groups = {for (final g in _LmGroup.values) g: all.where((l) => _groupOf(l) == g).toList()};
    final unescoNames = info?.unesco.toSet() ?? const <String>{};
    final sites = up.allSites.where((s) => unescoNames.contains(s.name)).toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    if (all.isEmpty && sites.isEmpty) return const [];

    // Top Landmarks에 든 곳은 나라 상세처럼 색 띠로 밝히고, 그 순서대로 목록 위에 둔다.
    final top = info?.top ?? const <String>[];
    Widget lmCard(List<Landmark> list) => _listCard([
          for (final l in [
            for (final n in top) ...list.where((l) => l.name == n),
            ...list.where((l) => !top.contains(l.name)),
          ])
            _switchRow(
              title: l.name,
              highlighted: top.contains(l.name),
              leading: _thumb(LandmarkPhoto(
                urls: landmarkImageUrlCandidates(l),
                placeholder: Container(color: Colors.grey.shade100),
                fallback: Center(
                    child: Icon(Icons.circle, size: 12, color: top.contains(l.name) ? themeColor : Colors.grey.shade300)),
              )),
              isVisited: lp.visitedLandmarks.contains(l.name),
              onToggle: (_) => toggleLandmarkVisited(context, lp, l),
              onDetail: () => showLandmarkDetailSheet(context, l, themeColor),
            ),
        ]);

    final out = <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Text(tr('Explore'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
      ),
    ];
    void category(String key, String title, int count, IconData icon, Color color, Widget Function() body) {
      if (count == 0) return;
      final open = _expanded.contains(key);
      out.add(_categoryButton(
        title: title,
        subtitle: '$count ${key == 'unesco' ? 'sites' : 'locations'}',
        icon: icon,
        color: color,
        isExpanded: open,
        onTap: () => setState(() => open ? _expanded.remove(key) : _expanded.add(key)),
      ));
      if (open) out.add(body());
    }

    category('cultural', 'Cultural Landmarks', groups[_LmGroup.cultural]!.length, Icons.public, Colors.indigo,
        () => lmCard(groups[_LmGroup.cultural]!));
    category('natural', 'Natural Wonders', groups[_LmGroup.natural]!.length, Icons.landscape, Colors.green,
        () => lmCard(groups[_LmGroup.natural]!));
    category('activities', 'Activities', groups[_LmGroup.activities]!.length, Icons.local_activity, Colors.pink,
        () => lmCard(groups[_LmGroup.activities]!));
    category('unesco', 'UNESCO World Heritage', sites.length, Icons.account_balance, Colors.orange, () {
      return _listCard([
        for (final s in sites)
          _switchRow(
            title: s.displayName,
            leading: _thumb(UnescoArt(s, size: 44, fallback: _unescoFallback(s))),
            isVisited: up.visitedSites.contains(s.name),
            onToggle: (v) async {
              if (!v && s.visitDates.isNotEmpty) {
                if (!await _confirmRemove(s.displayName, s.visitDates.length)) return;
              }
              up.toggleVisitedStatus(s.name);
            },
            onDetail: () => showUnescoDossier(context, s),
          ),
      ]);
    });
    return out;
  }

  Widget _thumb(Widget child) =>
      ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 44, height: 44, child: child));

  Widget _unescoFallback(UnescoSite site) {
    final (icon, color) = switch (site.type) {
      'Natural' => (Icons.landscape, Colors.green),
      'Mixed' => (Icons.auto_awesome, const Color(0xFF00798C)),
      _ => (Icons.account_balance, Colors.orange),
    };
    return ColoredBox(color: color.withOpacity(0.14), child: Center(child: Icon(icon, size: 20, color: color)));
  }

  Widget _listCard(List<Widget> rows) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: themeColor.withOpacity(0.2)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(children: rows),
        ),
      );

  Widget _categoryButton({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isExpanded,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: color.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 2))],
        border: Border.all(color: isExpanded ? color : Colors.grey.shade200, width: isExpanded ? 2 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Text(tr(subtitle),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                ]),
              ),
              Icon(isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: Colors.grey),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _credits() => Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
        child: Text(tr(info?.ownAbout ?? false ? 'Facts: Wikidata (CC0)' : 'Facts: Wikidata (CC0) · Summary: Wikipedia (CC BY-SA)'),
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
      );
}

// ── 지도 위젯 ─────────────────────────────────────────────────────────────

class _StateMap extends StatelessWidget {
  const _StateMap({
    required this.region,
    required this.bounds,
    required this.cities,
    required this.themeColor,
    required this.interactive,
    this.capital,
  });

  final AdminRegion region;
  final LatLngBounds? bounds;
  final List<City> cities;
  final Color themeColor;
  final bool interactive;
  final String? capital;

  @override
  Widget build(BuildContext context) {
    final polys = <Polygon>[
      for (final piece in region.polygonsData)
        if (piece.isNotEmpty && piece.first.length >= 3)
          Polygon(
            points: piece.first,
            holePointsList: piece.length > 1 ? piece.sublist(1) : null,
            color: themeColor.withOpacity(0.12),
            borderColor: themeColor,
            borderStrokeWidth: 1.6,
            isFilled: true,
          ),
    ];
    return FlutterMap(
      options: MapOptions(
        backgroundColor: const Color(0xFFF1F5F9),
        initialCameraFit: bounds == null ? null : CameraFit.bounds(bounds: bounds!, padding: const EdgeInsets.all(22)),
        minZoom: 1,
        maxZoom: 14,
        interactionOptions: InteractionOptions(
          flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
        ),
      ),
      children: [
        PolygonLayer(polygons: polys),
        Builder(builder: _cityMarkers),
      ],
    );
  }

  Widget _cityMarkers(BuildContext context) {
    final named = interactive ? _namedCities(MapCamera.of(context)) : const <int>{};
    return MarkerLayer(markers: [
      // 작은 도시부터 그리고, 이름표가 있는 도시는 점들 위에 오게 한다.
      for (final labels in const [false, true])
        for (final (i, c) in cities.indexed.toList().reversed)
          if (labels == (named.contains(i) || cityLabel(c.name) == capital))
            Marker(
              point: LatLng(c.latitude, c.longitude),
              width: 160,
              height: 30,
              // 왼쪽 끝에서 10픽셀(점의 중심)이 실제 좌표에 오게 한다. centerRight로 두면 점이 오른쪽으로 밀린다.
              alignment: const Alignment(1 - 2 * 10 / 160, 0),
              child: _CityPin(
                name: cityLabel(c.name),
                capital: cityLabel(c.name) == capital,
                major: i < 3,
                showLabel: labels,
                color: themeColor,
              ),
            ),
    ]);
  }

  /// 이름을 적을 도시. 주도와 큰 도시부터 겹치지 않는 만큼만 적고, 확대하면 나머지도 나온다.
  Set<int> _namedCities(MapCamera camera) {
    final order = [for (var i = 0; i < cities.length; i++) i]
      ..sort((a, b) {
        final ca = cityLabel(cities[a].name) == capital, cb = cityLabel(cities[b].name) == capital;
        return ca == cb ? a.compareTo(b) : (ca ? -1 : 1);
      });
    final taken = <Rect>[];
    final out = <int>{};
    for (final i in order) {
      final p = camera.project(LatLng(cities[i].latitude, cities[i].longitude));
      if (!camera.pixelBounds.contains(p)) continue;
      final width = 34 + cityLabel(cities[i].name).length * 6.5;
      final box = Rect.fromLTWH(p.x - 8.0, p.y - 9.0, width, 18);
      if (taken.any(box.overlaps)) continue;
      taken.add(box);
      out.add(i);
    }
    return out;
  }
}

class _StateMapPage extends StatelessWidget {
  const _StateMapPage({
    required this.title,
    required this.region,
    required this.bounds,
    required this.cities,
    required this.themeColor,
    this.capital,
  });

  final String title;
  final AdminRegion region;
  final LatLngBounds? bounds;
  final List<City> cities;
  final Color themeColor;
  final String? capital;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kStateDexBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: themeColor),
        title: Text(tr(title), style: TextStyle(fontWeight: FontWeight.bold, color: themeColor)),
      ),
      body: SafeArea(
        top: false,
        child: _StateMap(
          region: region,
          bounds: bounds,
          cities: cities,
          themeColor: themeColor,
          capital: capital,
          interactive: true,
        ),
      ),
    );
  }
}

/// 지도 위 도시 표시: 흰 테두리 점 + 흰 알약 이름표. 주도는 테마색 별, 큰 도시는 큰 점.
class _CityPin extends StatelessWidget {
  const _CityPin({
    required this.name,
    required this.capital,
    required this.major,
    required this.showLabel,
    required this.color,
  });

  final String name;
  final bool capital, major, showLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double dot = capital ? 20 : (major ? 12 : 8);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      // 마커 기준점이 점의 중심에 오도록 왼쪽 여백을 맞춘다.
      SizedBox(
        width: 20,
        child: Center(
          child: capital
              ? Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 4, offset: const Offset(0, 1))],
                  ),
                  child: const Icon(Icons.star_rounded, size: 11, color: Colors.white),
                )
              : Tooltip(
                  message: name,
                  triggerMode: TooltipTriggerMode.tap,
                  preferBelow: false,
                  child: Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    color: major ? const Color(0xFF1F2937) : const Color(0xFF6B7280),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: major ? 2 : 1.5),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 3, offset: const Offset(0, 1))],
                  ),
                ),
                ),
        ),
      ),
      if (showLabel) ...[
        const SizedBox(width: 3),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.92),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 3, offset: const Offset(0, 1))],
            ),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: major || capital ? FontWeight.w800 : FontWeight.w600,
                color: capital ? color : const Color(0xFF1F2937),
              ),
            ),
          ),
        ),
      ],
    ]);
  }
}
