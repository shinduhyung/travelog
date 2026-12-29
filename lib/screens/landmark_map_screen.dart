// lib/screens/landmark_map_screen.dart

import 'dart:async';
import 'dart:convert';
import 'dart:ui'; // For ImageFilter

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';
import 'package:flutter/services.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_map_theme.dart';
import 'package:jidoapp/widgets/landmark_map_view.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/bordered_polygon_layer.dart';

// --- Enums and Models ---
enum MapFilter { all, visited }

enum LandmarkColorMode { sameColor, byVisits, byRating, byContinent, bySubregion, wishlist }

class VisitCountRange {
  int from;
  Color color;
  TextEditingController controller;

  VisitCountRange({required this.from, required this.color})
      : controller = TextEditingController(text: from.toString());

  VisitCountRange copyWith({int? from, Color? color}) {
    return VisitCountRange(
      from: from ?? this.from,
      color: color ?? this.color,
    );
  }
}

class RatingCategory {
  double rating;
  Color color;

  RatingCategory({required this.rating, required this.color});

  RatingCategory copyWith({double? rating, Color? color}) {
    return RatingCategory(
      rating: rating ?? this.rating,
      color: color ?? this.color,
    );
  }
}
// --- End Enums and Models ---

class LandmarkMapScreen extends StatefulWidget {
  final String title;
  final List<Landmark> allItems;
  final Set<String> visitedItems;
  final Function(String) onToggleVisited;

  const LandmarkMapScreen({
    super.key,
    required this.title,
    required this.allItems,
    required this.visitedItems,
    required this.onToggleVisited,
  });

  @override
  State<LandmarkMapScreen> createState() => _LandmarkMapScreenState();
}

class _LandmarkMapScreenState extends State<LandmarkMapScreen> {
  final MapController _mapController = MapController();
  List<Landmark> _visibleItems = [];
  Timer? _debounce;
  final TextEditingController _searchController = TextEditingController();
  bool _isMapReady = false;
  Landmark? _selectedItem;

  // --- Color Settings State Variables ---
  late LandmarkColorMode _colorMode;
  late List<VisitCountRange> _byVisitRanges;
  late List<RatingCategory> _byRatingRanges;

  late Color _sameColor;
  late Color _wishlistColor;
  late Color _multiRegionColor;
  late Color _multiContinentColor;
  late Color _defaultVisitedColor;
  late Color _unknownRatingColor;

  Map<String, Color> _continentColors = {};
  Map<String, Color> _subregionColors = {};

  late final LandmarkMapTheme _theme = LandmarkMapTheme.of(widget.title);
  LandmarkListFilter _listFilter = LandmarkListFilter.all;
  RegionFilter _region = const RegionFilter();

  RegionPlace _placeOf(Landmark item, CountryProvider countries) => (
        countries: [
          for (final iso in item.countriesIsoA3) ?countries.countriesByIso[iso],
        ],
        city: item.city,
      );

