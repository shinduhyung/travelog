// lib/screens/landmark_stats_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:country_flags/country_flags.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ink = Color(0xFF1C1A17);
const _muted = Color(0xFF857F76);
const _line = Color(0xFFEDEAE4);
const _soft = Color(0xFFF2F0EC);
const _navy = Color(0xFF1D2A57);
const _gold = Color(0xFFFFE3A3);
const _rust = Color(0xFFC9501F);
const _teal = Color(0xFF1F6F68);
const _plum = Color(0xFF4B2A63);
const _art = 'assets/explore_art/stats_';

final _count = NumberFormat.decimalPattern('en_US');

String _percent(int visited, int total) {
  if (total == 0) return '0%';
  final value = visited / total * 100;
  return '${value.toStringAsFixed(value > 0 && value < 10 ? 1 : 0)}%';
}

double _share(int visited, int total) => total == 0 ? 0 : visited / total;

/// Visited and total number of places in one group.
class _Tally {
  int visited = 0;
  int total = 0;

  void add(bool isVisited) {
    total++;
    if (isVisited) visited++;
  }
}

const _continents = [
  ('Europe', 'europe', Color(0xFFC9501F)),
  ('Asia', 'asia', Color(0xFFB43F5E)),
  ('North America', 'north_america', Color(0xFF1F4C62)),
  ('South America', 'south_america', Color(0xFF1F6F68)),
  ('Africa', 'africa', Color(0xFFA55A1F)),
  ('Oceania', 'oceania', Color(0xFF215E78)),
];

/// Every landmark type, its silhouette and the colour that fills it.
const _silhouettes = [
  ('Ancient Site', 'ancient', Color(0xFFC9501F)),
  ('Modern History', 'modern_history', Color(0xFFB43F5E)),
  ('Archaeological Site', 'archaeological_site', Color(0xFF4B2A63)),
  ('Traditional Village', 'traditional_village', Color(0xFF1D2A57)),
  ('Castle', 'castle', Color(0xFF8A6D1F)),
  ('Palace', 'palace', Color(0xFF8E2F10)),
  ('Modern Architecture', 'modern_architecture', Color(0xFF1F4C62)),
  ('Tower', 'tower', Color(0xFF1F6F68)),
  ('Skyscraper', 'skyscraper', Color(0xFF155A52)),
  ('Bridge', 'bridge', Color(0xFFC9501F)),
  ('Gate', 'gate', Color(0xFFB43F5E)),
  ('Christian', 'christian', Color(0xFF4B2A63)),
  ('Islamic', 'islamic', Color(0xFF1D2A57)),
  ('Buddhist', 'buddhist', Color(0xFF8A6D1F)),
  ('Hindu', 'hindu', Color(0xFF8E2F10)),
  ('Other Religion', 'other_religion', Color(0xFF1F4C62)),
  ('Tomb', 'tomb', Color(0xFF1F6F68)),
  ('Museum', 'museum', Color(0xFF155A52)),
  ('Historical Square', 'historical_square', Color(0xFFC9501F)),
  ('Old Town', 'old_town', Color(0xFFB43F5E)),
  ('Urban Hub', 'urban_hub', Color(0xFF4B2A63)),
  ('University', 'university', Color(0xFF1D2A57)),
  ('Market', 'market', Color(0xFF8A6D1F)),
  ('Statue', 'statue', Color(0xFF8E2F10)),
  ('Park', 'park', Color(0xFF1F4C62)),
  ('Garden', 'garden', Color(0xFF1F6F68)),
  ('Harbor', 'harbor', Color(0xFF155A52)),
  ('Sea', 'sea', Color(0xFFC9501F)),
  ('Beach', 'beach', Color(0xFFB43F5E)),
  ('River', 'river', Color(0xFF4B2A63)),
  ('Lake', 'lake', Color(0xFF1D2A57)),
  ('Falls', 'falls', Color(0xFF8A6D1F)),
  ('Island', 'island', Color(0xFF8E2F10)),
  ('Mountain', 'mountain', Color(0xFF1F4C62)),
  ('Desert', 'desert', Color(0xFF1F6F68)),
  ('Volcano', 'volcano', Color(0xFF155A52)),
  ('Canyon', 'canyon', Color(0xFFC9501F)),
  ('Cave', 'cave', Color(0xFFB43F5E)),
  ('Geothermal', 'geothermal', Color(0xFF4B2A63)),
  ('Glacier', 'glacier', Color(0xFF1D2A57)),
  ('Jungle', 'jungle', Color(0xFF8A6D1F)),
  ('Unique Landscape', 'unique_landscape', Color(0xFF8E2F10)),
  ('Painting', 'painting', Color(0xFF1F4C62)),
  ('Artwork', 'artwork', Color(0xFF1F6F68)),
  ('Library', 'library', Color(0xFF155A52)),
  ('Bookstore', 'bookstore', Color(0xFFC9501F)),
  ('Filming Location', 'filming_location', Color(0xFFB43F5E)),
  ('Theater', 'theater', Color(0xFF4B2A63)),
  ('Performing Art', 'performing_art', Color(0xFF1D2A57)),
  ('Food', 'food', Color(0xFF8A6D1F)),
  ('Restaurant', 'restaurant', Color(0xFF8E2F10)),
  ('Brewery', 'brewery', Color(0xFF1F4C62)),
  ('Winery', 'winery', Color(0xFF1F6F68)),
  ('Cafe', 'cafe', Color(0xFF155A52)),
  ('Fast Food', 'fast_food', Color(0xFFC9501F)),
  ('Festival', 'festival', Color(0xFFB43F5E)),
  ('Event', 'event', Color(0xFF4B2A63)),
  ('Amusement Park', 'amusement_park', Color(0xFF1D2A57)),
  ('Football Stadium', 'football_stadium', Color(0xFF8A6D1F)),
  ('Zoo', 'zoo', Color(0xFF8E2F10)),
  ('Aquarium', 'aquarium', Color(0xFF1F4C62)),
  ('Cruise Tour', 'cruise_tour', Color(0xFF1F6F68)),
  ('Cable Car', 'cable_car', Color(0xFF155A52)),
];

