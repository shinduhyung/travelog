// lib/widgets/city_rank_widgets.dart
//
// Shared pieces for every city stats ranking card:
//  - RankMetricDropdown: one dropdown instead of a wall of metric chips/tabs.
//  - CityRankRow: rank · flag · city · value + 6px continent-coloured bar.
//    Visited cities get a light grey background, a continent-coloured left
//    stripe and a bold name (design "B4").

import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

const Color _ink = Color(0xFF141414);
const Color _inkLight = Color(0xFFA5A5A0);
const Color _track = Color(0xFFF1F1EE);

const Map<String, Color> cityRankContinentColors = {
  'Asia': Color(0xFFF48FB1),
  'Europe': Color(0xFFFFCA28),
  'Africa': Color(0xFF8D6E63),
  'North America': Color(0xFF90CAF9),
  'South America': Color(0xFF66BB6A),
  'Oceania': Color(0xFFCE93D8),
};

Color cityRankContinentColor(City city, {Color fallback = const Color(0xFFBDBDBD)}) =>
    cityRankContinentColors[city.continent] ?? fallback;

const Map<String, String> _countryIso = {
  'Afghanistan': 'AF', 'Albania': 'AL', 'Algeria': 'DZ', 'Argentina': 'AR', 'Armenia': 'AM',
  'Australia': 'AU', 'Austria': 'AT', 'Azerbaijan': 'AZ', 'Bahrain': 'BH', 'Bangladesh': 'BD',
  'Belarus': 'BY', 'Belgium': 'BE', 'Bolivia': 'BO', 'Brazil': 'BR', 'Bulgaria': 'BG',
  'Cambodia': 'KH', 'Canada': 'CA', 'Chile': 'CL', 'China': 'CN', 'Colombia': 'CO',
  'Croatia': 'HR', 'Cuba': 'CU', 'Czech Republic': 'CZ', 'Czechia': 'CZ', 'Denmark': 'DK',
  'Ecuador': 'EC', 'Egypt': 'EG', 'Ethiopia': 'ET', 'Finland': 'FI', 'France': 'FR',
  'Georgia': 'GE', 'Germany': 'DE', 'Ghana': 'GH', 'Greece': 'GR', 'Guatemala': 'GT',
  'Hong Kong': 'HK', 'Hungary': 'HU', 'Iceland': 'IS', 'India': 'IN', 'Indonesia': 'ID',
  'Iran': 'IR', 'Iraq': 'IQ', 'Ireland': 'IE', 'Israel': 'IL', 'Italy': 'IT', 'Jamaica': 'JM',
  'Japan': 'JP', 'Jordan': 'JO', 'Kazakhstan': 'KZ', 'Kenya': 'KE', 'Kuwait': 'KW',
  'Lebanon': 'LB', 'Libya': 'LY', 'Luxembourg': 'LU', 'Macau': 'MO', 'Malaysia': 'MY',
  'Mexico': 'MX', 'Morocco': 'MA', 'Myanmar': 'MM', 'Nepal': 'NP', 'Netherlands': 'NL',
  'New Zealand': 'NZ', 'Nigeria': 'NG', 'Norway': 'NO', 'Pakistan': 'PK', 'Panama': 'PA',
  'Paraguay': 'PY', 'Peru': 'PE', 'Philippines': 'PH', 'Poland': 'PL', 'Portugal': 'PT',
  'Qatar': 'QA', 'Romania': 'RO', 'Russia': 'RU', 'Saudi Arabia': 'SA', 'Senegal': 'SN',
  'Serbia': 'RS', 'Singapore': 'SG', 'Slovakia': 'SK', 'Slovenia': 'SI', 'South Africa': 'ZA',
  'South Korea': 'KR', 'Korea': 'KR', 'Republic of Korea': 'KR', 'Spain': 'ES',
  'Sri Lanka': 'LK', 'Sudan': 'SD', 'Sweden': 'SE', 'Switzerland': 'CH', 'Syria': 'SY',
  'Taiwan': 'TW', 'Tanzania': 'TZ', 'Thailand': 'TH', 'Tunisia': 'TN', 'Turkey': 'TR',
  'Turkiye': 'TR', 'Ukraine': 'UA', 'United Arab Emirates': 'AE', 'UAE': 'AE',
  'United Kingdom': 'GB', 'UK': 'GB', 'United States': 'US', 'USA': 'US',
  'United States of America': 'US', 'Uruguay': 'UY', 'Uzbekistan': 'UZ', 'Venezuela': 'VE',
  'Vietnam': 'VN', 'Yemen': 'YE', 'Zimbabwe': 'ZW', 'North Korea': 'KP',
  'Democratic Republic of the Congo': 'CD', 'Congo': 'CG', 'Ivory Coast': 'CI',
  'Dominican Republic': 'DO', 'El Salvador': 'SV', 'Costa Rica': 'CR', 'Honduras': 'HN',
  'Nicaragua': 'NI', 'Puerto Rico': 'PR', 'Bosnia and Herzegovina': 'BA', 'Trinidad and Tobago': 'TT',
};

Map<String, String>? _nameToA2;
Map<String, String> _a3ToA2 = const {};