  void _setRegion(RegionFilter value) {
    setState(() {
      _region = value;
      _selectedItem = null;
    });
    _filterVisibleItems();
    if (value.isEmpty || !_isMapReady) return;
    final countries = context.read<CountryProvider>();
    final matching = widget.allItems
        .where((item) =>
            value.matches(_placeOf(item, countries)) &&
            (item.latitude != 0 || item.longitude != 0))
        .toList();
    // A place shared with other countries may be pinned far outside this one.
    final local =
        matching.where((item) => item.countriesIsoA3.length == 1).toList();
    final points = [
      for (final item in local.isEmpty ? matching : local)
        LatLng(item.latitude, item.longitude),
    ];
    if (points.isEmpty) return;
    _mapController.fitCamera(CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(points),
      padding: const EdgeInsets.all(28),
      maxZoom: 10,
    ));
  }

  // Toggles
  bool _showUnvisited = false;
  bool _showWishlist = false;

  static const Color _defaultWishlistColor = Colors.redAccent;

  static List<VisitCountRange> _defaultVisitRanges() => [
    VisitCountRange(from: 1, color: Colors.lightBlue.shade100),
    VisitCountRange(from: 3, color: Colors.lightBlue.shade400),
    VisitCountRange(from: 5, color: Colors.blue.shade700),
    VisitCountRange(from: 10, color: Colors.indigo.shade900),
  ];

  static List<RatingCategory> _defaultRatingRanges() => [
    RatingCategory(rating: 1.0, color: Colors.red.shade300),
    RatingCategory(rating: 2.0, color: Colors.orange.shade400),
    RatingCategory(rating: 3.0, color: Colors.yellow.shade600),
    RatingCategory(rating: 4.0, color: Colors.lightGreen.shade500),
    RatingCategory(rating: 4.5, color: Colors.green.shade700),
  ];

  static Map<String, Color> _defaultContinentColors() => {
    'Europe': Colors.yellow.shade700,
    'Asia': Colors.pink.shade300,
    'Africa': Colors.brown.shade400,
    'North America': Colors.blue.shade400,
    'South America': Colors.green.shade400,
    'Oceania': Colors.purple.shade400,
  };

  static Map<String, Color> _defaultSubregionColors() => {
    'Western Asia': Colors.red.shade400,
    'Central Asia': Colors.orange.shade600,
    'Southern Asia': Colors.amber.shade600,
    'Eastern Asia': Colors.yellow.shade600,
    'South-Eastern Asia': Colors.lime.shade600,
    'Northern Europe': Colors.green.shade400,
    'Western Europe': Colors.teal.shade400,
    'Eastern Europe': Colors.cyan.shade500,
    'Southern Europe': Colors.lightBlue.shade400,
    'Central Europe': Colors.blue.shade800,
    'Northern Africa': Colors.indigo.shade300,
    'Western Africa': Colors.purple.shade300,
    'Middle Africa': Colors.pink.shade300,
    'Eastern Africa': Colors.red.shade300,
    'Southern Africa': Colors.orange.shade300,
    'Northern America': const Color(0xFF3DDAD7),
    'Central America': Colors.teal.shade700,
    'Caribbean': Colors.lightGreen.shade700,
    'South America': Colors.green.shade800,
    'Australia and New Zealand': Colors.deepPurple.shade400,
    'Melanesia': Colors.indigo.shade400,
    'Micronesia': Colors.blue.shade800,
    'Polynesia': Colors.cyan.shade800,
  };

  @override
  void initState() {
    super.initState();
    _visibleItems = widget.allItems;

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.bottom]);

    _colorMode = LandmarkColorMode.sameColor;
    _sameColor = Colors.purple;
    _wishlistColor = _defaultWishlistColor;
    _multiRegionColor = Colors.deepOrange;
    _multiContinentColor = Colors.deepOrange;
    _defaultVisitedColor = Colors.blueGrey;
    _unknownRatingColor = Colors.grey.shade400;

    _byVisitRanges = _defaultVisitRanges();
    _byRatingRanges = _defaultRatingRanges();
    _continentColors = _defaultContinentColors();
    _subregionColors = _defaultSubregionColors();

    _loadColorSettings();
    _filterVisibleItems();
    _searchController.addListener(_filterVisibleItems);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    for (var range in _byVisitRanges) {
      range.controller.dispose();
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _loadColorSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        final mode = prefs.getString('landmarkColorMode');
        _colorMode = LandmarkColorMode.values.firstWhere(
              (e) => e.toString() == 'LandmarkColorMode.$mode',
          orElse: () => LandmarkColorMode.sameColor,
        );
        _sameColor = Color(prefs.getInt('landmarkSameColor') ?? Colors.purple.value);
        _wishlistColor = Color(prefs.getInt('landmarkWishlistColor') ?? _defaultWishlistColor.value);
        _multiRegionColor = Color(prefs.getInt('landmarkMultiRegionColor') ?? Colors.deepOrange.value);
        _multiContinentColor = Color(prefs.getInt('landmarkMultiContinentColor') ?? Colors.deepOrange.value);
        _defaultVisitedColor = Color(prefs.getInt('landmarkDefaultVisitedColor') ?? Colors.blueGrey.value);
        _unknownRatingColor = Color(prefs.getInt('landmarkUnknownRatingColor') ?? Colors.grey.shade400.value);

        _showUnvisited = prefs.getBool('showLandmarkUnvisited') ?? false;
        _showWishlist = prefs.getBool('showLandmarkWishlist') ?? false;

        final visitRangesJson = prefs.getString('landmarkByVisitRanges');
        if (visitRangesJson != null) {
          try {
            final List<dynamic> decoded = json.decode(visitRangesJson);
            for (var range in _byVisitRanges) { range.controller.dispose(); }
            _byVisitRanges = decoded.map((e) => VisitCountRange(
              from: e['from'],
              color: Color(e['color']),
            )).toList();
            for (var range in _byVisitRanges) {
              range.controller = TextEditingController(text: range.from.toString());
            }
          } catch(e) {
            if (kDebugMode) { print("Error loading landmark visit ranges: $e"); }
          }
        }

        final ratingRangesJson = prefs.getString('landmarkByRatingRanges');
        if (ratingRangesJson != null) {
          try {
            final List<dynamic> decoded = json.decode(ratingRangesJson);
            _byRatingRanges = decoded.map((e) => RatingCategory(
              rating: (e['rating'] as num).toDouble(),
              color: Color(e['color']),
            )).toList();
          } catch (e) {
            if (kDebugMode) { print("Error loading landmark rating ranges: $e"); }
          }
        }

        final continentColorsJson = prefs.getString('landmarkByContinentColors');
        if (continentColorsJson != null) {
          final Map<String, dynamic> decoded = json.decode(continentColorsJson);
          _continentColors = decoded.map((key, value) => MapEntry(key, Color(value)));
          _continentColors.remove('Antarctica');
        }

        final subregionColorsJson = prefs.getString('landmarkBySubregionColors');
        if (subregionColorsJson != null) {
          final Map<String, dynamic> decoded = json.decode(subregionColorsJson);
          _subregionColors = decoded.map((key, value) => MapEntry(key, Color(value)));
        }
      });
    }
  }

  Future<void> _saveColorSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('landmarkColorMode', _colorMode.toString().split('.').last);
    await prefs.setInt('landmarkSameColor', _sameColor.value);
    await prefs.setInt('landmarkWishlistColor', _wishlistColor.value);
    await prefs.setInt('landmarkMultiRegionColor', _multiRegionColor.value);
    await prefs.setInt('landmarkMultiContinentColor', _multiContinentColor.value);
    await prefs.setInt('landmarkDefaultVisitedColor', _defaultVisitedColor.value);
    await prefs.setInt('landmarkUnknownRatingColor', _unknownRatingColor.value);

    await prefs.setBool('showLandmarkUnvisited', _showUnvisited);
    await prefs.setBool('showLandmarkWishlist', _showWishlist);

    final visitRangesJson = json.encode(_byVisitRanges.map((e) => {
      'from': int.tryParse(e.controller.text) ?? e.from,
      'color': e.color.value,
    }).toList());
    await prefs.setString('landmarkByVisitRanges', visitRangesJson);

    final ratingRangesJson = json.encode(_byRatingRanges.map((e) => {
      'rating': e.rating,
      'color': e.color.value,
    }).toList());
    await prefs.setString('landmarkByRatingRanges', ratingRangesJson);

    final continentColorsJson = json.encode(_continentColors.map((key, value) => MapEntry(key, value.value)));
    await prefs.setString('landmarkByContinentColors', continentColorsJson);

    final subregionColorsJson = json.encode(_subregionColors.map((key, value) => MapEntry(key, value.value)));
    await prefs.setString('landmarkBySubregionColors', subregionColorsJson);
  }

  void _onMapChanged(MapPosition position, bool hasGesture) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _filterVisibleItems);
  }

  void _filterVisibleItems() {
    if (!mounted) return;
    // A chosen region lists all its places, wherever the map is looking.
    // So does a search.
    final searchQuery = _searchController.text.toLowerCase();
    final bounds = _isMapReady && _region.isEmpty && searchQuery.isEmpty
        ? _mapController.camera.visibleBounds
        : null;
    final countries = context.read<CountryProvider>();

    final newVisibleItems = widget.allItems.where((item) {
      if (item.latitude == 0.0 && item.longitude == 0.0) return false;
      if (!_region.isEmpty && !_region.matches(_placeOf(item, countries))) {
        return false;
      }
      final isInBounds = bounds?.contains(LatLng(item.latitude, item.longitude)) ?? true;
      final matchesSearch = item.name.toLowerCase().contains(searchQuery);
      return isInBounds && matchesSearch;
    }).toList();

    newVisibleItems.sort((a, b) => a.global_rank.compareTo(b.global_rank));
    if (!listEquals(_visibleItems, newVisibleItems)) {
      setState(() => _visibleItems = newVisibleItems);
    }
  }

  Color _getMarkerColor(Landmark landmark, LandmarksProvider landmarksProvider, CountryProvider countryProvider) {
    final isVisited = landmarksProvider.visitedLandmarks.contains(landmark.name);
    final isWishlisted = landmarksProvider.wishlistedLandmarks.contains(landmark.name);

    if (_colorMode == LandmarkColorMode.wishlist) {
      if (isWishlisted) return _wishlistColor;
      return Colors.grey.withOpacity(0.6);
    }

    if (!isVisited) {
      if (_showWishlist && isWishlisted) return _wishlistColor;
      return Colors.grey.withOpacity(0.6);
    }

    Set<String?> getContinents(List<String> isoA3Codes, CountryProvider countryProvider) {
      return isoA3Codes.map((iso) {
        try {
          return countryProvider.allCountries.firstWhere((c) => c.isoA3 == iso).continent;
        } catch (e) {
          return null;
        }
      }).where((continent) => continent != null && continent != 'Antarctica').toSet();
    }

    Set<String?> getSubregions(List<String> isoA3Codes, CountryProvider countryProvider) {
      return isoA3Codes.map((iso) {
        try {
          return countryProvider.allCountries.firstWhere((c) => c.isoA3 == iso).subregion;
        } catch (e) {
          return null;
        }
      }).whereNotNull().toSet();
    }

    switch (_colorMode) {
      case LandmarkColorMode.byVisits:
        final landmarkData = landmarksProvider.allLandmarks.firstWhere((l) => l.name == landmark.name, orElse: () => landmark);
        final visitCount = landmarkData.visitDates.length;
        if (visitCount <= 0) return _defaultVisitedColor;

        VisitCountRange? selectedRange;
        for (int i = _byVisitRanges.length - 1; i >= 0; i--) {
          if (visitCount >= _byVisitRanges[i].from) {
            selectedRange = _byVisitRanges[i];
            break;
          }
        }
        return selectedRange?.color ?? _defaultVisitedColor;

      case LandmarkColorMode.byRating:
        final landmarkData = landmarksProvider.allLandmarks.firstWhere((l) => l.name == landmark.name, orElse: () => landmark);
        final rating = landmarkData.rating;
        if (rating == null || rating == 0.0) return _unknownRatingColor;

        RatingCategory? selectedCategory;
        for (int i = _byRatingRanges.length - 1; i >= 0; i--) {
          if (rating >= _byRatingRanges[i].rating) {
            selectedCategory = _byRatingRanges[i];
            break;
          }
        }
        return selectedCategory?.color ?? _defaultVisitedColor;

      case LandmarkColorMode.byContinent:
        if (landmark.countriesIsoA3.isEmpty) return _defaultVisitedColor;
        final continents = getContinents(landmark.countriesIsoA3, countryProvider);
        if (continents.length == 1) {
          return _continentColors[continents.first] ?? _defaultVisitedColor;
        } else if (continents.length > 1) {
          return _multiContinentColor;
        } else {
          return _defaultVisitedColor;
        }

      case LandmarkColorMode.bySubregion:
        if (landmark.countriesIsoA3.isEmpty) return _defaultVisitedColor;
        final subregions = getSubregions(landmark.countriesIsoA3, countryProvider);
        if (subregions.length == 1) {
          return _subregionColors[subregions.first] ?? _defaultVisitedColor;
        } else if (subregions.length > 1) {
          return _multiRegionColor;
        } else {
          return _defaultVisitedColor;
        }

      case LandmarkColorMode.sameColor:
      default:
        return _sameColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final theme = _theme;
    final provider = context.watch<LandmarksProvider>();
    final countries = context.read<CountryProvider>();
    bool passes(Landmark item) => switch (_listFilter) {
          LandmarkListFilter.all => true,
          LandmarkListFilter.visited =>
            provider.visitedLandmarks.contains(item.name),
          LandmarkListFilter.wishlist =>
            provider.wishlistedLandmarks.contains(item.name),
        };
    (String, String?) countryOf(Landmark item) {
      if (item.countriesIsoA3.isEmpty) return ('', null);
      final iso = item.countriesIsoA3.first;
      final country =
          countries.allCountries.firstWhereOrNull((c) => c.isoA3 == iso);
      return (country?.name ?? iso, country?.isoA2);
    }

    final list = _visibleItems.where(passes).toList();
    final selected = _selectedItem;
    final visitedCount = widget.allItems
        .where((item) => provider.visitedLandmarks.contains(item.name))
        .length;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: theme.paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            children: [
              Column(
                children: [
                  // The header folds away while typing so results stay visible.
                  if (!keyboardOpen)
                    LandmarkMapHeader(
 theme: theme,
                      title: widget.title,
                      visited: visitedCount,
                      total: widget.allItems.length,
                      onSettings: _showColorSettingsDialog,
                    ),
                  Container(
                    height: constraints.maxHeight * (keyboardOpen ? .2 : .3),
                    margin: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: theme.line),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: _buildThemedMap(provider, passes),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: LandmarkMapFilterBar(
 theme: theme,
                      controller: _searchController,
                      trailing: RegionFilterButton(
                        filter: _region,
                        accent: theme.accent,
                        places: () {
                          final countries = context.read<CountryProvider>();
                          return widget.allItems
                              .map((item) => _placeOf(item, countries));
                        },
                        onChanged: _setRegion,
                      ),
                      filter: _listFilter,
                      onFilter: (value) => setState(() {
                        _listFilter = value;
                        _selectedItem = null;
                      }),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 12),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final item = list[index];
                        final (country, isoA2) = countryOf(item);
                        return LandmarkMapRow(
                          theme: theme,
                          name: item.name,
                          photo: LandmarkMapPhoto(theme: theme, item: item),
                          meta: tr(country),
                          metaLeading: _flag(isoA2),
                          visited:
                              provider.visitedLandmarks.contains(item.name),
                          wished:
                              provider.wishlistedLandmarks.contains(item.name),
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            setState(() => _selectedItem = item);
                          },
                          onVisited: () =>
                              toggleLandmarkVisited(context, provider, item),
                          onWish: () =>
                              provider.toggleWishlistStatus(item.name),
                        );
                      },
                    ),
                  ),
                ],
              ),
              if (selected != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Center(
                    child: LandmarkMapCard(
                      theme: theme,
                      name: selected.name,
                      photo: LandmarkMapPhoto(theme: theme, item: selected),
                      meta: [
                        tr(countryOf(selected).$1),
                        if (selected.global_rank > 0)
                          '#${selected.global_rank}',
                      ].join(' · '),
                      metaLeading: _flag(countryOf(selected).$2),
                      overview: selected.overview == null
                          ? ''
                          : tr(selected.overview!),
                      visited:
                          provider.visitedLandmarks.contains(selected.name),
                      wished:
                          provider.wishlistedLandmarks.contains(selected.name),
                      maxHeight: constraints.maxHeight - 90,
                      onClose: () => setState(() => _selectedItem = null),
                      onVisited: () =>
                          toggleLandmarkVisited(context, provider, selected),
                      onWish: () =>
                          provider.toggleWishlistStatus(selected.name),
                      onDetails: () => showLandmarkDetailSheet(
                          context, selected, theme.accent),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _flag(String? isoA2) => isoA2 == null
      ? null
      : SizedBox(
          width: 17, height: 12, child: CountryFlag.fromCountryCode(isoA2));

  Widget _buildThemedMap(
      LandmarksProvider provider, bool Function(Landmark) passes) {
    final theme = _theme;
    final countryProvider = context.read<CountryProvider>();
    final plain = <Marker>[];
    final flagged = <Marker>[];
    for (final item in widget.allItems) {
      if (item.latitude == 0 && item.longitude == 0) continue;
      if (!passes(item)) continue;
      final visited = provider.visitedLandmarks.contains(item.name);
      final wished = provider.wishlistedLandmarks.contains(item.name);
      final marked = visited ||
          (wished &&
              (_showWishlist ||
                  _listFilter == LandmarkListFilter.wishlist ||
                  _colorMode == LandmarkColorMode.wishlist));
      if (!marked && !_showUnvisited) continue;

      var color = _getMarkerColor(item, provider, countryProvider);
      // Unchanged default colours take the category's own.
      if (visited && color.value == Colors.purple.value) {
        color = theme.accent;
      } else if (!visited && wished) {
        color = _wishlistColor.value == _defaultWishlistColor.value
            ? theme.wish
            : _wishlistColor;
      }
      (marked ? flagged : plain).add(Marker(
        width: 28,
        height: 28,
        point: LatLng(item.latitude, item.longitude),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _selectedItem = item),
          child: Center(
            child: Container(
              width: marked ? 11 : 6,
              height: marked ? 11 : 6,
              decoration: BoxDecoration(
                color: marked ? color : theme.muted,
                shape: BoxShape.circle,
                border:
                    Border.all(color: Colors.white, width: marked ? 1.6 : .8),
              ),
            ),
          ),
        ),
      ));
    }

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: const LatLng(40, 20),
        initialZoom: 1.2,
        onPositionChanged: _onMapChanged,
        onMapReady: () {
          if (mounted) {
            setState(() => _isMapReady = true);
            _filterVisibleItems();
          }
        },
        onTap: (_, __) => setState(() => _selectedItem = null),
        interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
        backgroundColor: theme.sea,
      ),
      children: [
        BorderedPolygonLayer(
          polygons: countryProvider.allCountries.expand((country) {
            return country.polygonsData.map((polygonData) => Polygon(
                  points: polygonData.first,
                  holePointsList:
                      polygonData.length > 1 ? polygonData.sublist(1) : null,
                  color: theme.land,
                  borderColor: theme.sea,
                  borderStrokeWidth: .7,
                  isFilled: true,
                ));
          }).toList(),
        ),
        MarkerLayer(markers: [...plain, ...flagged]),
      ],
    );
  }


  // --- Color Settings Dialog ---
  void _showColorSettingsDialog() {
    var tempColorMode = _colorMode;
    var tempSameColor = _sameColor;
    var tempWishlistColor = _wishlistColor;
    var tempMultiRegionColor = _multiRegionColor;
    var tempMultiContinentColor = _multiContinentColor;
    var tempDefaultVisitedColor = _defaultVisitedColor;
    var tempUnknownRatingColor = _unknownRatingColor;

    var tempShowUnvisited = _showUnvisited;
    var tempShowWishlist = _showWishlist;

    var tempByVisitRanges = _byVisitRanges.map((e) =>
    VisitCountRange(from: e.from, color: e.color)..controller.text = e.controller.text
    ).toList();
    var tempByRatingRanges = _byRatingRanges.map((e) => e.copyWith()).toList();

    var tempContinentColors = Map<String, Color>.from(_continentColors);
    var tempSubregionColors = Map<String, Color>.from(_subregionColors);

    void validateAndSave() {
      for (var range in tempByVisitRanges) {
        range.from = int.tryParse(range.controller.text) ?? range.from;
      }
      // The colour lookup walks these from the highest down.
      tempByVisitRanges.sort((a, b) => a.from.compareTo(b.from));
      tempByRatingRanges.sort((a, b) => a.rating.compareTo(b.rating));
      for (var range in _byVisitRanges) { range.controller.dispose(); }

      setState(() {
        _colorMode = tempColorMode;
        _sameColor = tempSameColor;
        _wishlistColor = tempWishlistColor;
        _multiRegionColor = tempMultiRegionColor;
        _multiContinentColor = tempMultiContinentColor;
        _defaultVisitedColor = tempDefaultVisitedColor;
        _unknownRatingColor = tempUnknownRatingColor;

        _showUnvisited = tempShowUnvisited;
        _showWishlist = tempShowWishlist;

        _byVisitRanges = tempByVisitRanges;
        _byRatingRanges = tempByRatingRanges;
        _continentColors = tempContinentColors;
        _subregionColors = tempSubregionColors;
      });
      _saveColorSettings();
      Navigator.pop(context);
    }

    Widget buildColorPicker(Color currentColor, ValueChanged<Color> onColorChanged) {
      return GestureDetector(
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text(tr('Pick a color'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: ColorPicker(
                  pickerColor: currentColor,
                  onColorChanged: onColorChanged,
                  displayThumbColor: true,
                  enableAlpha: false,
                  paletteType: PaletteType.hsvWithHue,
                ),
              ),
              actions: <Widget>[
                ElevatedButton(
                  child:  Text(tr('Select')),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          );
        },
        child: Container(
          width: 28, height: 28,
          margin: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            color: currentColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0, 2))],
          ),
        ),
      );
    }

    Widget buildColorPickerRow(String label, Color currentColor, ValueChanged<Color> onColorChanged) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(tr(label), style: GoogleFonts.poppins(fontSize: 13), overflow: TextOverflow.ellipsis)),
            buildColorPicker(currentColor, onColorChanged),
          ],
        ),
      );
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text(tr('Map Color Settings'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('General'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: Text(tr('Show Unvisited'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins())),
                          Switch(
                              value: tempShowUnvisited,
                              onChanged: (v) => setStateDialog(() => tempShowUnvisited = v),
                              activeColor: Colors.teal
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: Text(tr('Show Wishlist'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins())),
                          Switch(
                              value: tempShowWishlist,
                              onChanged: (v) => setStateDialog(() => tempShowWishlist = v),
                              activeColor: Colors.teal
                          ),
                        ],
                      ),
                      if (tempShowWishlist)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8.0, left: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: Text(tr('Wishlist Color'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))),
                              buildColorPicker(tempWishlistColor, (c) => setStateDialog(() => tempWishlistColor = c))
                            ],
                          ),
                        ),

                      const Divider(height: 24),
                      Text(tr('Color Mode'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),

                      ...LandmarkColorMode.values.map((mode) {
                        String title;
                        switch(mode) {
                          case LandmarkColorMode.sameColor: title = "Same Color"; break;
                          case LandmarkColorMode.byVisits: title = "By Visits"; break;
                          case LandmarkColorMode.byRating: title = "By Rating"; break;
                          case LandmarkColorMode.byContinent: title = "By Continent"; break;
                          case LandmarkColorMode.bySubregion: title = "By Subregion"; break;
                          case LandmarkColorMode.wishlist: title = "Wishlist Only"; break;
                        }
                        return RadioListTile<LandmarkColorMode>(
                          title: Text(tr(title), style: GoogleFonts.poppins(fontSize: 13)),
                          value: mode,
                          groupValue: tempColorMode,
                          onChanged: (v) => setStateDialog(() => tempColorMode = v!),
                          activeColor: Colors.teal,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        );
                      }).toList(),

                      const Divider(),

                      if (tempColorMode == LandmarkColorMode.sameColor)
                        buildColorPickerRow('Visited Marker Color', tempSameColor, (color) => setStateDialog(() => tempSameColor = color)),

                      if (tempColorMode == LandmarkColorMode.byVisits) ...[
                         Text(tr('Visit Count Ranges'), style: TextStyle(fontWeight: FontWeight.bold)),
                        ...List.generate(tempByVisitRanges.length, (index) {
                          final range = tempByVisitRanges[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: range.controller,
                                    decoration: InputDecoration(
                                      labelText: tr(index < tempByVisitRanges.length - 1 ? 'From' : 'From (and up)'),
                                      isDense: true,
                                    ),
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                 Expanded(flex: 2, child: Text(tr("Visits"), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                buildColorPicker(range.color, (newColor) => setStateDialog(() => range.color = newColor)),
                              ],
                            ),
                          );
                        }),
                        buildColorPickerRow('Default Visited (Fallback)', tempDefaultVisitedColor, (color) => setStateDialog(() => tempDefaultVisitedColor = color)),
                      ],

                      if (tempColorMode == LandmarkColorMode.byRating) ...[
                         Text(tr('Rating Categories'), style: TextStyle(fontWeight: FontWeight.bold)),
                        buildColorPickerRow('Unknown Rating', tempUnknownRatingColor, (color) => setStateDialog(() => tempUnknownRatingColor = color)),
                        const Divider(),
                        ...List.generate(tempByRatingRanges.length, (index) {
                          final category = tempByRatingRanges[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(tr(index < tempByRatingRanges.length - 1 ? "From" : "From (and up)"), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                    RatingBar.builder(
                                      initialRating: category.rating,
                                      minRating: 0.5,
                                      direction: Axis.horizontal,
                                      allowHalfRating: true,
                                      itemCount: 5,
                                      itemSize: 22.0,
                                      itemBuilder: (context, _) => const Icon(Icons.star, color: Colors.amber),
                                      onRatingUpdate: (rating) => setStateDialog(() => category.rating = rating),
                                    ),
                                  ],
                                ),
                                buildColorPicker(category.color, (newColor) => setStateDialog(() => category.color = newColor)),
                              ],
                            ),
                          );
                        }),
                        buildColorPickerRow('Default Visited (Fallback)', tempDefaultVisitedColor, (color) => setStateDialog(() => tempDefaultVisitedColor = color)),
                      ],

                      if (tempColorMode == LandmarkColorMode.byContinent) ...[
                         Text(tr('Continent Colors'), style: TextStyle(fontWeight: FontWeight.bold)),
                        buildColorPickerRow('Multi-Continent Marker', tempMultiContinentColor, (color) => setStateDialog(() => tempMultiContinentColor = color)),
                        buildColorPickerRow('Default/Fallback', tempDefaultVisitedColor, (color) => setStateDialog(() => tempDefaultVisitedColor = color)),
                        const Divider(),
                        ...tempContinentColors.entries.map((entry) => buildColorPickerRow(
                          entry.key,
                          entry.value,
                              (color) => setStateDialog(() => tempContinentColors[entry.key] = color),
                        )).toList(),
                      ],

                      if (tempColorMode == LandmarkColorMode.bySubregion) ...[
                         Text(tr('Subregion Colors'), style: TextStyle(fontWeight: FontWeight.bold)),
                        buildColorPickerRow('Multi-Region Marker', tempMultiRegionColor, (color) => setStateDialog(() => tempMultiRegionColor = color)),
                        buildColorPickerRow('Default/Fallback', tempDefaultVisitedColor, (color) => setStateDialog(() => tempDefaultVisitedColor = color)),
                        const Divider(),
                        ...tempSubregionColors.entries.map((entry) => buildColorPickerRow(
                          entry.key,
                          entry.value,
                              (color) => setStateDialog(() => tempSubregionColors[entry.key] = color),
                        )).toList(),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  child: Text(tr('Reset'), style: GoogleFonts.poppins(color: Colors.redAccent)),
                  onPressed: () {
                    final oldRanges = tempByVisitRanges;
                    setStateDialog(() {
                      tempColorMode = LandmarkColorMode.sameColor;
                      tempSameColor = Colors.purple;
                      tempWishlistColor = _defaultWishlistColor;
                      tempMultiRegionColor = Colors.deepOrange;
                      tempMultiContinentColor = Colors.deepOrange;
                      tempDefaultVisitedColor = Colors.blueGrey;
                      tempUnknownRatingColor = Colors.grey.shade400;
                      tempShowUnvisited = false;
                      tempShowWishlist = false;
                      tempByVisitRanges = _defaultVisitRanges();
                      tempByRatingRanges = _defaultRatingRanges();
                      tempContinentColors = _defaultContinentColors();
                      tempSubregionColors = _defaultSubregionColors();
                    });
                    // The fields still hold the old controllers until the next frame.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      for (var range in oldRanges) { range.controller.dispose(); }
                    });
                  },
                ),
                TextButton(
                  child: Text(tr('Cancel'), style: GoogleFonts.poppins(color: Colors.grey)),
                  onPressed: () {
                    for (var range in tempByVisitRanges) { range.controller.dispose(); }
                    Navigator.pop(context);
                  },
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      shape: const StadiumBorder(),
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white
                  ),
                  child: Text(tr('Done'), style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                  onPressed: validateAndSave,
                ),
              ],
            );
          },
        );
      },
    );
  }
}



// Extension for constraints convenience (if needed)
extension WidgetModifier on Widget {
  Widget constraints({double? width, double? height}) {
    return SizedBox(width: width, height: height, child: this);
  }
}