class LandmarkStatsScreen extends StatefulWidget {
  const LandmarkStatsScreen({super.key});

  @override
  State<LandmarkStatsScreen> createState() => _LandmarkStatsScreenState();
}

class _LandmarkStatsScreenState extends State<LandmarkStatsScreen> {
  // 모든 메뉴 파일의 속성을 통합한 리스트
  final Map<String, List<String>> _attributeGroups = {
    'Cultural': [
      'Ancient Site', 'Modern History', 'Archaeological Site', 'Traditional Village',
      'Castle', 'Palace', 'Modern Architecture', 'Tower', 'Skyscraper',
      'Bridge', 'Gate', 'Christian', 'Islamic', 'Buddhist', 'Hindu', 'Other Religion',
      'Tomb', 'Museum', 'Historical Square', 'Old Town', 'Urban Hub', 'University',
      'Market', 'Statue', 'Park', 'Garden', 'Harbor'
    ],
    'Natural': [
      'Sea', 'Beach', 'River', 'Lake', 'Falls', 'Island', 'Mountain',
      'Desert', 'Volcano', 'Canyon', 'Cave', 'Geothermal', 'Glacier',
      'Jungle', 'Unique Landscape'
    ],
    'Activities': [
      'Painting', 'Artwork', 'Library', 'Bookstore', 'Filming Location',
      'Theater', 'Food', 'Restaurant', 'Brewery',
      'Cafe', 'Fast Food', 'Festival', 'Amusement Park',
      'Football Stadium', 'Zoo', 'Aquarium', 'Cruise Tour', 'Cable Car'
    ]
  };

  late Set<String> _selectedAttributes;
  bool _isInit = false;

  @override
  void initState() {
    super.initState();
    _selectedAttributes = {};
    _loadSavedFilters(); // 저장된 필터 불러오기
  }

  // SharedPreferences에서 필터 설정 불러오기
  Future<void> _loadSavedFilters() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? savedList = prefs.getStringList('stat_selected_attributes');
    if (!mounted) return;

