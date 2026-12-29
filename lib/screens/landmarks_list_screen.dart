// lib/screens/landmarks_list_screen.dart

import 'dart:io';
import 'package:jidoapp/utils/storage_name.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';
import 'package:provider/provider.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:image_picker/image_picker.dart';
import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/landmark_map_screen.dart';
import 'package:jidoapp/widgets/landmark_info_card.dart';
import 'package:jidoapp/widgets/landmark_visit_editor_card.dart'; // 공통 위젯 import 추가
import 'package:intl/intl.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';

enum LandmarkSortOption { nameAsc, country, metricDesc }

class LandmarksListScreen extends StatefulWidget {
  final String title;
  final List<String> attributes;

  const LandmarksListScreen({
    super.key,
    required this.title,
    required this.attributes,
  });

  @override
  State<LandmarksListScreen> createState() => _LandmarksListScreenState();
}

class _LandmarksListScreenState extends State<LandmarksListScreen> {
  final TextEditingController _searchController = TextEditingController();

  // State Variables
  LandmarkSortOption _sortOption = LandmarkSortOption.country;
  bool _showVisitedOnly = false;
  RegionFilter _region = const RegionFilter();

  RegionPlace _placeOf(Landmark item, CountryProvider cp) => (
        countries: [
          for (final iso in item.countriesIsoA3) ?cp.countriesByIso[iso],
        ],
        city: item.city,
      );

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));

    // Set default sort for Fast Food and Natural Categories
    if (_isFastFoodCategory ||
        _isRiverCategory ||
        _isLakeCategory ||
        _isMountainCategory ||
        _isFallsCategory) {
      _sortOption = LandmarkSortOption.metricDesc;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // --- Logic Helper Methods ---

  // Category Helpers used in initState/build
  bool get _isFastFoodCategory => widget.attributes.contains('Fast Food');
  bool get _isRiverCategory => widget.attributes.contains('River');
  bool get _isMountainCategory => widget.attributes.contains('Mountain');
  bool get _isFallsCategory => widget.attributes.any((a) => ['Waterfall', 'Falls'].contains(a));
  bool get _isLakeCategory => widget.attributes.contains('Lake');
  bool get _isFoodCategory => widget.attributes.contains('Food');

  // Check Item Attributes
  bool _isItemCategory(Landmark item, String category) => item.attributes.contains(category);

  // ─────────────────────────────────────────────────────────────────────

  // 리스트 카드 왼쪽 리딩 영역용 작은 썸네일. 이미지 없으면 기존 점(dot)으로 fallback.
  Widget _buildSmallLandmarkThumb(Landmark item, bool isHighlighted, Color themeColor) {
    final candidates = landmarkImageUrlCandidates(item);
    if (candidates.isEmpty) {
      return Icon(Icons.circle, size: 12, color: isHighlighted ? themeColor : Colors.grey[300]);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 48,
        height: 48,
        child: LandmarkFallbackImage(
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

  String? _getHeaderImagePath() {
    final map = {
      'Seas': 'assets/explore_art/seas.webp',
      'Beaches': 'assets/explore_art/beaches.webp',
      'Rivers': 'assets/explore_art/rivers.webp',
      'Lakes': 'assets/explore_art/lakes.webp',
      'Waterfalls': 'assets/explore_art/falls.webp',
      'Islands': 'assets/explore_art/islands.webp',
      'Mountains': 'assets/explore_art/mountains.webp',
      'Deserts': 'assets/explore_art/deserts.webp',
      'Volcanic & Lava': 'assets/explore_art/volcanoes.webp',
      'Canyons & Cliffs': 'assets/explore_art/canyons.webp',
      'Caves & Underground': 'assets/explore_art/caves.webp',
      'Geothermal': 'assets/explore_art/geothermal.webp',
      'Glaciers': 'assets/explore_art/glaciers.webp',
      'Forests & Jungles': 'assets/explore_art/forests.webp',
      'Unique Landscapes': 'assets/explore_art/unique_landscapes.webp',
      'Ancient & Medieval': 'assets/explore_art/ancient_ruins.webp',
      'Modern History': 'assets/explore_art/historical_sites.webp',
      'Archaeological Sites': 'assets/explore_art/archaeological_sites.webp',
      'Traditional Villages': 'assets/explore_art/traditional_villages.webp',
      'Castles & Forts': 'assets/explore_art/castles.webp',
      'Palaces': 'assets/explore_art/palaces.webp',
      'Modern Architecture': 'assets/explore_art/modern_architecture.webp',
      'Towers': 'assets/explore_art/towers_skyscrapers.webp',
      'Bridges': 'assets/explore_art/bridges.webp',
      'Arches & Gates': 'assets/explore_art/gates.webp',
      'Christian': 'assets/explore_art/christian.webp',
      'Islamic': 'assets/explore_art/islamic.webp',
      'Buddhist': 'assets/explore_art/buddhist.webp',
      'Hindu': 'assets/explore_art/hindu.webp',
      'Other Religions': 'assets/explore_art/other_religion.webp',
      'Tombs & Cemeteries': 'assets/explore_art/tombs.webp',
      'Museums & Galleries': 'assets/explore_art/museums.webp',
      'Squares & Old Towns': 'assets/explore_art/historical_squares.webp',
      'Urban Hubs': 'assets/explore_art/urban_hubs.webp',
      'Universities': 'assets/explore_art/universities.webp',
      'Markets': 'assets/explore_art/markets.webp',
      'Statues': 'assets/explore_art/statues.webp',
      'Parks & Gardens': 'assets/explore_art/parks.webp',
      'Harbors & Waterfronts': 'assets/explore_art/harbors.webp',

      // Activities Menu에서 넘어오는 타이틀 추가
      'Painting & Artworks': 'assets/explore_art/paintings.webp',
      'Libraries & Bookstores': 'assets/explore_art/library.webp',
      'Filming Locations': 'assets/explore_art/filming_locations.webp',
      'Theaters': 'assets/explore_art/theaters.webp',
      'Theaters & Performing Arts': 'assets/explore_art/theaters.webp',
      'National Dishes': 'assets/explore_art/food.webp',
      'Restaurants': 'assets/explore_art/restaurants.webp',
      'Breweries': 'assets/explore_art/brewery.webp',
      'Breweries & Wineries': 'assets/explore_art/brewery.webp',
      'Starbucks Reserve': 'assets/explore_art/starbucks.webp',
      'Fast Food': 'assets/explore_art/fast_food.webp',
      'Festivals & Events': 'assets/explore_art/festival.webp',
      'Amusement Parks': 'assets/explore_art/amusement_parks.webp',
      'Football Stadiums': 'assets/explore_art/football_stadiums.webp',
      'Zoos': 'assets/explore_art/zoo.webp',
      'Aquariums': 'assets/explore_art/aquarium.webp',
      'Cruise Tours': 'assets/explore_art/cruise_tours.webp',
      'Cable Cars': 'assets/explore_art/cable_car.webp',
    };
    return map[widget.title];
  }

  /// The dark ground colour of each illustration, used behind its header.
  static const _headerColors = <String, Color>{
    'assets/explore_art/amusement_parks.webp': Color(0xFF1C4B34),
    'assets/explore_art/ancient_ruins.webp': Color(0xFF303A22),
    'assets/explore_art/aquarium.webp': Color(0xFF05131E),
    'assets/explore_art/archaeological_sites.webp': Color(0xFF6E4A1B),
    'assets/explore_art/beaches.webp': Color(0xFF9C7442),
    'assets/explore_art/brewery.webp': Color(0xFF190B09),
    'assets/explore_art/bridges.webp': Color(0xFF1F4B5E),
    'assets/explore_art/buddhist.webp': Color(0xFF4B3425),
    'assets/explore_art/cable_car.webp': Color(0xFF285B65),
    'assets/explore_art/canyons.webp': Color(0xFF4A1D0F),
    'assets/explore_art/castles.webp': Color(0xFF44200F),
    'assets/explore_art/caves.webp': Color(0xFF0F3B45),
    'assets/explore_art/christian.webp': Color(0xFF4D4337),
    'assets/explore_art/cruise_tours.webp': Color(0xFF10183A),
    'assets/explore_art/deserts.webp': Color(0xFF311309),
    'assets/explore_art/falls.webp': Color(0xFF24382D),
    'assets/explore_art/fast_food.webp': Color(0xFF3E120A),
    'assets/explore_art/festival.webp': Color(0xFF131033),
    'assets/explore_art/filming_locations.webp': Color(0xFF24122D),
    'assets/explore_art/food.webp': Color(0xFF11291F),
    'assets/explore_art/football_stadiums.webp': Color(0xFF0F401D),
    'assets/explore_art/forests.webp': Color(0xFF0B1E15),
    'assets/explore_art/gates.webp': Color(0xFF4B3418),
    'assets/explore_art/geothermal.webp': Color(0xFF245240),
    'assets/explore_art/glaciers.webp': Color(0xFF2A4265),
    'assets/explore_art/harbors.webp': Color(0xFF63395C),
    'assets/explore_art/hindu.webp': Color(0xFF2E5561),
    'assets/explore_art/historical_sites.webp': Color(0xFF3E3E3E),
    'assets/explore_art/historical_squares.webp': Color(0xFF4E4A46),
    'assets/explore_art/islamic.webp': Color(0xFF2B1C13),
    'assets/explore_art/islands.webp': Color(0xFF132E1E),
    'assets/explore_art/lakes.webp': Color(0xFF24461A),
    'assets/explore_art/library.webp': Color(0xFF160C04),
    'assets/explore_art/markets.webp': Color(0xFF2B1E1C),
    'assets/explore_art/modern_architecture.webp': Color(0xFF154C69),
    'assets/explore_art/mountains.webp': Color(0xFF3B404C),
    'assets/explore_art/museums.webp': Color(0xFF14444F),
    'assets/explore_art/other_religion.webp': Color(0xFF4F4438),
    'assets/explore_art/paintings.webp': Color(0xFF1C070E),
    'assets/explore_art/palaces.webp': Color(0xFF565149),
    'assets/explore_art/parks.webp': Color(0xFFC9B79B),
    'assets/explore_art/restaurants.webp': Color(0xFF1A1327),
    'assets/explore_art/rivers.webp': Color(0xFF3F6F78),
    'assets/explore_art/seas.webp': Color(0xFF3B2858),
    'assets/explore_art/starbucks.webp': Color(0xFF5A351F),
    'assets/explore_art/statues.webp': Color(0xFF34566A),
    'assets/explore_art/theaters.webp': Color(0xFF2A0508),
    'assets/explore_art/tombs.webp': Color(0xFF5A3A0E),
    'assets/explore_art/towers_skyscrapers.webp': Color(0xFF1C1425),
    'assets/explore_art/traditional_villages.webp': Color(0xFF23372C),
    'assets/explore_art/unique_landscapes.webp': Color(0xFF102F5E),
    'assets/explore_art/universities.webp': Color(0xFF2E3A2A),
    'assets/explore_art/urban_hubs.webp': Color(0xFF17181F),
    'assets/explore_art/volcanoes.webp': Color(0xFF0D0A10),
    'assets/explore_art/zoo.webp': Color(0xFF1F4B2C),
  };

  double _getMetricValue(Landmark item) {
    if (_isItemCategory(item, 'Mountain') || item.attributes.contains('Falls') || item.attributes.contains('Waterfall')) {
      return (item.height ?? 0).toDouble();
    } else if (_isItemCategory(item, 'Lake')) {
      return (item.area ?? 0).toDouble();
    } else if (_isItemCategory(item, 'River')) {
      if (item.length != null) {
        return double.tryParse(item.length!.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
      }
    } else if (_isItemCategory(item, 'Fast Food')) {
      return (item.numberOfLocations ?? 0).toDouble();
    }
    return 0.0;
  }

  String _getContinent(Landmark landmark, CountryProvider cp) {
    if (landmark.countriesIsoA3.isEmpty) return 'Unknown';
    final country = cp.allCountries.firstWhereOrNull(
            (c) => c.isoA3 == landmark.countriesIsoA3.first);
    // Antarctica is not among the countries.
    if (landmark.countriesIsoA3.first == 'ATA') return 'Antarctica';
    return country?.continent ?? 'Unknown';
  }

  String _getCountryName(Landmark item, CountryProvider cp) {
    if (item.countriesIsoA3.isEmpty) return 'Unknown';
    if (item.countriesIsoA3.length > 1) return 'Multinational';
    if (item.countriesIsoA3.first == 'ATA') return 'Antarctica';
    return cp.isoToCountryNameMap[item.countriesIsoA3.first] ?? 'Unknown';
  }

  // Data Processing: Filter -> Sort -> Group
  Map<String, List<Landmark>> _processData(
      List<Landmark> allItems,
      LandmarksProvider provider,
      CountryProvider countryProvider
      ) {
    final searchQuery = _searchController.text.toLowerCase();

    // 1. Filtering
    List<Landmark> filtered = allItems.where((item) {
      if (_showVisitedOnly && !provider.visitedLandmarks.contains(item.name)) {
        return false;
      }
      if (!_region.isEmpty && !_region.matches(_placeOf(item, countryProvider))) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final matchesName = item.name.toLowerCase().contains(searchQuery);
        final matchesCountry = item.countriesIsoA3.any((iso) =>
            (countryProvider.isoToCountryNameMap[iso] ?? '').toLowerCase().contains(searchQuery));
        if (!matchesName && !matchesCountry) return false;
      }
      return true;
    }).toList();

    // 2. Sorting
    switch (_sortOption) {
      case LandmarkSortOption.metricDesc:
        filtered.sort((a, b) => _getMetricValue(b).compareTo(_getMetricValue(a)));
        break;
      case LandmarkSortOption.country:
        filtered.sort((a, b) => a.name.compareTo(b.name));
        break;
      case LandmarkSortOption.nameAsc:
      default:
        filtered.sort((a, b) => a.name.compareTo(b.name));
        break;
    }

    // 3. Grouping
    Map<String, List<Landmark>> groupedMap = {};

    if (_isFoodCategory) {
      for (var item in filtered) {
        String key = _getContinent(item, countryProvider);
        groupedMap.putIfAbsent(key, () => []).add(item);
      }
    } else if (_sortOption == LandmarkSortOption.country) {
      for (var item in filtered) {
        String key = _getCountryName(item, countryProvider);
        groupedMap.putIfAbsent(key, () => []).add(item);
      }
    } else {
      groupedMap['All'] = filtered;
    }

    // 4. Sorting Groups
    if (_isFoodCategory || _sortOption == LandmarkSortOption.country) {
      var sortedKeys = groupedMap.keys.toList();
      sortedKeys.sort((k1, k2) {
        int visited1 = groupedMap[k1]!.where((i) => provider.visitedLandmarks.contains(i.name)).length;
        int visited2 = groupedMap[k2]!.where((i) => provider.visitedLandmarks.contains(i.name)).length;
        int compare = visited2.compareTo(visited1);
        if (compare != 0) return compare;
        return k1.compareTo(k2);
      });

      Map<String, List<Landmark>> sortedMap = {};
      for (var key in sortedKeys) {
        sortedMap[key] = groupedMap[key]!;
      }
      return sortedMap;
    }

    return groupedMap;
  }

  void _navigateToMap(BuildContext context, List<Landmark> items) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LandmarkMapScreen(
          title: widget.title,
          allItems: items,
          visitedItems: context.read<LandmarksProvider>().visitedLandmarks,
          onToggleVisited: context.read<LandmarksProvider>().toggleVisitedStatus,
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String? imagePath, Color color, double percentage,
      int visitedCount, int totalCount, List<Landmark> items) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (imagePath != null) ...[
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(19),
                    child: Image.asset(
                      imagePath,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: Text(
                  tr(widget.title),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.6,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildProgressCard(context, color, percentage, visitedCount, totalCount, items),
        ],
      ),
    );
  }

  Widget _buildProgressCard(BuildContext context, Color color, double percentage, int visitedCount,
      int totalCount, List<Landmark> items) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('$visitedCount / $totalCount visited'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
                ),
              ),
              Text(
                '${(percentage * 100).toStringAsFixed(0)}%',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: percentage,
              minHeight: 8,
              backgroundColor: color.withOpacity(0.14),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          if (!_isFoodCategory) ...[
            const SizedBox(height: 12),
            Material(
              color: color.withOpacity(0.09),
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _navigateToMap(context, items),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.map_rounded, color: color, size: 18),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          tr('View Map'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- UI Build Methods ---

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Consumer<LandmarksProvider>(
      builder: (context, provider, child) {
        final countryProvider = context.watch<CountryProvider>();
        if (provider.isLoading) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final allRelatedItems = provider.getLandmarksByAttributes(widget.attributes);
        final Map<String, List<Landmark>> groupedMap = _processData(allRelatedItems, provider, countryProvider);
        final List<String> sortedGroupKeys = groupedMap.keys.toList();

        final regionItems = _region.isEmpty
            ? allRelatedItems
            : allRelatedItems
                .where((i) => _region.matches(_placeOf(i, countryProvider)))
                .toList();
        final visitedCount = regionItems.where((i) => provider.visitedLandmarks.contains(i.name)).length;
        final totalCount = regionItems.length;
        final percentage = totalCount > 0 ? (visitedCount / totalCount) : 0.0;
        final themeColor = Theme.of(context).primaryColor;
        final imagePath = _getHeaderImagePath();

        return Scaffold(
          backgroundColor: Colors.grey[50],
          body: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: _buildHeader(context, imagePath, _headerColors[imagePath] ?? themeColor,
                      percentage, visitedCount, totalCount, regionItems),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                    child: Column(
                      children: [
                        Row(children: [
                        Expanded(child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2)),
                            ],
                          ),
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: tr('Search...'),
                              hintStyle: TextStyle(color: Colors.grey[400], fontSize: 15),
                              prefixIcon: Icon(Icons.search, color: Colors.grey[400]),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                              filled: true,
                              fillColor: Colors.white,
                              suffixIcon: _searchController.text.isNotEmpty ? IconButton(icon: Icon(Icons.clear, color: Colors.grey[400]), onPressed: () => _searchController.clear()) : null,
                            ),
                          ),
                        )),
                        const SizedBox(width: 8),
                        RegionFilterButton(
                            filter: _region,
                            accent: themeColor,
                            places: () => allRelatedItems
                                .map((i) => _placeOf(i, countryProvider)),
                            onChanged: (value) => setState(() => _region = value),
                          ),
                        ]),
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16), // 드롭다운 테두리를 16으로 변경하여 더 둥글게 처리
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<LandmarkSortOption>(
                                    value: _sortOption,
                                    isExpanded: true,
                                    borderRadius: BorderRadius.circular(16), // 드롭다운 메뉴 자체를 둥글게 처리
                                    icon: const Icon(Icons.sort, size: 20),
                                    onChanged: (LandmarkSortOption? newValue) {
                                      if (newValue != null) {
                                        setState(() {
                                          _sortOption = newValue;
                                        });
                                      }
                                    },
                                    items: [
                                       DropdownMenuItem(
                                        value: LandmarkSortOption.nameAsc,
                                        child: Text(tr("Name (A-Z)"), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14)),
                                      ),
                                       DropdownMenuItem(
                                        value: LandmarkSortOption.country,
                                        child: Text(tr("Country"), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14)),
                                      ),
                                      if (widget.attributes.contains('River'))
                                         DropdownMenuItem(
                                          value: LandmarkSortOption.metricDesc,
                                          child: Text(tr("Length"), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14)),
                                        ),
                                      if (widget.attributes.contains('Lake'))
                                         DropdownMenuItem(
                                          value: LandmarkSortOption.metricDesc,
                                          child: Text(tr("Area"), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14)),
                                        ),
                                      if (widget.attributes.contains('Mountain') || widget.attributes.contains('Falls') || widget.attributes.contains('Waterfall'))
                                         DropdownMenuItem(
                                          value: LandmarkSortOption.metricDesc,
                                          child: Text(tr("Height"), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14)),
                                        ),
                                      if (widget.attributes.contains('Fast Food'))
                                         DropdownMenuItem(
                                          value: LandmarkSortOption.metricDesc,
                                          child: Text(tr("Number of Locations"), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14)),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            FilterChip(
                              label:  Text(tr('Visited'), style: TextStyle(fontSize: 13)),
                              selected: _showVisitedOnly,
                              onSelected: (bool selected) {
                                setState(() {
                                  _showVisitedOnly = selected;
                                });
                              },
                              backgroundColor: Colors.white,
                              selectedColor: themeColor.withOpacity(0.15),
                              checkmarkColor: themeColor,
                              side: BorderSide(color: Colors.grey[300]!),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              labelStyle: TextStyle(
                                color: _showVisitedOnly ? themeColor : Colors.grey[700],
                                fontWeight: _showVisitedOnly ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                          (context, index) {
                        final groupKey = sortedGroupKeys[index];
                        final groupItems = groupedMap[groupKey]!;

                        if (groupKey == 'All') {
                          return Column(
                            children: groupItems.map((item) => _buildLandmarkCard(context, provider, item, showFlag: true)).toList(),
                          );
                        } else {
                          final continentColor = context.read<CountryProvider>().continentColors[groupKey] ?? themeColor;
                          int visitedInGroup = groupItems.where((i) => provider.visitedLandmarks.contains(i.name)).length;

                          Widget? headerBadge;
                          if (_sortOption == LandmarkSortOption.country && !widget.attributes.contains('Food')) {
                            String? headerIso;
                            try {
                              final country = countryProvider.allCountries.firstWhere((c) => c.name == groupKey);
                              headerIso = country.isoA2;
                            } catch(e) {}

                            if (headerIso != null) {
                              headerBadge = ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: SizedBox(width: 28, height: 20, child: CountryFlag.fromCountryCode(headerIso)),
                              );
                            } else {
                              headerBadge = const Icon(Icons.flag, size: 20, color: Colors.grey);
                            }
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 20, bottom: 8),
                                child: Row(
                                  children: [
                                    if (headerBadge != null) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                        decoration: BoxDecoration(color: themeColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                                        child: headerBadge,
                                      ),
                                      const SizedBox(width: 10),
                                    ] else ...[
                                      Container(width: 4, height: 18, color: continentColor, margin: const EdgeInsets.only(right: 8)),
                                    ],

                                    Expanded(
                                      child: Text(
                                          "${tr(groupKey)} $visitedInGroup/${groupItems.length}",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ...groupItems.map((item) => _buildLandmarkCard(
                                  context,
                                  provider,
                                  item,
                                  showFlag: widget.attributes.contains('Food') || _sortOption != LandmarkSortOption.country
                              )).toList(),
                            ],
                          );
                        }
                      },
                      childCount: sortedGroupKeys.length,
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleLandmarkToggle(BuildContext context, Landmark item, bool isVisited, LandmarksProvider provider) async {
    if (isVisited) {
      if (item.visitDates.isNotEmpty) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title:  Text(tr('Confirm Removal')),
            content: Text(tr('Are you sure you want to remove all visit records for ${item.name}?', entities: [item.name])),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child:  Text(tr('Cancel'))
              ),
              TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child:  Text(tr('Yes, Remove'), style: TextStyle(color: Colors.red))
              ),
            ],
          ),
        );

        if (confirm == true) {
          provider.toggleVisitedStatus(item.name);
        }
      } else {
        provider.toggleVisitedStatus(item.name);
      }
    } else {
      provider.toggleVisitedStatus(item.name);
    }
  }

  Widget _buildLandmarkCard(BuildContext context, LandmarksProvider provider, Landmark item, {required bool showFlag}) {
    final isVisited = provider.visitedLandmarks.contains(item.name);
    final isWishlisted = provider.wishlistedLandmarks.contains(item.name);
    final visitedSubCount = provider.getVisitedSubLocationCount(item.name);
    final themeColor = Theme.of(context).primaryColor;

    final countryProvider = context.read<CountryProvider>();
    Widget leadingWidget;

    String? displayIsoA2 = landmarkDisplayIsoA2(item, countryProvider);

    final List<String> sortedIsoA3 = List.from(item.countriesIsoA3)
      ..sort((a, b) => a == 'CHN' ? -1 : (b == 'CHN' ? 1 : 0));

    if (showFlag) {
      if (sortedIsoA3.length == 2) {
        String? iso1, iso2;
        try {
          iso1 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[0])?.isoA2;
          iso2 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[1])?.isoA2;
        } catch(e){}

        if (iso1 != null && iso2 != null) {
          leadingWidget = ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 48, height: 48,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CountryFlag.fromCountryCode(iso1),
                  ClipPath(clipper: const DiagonalClipper(), child: CountryFlag.fromCountryCode(iso2)),
                ],
              ),
            ),
          );
        } else {
          leadingWidget = Icon(Icons.place, color: isVisited ? themeColor : Colors.grey, size: 24);
        }
      }
      else if (sortedIsoA3.length == 3) {
        String? iso1, iso2, iso3;
        try {
          iso1 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[0])?.isoA2;
          iso2 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[1])?.isoA2;
          iso3 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[2])?.isoA2;
        } catch(e){}

        if (iso1 != null && iso2 != null && iso3 != null) {
          leadingWidget = ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 48, height: 48, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: CountryFlag.fromCountryCode(iso1)), Expanded(child: CountryFlag.fromCountryCode(iso2)), Expanded(child: CountryFlag.fromCountryCode(iso3))])),
          );
        } else {
          leadingWidget = Icon(Icons.place, color: isVisited ? themeColor : Colors.grey, size: 24);
        }
      }
      else if (sortedIsoA3.length >= 4) {
        String? iso1, iso2, iso3, iso4;
        try {
          iso1 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[0])?.isoA2;
          iso2 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[1])?.isoA2;
          iso3 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[2])?.isoA2;
          iso4 = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == sortedIsoA3[3])?.isoA2;
        } catch(e){}

        if (iso1 != null && iso2 != null && iso3 != null && iso4 != null) {
          leadingWidget = ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 48, height: 48, child: Column(children: [Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: CountryFlag.fromCountryCode(iso1)), Expanded(child: CountryFlag.fromCountryCode(iso2))])), Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: CountryFlag.fromCountryCode(iso3)), Expanded(child: CountryFlag.fromCountryCode(iso4))]))])),
          );
        } else {
          leadingWidget = Icon(Icons.place, color: isVisited ? themeColor : Colors.grey, size: 24);
        }
      }
      else if (displayIsoA2 != null) {
        leadingWidget = ClipRRect(borderRadius: BorderRadius.circular(12), child: CountryFlag.fromCountryCode(displayIsoA2));
      }
      else {
        leadingWidget = Icon(Icons.place, color: isVisited ? themeColor : Colors.grey, size: 24);
      }
    } else {
      leadingWidget = _buildSmallLandmarkThumb(item, isVisited || visitedSubCount > 0, themeColor);
    }

    String metricText = landmarkMetricText(item);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: (isVisited || visitedSubCount > 0) ? themeColor.withOpacity(0.3) : Colors.grey[200]!, width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => showLandmarkDetailSheet(context, item, themeColor).then((_) {
              if (mounted) setState(() {});
            }),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: (isVisited || visitedSubCount > 0) ? themeColor.withOpacity(0.1) : Colors.grey.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                    child: Center(child: leadingWidget),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15), maxLines: 2, overflow: TextOverflow.ellipsis),
                        if (metricText.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2.0),
                            child: Text(tr(metricText), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.w500)),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(isWishlisted ? Icons.favorite : Icons.favorite_border, color: isWishlisted ? Colors.red : Colors.grey[400], size: 22),
                        onPressed: () => provider.toggleWishlistStatus(item.name),
                      ),
                      Transform.scale(
                        scale: 1.1,
                        child: Checkbox(
                          value: isVisited,
                          activeColor: themeColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          onChanged: (bool? value) {
                            _handleLandmarkToggle(context, item, isVisited, provider);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DiagonalClipper extends CustomClipper<Path> {
  const DiagonalClipper();

  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(size.width, 0.0);
    path.lineTo(size.width, size.height);
    path.lineTo(0.0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