/// Best-effort ISO A2 for a city's flag: the city's own code (A2 or A3), the
/// country field when it already is a code, then the country name via the
/// app's country list, then a small alias table.
String cityRankIsoA2(City city, [BuildContext? context]) {
  if (_nameToA2 == null && context != null) {
    final cp = Provider.of<CountryProvider>(context, listen: false);
    final a2ToName = cp.isoA2ToCountryNameMap;
    if (a2ToName.isNotEmpty) {
      _nameToA2 = {for (final e in a2ToName.entries) _norm(e.value): e.key};
      _a3ToA2 = {for (final e in cp.isoA2ToIsoA3Map.entries) e.value: e.key};
    }
  }
  String? fromCode(String raw) {
    final c = raw.trim().toUpperCase();
    if (c.length == 2 && RegExp(r'^[A-Z]{2}$').hasMatch(c)) return c;
    if (c.length == 3) return _a3ToA2[c];
    return null;
  }
  final own = fromCode(city.countryIsoA2);
  if (own != null) return own;
  final country = city.country.trim();
  final asCode = fromCode(country);
  if (asCode != null) return asCode;
  return _isoForName(country);
}

String _isoForName(String country) {
  final base = country.replaceAll(RegExp(r'\s*\(.*\)\s*'), '').trim();
  return _countryIso[country] ?? _countryIso[base] ?? _nameToA2?[_norm(country)] ?? _nameToA2?[_norm(base)] ?? '';
}

/// Flags for a city. A shared/disputed country written as "A/B"
/// (e.g. "Israel/Palestine") gives both codes.
List<String> cityRankIsoCodes(City city, [BuildContext? context]) {
  final single = cityRankIsoA2(city, context);
  final country = city.country.trim();
  if (single.isEmpty && country.contains('/')) {
    final codes = country.split('/').map((p) => _isoForName(p.trim())).where((c) => c.isNotEmpty).take(2).toList();
    if (codes.isNotEmpty) return codes;
  }
  return single.isEmpty ? const [] : [single];
}

/// One flag, or two flags split along the diagonal at the same size.
class CityRankFlag extends StatelessWidget {
  final List<String> codes;
  final double width, height;
  const CityRankFlag({super.key, required this.codes, this.width = 22, this.height = 15});

  @override
  Widget build(BuildContext context) {
    Widget flag(String c) => SizedBox(width: width, height: height, child: CountryFlag.fromCountryCode(c));
    final child = codes.length < 2
        ? flag(codes.first)
        : Stack(children: [
            ClipPath(clipper: const _DiagonalClipper(upper: true), child: flag(codes[0])),
            ClipPath(clipper: const _DiagonalClipper(upper: false), child: flag(codes[1])),
          ]);
    return SizedBox(width: width, height: height, child: ClipRRect(borderRadius: BorderRadius.circular(3), child: child));
  }
}

class _DiagonalClipper extends CustomClipper<Path> {
  final bool upper;
  const _DiagonalClipper({required this.upper});
  @override
  Path getClip(Size s) => upper
      ? (Path()..moveTo(0, 0)..lineTo(s.width, 0)..lineTo(0, s.height)..close())
      : (Path()..moveTo(s.width, 0)..lineTo(s.width, s.height)..lineTo(0, s.height)..close());
  @override
  bool shouldReclip(covariant _DiagonalClipper old) => old.upper != upper;
}

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

/// Single dropdown that replaces the row/wrap of metric switches.
class RankMetricDropdown<T> extends StatelessWidget {
  final List<T> items;
  final T value;
  final String Function(T) label;
  final IconData Function(T)? icon;
  final ValueChanged<T> onChanged;

  const RankMetricDropdown({
    super.key,
    required this.items,
    required this.value,
    required this.label,
    required this.onChanged,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    Widget entry(T it, {bool selected = false}) => Row(children: [
          if (icon != null) ...[
            Icon(icon!(it), size: 17, color: _ink),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(tr(label(it)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: _ink)),
          ),
        ]);

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE8E8E4)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isExpanded: true,
          value: value,
          borderRadius: BorderRadius.circular(12),
          dropdownColor: Colors.white,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: _ink),
          selectedItemBuilder: (_) => items.map((it) => Align(alignment: Alignment.centerLeft, child: entry(it, selected: true))).toList(),
          items: items.map((it) => DropdownMenuItem<T>(value: it, child: entry(it, selected: it == value))).toList(),
          onChanged: (v) {
            if (v != null && v != value) onChanged(v);
          },
        ),
      ),
    );
  }
}

/// One ranking row (design B4).
class CityRankRow extends StatelessWidget {
  final int rank;
  final City city;
  final String valueText;
  final double barFraction;
  final bool visited;
  final Color? barColor;
  final VoidCallback? onTap;

  const CityRankRow({
    super.key,
    required this.rank,
    required this.city,
    required this.valueText,
    required this.barFraction,
    required this.visited,
    this.barColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cc = barColor ?? cityRankContinentColor(city);
    final flags = cityRankIsoCodes(city, context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
        decoration: BoxDecoration(
          color: visited ? const Color(0xFFF3F3EF) : Colors.transparent,
          // Always a 3px left edge so visited/unvisited rows stay aligned.
          border: Border(left: BorderSide(color: visited ? cc : Colors.transparent, width: 3)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(
              width: 26,
              child: Text('$rank',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _inkLight, fontFeatures: [FontFeature.tabularFigures()])),
            ),
            if (flags.isNotEmpty) ...[
              CityRankFlag(codes: flags),
              const SizedBox(width: 9),
            ],
            Expanded(
              child: Text(cityLabel(city.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: visited ? FontWeight.w800 : FontWeight.w500, color: _ink)),
            ),
            const SizedBox(width: 8),
            Text(tr(valueText),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink, fontFeatures: [FontFeature.tabularFigures()])),
          ]),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: LinearProgressIndicator(
                value: barFraction.clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: _track,
                valueColor: AlwaysStoppedAnimation<Color>(cc),
              ),
            ),
          ),
        ]),
      ),
      ),
      ),
    );
  }
}