    setState(() {
      if (savedList != null) {
        // 1. 저장된 값이 있다면 그것을 사용
        _selectedAttributes = savedList.toSet();
      } else {
        // 2. 저장된 값이 없다면(최초 실행) 기본 로직 적용
        // Cultural: 모두 포함
        _selectedAttributes.addAll(_attributeGroups['Cultural']!);

        // Natural: Sea, River, Jungle 제외하고 포함
        for (var attr in _attributeGroups['Natural']!) {
          if (attr != 'Sea' && attr != 'River' && attr != 'Jungle') {
            _selectedAttributes.add(attr);
          }
        }

        // Activities: 기본적으로 모두 제외 (아무것도 추가하지 않음)
      }
      _isInit = true;
    });
  }

  // 필터 변경 시 저장
  Future<void> _saveFilters() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('stat_selected_attributes', _selectedAttributes.toList());
  }

  void _showFilterSettings() {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                title:  Text(tr('Select Landmark Types'), style: TextStyle(fontWeight: FontWeight.w800)),
                content: SizedBox(
                  width: double.maxFinite,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: _attributeGroups.entries.map((group) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8.0),
                              child: Text(
                                  tr(group.key),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Theme.of(context).primaryColor,
                                    fontSize: 16,
                                  )
                              ),
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: group.value.map((attr) {
                                final isSelected = _selectedAttributes.contains(attr);
                                return FilterChip(
                                  label: Text(landmarkTypeLabel(attr), style: const TextStyle(fontSize: 12)),
                                  selected: isSelected,
                                  onSelected: (val) {
                                    setState(() {
                                      if (val) _selectedAttributes.add(attr);
                                      else _selectedAttributes.remove(attr);
                                    });
                                    _saveFilters(); // 변경 즉시 저장
                                    setDialogState(() {});
                                  },
                                );
                              }).toList(),
                            ),
                            const Divider(height: 30),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child:  Text(tr('Close'), style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              );
            }
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final landmarks = context.watch<LandmarksProvider>();
    final countries = context.watch<CountryProvider>();
    if (!_isInit || landmarks.isLoading || countries.isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final visited = landmarks.visitedLandmarks;
    final selected = [
      for (final l in landmarks.allLandmarks)
        if (l.attributes.any(_selectedAttributes.contains)) l,
    ];
    final continentOf = {
      for (final c in countries.allCountries) c.isoA3: c.continent,
    };

    final total = _Tally();
    final groups = {for (final g in _attributeGroups.keys) g: _Tally()};
    final continents = <String, _Tally>{};
    final types = <String, _Tally>{};
    final byCountry = <String, _Tally>{};
    for (final l in selected) {
      final seen = visited.contains(l.name);
      total.add(seen);
      for (final group in _attributeGroups.entries) {
        if (l.attributes.any(
            (a) => _selectedAttributes.contains(a) && group.value.contains(a))) {
          groups[group.key]!.add(seen);
        }
      }
      for (final a in l.attributes.toSet()) {
        if (_selectedAttributes.contains(a)) {
          (types[a] ??= _Tally()).add(seen);
        }
      }
      for (final iso in l.countriesIsoA3) {
        (byCountry[iso] ??= _Tally()).add(seen);
      }
      for (final name in {
        for (final iso in l.countriesIsoA3)
          if (continentOf[iso] != null) continentOf[iso]!,
      }) {
        (continents[name] ??= _Tally()).add(seen);
      }
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onFilter: _showFilterSettings),
              const SizedBox(height: 14),
              _Panorama(total),
              const SizedBox(height: 14),
              _GroupCards(groups),
              _Section(tr('Continents')),
              for (final (name, art, color) in _continents)
                if (continents[name] != null)
                  _ContinentPoster(
                      name: name,
                      art: art,
                      color: color,
                      tally: continents[name]!),
              if (types.isNotEmpty) ...[
                _Section(tr('By type')),
                _TypeSkyline(types),
              ],
              _TopLandmarks(selected),
              _Explorer(selected),
              _CountryRanking(
                tallies: byCountry,
                countries: countries.allCountries,
                visitedCountries: countries.visitedCountries,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onFilter});

  final VoidCallback onFilter;

  Widget _round(IconData icon, VoidCallback onTap, String label) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: _soft,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
                width: 40, height: 40, child: Icon(icon, size: 20, color: _ink)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _round(Icons.arrow_back_ios_new_rounded,
            () => Navigator.maybePop(context), tr('Back')),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                    AppLocale.instance.isEnglish
                        ? 'My Landmarks'
                        : '${tr('Landmarks')} ${tr('Stats')}',
                    maxLines: 1,
                    style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: _navy,
                        letterSpacing: -0.8)),
              ),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                    color: _navy, borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _round(Icons.tune_rounded, onFilter, tr('Select Landmark Types')),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Text(title,
            style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: _ink,
                letterSpacing: -0.3)),
      );
}

