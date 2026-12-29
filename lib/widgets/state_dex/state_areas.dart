// 한국 밖의 시·군·구 한 줄과, 한 지역의 시·군·구를 모두 보고 찾는 화면.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/state_units.dart';
import 'package:jidoapp/widgets/country_region_access_gate.dart';
import 'package:jidoapp/widgets/state_dex/state_dex_theme.dart';
import 'package:provider/provider.dart';

class StateAreaRow extends StatelessWidget {
  const StateAreaRow({super.key, required this.area, required this.country, required this.region, required this.color});

  final StateArea area;
  final Country country;
  final AdminRegion region;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cities = context.watch<CityProvider>();
    final regions = context.watch<SubregionProvider>();
    // 이름이 단위와 같은 도시는 다시 적지 않는다.
    final inside = [for (final c in area.cities) if (cityLabel(c) != area.name) cityLabel(c)];
    // 안의 도시에 가서 켜진 곳은 도시 스위치로만 끈다.
    final byCity = isAreaVisitedByCity(area, cities);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(area.name, style: const TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w500)),
            if (inside.isNotEmpty)
              Text(inside.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ]),
        ),
        const SizedBox(width: 8),
        Switch(
          value: byCity || isAreaVisited(area, region, cities, regions),
          activeColor: color,
          onChanged: byCity
              ? null
              : (v) {
                  HapticFeedback.selectionClick();
                  setAreaVisited(area, v,
                      countryIsoA3: country.isoA3, region: region, cities: cities, regions: regions);
                },
        ),
      ]),
    );
  }
}

class StateAreasPage extends StatefulWidget {
  const StateAreasPage({
    super.key,
    required this.title,
    required this.label,
    required this.areas,
    required this.country,
    required this.region,
    required this.color,
  });

  final String title;
  final String label;
  final List<StateArea> areas;
  final Country country;
  final AdminRegion region;
  final Color color;

  @override
  State<StateAreasPage> createState() => _StateAreasPageState();
}

class _StateAreasPageState extends State<StateAreasPage> {
  late final List<StateArea> _sorted = [...widget.areas]..sort((a, b) => a.name.compareTo(b.name));
  String _query = '';

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final a in _sorted)
        if (q.isEmpty || a.name.toLowerCase().contains(q) || a.cities.any((c) => cityLabel(c).toLowerCase().contains(q))) a,
    ];
    return Scaffold(
      backgroundColor: kStateDexBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: widget.color),
        title: Text('${tr(widget.title)} · ${tr(widget.label)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: widget.color)),
      ),
      body: SafeArea(
        top: false,
        // 열어 둔 채 구독이 끝나면 내용을 치우고 안내를 보여 준다.
        child: CountryRegionAccessGate(
          countryIsoA2: widget.country.isoA2,
          countryName: widget.country.name,
          builder: (context) => Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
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
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(child: Text(tr('No matching regions.'), style: TextStyle(color: Colors.grey.shade600)))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: shown.length,
                      itemBuilder: (_, i) => StateAreaRow(
                        key: ValueKey(shown[i].name),
                        area: shown[i],
                        country: widget.country,
                        region: widget.region,
                        color: widget.color,
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}
