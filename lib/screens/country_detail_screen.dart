import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/utils/visit_years.dart';
import 'package:jidoapp/utils/storage_name.dart';
import 'package:jidoapp/screens/cities_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/widgets/city_tour_navigation.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

// Models
import 'package:jidoapp/models/country_info_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/widgets/landmark_photo.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/economy_data_model.dart';

// Providers
import 'package:jidoapp/providers/country_info_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/widgets/unesco_temple_art.dart';
import 'package:jidoapp/providers/economy_provider.dart';

// Widgets
import 'package:jidoapp/widgets/my_match_badge.dart';
import 'package:jidoapp/widgets/country_regions_section.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/unesco_dossier_sheet.dart';
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

/// 나라 정보의 도시 이름과 도시 데이터의 이름이 다른 곳(같은 도시).
const Map<String, String> _majorCityAliases = {
  'SA:Medina': 'Madinah',
  'MX:León': 'León de los Aldama',
  'GU:Dededo': 'Dededo Village',
};

/// 나라 정보의 주요 도시에 해당하는 도시. 같은 이름이 여러 나라에 있으면
/// 도시 데이터에서는 "이름(번호)"로 나뉘므로 나라 코드까지 맞는 것만 찾는다.
City? findMajorCity(Iterable<City> cities, String name, String countryIsoA2) {
  final iso = countryIsoA2.toUpperCase();
  final target = _majorCityAliases['$iso:$name'] ?? name;
  City? best, merged;
  final now = cityKeyNow(target);
  for (final city in cities) {
    if (now != target && city.name == now && city.countryIsoA2.toUpperCase() == iso) merged = city;
    if (city.countryIsoA2.toUpperCase() != iso || !city.name.startsWith(target)) continue;
    if (city.name.replaceFirst(RegExp(r'\(\d+\)$'), '') != target) continue;
    if (best == null || city.population > best.population) best = city;
  }
  return best ?? merged;
}

class CountryDetailScreen extends StatefulWidget {
  final Country country;

  const CountryDetailScreen({super.key, required this.country});

  @override
  State<CountryDetailScreen> createState() => _CountryDetailScreenState();
}

class _CountryDetailScreenState extends State<CountryDetailScreen> {
  // Expansion States for Explore Section
  bool _showAllCities = false;
  bool _isCulturalExpanded = false;
  bool _isNaturalExpanded = false;
  bool _isActivitiesExpanded = false;
  bool _isUnescoExpanded = false;

  final Set<String> _naturalAttributes = {
    'Mountain', 'Volcano', 'Desert', 'River', 'Lake', 'Sea', 'Beach',
    'Waterfall', 'Falls', 'Cave', 'Island', 'Unique Landscape', 'Glacier',
    'Canyon', 'Geothermal', 'Jungle'
  };

  final Set<String> _activityAttributes = {
    'Painting', 'Artwork', 'Library', 'Bookstore', 'Filming Location',
    'Theater', 'Performing Art', 'Food', 'Restaurant', 'Brewery', 'Winery',
    'Cafe', 'Fast Food', 'Festival', 'Event', 'Amusement Park',
    'Football Stadium', 'Zoo', 'Aquarium', 'Cruise Tour', 'Cable Car'
  };

  // Helper: Confirmation Dialog
  Future<bool> _showRemovalConfirmation(BuildContext context, String name, int count) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(tr('Confirm Removal'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.black87)),
        content: Text(
            tr('Are you sure you want to remove all $count visit records for $name?', entities: [name]),
            style: GoogleFonts.poppins(color: Colors.black54)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Cancel'), style: GoogleFonts.poppins(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Yes, Remove'), style: GoogleFonts.poppins(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ) ?? false;
  }

  // Data Fetching Logic