class _Bar extends StatelessWidget {
  const _Bar(this.value, {required this.color, this.background = _soft});

  final double value;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          // A first visit should still show on the bar.
          value: value == 0 ? 0 : value.clamp(0.03, 1.0),
          minHeight: 6,
          color: color,
          backgroundColor: background,
        ),
      );
}

/// "72 / 1,869", shrinking instead of wrapping.
class _Fraction extends StatelessWidget {
  const _Fraction(this.tally, {this.size = 24});

  final _Tally tally;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(
            text: _count.format(tally.visited),
            style: TextStyle(
                fontSize: size,
                fontWeight: FontWeight.w900,
                color: Colors.white),
            children: [
              TextSpan(
                text: ' / ${_count.format(tally.total)}',
                style: TextStyle(
                    fontSize: size * 0.54,
                    fontWeight: FontWeight.w800,
                    color: Colors.white70),
              ),
            ],
          ),
          maxLines: 1,
        ),
      );
}

class _Panorama extends StatelessWidget {
  const _Panorama(this.tally);

  final _Tally tally;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ColoredBox(
        color: const Color(0xFF111A3A),
        child: Column(
          children: [
            AspectRatio(
              // Crops most of the picture's flat foot, which the number sits on.
              aspectRatio: 358 / 192,
              child: Image.asset('${_art}panorama.webp',
                  fit: BoxFit.cover, alignment: Alignment.topCenter),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(_count.format(tally.visited),
                              style: const TextStyle(
                                  fontSize: 46,
                                  height: 1.05,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white)),
                        ),
                        Text('/ ${tr('${_count.format(tally.total)} landmarks')}',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFC9CDE4))),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(_percent(tally.visited, tally.total),
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: _gold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cultural and Natural posters, plus Activities once any of them is chosen.
class _GroupCards extends StatelessWidget {
  const _GroupCards(this.groups);

  final Map<String, _Tally> groups;

  static const _looks = {
    'Cultural': ('cultural', _rust),
    'Natural': ('natural', _teal),
    'Activities': ('activities', _plum),
  };

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final name in _looks.keys)
        if (groups[name]!.total > 0) name,
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, name) in shown.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: _card(name, groups[name]!, shown.length > 2)),
        ],
      ],
    );
  }

  Widget _card(String name, _Tally tally, bool narrow) {
    final (art, color) = _looks[name]!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 174 / 108,
              child: Image.asset('$_art$art.webp', fit: BoxFit.cover),
            ),
            Padding(
              padding: EdgeInsets.all(narrow ? 8 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tr(name),
                        maxLines: 1,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                  ),
                  _Fraction(tally, size: narrow ? 20 : 24),
                  const SizedBox(height: 4),
                  _Bar(_share(tally.visited, tally.total),
                      color: _gold, background: Colors.white24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContinentPoster extends StatelessWidget {
  const _ContinentPoster({
    required this.name,
    required this.art,
    required this.color,
    required this.tally,
  });

  final String name;
  final String art;
  final Color color;
  final _Tally tally;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 104,
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
          color: color, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tr(name),
                        maxLines: 1,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: Colors.white)),
                  ),
                  _Fraction(tally),
                  const SizedBox(height: 6),
                  _Bar(_share(tally.visited, tally.total),
                      color: _gold, background: Colors.white24),
                ],
              ),
            ),
          ),
          Image.asset('$_art$art.webp',
              width: 132, height: 104, fit: BoxFit.cover),
        ],
      ),
    );
  }
}

/// Silhouettes that fill up with colour as places are visited.
class _TypeSkyline extends StatelessWidget {
  const _TypeSkyline(this.types);

