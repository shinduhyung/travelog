// 구 선택: 서울의 종로구, 성남의 분당구처럼 들른 구를 고른다. 고르지 않아도 된다.
// 도시 모달 본문(간 적 있는 모든 구)과 방문 기록 카드 안(그 방문에서 간 구)에 같이 쓴다.
// 구 자료가 없는 도시는 아무것도 그리지 않는다.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/state_dex.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/utils/point_in_polygon.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

class CityDistricts extends StatefulWidget {
  const CityDistricts({super.key, required this.city, required this.selected, required this.onToggle});

  final City city;

  /// 켜져 있는 구.
  final List<String> selected;
  final void Function(String district, bool visited) onToggle;

  @override
  State<CityDistricts> createState() => _CityDistrictsState();
}

class _CityDistrictsState extends State<CityDistricts> {
  List<String> _names = const [];
  AdminRegion? _region;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final city = widget.city;
    final rawIso2 = city.countryIsoA2.toUpperCase();
    final iso2 = StateDexRepository.regionCountryOfCityIso[rawIso2] ?? rawIso2;
    if (!StateDexRepository.supports(iso2)) return;
    final names = (await StateDexRepository.districtsFor(iso2))[city.name] ?? const <String>[];
    if (names.isEmpty) return;
    final fixed = (await StateDexRepository.cityFixFor(iso2))[city.name];
    final point = LatLng(city.latitude, city.longitude);
    AdminRegion? region;
    for (final r in await AdminRegionRepository.regionsFor(iso2)) {
      if (fixed != null ? r.stableKey == fixed : isPointInRegion(point, r.polygonsData)) {
        region = r;
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      _names = names;
      _region = region;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_names.isEmpty) return const SizedBox.shrink();
    final city = widget.city;
    Country? country;
    for (final c in context.read<CountryProvider>().allCountries) {
      if (c.isoA2.toUpperCase() != city.countryIsoA2.toUpperCase()) continue;
      country = c;
      break;
    }
    final accent = country?.themeColor ?? Theme.of(context).primaryColor;
    final picked = widget.selected;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Districts (optional)'), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, children: [
          for (final d in _names)
            FilterChip(
              label: Text(d),
              selected: picked.contains(d),
              showCheckmark: false,
              backgroundColor: Colors.white,
              selectedColor: accent,
              side: BorderSide(color: accent.withOpacity(0.35)),
              labelStyle: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: picked.contains(d) ? Colors.white : const Color(0xFF1F2937)),
              visualDensity: VisualDensity.compact,
              onSelected: (v) {
                HapticFeedback.selectionClick();
                widget.onToggle(d, v);
                // 구에 갔으면 그 지역에도 간 것이다.
                final region = _region;
                if (!v || country == null || region == null) return;
                final regions = context.read<SubregionProvider>();
                if (!regions.isRegionVisited(country.isoA3, region)) {
                  regions.setRegionVisited(country.isoA3, region, true);
                }
              },
            ),
        ]),
      ]),
    );
  }
}