// Data Fetching Logic

  String _getDisplayCityName(Landmark landmark) {
    if (landmark.name == 'Öresund Bridge') {
      if (widget.country.isoA3 == 'SWE') return 'Malmö';
      if (widget.country.isoA3 == 'DNK') return 'Copenhagen';
    }
    return landmark.city;
  }

  // ── Landmark Hero Image (Firebase Storage: new_countrydex/) ─────────────
  // 이름 슬러그(파일명의 나머지 부분)만 뽑아내는 헬퍼.
  String _getLandmarkNameSlug(Landmark landmark) {
    return foldedSnake(landmark.name);
  }

  // 시도할 후보 URL 리스트를 반환.
  // 1) {iso}_{name} (기존 방식, iso 코드가 있을 때만)
  // 2) m_{name} (다국적/미매칭 랜드마크 대비 fallback)
  // 두 후보를 동시에 요청해서 먼저 성공하는 걸 사용한다 (_FallbackNetworkImage 참고).
  List<String> _getLandmarkImageUrlCandidates(Landmark landmark) {
    final snake = _getLandmarkNameSlug(landmark);
    if (snake.isEmpty) return [];

    const base = 'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/new_countrydex%2F';
    // Replaced painting files must bypass older letterboxed images in the cache.
    final suffix = landmark.attributes.any(
      (attribute) => attribute == 'Painting' || attribute == 'Artwork',
    )
        ? '.webp?alt=media&v=painting-square-20261023'
        : '.webp?alt=media';

    final List<String> fileNames = [];
    if (landmark.countriesIsoA3.isNotEmpty) {
      final iso = landmark.countriesIsoA3.first.toLowerCase();
      fileNames.add('${iso}_$snake');
    }
    fileNames.add('m_$snake');
    // 예전 방식(악센트 글자를 지움)으로 올라간 파일도 찾는다
    final legacy = legacySnake(landmark.name);
    if (legacy != snake) {
      if (landmark.countriesIsoA3.isNotEmpty) fileNames.add('${landmark.countriesIsoA3.first.toLowerCase()}_$legacy');
      fileNames.add('m_$legacy');
    }

    return fileNames.map((name) => '$base$name$suffix').toList();
  }

  Widget _buildLandmarkHeroImage(Landmark landmark) {
    final candidates = _getLandmarkImageUrlCandidates(landmark);
    if (candidates.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 1,
          child: _FallbackNetworkImage(
            urls: candidates,
            placeholderBuilder: (context) => Container(
              color: Colors.grey.shade100,
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            emptyBuilder: (context) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
  // ─────────────────────────────────────────────────────────────────────

  // 리스트(문화/자연/액티비티) 왼쪽에 보이는 작은 랜드마크 썸네일.
  // 이미지가 없으면 점(dot) 아이콘으로 fallback.
  Widget _buildSmallLandmarkThumb(Landmark item, bool isHighlighted, Color themeColor) {
    final candidates = _getLandmarkImageUrlCandidates(item);
    if (candidates.isEmpty) {
      return Icon(Icons.circle, size: 12, color: isHighlighted ? themeColor : Colors.grey[300]);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 44,
        height: 44,
        child: _FallbackNetworkImage(
          urls: candidates,
          placeholderBuilder: (context) => Center(
            child: SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 1.5, color: themeColor),
            ),
          ),
          emptyBuilder: (context) =>
              Icon(Icons.circle, size: 12, color: isHighlighted ? themeColor : Colors.grey[300]),
        ),
      ),
    );
  }
  // ─────────────────────────────────────────────────────────────────────
  List<Landmark> _getTop30Landmarks(List<Landmark> countryLandmarks) {
    final currentIso = widget.country.isoA3;

    final filtered = countryLandmarks.where((landmark) {
      final rank = landmark.getRankForCountry(currentIso);
      return rank > 0 && rank <= 30;
    }).toList();

    filtered.sort((a, b) =>
        a.getRankForCountry(currentIso).compareTo(b.getRankForCountry(currentIso)));
    return filtered;
  }

  // Helper to split landmarks into categories with Priority: Cultural -> Natural -> Activities
  Map<String, List<Landmark>> _categorizeLandmarks(List<Landmark> allCountryLandmarks) {
    final cultural = <Landmark>[];
    final natural = <Landmark>[];
    final activities = <Landmark>[];

    for (var l in allCountryLandmarks) {
      // 1. Cultural Check (Priority 1)
      // If it has any attribute distinct from natural/activity sets, treat as Cultural.
      bool isCultural = l.attributes.any((a) =>
      !_naturalAttributes.contains(a) && !_activityAttributes.contains(a));

      // 2. Natural Check (Priority 2)
      bool isNatural = l.attributes.any((a) => _naturalAttributes.contains(a));

      // 3. Activity Check (Priority 3)
      bool isActivity = l.attributes.any((a) => _activityAttributes.contains(a));

      if (isCultural) {
        cultural.add(l);
      } else if (isNatural) {
        // Now Natural takes precedence over Activities if both are present (and not cultural)
        natural.add(l);
      } else if (isActivity) {
        activities.add(l);
      } else {
        // Default / No attributes -> Cultural
        cultural.add(l);
      }
    }

    return {
      'cultural': cultural,
      'natural': natural,
      'activities': activities,
    };
  }

  List<UnescoSite> _getUnescoSitesForCountry(BuildContext context) {
    final unescoProvider = context.watch<UnescoProvider>();
    return unescoProvider.allSites.where((site) {
      return site.countriesIsoA3.contains(widget.country.isoA3);
    }).toList();
  }

  Widget _unescoArtFallback(UnescoSite site) {
    final (icon, color) = switch (site.type) {
      'Natural' => (Icons.landscape, Colors.green),
      'Mixed' => (Icons.auto_awesome, const Color(0xFF00798C)),
      _ => (Icons.account_balance, Colors.orange),
    };
    return ColoredBox(
      color: color.withOpacity(0.14),
      child: Center(child: Icon(icon, size: 20, color: color)),
    );
  }

  // Modal Logic (Full Detail Screens)

  void _showUnescoSiteDetailsModal(BuildContext context, UnescoSite site, Color themeColor) {
    showUnescoDossier(context, site);
  }

  // UI Builders

  Widget _buildSectionHeader(BuildContext context, String title, IconData icon, Color themeColor, {Widget? trailing}) {
    return Container(
      margin: const EdgeInsets.only(top: 20.0, bottom: 12.0),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: themeColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: themeColor, width: 4)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: themeColor),
          const SizedBox(width: 10),
          Expanded(child: Text(tr(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: themeColor))),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String key, String value, {bool isSub = false}) {
    return Padding(
      padding: EdgeInsets.only(left: isSub ? 16.0 : 0, top: 6.0, bottom: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(tr('${isSub ? '↳ ' : ''}$key'), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.grey.shade700))),
          const SizedBox(width: 12),
            Expanded(flex: 3, child: Text(key == 'Capital' ? value : tr(value), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black87))),
        ],
      ),
    );
  }

  Widget _buildListItem(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(margin: const EdgeInsets.only(top: 6), width: 6, height: 6, decoration: BoxDecoration(color: Colors.blue.shade400, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Expanded(child: Text(tr(text), style: const TextStyle(fontSize: 14, height: 1.5, color: Colors.black87))),
        ],
      ),
    );
  }

  /// Under the major cities: expands in place to every other city of the country,
  /// and opens the same cities on the map.
  List<Widget> _allCitiesRows(BuildContext context, CountryInfo info, Color themeColor) {
    final cityProvider = context.watch<CityProvider>();
    final shown = {
      for (final c in info.majorCities)
        findMajorCity(cityProvider.allCities, c.name, widget.country.isoA2)?.name ?? c.name,
    };
    final others = cityProvider.allCities
        .where((c) => c.countryIsoA2.toUpperCase() == widget.country.isoA2.toUpperCase() && !shown.contains(c.name))
        .toList()
      ..sort((a, b) => b.population.compareTo(a.population));
    if (others.isEmpty) return const [];
    return [
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _showAllCities = !_showAllCities),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Icon(Icons.checklist_rounded, size: 20, color: themeColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${tr('See all cities')} (${others.length + shown.length})',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: themeColor)),
              ),
              Icon(_showAllCities ? Icons.expand_less : Icons.expand_more, color: themeColor),
            ],
          ),
        ),
      ),
      if (_showAllCities)
        for (final city in others)
          _buildSyncableListItem(
            title: '${cityLabel(city.name)} (${_compactPopulation(city.population)})',
            subtitle: null,
            tourAction: CityTourIconButton(city: city.name, countryCode: city.countryIsoA2, color: themeColor),
            isVisited: cityProvider.visitedCities.contains(city.name),
            onToggle: (value) async {
              if (!value) {
                final details = cityProvider.visitDetails[city.name];
                if (details != null && details.visitDateRanges.isNotEmpty) {
                  if (!await _showRemovalConfirmation(context, cityLabel(city.name), details.visitDateRanges.length)) return;
                }
              }
              cityProvider.setVisitedStatus(city.name, value);
            },
            onDetailPressed: () => showExternalCityDetailsModal(context, city),
            themeColor: themeColor,
          ),
    ];
  }

  String _compactPopulation(int n) =>
      n >= 1000000 ? '${(n / 1000000).toStringAsFixed(1)}M' : n >= 1000 ? '${(n / 1000).round()}K' : '$n';

  Widget _buildSyncableListItem({
    required String title,
    String? subtitle,
    required bool isVisited,
    required ValueChanged<bool>? onToggle,
    required VoidCallback onDetailPressed,
    required Color themeColor,
    int? rank,
    Widget? leading,
    Widget? tourAction,
  }) {
    final bool showSubtitle = subtitle != null && subtitle.trim().isNotEmpty;

    final bool isHighlighted = rank != null && rank > 0;
    final luminance = themeColor.computeLuminance();
    final highlightTextColor = luminance > 0.35 ? Colors.black87 : Colors.white;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: isHighlighted
          ? BoxDecoration(
        color: themeColor.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: themeColor.withOpacity(0.25), width: 1),
      )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[
            leading,
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 이름 영역: 짧든 길든 항상 2줄 높이로 고정 → 카드 높이가 균일하게 유지되고
                // 넘치는 텍스트는 ...으로 잘림 (overflow 방지)
                SizedBox(
                  height: 40,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
                        color: isHighlighted ? themeColor.withOpacity(0.9) : null,
                      ),
                    ),
                  ),
                ),
                if (showSubtitle)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 0),
                    child: Text(tr(subtitle), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                  ),
              ],
            ),
          ),
          if (tourAction != null) tourAction,
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            color: themeColor,
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            iconSize: 24,
            onPressed: onDetailPressed,
            tooltip: tr('Details'),
          ),
          const SizedBox(width: 4),
          Switch(value: isVisited, onChanged: onToggle, activeColor: themeColor),
        ],
      ),
    );
  }

  // 1. Modified Top 30 Card (Correct Rank Display)

  Widget _buildTopLandmarkCardSimple(BuildContext context, Landmark landmark, LandmarksProvider provider, Color themeColor) {
    final isVisited = provider.visitedLandmarks.contains(landmark.name);

    // Derive a readable text color against themeColor background
    final luminance = themeColor.computeLuminance();
    final nameTextColor = luminance > 0.35 ? Colors.black87 : Colors.white;

    return GestureDetector(
      onTap: () => showLandmarkDetailSheet(context, landmark, themeColor).then((_) { if (mounted) setState(() {}); }),
      child: Container(
        width: 140,
        margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image area
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                    child: LandmarkPhoto(
                      urls: landmarkImageUrlCandidates(landmark),
                      width: double.infinity,
                      height: double.infinity,
                      placeholder: Container(
                        color: themeColor.withOpacity(0.12),
                        child: Center(child: CircularProgressIndicator(color: themeColor, strokeWidth: 2)),
                      ),
                      fallback: Container(
                        width: double.infinity,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          color: themeColor.withOpacity(0.12),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                        ),
                        child: Icon(Icons.landscape_outlined, color: themeColor.withOpacity(0.5), size: 36),
                      ),
                    ),
                  ),
                  // Rank badge (top-left)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Builder(builder: (_) {
                      final rank = landmark.getRankForCountry(widget.country.isoA3);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(tr('#$rank'), style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 11)),
                      );
                    }),
                  ),
                  // Visited check (top-right)
                  if (isVisited)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 4)],
                        ),
                        child: Icon(Icons.check_circle, color: themeColor, size: 16),
                      ),
                    ),
                ],
              ),
            ),
            // Name area — theme color background, always 2-line height
            Container(
              height: 48,
              width: double.infinity,
              decoration: BoxDecoration(
                color: isVisited ? themeColor : themeColor.withOpacity(0.85),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  landmark.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: nameTextColor,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 2. New Expandable Explore Buttons & Logic

  Widget _buildExpandableCategoryButton({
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
        boxShadow: [
          BoxShadow(color: color.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 2)),
        ],
        border: Border.all(color: isExpanded ? color : Colors.grey.shade200, width: isExpanded ? 2 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Text(tr(subtitle), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
                Icon(isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Sub-builders for specific lists

  Widget _buildListGroupedByCity(
      BuildContext context,
      List<Landmark> items,
      Set<String> visitedItems,
      Function(String) onToggleVisited,
      Color themeColor,
      ) {
    if (items.isEmpty) return  Padding(padding: EdgeInsets.all(16), child: Text(tr("No items found.")));

    final Map<String, List<Landmark>> cityBuckets = {};
    for (var item in items) {
      final displayCity = _getDisplayCityName(item);
      final city = (displayCity == 'Unknown' || displayCity == 'Unknown City')
          ? 'Unknown Location'
          : displayCity;
      cityBuckets.putIfAbsent(city, () => []).add(item);
    }

    final sortedCityKeys = cityBuckets.keys.toList()
      ..sort((a, b) {
        int countA = cityBuckets[a]!.length;
        int countB = cityBuckets[b]!.length;
        if (countA != countB) return countB.compareTo(countA);
        return a.compareTo(b);
      });

    final landmarksProvider = context.read<LandmarksProvider>();
    final currentIso = widget.country.isoA3;

    return Column(
      children: sortedCityKeys.map((cityKey) {
        var cityItems = cityBuckets[cityKey]!;

        cityItems.sort((a, b) {
          int rankA = a.getRankForCountry(currentIso);
          int rankB = b.getRankForCountry(currentIso);

          bool hasRankA = rankA > 0;
          bool hasRankB = rankB > 0;

          if (hasRankA && !hasRankB) return -1;
          if (!hasRankA && hasRankB) return 1;
          if (hasRankA && hasRankB) {
            return rankA.compareTo(rankB);
          }
          return a.name.compareTo(b.name);
        });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.grey.shade50,
              child: Text(cityKey == 'Unknown Location' ? tr(cityKey) : cityKey, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700, fontSize: 13)),
            ),
            ...cityItems.map((item) {
              final isVisited = visitedItems.contains(item.name);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _buildSyncableListItem(
                  title: item.name,
                  subtitle: null, // City shown as group header
                  isVisited: isVisited,
                  onToggle: (val) async {
                    if (!val) {
                      if (item.visitDates.isNotEmpty) {
                        bool confirm = await _showRemovalConfirmation(context, item.name, item.visitDates.length);
                        if (!confirm) return;
                      }
                    }
                    landmarksProvider.toggleVisitedStatus(item.name);
                  },
                  onDetailPressed: () => showLandmarkDetailSheet(context, item, themeColor).then((_) { if (mounted) setState(() {}); }),
                  themeColor: themeColor,
                  rank: item.getRankForCountry(currentIso),
                  leading: _buildSmallLandmarkThumb(item, isVisited, themeColor),
                ),
              );
            }),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildGroupedList(
      BuildContext context,
      List<Landmark> items,
      Set<String> visitedItems,
      Function(String) onToggleVisited,
      Color themeColor,
      {required Map<String, List<String>> groupingRules, required String defaultGroup}
      ) {
    if (items.isEmpty) return  Padding(padding: EdgeInsets.all(16), child: Text(tr("No items found.")));

    final Map<String, List<Landmark>> grouped = {};

    for (var item in items) {
      String group = defaultGroup;
      bool assigned = false;
      for (var entry in groupingRules.entries) {
        if (item.attributes.any((attr) => entry.value.contains(attr))) {
          group = entry.key;
          assigned = true;
          break;
        }
      }
      if (!assigned && defaultGroup == "NaturalAttribute") {
        for (var attr in item.attributes) {
          if (_naturalAttributes.contains(attr)) {
            group = attr == 'Waterfall' ? 'Falls' : attr;
            break;
          }
        }
        if (group == "NaturalAttribute") group = "Other Nature";
      }
      grouped.putIfAbsent(group, () => []).add(item);
    }

    final sortedKeys = grouped.keys.toList()..sort();
    final landmarksProvider = context.read<LandmarksProvider>();
    final currentIso = widget.country.isoA3;

    return Column(
      children: sortedKeys.map((key) {
        final categoryItems = grouped[key]!;

        final Map<String, List<Landmark>> cityBuckets = {};
        for (var item in categoryItems) {
          final displayCity = _getDisplayCityName(item);
          final city = (displayCity == 'Unknown' || displayCity == 'Unknown City')
              ? 'Unknown Location'
              : displayCity;
          cityBuckets.putIfAbsent(city, () => []).add(item);
        }

        final sortedCityKeys = cityBuckets.keys.toList()
          ..sort((a, b) {
            int countA = cityBuckets[a]!.length;
            int countB = cityBuckets[b]!.length;
            if (countA != countB) return countB.compareTo(countA);
            return a.compareTo(b);
          });

        List<Landmark> sortedItems = [];
        for (var cityKey in sortedCityKeys) {
          var cityItems = cityBuckets[cityKey]!;

          cityItems.sort((a, b) {
            int rankA = a.getRankForCountry(currentIso);
            int rankB = b.getRankForCountry(currentIso);

            bool hasRankA = rankA > 0;
            bool hasRankB = rankB > 0;

            if (hasRankA && !hasRankB) return -1;
            if (!hasRankA && hasRankB) return 1;
            if (hasRankA && hasRankB) {
              return rankA.compareTo(rankB);
            }
            return a.name.compareTo(b.name);
          });

          sortedItems.addAll(cityItems);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.grey.shade50,
              child: Text(key == 'Unknown Location' ? tr(key) : key, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700, fontSize: 13)),
            ),
            ...sortedItems.map((item) {
              final isVisited = visitedItems.contains(item.name);

              // City name hidden for non-cultural landmarks
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _buildSyncableListItem(
                  title: item.name,
                  subtitle: null,
                  isVisited: isVisited,
                  onToggle: (val) async {
                    if (!val) {
                      if (item.visitDates.isNotEmpty) {
                        bool confirm = await _showRemovalConfirmation(context, item.name, item.visitDates.length);
                        if (!confirm) return;
                      }
                    }
                    landmarksProvider.toggleVisitedStatus(item.name);
                  },
                  onDetailPressed: () => showLandmarkDetailSheet(context, item, themeColor).then((_) { if (mounted) setState(() {}); }),
                  themeColor: themeColor,
                  rank: item.getRankForCountry(currentIso),
                  leading: _buildSmallLandmarkThumb(item, isVisited, themeColor),
                ),
              );
            }),
          ],
        );
      }).toList(),
    );
  }

  // UNESCO Sorting Logic
  List<UnescoSite> _sortSitesByCityPopularity(List<UnescoSite> sites) {
    if (sites.isEmpty) return [];

    final Map<String, List<UnescoSite>> cityBuckets = {};
    for (var item in sites) {
      final city = (item.city == null || item.city == 'Unknown' || item.city == 'Unknown City')
          ? 'Unknown Location'
          : item.city!;
      cityBuckets.putIfAbsent(city, () => []).add(item);
    }

    final sortedCityKeys = cityBuckets.keys.toList()
      ..sort((a, b) {
        int countA = cityBuckets[a]!.length;
        int countB = cityBuckets[b]!.length;
        if (countA != countB) return countB.compareTo(countA);
        return a.compareTo(b);
      });

    List<UnescoSite> sortedItems = [];
    for (var cityKey in sortedCityKeys) {
      var cityItems = cityBuckets[cityKey]!;
      cityItems.sort((a, b) => a.displayName.compareTo(b.displayName));
      sortedItems.addAll(cityItems);
    }
    return sortedItems;
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final countryInfoProvider = context.watch<CountryInfoProvider>();
    final landmarksProvider = context.watch<LandmarksProvider>();
    final unescoProvider = context.watch<UnescoProvider>();

    final themeColor = widget.country.themeColor ?? Theme.of(context).primaryColor;

    // Data Preparation
    final allLandmarks = landmarksProvider.allLandmarks
        .where((landmark) =>
            !landmark.hideFromCountryDetail &&
            landmark.countriesIsoA3.contains(widget.country.isoA3))
        .toList();
    final topLandmarks = _getTop30Landmarks(allLandmarks);
    final categorized = _categorizeLandmarks(allLandmarks);
    final unescoSites = _getUnescoSitesForCountry(context);

    // Modified: Highly granular grouping for Activities to match menu screen
    final activityGrouping = {
      'Painting & Artworks': ['Painting', 'Artwork'],
      'Libraries & Bookstores': ['Library', 'Bookstore'],
      'Filming Locations': ['Filming Location'],
      'Theaters': ['Theater', 'Performing Art'],
      'National Dishes': ['Food'],
      'Restaurants': ['Restaurant'],
      'Breweries & Wineries': ['Brewery', 'Winery'],
      'Starbucks Reserve': ['Starbucks Reserve'],
      'Fast Food': ['Fast Food'],
      'Festivals & Events': ['Festival', 'Event'],
      'Amusement Parks': ['Amusement Park'],
      'Football Stadiums': ['Football Stadium'],
      'Zoos': ['Zoo'],
      'Aquariums': ['Aquarium'],
      'Cruise Tours': ['Cruise Tour'],
      'Cable Cars': ['Cable Car'],
    };

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: countryInfoProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildVisitLogCard(context),
              _buildCountryInfoCard(context, themeColor),

              const SizedBox(height: 12),

              // Top 30 Highlights
              if (topLandmarks.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.emoji_events_rounded, color: Colors.amber, size: 24),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          tr('Highlights in ${widget.country.name}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF111827),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 190,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    physics: const BouncingScrollPhysics(),
                    itemCount: topLandmarks.length,
                    itemBuilder: (context, index) {
                      return _buildTopLandmarkCardSimple(context, topLandmarks[index], landmarksProvider, themeColor);
                    },
                  ),
                ),
                const SizedBox(height: 32),
              ],

              // Explore Title Changed
               Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Text(
                  tr('Explore'),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF111827)),
                ),
              ),

              // 1. Cultural Landmarks (First Priority Display)
              _buildExpandableCategoryButton(
                title: 'Cultural Landmarks',
                subtitle: '${categorized['cultural']!.length} locations',
                icon: Icons.public,
                color: Colors.indigo,
                isExpanded: _isCulturalExpanded,
                onTap: () => setState(() => _isCulturalExpanded = !_isCulturalExpanded),
              ),
              if (_isCulturalExpanded)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: themeColor.withOpacity(0.2))),
                  child: _buildListGroupedByCity(
                      context,
                      categorized['cultural']!,
                      landmarksProvider.visitedLandmarks,
                      landmarksProvider.toggleVisitedStatus,
                      themeColor
                  ),
                ),

              // 2. Natural Wonders (Second Priority Display)
              _buildExpandableCategoryButton(
                title: 'Natural Wonders',
                subtitle: '${categorized['natural']!.length} locations',
                icon: Icons.landscape,
                color: Colors.green,
                isExpanded: _isNaturalExpanded,
                onTap: () => setState(() => _isNaturalExpanded = !_isNaturalExpanded),
              ),
              if (_isNaturalExpanded)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: themeColor.withOpacity(0.2))),
                  child: _buildGroupedList(
                      context,
                      categorized['natural']!,
                      landmarksProvider.visitedLandmarks,
                      landmarksProvider.toggleVisitedStatus,
                      themeColor,
                      groupingRules: {},
                      defaultGroup: "NaturalAttribute"
                  ),
                ),

              // 3. Activities (Third Priority Display)
              _buildExpandableCategoryButton(
                title: 'Activities',
                subtitle: '${categorized['activities']!.length} locations',
                icon: Icons.local_activity,
                color: Colors.pink,
                isExpanded: _isActivitiesExpanded,
                onTap: () => setState(() => _isActivitiesExpanded = !_isActivitiesExpanded),
              ),
              if (_isActivitiesExpanded)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: themeColor.withOpacity(0.2))),
                  child: _buildGroupedList(
                      context,
                      categorized['activities']!,
                      landmarksProvider.visitedLandmarks,
                      landmarksProvider.toggleVisitedStatus,
                      themeColor,
                      groupingRules: activityGrouping,
                      defaultGroup: "Other Activities"
                  ),
                ),

              // 4. UNESCO
              _buildExpandableCategoryButton(
                title: 'UNESCO World Heritage',
                subtitle: '${unescoSites.length} sites',
                icon: Icons.account_balance,
                color: Colors.orange,
                isExpanded: _isUnescoExpanded,
                onTap: () => setState(() => _isUnescoExpanded = !_isUnescoExpanded),
              ),
              if (_isUnescoExpanded)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: themeColor.withOpacity(0.2))),
                  child: Column(
                    children: unescoSites.isEmpty
                        ? [ Padding(padding: EdgeInsets.all(16), child: Text(tr("No UNESCO sites found.")))]
                        : ['Cultural', 'Natural', 'Mixed'].map((type) {
                      final rawSites = unescoSites.where((s) => s.type == type).toList();
                      if (rawSites.isEmpty) return const SizedBox.shrink();

                      final sortedSites = _sortSitesByCityPopularity(rawSites);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            color: Colors.grey.shade50,
                            child: Text(tr(type), style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700, fontSize: 13)),
                          ),
                          ...sortedSites.map((item) {
                            final isVisited = unescoProvider.visitedSites.contains(item.name);
                            String? subtitle = null; // City name hidden
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: _buildSyncableListItem(
                                // Same short name as the World Heritage list.
                                title: item.displayName,
                                leading: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: UnescoArt(item, size: 44, fallback: _unescoArtFallback(item)),
                                ),
                                subtitle: subtitle,
                                isVisited: isVisited,
                                onToggle: (val) async {
                                  if (!val) {
                                    if (item.visitDates.isNotEmpty) {
                                      bool confirm = await _showRemovalConfirmation(context, item.displayName, item.visitDates.length);
                                      if (!confirm) return;
                                    }
                                  }
                                  unescoProvider.toggleVisitedStatus(item.name);
                                },
                                onDetailPressed: () => _showUnescoSiteDetailsModal(context, item, themeColor),
                                themeColor: themeColor,
                              ),
                            );
                          }),
                        ],
                      );
                    }).toList(),
                  ),
                ),

              const SizedBox(height: 50),
            ],
          ),
        ),
      ),
    );
  }

  // Visit Log & Info Card Methods
  Widget _buildVisitLogCard(BuildContext context) {
    final countryProvider = context.watch<CountryProvider>();
    final visitDetails = countryProvider.visitDetails[widget.country.name];
    final isHomeCountry = countryProvider.homeCountryIsoA3 == widget.country.isoA3;
    final hasLived = visitDetails?.hasLived ?? false;
    final visitedCount = visitDetails?.visitDateRanges.length ?? 0;
    final totalVisitDuration = visitDetails?.totalDurationInDays() ?? 0;
    final isWishlisted = countryProvider.wishlistedCountries.contains(widget.country.name);

    final cardColor = widget.country.themeColor ?? Theme.of(context).primaryColor;
    final textColor = ThemeData.estimateBrightnessForColor(cardColor) == Brightness.dark ? Colors.white : Colors.black;

    final info = context.watch<CountryInfoProvider>().countryInfoMap[widget.country.isoA3];
    final int safetyLevel = info?.safetyLevel ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardColor.withOpacity(0.2), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: cardColor.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: SizedBox(
                              width: 32,
                              height: 24,
                              child: CountryFlag.fromCountryCode(
                                widget.country.isoA2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),

                          Flexible(
                            child: Text(
                              tr(widget.country.name),
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: cardColor,
                              ),
                            ),
                          ),

                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            tr('$visitedCount visits · $totalVisitDuration days'),
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          if (safetyLevel > 0) ...[
                            _buildSafetyBadge(safetyLevel),
                          ],
                          MyMatchBadge.country(
                            name: widget.country.name,
                            isoA2: widget.country.isoA2,
                          ),
                        ],
                      ),

                    ],
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: Colors.grey.shade200),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Flexible(child: InkWell(
                            onTap: () {
                              if (isHomeCountry) {
                                countryProvider.clearHomeCountry();
                              } else {
                                countryProvider.setHomeCountry(widget.country.name, widget.country.isoA3);
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isHomeCountry ? Icons.home_rounded : Icons.home_outlined,
                                    color: isHomeCountry ? cardColor : Colors.grey.shade400,
                                    size: 24,
                                  ),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      tr('Home'),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isHomeCountry ? cardColor : Colors.grey.shade600,
                                        fontWeight: isHomeCountry ? FontWeight.bold : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                          Flexible(child: InkWell(
                            onTap: () {
                              countryProvider.toggleLivedStatus(widget.country.name);
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    hasLived ? Icons.apartment_rounded : Icons.apartment_outlined,
                                    color: hasLived ? cardColor : Colors.grey.shade400,
                                    size: 24,
                                  ),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      tr('Lived'),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: hasLived ? cardColor : Colors.grey.shade600,
                                        fontWeight: hasLived ? FontWeight.bold : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                          Flexible(child: InkWell(
                            onTap: () {
                              countryProvider.toggleCountryWishlistStatus(widget.country.name);
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isWishlisted ? Icons.favorite : Icons.favorite_border,
                                    color: isWishlisted ? Colors.red : Colors.grey.shade400,
                                    size: 24,
                                  ),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      tr('Favorite'),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isWishlisted ? Colors.red : Colors.grey.shade600,
                                        fontWeight: isWishlisted ? FontWeight.bold : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Column(
                        children: [
                          _StarRating(
                            size: 20,
                            rating: visitDetails?.rating ?? 0.0,
                            onRatingChanged: (rating) {
                              countryProvider.setCountryRating(widget.country.name, rating);
                            },
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tr((visitDetails?.rating ?? 0) > 0
                                ? '${(visitDetails?.rating ?? 0).toStringAsFixed(1)}'
                                : 'Rate'),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.amber.shade800,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      countryProvider.addDateRange(widget.country.name);
                    },
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                    label:  Text(tr('Add Visit Record')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: cardColor,
                      foregroundColor: textColor,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (visitDetails != null && visitDetails.visitDateRanges.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Column(
                children: visitDetails.visitDateRanges.asMap().entries.map((entry) {
                  final index = entry.key;
                  final dateRange = entry.value;
                  final String title = dateRange.title.isNotEmpty ? dateRange.title : '#${index + 1}';

                  String subtitle = '';
                  if (dateRange.arrival != null && dateRange.departure != null) {
                    subtitle = '${DateFormat('yyyy-MM-dd').format(dateRange.arrival!)} - ${DateFormat('yyyy-MM-dd').format(dateRange.departure!)}';
                  } else if (dateRange.arrival != null) {
                    subtitle = 'From ${DateFormat('yyyy-MM-dd').format(dateRange.arrival!)}';
                  } else if (dateRange.departure != null) {
                    subtitle = 'Until ${DateFormat('yyyy-MM-dd').format(dateRange.departure!)}';
                  }

                  return CountryVisitDetailEditorTile(
                    key: ValueKey('${widget.country.name}_visit_${index}_$countryDateRangeRemovals'),
                    title: title,
                    subtitle: subtitle.isNotEmpty ? subtitle : null,
                    range: dateRange,
                    themeColor: cardColor,
                    country: widget.country,
                    onSave: (updatedRange) {
                      countryProvider.saveDateRange(widget.country.name, index, updatedRange);
                    },
                    onDelete: () {
                      countryProvider.removeDateRange(widget.country.name, index);
                    },
                  );
                }).toList(),
              ),
            )
          else
             Padding(
              padding: EdgeInsets.only(bottom: 16.0),
              child: Center(child: Text(tr('No visits recorded.'))),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // Helper Widget for Safety Badge
  Widget _buildSafetyBadge(int level) {
    Color color;
    String text;

    switch (level) {
      case 1:
        color = const Color(0xFF2ECC71);
        text = "Very Safe";
        break;
      case 2:
        color = const Color(0xFFF1C40F);
        text = "Generally Safe";
        break;
      case 3:
        color = const Color(0xFFE67E22);
        text = "Exercise Caution";
        break;
      case 4:
        color = const Color(0xFFE74C3C);
        text = "High Risk";
        break;
      case 5:
        color = const Color(0xFF2C2C2C);
        text = "Do Not Travel";
        break;
      default:
        return const SizedBox.shrink();
    }

    return Container(
      constraints: const BoxConstraints(minHeight: placeDetailBadgeMinHeight),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 6),
          Text(
            tr(text),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountryInfoCard(BuildContext context, Color themeColor) {
    final economyProvider = context.watch<EconomyProvider>();
    final info = context.watch<CountryInfoProvider>().countryInfoMap[widget.country.isoA3];

    final EconomyData? economyData = economyProvider.economyData
        .firstWhereOrNull((e) => e.isoA3 == widget.country.isoA3);

    final numberFormat = NumberFormat.decimalPattern('en_US');
    final compactCurrencyFormat = NumberFormat.compactSimpleCurrency(locale: 'en_US');
    final currencyFormat = NumberFormat.simpleCurrency(locale: 'en_US', decimalDigits: 0);

    String populationDisplay = numberFormat.format(widget.country.populationEst);
    String areaDisplay = '${numberFormat.format(widget.country.area)} km²';

    String gdpDisplay = 'N/A';
    String gdpPerCapitaDisplay = 'N/A';

    if (economyData != null) {
      double gdpRaw = economyData.gdpNominal * 1e9;
      gdpDisplay = compactCurrencyFormat.format(gdpRaw);

      if (widget.country.populationEst > 0) {
        double perCapita = gdpRaw / widget.country.populationEst;
        gdpPerCapitaDisplay = currencyFormat.format(perCapita);
      }
    }

    // 주/도 지역 지도 — 지역 데이터가 없는 국가는 스스로 숨겨진다.
    final regionsSection = CountryRegionsSection(
      country: widget.country,
      themeColor: themeColor,
      header: _buildSectionHeader(context, 'Regions', Icons.map_outlined, themeColor),
    );

    if (info == null) {
      return Container(
        margin: const EdgeInsets.only(bottom: 24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            regionsSection,
             Text(tr('No additional info available.')),
          ],
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            regionsSection,
            _buildSectionHeader(
              context,
              'Major Cities',
              Icons.location_city,
              themeColor,
              trailing: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: themeColor,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.map_outlined, size: 20),
                label: Text(tr('Map'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CitiesScreen(initialCountryIsoA3: widget.country.isoA3))),
              ),
            ),
            ...info.majorCities.map((city) {
              final cityProvider = context.watch<CityProvider>();
              final cityObj = findMajorCity(cityProvider.allCities, city.name, widget.country.isoA2);
              final isVisited = cityObj != null && cityProvider.visitedCities.contains(cityObj.name);
              final isAppDefinedCityInMapData = cityObj != null;

              return _buildSyncableListItem(
                title: '${cityLabel(city.name)} (${city.population})',
                subtitle: null,
                tourAction: cityObj == null
                    ? null
                    : CityTourIconButton(
                        city: cityObj.name,
                        countryCode: cityObj.countryIsoA2,
                        color: themeColor),
                isVisited: isVisited,
                onToggle: isAppDefinedCityInMapData
                    ? (value) async {
                  if (!value) {
                    final details = cityProvider.visitDetails[cityObj.name];
                    if (details != null && details.visitDateRanges.isNotEmpty) {
                      bool confirm = await _showRemovalConfirmation(context, cityLabel(city.name), details.visitDateRanges.length);
                      if (!confirm) return;
                    }
                  }
                  cityProvider.setVisitedStatus(cityObj.name, value);
                }
                    : null,
                onDetailPressed: () {
                  if (cityObj != null) {
                    showExternalCityDetailsModal(context, cityObj, description: city.description);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                       SnackBar(content: Text(tr('This city is not currently in the map database.'))),
                    );
                  }
                },
                themeColor: themeColor,
              );
            }),
            ..._allCitiesRows(context, info, themeColor),

            _buildSectionHeader(context, 'General Info', Icons.info_outline, themeColor),
            _buildInfoRow('Capital', info.capital),
            _buildInfoRow('Official Language', info.officialLanguage),
            _buildInfoRow('Currency', info.currency),
            _buildInfoRow('Population', populationDisplay),
            _buildInfoRow('Area', areaDisplay),
            _buildInfoRow('GDP', gdpDisplay),
            _buildInfoRow('GDP per Capita', gdpPerCapitaDisplay),

            _buildSectionHeader(context, 'Country History', Icons.history_edu, themeColor),
            if (info.history.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                child: Text(tr("History data unavailable."), style: TextStyle(color: Colors.grey.shade600, fontStyle: FontStyle.italic)),
              )
            else
              ...info.history.map((item) => _buildListItem(item)),

            _buildSectionHeader(context, 'Culture Highlights', Icons.palette_outlined, themeColor),
            ...info.cultureHighlights.map((item) => _buildListItem(item)),
            _buildSectionHeader(context, 'Transportation', Icons.train_outlined, themeColor),
            ...info.transportation.map((item) => _buildListItem(item)),
            _buildSectionHeader(context, 'Good to Know', Icons.lightbulb_outline, themeColor),
            ...info.goodToKnow.map((item) => _buildListItem(item)),
          ],
        ),
      ),
    );
  }
}

// Helper Classes

class _StarRating extends StatelessWidget {
  final double rating;
  final void Function(double) onRatingChanged;
  final double size;

  const _StarRating({
    required this.rating,
    required this.onRatingChanged,
    this.size = 28.0,
  });

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return RatingBar.builder(
      initialRating: rating,
      minRating: 0.5,
      direction: Axis.horizontal,
      allowHalfRating: true,
      itemCount: 5,
      itemSize: size,
      itemBuilder: (context, _) => const Icon(
        Icons.star,
        color: Colors.amber,
      ),
      onRatingUpdate: (rating) {
        onRatingChanged(rating);
      },
    );
  }
}

class CountryVisitDetailEditorTile extends StatefulWidget {
  final DateRange range;
  final ValueChanged<DateRange> onSave;
  final VoidCallback onDelete;
  final String title;
  final String? subtitle;
  final Color themeColor;
  final Country country;

  const CountryVisitDetailEditorTile({
    super.key,
    required this.range,
    required this.onSave,
    required this.onDelete,
    required this.title,
    this.subtitle,
    required this.themeColor,
    required this.country,
  });

  @override
  State<CountryVisitDetailEditorTile> createState() =>
      CountryVisitDetailEditorTileState();
}

class CountryVisitDetailEditorTileState extends State<CountryVisitDetailEditorTile> {
  late final TextEditingController _titleController;
  late final TextEditingController _memoController;
  late final TextEditingController _durationController;
  late bool _isLayover;
  late bool _isTransfer;
  late List<String> _currentPhotos;
  late final TextEditingController _citiesController;

  final ExpansionTileController _expansionTileController = ExpansionTileController();
  bool _isEditMode = false;

  int? _arrivalYear, _arrivalMonth, _arrivalDay;
  int? _departureYear, _departureMonth, _departureDay;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _memoController = TextEditingController();
    _durationController = TextEditingController();
    _citiesController = TextEditingController();
    _resetToRange();
  }

  /// 화면의 입력값을 저장된 기록으로 맞춘다(처음 열 때와 편집을 취소할 때).
  void _resetToRange() {
    _titleController.text = widget.range.title;
    _memoController.text = widget.range.memo;
    _isLayover = widget.range.isLayover;
    _isTransfer = widget.range.isTransfer;
    _currentPhotos = List.from(widget.range.photos);
    _citiesController.text = widget.range.cities.join(', ');

    _arrivalYear = widget.range.arrival?.year;
    _arrivalMonth = widget.range.arrival?.month;
    _arrivalDay = widget.range.arrival?.day;

    _departureYear = widget.range.departure?.year;
    _departureMonth = widget.range.departure?.month;
    _departureDay = widget.range.departure?.day;

    if (widget.range.userDefinedDuration != null) {
      _durationController.text = widget.range.userDefinedDuration.toString();
    } else {
      final calculatedDuration = _calculateDuration();
      _durationController.text =
          calculatedDuration?.toString() ?? (widget.range.isDurationUnknown ? 'Unknown' : '');
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _memoController.dispose();
    _durationController.dispose();
    _citiesController.dispose();
    super.dispose();
  }

  int? _calculateDuration() {
    if (_arrivalYear == null ||
        _arrivalMonth == null ||
        _arrivalDay == null ||
        _departureYear == null ||
        _departureMonth == null ||
        _departureDay == null) {
      return null;
    }

    final arrivalDate = DateTime(_arrivalYear!, _arrivalMonth!, _arrivalDay!);
    final departureDate =
    DateTime(_departureYear!, _departureMonth!, _departureDay!);

    if (departureDate.isBefore(arrivalDate)) {
      return null;
    }
    return calendarDaysBetween(arrivalDate, departureDate) + 1;
  }

  /// 저장했으면 true, 날짜가 잘못돼 저장하지 않았으면 false.
  bool _handleSave() {
    final userDuration = int.tryParse(_durationController.text);

    if (_arrivalYear != null && _arrivalMonth != null && _arrivalDay != null &&
        _departureYear != null && _departureMonth != null && _departureDay != null) {
      final arrivalDate = DateTime(_arrivalYear!, _arrivalMonth!, _arrivalDay!);
      final departureDate = DateTime(_departureYear!, _departureMonth!, _departureDay!);
      if (departureDate.isBefore(arrivalDate)) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text(tr('Departure date cannot be before arrival date.'))),
        );
        return false;
      }
    }

    final isAllDatesKnown = _arrivalYear != null && _arrivalMonth != null && _arrivalDay != null &&
        _departureYear != null && _departureMonth != null && _departureDay != null;

    final calculatedDuration = isAllDatesKnown ? _calculateDuration() : null;
    final finalDuration = userDuration ?? calculatedDuration;

    final cities = _citiesController.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // copyWith는 null을 "그대로"로 보므로, 지운 날짜·기간도 저장되게 새로 만든다.
    final updatedRange = DateRange(
      title: _titleController.text,
      memo: _memoController.text,
      isLayover: _isLayover,
      isTransfer: _isTransfer,
      userDefinedDuration: finalDuration,
      isDurationUnknown: finalDuration == null || finalDuration <= 0,
      arrival: _arrivalYear != null && _arrivalMonth != null && _arrivalDay != null
          ? DateTime(_arrivalYear!, _arrivalMonth!, _arrivalDay!)
          : null,
      departure:
      _departureYear != null && _departureMonth != null && _departureDay != null
          ? DateTime(_departureYear!, _departureMonth!, _departureDay!)
          : null,
      photos: _currentPhotos,
      cities: cities,
    );
    widget.onSave(updatedRange);
    _expansionTileController.collapse();
    return true;
  }

  void _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await keepPhoto(await picker.pickImage(source: source));
      if (pickedFile != null && mounted) {
        setState(() {
          _currentPhotos.add(pickedFile.path);
        });
      }
    } catch (e) {
      debugPrint('Photo pick failed: $e');
    }
  }

  Widget _buildPhotoPreview(String photoPath, int index) {
    final file = photoFile(photoPath);
    bool fileExists = file.existsSync();
    return Stack(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: fileExists
              ? ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(file, fit: BoxFit.cover),
          )
              : const Center(
            child: Icon(Icons.error_outline, color: Colors.red),
          ),
        ),
        if (_isEditMode)
          Positioned(
            top: -8,
            right: -8,
            child: IconButton(
              icon: const Icon(Icons.remove_circle, color: Colors.red, size: 20),
              onPressed: () {
                setState(() {
                  _currentPhotos.removeAt(index);
                });
              },
            ),
          ),
      ],
    );
  }

  Widget _buildDateSection(String label, int? year, int? month, int? day,
      Function(int?, int?, int?) onChanged) {
    final years = visitYears(year);
    final months = [null, ...List.generate(12, (index) => index + 1)];
    int daysInMonth = 31;
    if (year != null && month != null) {
      try {
        daysInMonth = DateUtils.getDaysInMonth(year, month);
      } catch (e) {
      }
    }
    final days = [null, ...List.generate(daysInMonth, (index) => index + 1)];
    int? currentDay = (day != null && day <= daysInMonth) ? day : null;
    // 월·연도를 바꿔 그 달에 없는 날이 되면 말일로 맞춘다(2월 31일 → 3월 3일 방지).
    int? fitDay(int? y, int? m) {
      if (currentDay == null || m == null) return currentDay;
      final last = DateUtils.getDaysInMonth(y ?? 2000, m);
      return currentDay > last ? last : currentDay;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                label == 'Arrival' ? Icons.flight_land : Icons.flight_takeoff,
                size: 18,
                color: Colors.blue.shade700,
              ),
              const SizedBox(width: 8),
              Text(
                tr(label),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.blue.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: _buildDropdown(
                      'Year', year, years, (val) => onChanged(val, month, fitDay(val, month)))),
              const SizedBox(width: 8),
              Expanded(
                  child: _buildDropdown('Month', month, months,
                          (val) => onChanged(year, val, fitDay(year, val)))),
              const SizedBox(width: 8),
              Expanded(
                  child: _buildDropdown(
                      'Day', currentDay, days, (val) => onChanged(year, month, val))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown<T>(
      String hint, T? value, List<T> items, ValueChanged<T?> onChanged) {
    return IgnorePointer(
      ignoring: !_isEditMode,
      child: DropdownButtonFormField<T>(
        isExpanded: true,
        value: value,
        isDense: true,
        decoration: InputDecoration(
          labelText: tr(hint),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.blue, width: 2),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
        items: items
            .map((item) => DropdownMenuItem<T>(
          value: item,
          child: Text(
            tr(item?.toString() ?? '-'),
            style: TextStyle(
              fontSize: (item == null) ? 9.0 : 13.5,
              color: (item == null) ? Colors.grey.shade600 : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4.0),
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colors.grey.shade300, width: 1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ExpansionTile(
        controller: _expansionTileController,
        title: Row(
          children: [
            Flexible(
              child: Text(
                tr(widget.title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: widget.themeColor,
                ),
              ),
            ),
          ],
        ),
        subtitle: widget.subtitle != null
            ? Text(
          tr(widget.subtitle!),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
        )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_isEditMode)
              IconButton(
                icon: Icon(Icons.edit_outlined, color: widget.themeColor, size: 20),
                onPressed: () {
                  setState(() {
                    _isEditMode = true;
                  });
                  _expansionTileController.expand();
                },
                tooltip: tr('Edit'),
              ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title:  Text(tr('Delete Visit Record')),
                    content:  Text(tr('Are you sure you want to delete this visit record?')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child:  Text(tr('Cancel')),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onDelete();
                        },
                        child:  Text(tr('Delete'), style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );
              },
              tooltip: tr('Delete'),
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _titleController,
                  readOnly: !_isEditMode,
                  decoration: InputDecoration(
                    labelText: tr('Title'),
                    prefixIcon: Icon(Icons.title, size: 20, color: Colors.blue.shade600),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.blue, width: 2),
                    ),
                    disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  onChanged: (val) {
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _memoController,
                  readOnly: !_isEditMode,
                  decoration: InputDecoration(
                    labelText: tr('Memo'),
                    prefixIcon: Icon(Icons.edit_note, size: 20, color: Colors.green.shade600),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.green, width: 2),
                    ),
                    disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  maxLines: 3,
                  onChanged: (val) {
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.location_city, size: 20, color: Colors.purple.shade600),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr('Visited Cities'),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ),
                    if (_isEditMode)
                      IconButton(
                        icon: Icon(Icons.add_circle, color: Colors.purple.shade600),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (dialogContext) {
                              final cityProvider = context.read<CityProvider>();
                              final searchController = TextEditingController();

                              List<City> filteredCities = [];

                              return StatefulBuilder(
                                builder: (context, setDialogState) {
                                  return AlertDialog(
                                    title:  Text(tr('Add City')),
                                    content: SizedBox(
                                      width: double.maxFinite,
                                      height: 300,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TextField(
                                            controller: searchController,
                                            decoration:  InputDecoration(
                                              labelText: tr('Search City'),
                                              prefixIcon: Icon(Icons.search),
                                              border: OutlineInputBorder(),
                                              hintText: tr('Type city name...'),
                                            ),
                                            onChanged: (value) {
                                              setDialogState(() {
                                                if (value.trim().isEmpty) {
                                                  filteredCities = [];
                                                } else {
                                                  final targetIso = widget.country.isoA2.toUpperCase();
                                                  final targetName = widget.country.name.toLowerCase();
                                                  final query = value.toLowerCase();

                                                  filteredCities = cityProvider.allCities.where((city) {
                                                    if (!cityNameContains(city.name, query)) {
                                                      return false;
                                                    }

                                                    bool isSameCountry = false;

                                                    if (city.countryIsoA2.isNotEmpty) {
                                                      if (city.countryIsoA2.toUpperCase() == targetIso) {
                                                        isSameCountry = true;
                                                      }
                                                    }

                                                    if (!isSameCountry) {
                                                      if (city.country.toLowerCase() == targetName) {
                                                        isSameCountry = true;
                                                      }
                                                    }

                                                    return isSameCountry;
                                                  }).take(20).toList();
                                                }
                                              });
                                            },
                                          ),
                                          const SizedBox(height: 10),
                                          Expanded(
                                            child: ListView(
                                              shrinkWrap: true,
                                              children: [
                                                if (searchController.text.trim().isNotEmpty)
                                                  ListTile(
                                                    leading: const Icon(Icons.add_circle_outline, color: Colors.blue),
                                                    title: Text(tr('Add "${searchController.text}" (Custom)')),
                                                    subtitle:  Text(tr('Add manually if not found')),
                                                    onTap: () {
                                                      setState(() {
                                                        final current = _citiesController.text;
                                                        final newCityName = searchController.text.trim();
                                                        if (current.isEmpty) {
                                                          _citiesController.text = newCityName;
                                                        } else {
                                                          _citiesController.text = '$current, $newCityName';
                                                        }
                                                      });
                                                      Navigator.pop(dialogContext);
                                                    },
                                                  ),

                                                if (filteredCities.isNotEmpty) const Divider(),

                                                ...filteredCities.map((city) => ListTile(
                                                  title: Text(cityLabel(city.name)),
                                                  subtitle: city.population > 0
                                                      ? Text(tr('Population: ${NumberFormat.compact().format(city.population)}'))
                                                      : null,
                                                  onTap: () {
                                                    setState(() {
                                                      final current = _citiesController.text;
                                                      if (current.isEmpty) {
                                                        _citiesController.text = city.name;
                                                      } else {
                                                        _citiesController.text = '$current, ${city.name}';
                                                      }
                                                    });
                                                    Navigator.pop(dialogContext);
                                                  },
                                                )).toList(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(dialogContext),
                                        child:  Text(tr('Cancel')),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          );
                        },
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _citiesController.text.split(',').where((e) => e.trim().isNotEmpty).isEmpty
                    ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    tr('No cities added'),
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                )
                    : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _citiesController.text
                      .split(',')
                      .where((e) => e.trim().isNotEmpty)
                      .map((city) {
                    return Chip(
                      label: Text(
                        city.trim(),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      backgroundColor: Colors.purple.shade400,
                      deleteIcon: _isEditMode ? const Icon(Icons.close, size: 16, color: Colors.white) : null,
                      onDeleted: _isEditMode ? () {
                        setState(() {
                          final cities = _citiesController.text
                              .split(',')
                              .map((e) => e.trim())
                              .where((e) => e.isNotEmpty && e != city.trim())
                              .toList();
                          _citiesController.text = cities.join(', ');
                        });
                      } : null,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.photo_library, size: 20, color: Colors.blue.shade600),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr('Photos'),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ),
                    if (_isEditMode)
                      IconButton(
                        icon: Icon(Icons.add_circle, color: Colors.blue.shade600),
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            builder: (modalContext) => SafeArea(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  ListTile(
                                    leading: const Icon(Icons.photo_library),
                                    title:  Text(tr('Photo Library')),
                                    onTap: () {
                                      Navigator.pop(modalContext);
                                      _pickImage(ImageSource.gallery);
                                    },
                                  ),
                                  ListTile(
                                    leading: const Icon(Icons.photo_camera),
                                    title:  Text(tr('Camera')),
                                    onTap: () {
                                      Navigator.pop(modalContext);
                                      _pickImage(ImageSource.camera);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: _currentPhotos.isEmpty
                      ? Text(
                    tr('No photos added'),
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  )
                      : Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _currentPhotos.asMap().entries.map(
                          (entry) => _buildPhotoPreview(entry.value, entry.key),
                    ).toList(),
                  ),
                ),
                const Divider(height: 24),
                _buildDateSection(
                    'Arrival', _arrivalYear, _arrivalMonth, _arrivalDay,
                        (y, m, d) {
                      setState(() {
                        _arrivalYear = y;
                        _arrivalMonth = m;
                        _arrivalDay = d;

                        final calculatedDuration = _calculateDuration();
                        if (calculatedDuration != null) {
                          _durationController.text = calculatedDuration.toString();
                        }
                      });
                    }),
                const SizedBox(height: 12),
                _buildDateSection(
                    'Departure', _departureYear, _departureMonth, _departureDay,
                        (y, m, d) {
                      setState(() {
                        _departureYear = y;
                        _departureMonth = m;
                        _departureDay = d;

                        final calculatedDuration = _calculateDuration();
                        if (calculatedDuration != null) {
                          _durationController.text = calculatedDuration.toString();
                        }
                      });
                    }),
                const SizedBox(height: 12),
                TextField(
                  controller: _durationController,
                  readOnly: !_isEditMode,
                  decoration: InputDecoration(
                    labelText: tr('Duration (days)'),
                    prefixIcon: Icon(Icons.schedule, size: 20, color: Colors.orange.shade600),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.orange, width: 2),
                    ),
                    disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (val) {
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: !_isEditMode ? null : () {
                          setState(() => _isTransfer = !_isTransfer);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                          decoration: BoxDecoration(
                            color: _isTransfer ? Colors.blue.shade50 : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _isTransfer ? Colors.blue.shade300 : Colors.grey.shade300,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.transfer_within_a_station,
                                size: 20,
                                color: _isTransfer ? Colors.blue : Colors.grey.shade600,
                              ),
                              const SizedBox(width: 6),
                               Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Transfer'), maxLines: 1, style: TextStyle(fontWeight: FontWeight.w500)))),
                              Checkbox(
                                value: _isTransfer,
                                onChanged: !_isEditMode ? null : (val) {
                                  setState(() => _isTransfer = val ?? false);
                                },
                                activeColor: Colors.blue,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: !_isEditMode ? null : () {
                          setState(() => _isLayover = !_isLayover);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                          decoration: BoxDecoration(
                            color: _isLayover ? Colors.orange.shade50 : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _isLayover ? Colors.orange.shade300 : Colors.grey.shade300,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.flight_land,
                                size: 20,
                                color: _isLayover ? Colors.orange : Colors.grey.shade600,
                              ),
                              const SizedBox(width: 6),
                               Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Layover'), maxLines: 1, style: TextStyle(fontWeight: FontWeight.w500)))),
                              Checkbox(
                                value: _isLayover,
                                onChanged: !_isEditMode ? null : (val) {
                                  setState(() => _isLayover = val ?? false);
                                },
                                activeColor: Colors.orange,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title:  Text(tr('Delete Visit Record')),
                              content:  Text(tr('Are you sure you want to delete this visit record?')),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child:  Text(tr('Cancel')),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    widget.onDelete();
                                  },
                                  child:  Text(tr('Delete'), style: TextStyle(color: Colors.red)),
                                ),
                              ],
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red, width: 1.5),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child:  Text(tr('Delete')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isEditMode ? () {
                          setState(() {
                            _resetToRange();
                            _isEditMode = false;
                          });
                          _expansionTileController.collapse();
                        } : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _isEditMode ? Colors.grey.shade700 : Colors.grey.shade400,
                          side: BorderSide(
                            color: _isEditMode ? Colors.grey.shade400 : Colors.grey.shade300,
                            width: 1.5,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child:  Text(tr('Cancel')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isEditMode ? () {
                          if (_handleSave()) setState(() => _isEditMode = false);
                        } : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isEditMode ? widget.themeColor : Colors.grey.shade300,
                          foregroundColor: _isEditMode ? Colors.white : Colors.grey.shade600,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child:  Text(tr('Save')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}





/// 여러 후보 URL을 동시에 요청해서, 먼저 성공하는 것을 보여주는 위젯.
/// 후보 파일들은 서로 배타적으로만 존재한다는 전제(iso와 m이 동시에 있지 않음).
class _FallbackNetworkImage extends StatefulWidget {
  final List<String> urls;
  final WidgetBuilder placeholderBuilder;
  final WidgetBuilder emptyBuilder;

  const _FallbackNetworkImage({
    required this.urls,
    required this.placeholderBuilder,
    required this.emptyBuilder,
  });

  @override
  State<_FallbackNetworkImage> createState() => _FallbackNetworkImageState();
}

class _FallbackNetworkImageState extends State<_FallbackNetworkImage> {
  Set<String> _failed = {};

  @override
  void didUpdateWidget(covariant _FallbackNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 랜드마크(후보 리스트)가 바뀌면 실패 기록 초기화
    if (!listEquals(oldWidget.urls, widget.urls)) {
      _failed = {};
    }
  }

  void _markFailed(String url) {
    if (!_failed.contains(url)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _failed = {..._failed, url});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    if (widget.urls.isEmpty) return widget.emptyBuilder(context);

    final allFailed = widget.urls.every(_failed.contains);
    if (allFailed) {
      return widget.emptyBuilder(context);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // 모두 로딩/실패 상태일 때 보일 기본 배경 (스피너)
        widget.placeholderBuilder(context),
        // 후보들을 동시에 겹쳐서 요청 — 성공한 것만 위에 그려짐
        for (final url in widget.urls)
          if (!_failed.contains(url))
            CachedNetworkImage(
              key: ValueKey(url),
              imageUrl: url,
              fit: BoxFit.cover,
              fadeInDuration: Duration.zero,
              placeholder: (context, _) => const SizedBox.shrink(),
              errorWidget: (context, _, __) {
                _markFailed(url);
                return const SizedBox.shrink();
              },
            ),
      ],
    );
  }
}