  final Map<String, _Tally> types;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = (constraints.maxWidth - 24) / 3;
      return Wrap(
        spacing: 12,
        runSpacing: 18,
        children: [
          for (final (name, art, color) in _silhouettes)
            if (types[name] != null)
              _silhouette(name, art, color, types[name]!, width),
        ],
      );
    });
  }

  Widget _silhouette(
      String name, String art, Color color, _Tally tally, double width) {
    final asset = '${_art}sil_$art.webp';
    // Keep a sliver of colour as soon as anything has been visited.
    final filled = tally.visited == 0
        ? 0.0
        : _share(tally.visited, tally.total).clamp(0.1, 1.0);
    return SizedBox(
      width: width,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _ink, width: 3))),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(asset,
                      color: const Color(0xFFE7DFD0), cacheWidth: 240),
                  ClipRect(
                    clipper: _BottomClipper(filled),
                    child:
                        Image.asset(asset, color: color, cacheWidth: 240),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          _typeName(landmarkTypeLabel(name), width),
          Text('${_count.format(tally.visited)} / ${_count.format(tally.total)}',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  /// Wraps between words only: a word wider than its cell shrinks the label.
  Widget _typeName(String label, double width) {
    const style = TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        color: _ink);
    return Builder(builder: (context) {
      final scaler = MediaQuery.textScalerOf(context);
      var widest = 0.0;
      for (final word in label.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(
              text: word, style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
      return Text(label,
          textAlign: TextAlign.center,
          style: widest > width
              ? style.copyWith(fontSize: 12.5 * width / widest * 0.98)
              : style);
    });
  }
}

class _BottomClipper extends CustomClipper<Rect> {
  const _BottomClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
      0, size.height * (1 - fraction), size.width, size.height);

  @override
  bool shouldReclip(_BottomClipper oldClipper) =>
      oldClipper.fraction != fraction;
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
                backgroundColor: _soft,
                foregroundColor: _navy,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            child: Text(tr(open ? 'Show less' : 'Show all'),
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
      );
}

class _Toggle<T> extends StatelessWidget {
  const _Toggle({
    required this.values,
    required this.selected,
    required this.onChanged,
  });

  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: _soft, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            for (final e in values.entries)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(e.key),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: e.key == selected ? _navy : null,
                        borderRadius: BorderRadius.circular(9)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tr(e.value),
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color:
                                  e.key == selected ? Colors.white : _muted)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.landmark);

  final Landmark landmark;

  @override
  Widget build(BuildContext context) {
    Widget blank(BuildContext _) => const ColoredBox(
        color: _soft, child: Icon(Icons.place_rounded, color: _muted));
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 48,
        height: 48,
        child: LandmarkFallbackImage(
          urls: landmarkImageUrlCandidates(landmark),
          placeholderBuilder: blank,
          emptyBuilder: blank,
        ),
      ),
    );
  }
}

class _TopLandmarks extends StatefulWidget {
  const _TopLandmarks(this.landmarks);

  final List<Landmark> landmarks;

  @override
  State<_TopLandmarks> createState() => _TopLandmarksState();
}

class _TopLandmarksState extends State<_TopLandmarks> {
  bool _byRating = false;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final ranked = [
      for (final l in widget.landmarks)
        if (_byRating ? (l.rating ?? 0) > 0 : l.visitDates.isNotEmpty) l,
    ]..sort((a, b) => _byRating
        ? (b.rating ?? 0).compareTo(a.rating ?? 0)
        : b.visitDates.length.compareTo(a.visitDates.length));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(tr('Top Landmarks')),
        _Toggle<bool>(
          values: const {false: 'By Number of Visits', true: 'By Ratings'},
          selected: _byRating,
          onChanged: (v) => setState(() => _byRating = v),
        ),
        if (ranked.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
                child: Text(tr('No data available.'),
                    style: const TextStyle(color: _muted))),
          ),
        for (final (i, l) in ranked.take(_all ? 50 : 3).indexed)
          InkWell(
            onTap: () => showLandmarkDetailSheet(context, l, _navy),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text('${i + 1}',
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: _muted)),
                  ),
                  _Thumb(l),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(l.name,
                        style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: _ink)),
                  ),
                  const SizedBox(width: 8),
                  if (_byRating) ...[
                    const Icon(Icons.star_rounded,
                        size: 16, color: Color(0xFFE9A300)),
                    Text((l.rating ?? 0).toStringAsFixed(1),
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, color: _navy)),
                  ] else
                    Text(
                        tr(l.visitDates.length == 1
                            ? '1 visit'
                            : '${l.visitDates.length} visits'),
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _navy)),
                ],
              ),
            ),
          ),
        if (ranked.length > 3)
          _MoreButton(open: _all, onTap: () => setState(() => _all = !_all)),
      ],
    );
  }
}

/// Finds places by name, continent or country and marks them visited.
class _Explorer extends StatefulWidget {
  const _Explorer(this.landmarks);

  final List<Landmark> landmarks;

  @override
  State<_Explorer> createState() => _ExplorerState();
}

class _ExplorerState extends State<_Explorer> {
  static const _limit = 30;

  final _search = TextEditingController();
  String? _continent;
  String? _iso;
  bool _alphabetical = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  InputDecoration _field({Widget? prefix, Widget? suffix, String? hint}) =>
      InputDecoration(
        isDense: true,
        filled: true,
        fillColor: _soft,
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: _muted),
        prefixIcon: prefix,
        suffixIcon: suffix,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
      );

  Widget _picker({
    required String? value,
    required String hint,
    required Map<String, String> items,
    required ValueChanged<String?>? onChanged,
  }) {
    final label = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(hint,
            maxLines: 1,
            style: const TextStyle(fontSize: 13, color: _muted)));
    return DropdownButtonFormField<String>(
      borderRadius: BorderRadius.circular(16),
      key: ValueKey('$hint $value ${items.length}'),
      initialValue: value,
      isExpanded: true,
      decoration: _field(),
      hint: label,
      disabledHint: label,
      items: [
        for (final e in items.entries)
          DropdownMenuItem(
            value: e.key,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(e.value,
                  style: const TextStyle(fontSize: 13, color: _ink)),
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final countries = context.watch<CountryProvider>().allCountries;
    final provider = context.watch<LandmarksProvider>();
    final inContinent = [
      for (final c in countries)
        if (c.continent == _continent) c,
    ]..sort((a, b) => a.name.compareTo(b.name));
    final isoInContinent = {for (final c in inContinent) c.isoA3};

    final query = _search.text.trim().toLowerCase();
    var results = <Landmark>[];
    if (query.isNotEmpty || _iso != null) {
      results = [
        for (final l in widget.landmarks)
          if ((query.isEmpty || l.name.toLowerCase().contains(query)) &&
              (_iso != null
                  ? l.countriesIsoA3.contains(_iso)
                  : _continent == null ||
                      l.countriesIsoA3.any(isoInContinent.contains)))
            l,
      ];
      if (_alphabetical) results.sort((a, b) => a.name.compareTo(b.name));
    }
    // A country is short enough to list in full; a name search may not be.
    final shown = query.isEmpty ? results : results.take(_limit).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(tr('Landmark Explorer')),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: _field(
            hint: tr('Search'),
            prefix: const Icon(Icons.search_rounded, color: _muted),
            suffix: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: tr('Clear'),
                    icon: const Icon(Icons.close_rounded, color: _muted),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _picker(
                value: _continent,
                hint: tr('Select Continent'),
                items: {for (final c in _continents) c.$1: tr(c.$1)},
                onChanged: (v) => setState(() {
                  _continent = v;
                  _iso = null;
                }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _picker(
                value: _iso,
                hint: tr('Select Country'),
                items: {for (final c in inContinent) c.isoA3: tr(c.name)},
                onChanged: inContinent.isEmpty
                    ? null
                    : (v) => setState(() => _iso = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _Toggle<bool>(
          values: const {false: 'Default', true: 'Alphabet'},
          selected: _alphabetical,
          onChanged: (v) => setState(() => _alphabetical = v),
        ),
        for (final l in shown) _result(provider, l),
        if (shown.length < results.length)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Center(
              child: Text('+${_count.format(results.length - shown.length)}',
                  style: const TextStyle(
                      color: _muted, fontWeight: FontWeight.w800)),
            ),
          ),
      ],
    );
  }

  Widget _result(LandmarksProvider provider, Landmark l) {
    final visited = provider.visitedLandmarks.contains(l.name);
    return Container(
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _line))),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => showLandmarkDetailSheet(context, l, _navy),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(l.name,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: _ink)),
              ),
            ),
          ),
          IconButton(
            tooltip: tr('Visited'),
            icon: Icon(
                visited
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: visited ? _teal : const Color(0xFFD1CCC3),
                size: 26),
            onPressed: () => _toggle(provider, l, visited),
          ),
        ],
      ),
    );
  }

  Future<void> _toggle(
      LandmarksProvider provider, Landmark l, bool visited) async {
    if (visited) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr('Confirm Removal')),
          content: Text(tr('Remove all records for ${l.name}?', entities: [l.name])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(tr('Cancel'))),
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(tr('Remove'),
                    style: const TextStyle(color: Colors.red))),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    provider.toggleVisitedStatus(l.name);
  }
}

class _CountryRanking extends StatefulWidget {
  const _CountryRanking({
    required this.tallies,
    required this.countries,
    required this.visitedCountries,
  });

  final Map<String, _Tally> tallies;
  final List<Country> countries;
  final Set<String> visitedCountries;

  @override
  State<_CountryRanking> createState() => _CountryRankingState();
}

enum _Metric { visits, percentage, sites }

class _CountryRankingState extends State<_CountryRanking> {
  _Metric _metric = _Metric.visits;
  bool _visitedOnly = false;
  bool _lowFirst = false;
  bool _all = false;

  num _value(_Tally t) => switch (_metric) {
        _Metric.visits => t.visited,
        _Metric.percentage => _share(t.visited, t.total),
        _Metric.sites => t.total,
      };

  @override
  Widget build(BuildContext context) {
    final ranked = [
      for (final c in widget.countries)
        if (widget.tallies[c.isoA3] != null &&
            (!_visitedOnly || widget.visitedCountries.contains(c.name)))
          (c, widget.tallies[c.isoA3]!),
    ]..sort((a, b) {
        final compare = _value(a.$2).compareTo(_value(b.$2));
        if (compare == 0) return a.$1.name.compareTo(b.$1.name);
        return _lowFirst ? compare : -compare;
      });
    final top = ranked.fold<num>(
        0, (most, e) => _value(e.$2) > most ? _value(e.$2) : most);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(tr('Country Rankings')),
        DropdownButtonFormField<_Metric>(
          initialValue: _metric,
          isExpanded: true,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: _soft,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
          ),
          items: [
            for (final (metric, label) in const [
              (_Metric.visits, 'By Visit Count'),
              (_Metric.percentage, 'By Visit Percentage'),
              (_Metric.sites, 'By Number of Sites'),
            ])
              DropdownMenuItem(
                value: metric,
                child: Text(tr(label),
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: _navy)),
              ),
          ],
          onChanged: (v) => setState(() => _metric = v ?? _metric),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _Toggle<bool>(
                values: const {false: 'All', true: 'Visited'},
                selected: _visitedOnly,
                onChanged: (v) => setState(() => _visitedOnly = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Toggle<bool>(
                values: const {false: 'High', true: 'Low'},
                selected: _lowFirst,
                onChanged: (v) => setState(() => _lowFirst = v),
              ),
            ),
          ],
        ),
        if (ranked.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
                child: Text(tr('No data found.'),
                    style: const TextStyle(color: _muted))),
          ),
        for (final (i, (country, tally))
            in ranked.take(_all ? ranked.length : 5).indexed)
          _row(i + 1, country, tally,
              top == 0 ? 0 : (_value(tally) / top).toDouble()),
        if (ranked.length > 5)
          _MoreButton(open: _all, onTap: () => setState(() => _all = !_all)),
      ],
    );
  }

  Widget _row(int rank, Country country, _Tally tally, double bar) {
    final color = _continents
        .firstWhere((c) => c.$1 == country.continent,
            orElse: () => ('', '', _navy))
        .$3;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('$rank',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: _muted)),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
                width: 30,
                height: 21,
                child: CountryFlag.fromCountryCode(country.isoA2)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(tr(country.name),
                          style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: _ink)),
                    ),
                    const SizedBox(width: 6),
                    if (_metric == _Metric.percentage)
                      Text('${_percent(tally.visited, tally.total)}  ',
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: _ink)),
                    Text('${tally.visited}/${tally.total}',
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: _muted)),
                  ],
                ),
                const SizedBox(height: 6),
                _Bar(bar, color: color),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
