// lib/screens/unesco_map_screen.dart

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/widgets/landmark_map_theme.dart';
import 'package:jidoapp/widgets/landmark_map_view.dart';
import 'package:jidoapp/widgets/unesco_dossier_sheet.dart';
import 'package:jidoapp/widgets/unesco_temple_art.dart';
import 'package:jidoapp/widgets/bordered_polygon_layer.dart';

enum UnescoColorMode { sameColor, byVisits, byType, byRating, byContinent, wishlist }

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

class UnescoMapScreen extends StatefulWidget {
  final String title;
  final List<UnescoSite> allItems;
  final Set<String> visitedItems;
  final Function(String) onToggleVisited;

  const UnescoMapScreen({
    super.key,
    required this.title,
    required this.allItems,
    required this.visitedItems,
    required this.onToggleVisited,
  });

  @override
  State<UnescoMapScreen> createState() => _UnescoMapScreenState();
}

class _UnescoMapScreenState extends State<UnescoMapScreen> {
  final MapController _mapController = MapController();
  List<UnescoSite> _visibleItems = [];
  Timer? _debounce;
  final TextEditingController _searchController = TextEditingController();
  bool _isMapReady = false;

  UnescoSite? _selectedItem; // The card shown over the screen
  String? _type; // Cultural, Natural, Mixed; null for all
  LandmarkListFilter _listFilter = LandmarkListFilter.all;
  RegionFilter _region = const RegionFilter();

  RegionPlace _placeOf(UnescoSite item, CountryProvider countries) => (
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

  // --- Color Settings State Variables ---
  late UnescoColorMode _colorMode;
  late List<VisitCountRange> _byVisitRanges;
  late List<RatingCategory> _byRatingRanges;
  late Color _sameColor;
  late Color _multiContinentColor;
  late Color _defaultVisitedColor;
  late Color _unknownRatingColor;
  late Color _wishlistColor;

  Map<String, Color> _continentColors = {};
  Map<String, Color> _typeColors = {}; // Colors for Types

  // Toggles
  bool _showUnvisited = false;
  bool _showWishlist = false;

  static final Color _defaultWishlistColor = Colors.red.shade700;

  static Map<String, Color> _defaultTypeColors() => {
    'Cultural': Colors.orange.shade600,
    'Natural': Colors.green.shade600,
    'Mixed': Colors.teal.shade600,
  };

  static List<VisitCountRange> _defaultVisitRanges() => [
    VisitCountRange(from: 1, color: Colors.lightGreen.shade200),
    VisitCountRange(from: 2, color: Colors.green.shade400),
    VisitCountRange(from: 3, color: Colors.green.shade700),
    VisitCountRange(from: 5, color: Colors.teal.shade900),
  ];

  @override
  void initState() {
    super.initState();
    _visibleItems = widget.allItems;

    _typeColors = _defaultTypeColors();

    _colorMode = UnescoColorMode.sameColor;
    _sameColor = _typeColors['Cultural']!;
    _wishlistColor = _defaultWishlistColor;
    _multiContinentColor = Colors.deepOrange;
    _defaultVisitedColor = Colors.blueGrey;
    _unknownRatingColor = Colors.grey.shade400;

    _byVisitRanges = _defaultVisitRanges();

    _byRatingRanges = [
      RatingCategory(rating: 1.0, color: Colors.red.shade300),
      RatingCategory(rating: 2.0, color: Colors.orange.shade400),
      RatingCategory(rating: 3.0, color: Colors.yellow.shade600),
      RatingCategory(rating: 4.0, color: Colors.lightGreen.shade500),
      RatingCategory(rating: 4.5, color: Colors.green.shade700),
    ];

    _continentColors = {
      'Europe': Colors.yellow.shade700,
      'Asia': Colors.pink.shade300,
      'Africa': Colors.brown.shade400,
      'North America': Colors.blue.shade400,
      'South America': Colors.green.shade400,
      'Oceania': Colors.purple.shade400,
    };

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
    super.dispose();
  }

  Future<void> _loadColorSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        final mode = prefs.getString('unescoColorMode');
        _colorMode = UnescoColorMode.values.firstWhere(
              (e) => e.toString() == 'UnescoColorMode.$mode',
          orElse: () => UnescoColorMode.sameColor,
        );
        _sameColor = Color(
            prefs.getInt('unescoSameColor') ?? _typeColors['Cultural']!.value);
        _wishlistColor = Color(
            prefs.getInt('unescoWishlistColor') ?? _defaultWishlistColor.value);

        _showUnvisited = prefs.getBool('showUnescoUnvisited') ?? false;
        _showWishlist = prefs.getBool('showUnescoWishlist') ?? false;

        final visitRangesJson = prefs.getString('unescoByVisitRanges');
        if (visitRangesJson != null) {
          try {
            final List<dynamic> decoded = json.decode(visitRangesJson);
            for (var range in _byVisitRanges) {
              range.controller.dispose();
            }
            _byVisitRanges = decoded
                .map((e) => VisitCountRange(
              from: e['from'],
              color: Color(e['color']),
            ))
                .toList();
            for (var range in _byVisitRanges) {
              range.controller =
                  TextEditingController(text: range.from.toString());
            }
          } catch (e) {
            if (kDebugMode) print('Error loading visit ranges: $e');
          }
        }

        final typeColorsJson = prefs.getString('unescoTypeColors');
        if (typeColorsJson != null) {
          final Map<String, dynamic> decoded = json.decode(typeColorsJson);
          _typeColors = decoded.map((key, value) => MapEntry(key, Color(value)));
        }
      });
    }
  }

  Future<void> _saveColorSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'unescoColorMode', _colorMode.toString().split('.').last);
    await prefs.setInt('unescoSameColor', _sameColor.value);
    await prefs.setInt('unescoWishlistColor', _wishlistColor.value);

    await prefs.setBool('showUnescoUnvisited', _showUnvisited);
    await prefs.setBool('showUnescoWishlist', _showWishlist);

    final visitRangesJson = json.encode(_byVisitRanges
        .map((e) => {
      'from': int.tryParse(e.controller.text) ?? e.from,
      'color': e.color.value,
    })
        .toList());
    await prefs.setString('unescoByVisitRanges', visitRangesJson);

    final typeColorsJson = json.encode(_typeColors.map((key, value) => MapEntry(key, value.value)));
    await prefs.setString('unescoTypeColors', typeColorsJson);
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
      if (!_region.isEmpty && !_region.matches(_placeOf(item, countries))) {
        return false;
      }
      bool anyLocationInBounds = false;
      if (bounds != null) {
        for (var loc in item.locations) {
          if (bounds.contains(LatLng(loc.latitude, loc.longitude))) {
            anyLocationInBounds = true;
            break;
          }
        }
      } else {
        anyLocationInBounds = true;
      }

      final names = context.read<CountryProvider>().isoToCountryNameMap;
      final matchesSearch = item.name.toLowerCase().contains(searchQuery) ||
          item.displayName.toLowerCase().contains(searchQuery) ||
          item.countriesIsoA3.any(
              (iso) => tr(names[iso] ?? '').toLowerCase().contains(searchQuery));
      return anyLocationInBounds && matchesSearch;
    }).toList();

    newVisibleItems.sort((a, b) => a.displayName.compareTo(b.displayName));
    if (!listEquals(_visibleItems, newVisibleItems)) {
      setState(() => _visibleItems = newVisibleItems);
    }
  }

  // --- Territory Flag Helper ---
  Color _getMarkerColor(UnescoSite site, UnescoProvider unescoProvider,
      CountryProvider countryProvider, bool isSubVisited) {
    final isMainVisited = unescoProvider.visitedSites.contains(site.name);
    final isVisited = isMainVisited || isSubVisited;
    final isWishlisted = unescoProvider.wishlistedSites.contains(site.name);

    if (_colorMode == UnescoColorMode.wishlist) {
      if (isWishlisted) return _wishlistColor;
      return Colors.grey.withOpacity(0.6);
    }

    if (!isVisited) {
      if (_showWishlist && isWishlisted) return _wishlistColor;
      return Colors.grey.withOpacity(0.6);
    }

    Set<String?> getContinents(List<String> isoA3Codes) {
      return isoA3Codes.map((iso) {
        try {
          return countryProvider.allCountries
              .firstWhere((c) => c.isoA3 == iso)
              .continent;
        } catch (e) {
          return null;
        }
      }).where((c) => c != null && c != 'Antarctica').toSet();
    }

    switch (_colorMode) {
      case UnescoColorMode.byType:
        return _typeColors[site.type] ?? _typeColors['Cultural']!;

      case UnescoColorMode.byVisits:
        final visitCount = site.visitDates.length;
        if (visitCount <= 0 && !isSubVisited) return _defaultVisitedColor;

        VisitCountRange? selectedRange;
        for (int i = _byVisitRanges.length - 1; i >= 0; i--) {
          if (visitCount >= _byVisitRanges[i].from) {
            selectedRange = _byVisitRanges[i];
            break;
          }
        }
        return selectedRange?.color ?? _defaultVisitedColor;

      case UnescoColorMode.byRating:
        final rating = site.rating;
        if (rating == null || rating == 0.0) return _unknownRatingColor;
        RatingCategory? selectedCategory;
        for (int i = _byRatingRanges.length - 1; i >= 0; i--) {
          if (rating >= _byRatingRanges[i].rating) {
            selectedCategory = _byRatingRanges[i];
            break;
          }
        }
        return selectedCategory?.color ?? _defaultVisitedColor;

      case UnescoColorMode.byContinent:
        final continents = getContinents(site.countriesIsoA3);
        if (continents.length == 1) {
          return _continentColors[continents.first] ?? _defaultVisitedColor;
        } else if (continents.length > 1) {
          return _multiContinentColor;
        }
        return _defaultVisitedColor;

      case UnescoColorMode.sameColor:
      default:
        return _sameColor;
    }
  }

  IconData _getTypeIcon(String type) => switch (type) {
        'Natural' => Icons.landscape,
        'Mixed' => Icons.auto_awesome,
        _ => Icons.account_balance,
      };

  static Color _typeColor(String type) => switch (type) {
        'Natural' => const Color(0xFF2E7D32),
        'Mixed' => const Color(0xFF00798C),
        _ => const Color(0xFFEF7D12),
      };

  Widget _photo(UnescoSite site, double iconSize) {
    final color = _typeColor(site.type);
    return UnescoArt(
      site,
      // Large icon sizes are the big card, which needs the full picture.
      thumb: iconSize <= 40,
      fallback: ColoredBox(
        color: Color.lerp(Colors.white, color, .14)!,
        child: Icon(_getTypeIcon(site.type), color: color, size: iconSize),
      ),
    );
  }

  Widget _typeDot(String type) => Container(
        width: 7,
        height: 7,
        decoration:
            BoxDecoration(color: _typeColor(type), shape: BoxShape.circle),
      );

  void _select(UnescoSite site, {bool move = false}) {
    FocusScope.of(context).unfocus();
    if (move && _isMapReady && site.locations.isNotEmpty) {
      _mapController.move(
          LatLng(site.locations.first.latitude,
              site.locations.first.longitude),
          math.max(_mapController.camera.zoom, 3));
    }
    setState(() => _selectedItem = site);
  }

  Future<void> _toggleVisited(UnescoProvider provider, UnescoSite site) async {
    // Unchecking throws the visit records away, so ask first.
    if (provider.visitedSites.contains(site.name) &&
        site.visitDates.isNotEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr('Confirm Removal')),
          content: Text(tr(
              'Are you sure you want to remove all visit records for ${site.displayName}?',
                        entities: [site.displayName])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(tr('Cancel'))),
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(tr('Yes, Remove'),
                    style: const TextStyle(color: Colors.red))),
          ],
        ),
      );
      if (confirm != true) return;
    }
    provider.toggleVisitedStatus(site.name);
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final theme = LandmarkMapTheme.unesco;
    final provider = context.watch<UnescoProvider>();
    final countryNames = context.read<CountryProvider>().isoToCountryNameMap;

    String countryOf(UnescoSite site) {
      final iso =
          site.countriesIsoA3.isNotEmpty ? site.countriesIsoA3.first : '';
      return countryNames[iso] == null ? '' : tr(countryNames[iso]!);
    }

    bool visited(UnescoSite site) => provider.visitedSites.contains(site.name);
    bool passes(UnescoSite site) =>
        (_type == null || site.type == _type) &&
        switch (_listFilter) {
          LandmarkListFilter.all => true,
          LandmarkListFilter.visited => visited(site) ||
              provider.getVisitedSubLocationCount(site.name) > 0,
          LandmarkListFilter.wishlist =>
            provider.wishlistedSites.contains(site.name),
        };
    String meta(UnescoSite site) => [
          if (countryOf(site).isNotEmpty) countryOf(site),
          if (site.inscription != null) site.inscription!,
        ].join(' · ');

    final list = _visibleItems.where(passes).toList();
    final selected = _selectedItem;
    final visitedCount = widget.allItems.where(visited).length;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    Widget chip(String? type, String label) {
      final on = _type == type;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: GestureDetector(
          onTap: () => setState(() {
            _type = type;
            _selectedItem = null;
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: on ? theme.accent : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: on ? theme.accent : const Color(0xFFE3D9CB)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (type != null) ...[
                  _typeDot(type),
                  const SizedBox(width: 5),
                ],
                Text(tr(label),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                        color: on ? Colors.white : theme.ink)),
              ],
            ),
          ),
        ),
      );
    }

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
                    _buildHeader(theme, visitedCount, widget.allItems.length),
                  Container(
                    height: constraints.maxHeight * (keyboardOpen ? .2 : .3),
                    margin: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFF0E2CF)),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: _buildMap(theme, provider, passes),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: LandmarkMapFilterBar(
                      theme: theme,
                      hint: 'Search sites or countries...',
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
                  SizedBox(
                    height: 46,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
                      children: [
                        chip(null, 'All'),
                        chip('Cultural', 'Cultural'),
                        chip('Natural', 'Natural'),
                        chip('Mixed', 'Mixed'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 12),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final site = list[index];
                        return LandmarkMapRow(
                          theme: theme,
                          name: site.displayName,
                          photo: _photo(site, 22),
                          meta: meta(site),
                          metaLeading: _typeDot(site.type),
                          visited: visited(site),
                          partly:
                              provider.getVisitedSubLocationCount(site.name) >
                                  0,
                          wished: provider.wishlistedSites.contains(site.name),
                          onTap: () => _select(site, move: true),
                          onVisited: () => _toggleVisited(provider, site),
                          onWish: () =>
                              provider.toggleWishlistStatus(site.name),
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
                      name: selected.displayName,
                      photo: _photo(selected, 72),
                      meta: [meta(selected), tr(selected.type)]
                          .where((part) => part.isNotEmpty)
                          .join(' · '),
                      metaLeading: _typeDot(selected.type),
                      overview: selected.overview == null
                          ? ''
                          : tr(selected.overview!),
                      visited: visited(selected),
                      wished: provider.wishlistedSites.contains(selected.name),
                      maxHeight: constraints.maxHeight - 90,
                      onClose: () => setState(() => _selectedItem = null),
                      onVisited: () => _toggleVisited(provider, selected),
                      onWish: () =>
                          provider.toggleWishlistStatus(selected.name),
                      onDetails: () => showUnescoDossier(context, selected),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(LandmarkMapTheme theme, int visited, int total) {
    Widget round(IconData icon, String tooltip, VoidCallback onPressed) =>
        Material(
          color: const Color(0xFFF3F1ED),
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: tooltip,
            visualDensity: VisualDensity.compact,
            icon: Icon(icon, size: 20, color: theme.ink),
            onPressed: onPressed,
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              round(
                  Icons.chevron_left,
                  MaterialLocalizations.of(context).backButtonTooltip,
                  () => Navigator.maybePop(context)),
              const Spacer(),
              round(Icons.tune, tr('Settings'), _showColorSettingsDialog),
            ],
          ),
          CustomPaint(
            painter: LandmarkSkylinePainter(theme),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 118, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('UNESCO',
                      style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 4,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFC4600A))),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(tr('World Heritage'),
                        style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.5,
                            color: theme.ink)),
                  ),
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: '$visited',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: theme.accent)),
                    TextSpan(
                        text: ' / $total',
                        style: TextStyle(fontSize: 13, color: theme.muted)),
                  ])),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Only places already visited get a dot (and wishlisted ones when asked
  /// for): drawing all of them made the map crawl.
  Widget _buildMap(LandmarkMapTheme theme, UnescoProvider provider,
      bool Function(UnescoSite) passes) {
    final countryProvider = context.read<CountryProvider>();
    final markers = <Marker>[];
    for (final site in widget.allItems) {
      if (!passes(site)) continue;
      final siteVisited = provider.visitedSites.contains(site.name);
      final partCount = provider.getVisitedSubLocationCount(site.name);
      final wished = provider.wishlistedSites.contains(site.name) &&
          (_showWishlist ||
              _listFilter == LandmarkListFilter.wishlist ||
              _colorMode == UnescoColorMode.wishlist);
      if (!siteVisited && partCount == 0 && !wished && !_showUnvisited) {
        continue;
      }
      for (final location in site.locations) {
        final partVisited =
            provider.isSubLocationVisited(site.name, location.name);
        // With single places ticked off, only those are marked.
        if (partCount > 0 && !partVisited && !_showUnvisited) continue;
        final marked = partCount > 0 ? partVisited : siteVisited || wished;
        var color = _getMarkerColor(site, provider, countryProvider, partVisited);
        if (!siteVisited && !partVisited && wished) {
          color = _wishlistColor.value == _defaultWishlistColor.value
              ? theme.wish
              : _wishlistColor;
        }
        markers.add(Marker(
          width: 28,
          height: 28,
          point: LatLng(location.latitude, location.longitude),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _select(site),
            child: Center(
              child: Container(
                width: marked ? 11 : 6,
                height: marked ? 11 : 6,
                decoration: BoxDecoration(
                  color: marked ? color : theme.muted,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: Colors.white, width: marked ? 1.6 : .8),
                ),
              ),
            ),
          ),
        ));
      }
    }

    final selected = _selectedItem;
    if (selected != null && selected.locations.isNotEmpty) {
      markers.add(Marker(
        width: 22,
        height: 22,
        point: LatLng(selected.locations.first.latitude,
            selected.locations.first.longitude),
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFC4600A), width: 2.5),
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
        MarkerLayer(markers: markers),
      ],
    );
  }

  void _showColorSettingsDialog() {
    var tempColorMode = _colorMode;
    var tempSameColor = _sameColor;
    var tempWishlistColor = _wishlistColor;
    var tempShowUnvisited = _showUnvisited;
    var tempShowWishlist = _showWishlist;

    var tempByVisitRanges = _byVisitRanges.map((e) => VisitCountRange(
      from: int.tryParse(e.controller.text) ?? e.from,
      color: e.color,
    )).toList();
    for (var range in tempByVisitRanges) {
      range.controller = TextEditingController(text: range.from.toString());
    }

    var tempTypeColors = Map<String, Color>.from(_typeColors);

    void validateAndSave() {
      for (var range in tempByVisitRanges) {
        range.from = int.tryParse(range.controller.text) ?? range.from;
      }
      // The colour lookup walks these from the highest down.
      tempByVisitRanges.sort((a, b) => a.from.compareTo(b.from));
      for (var range in _byVisitRanges) range.controller.dispose();

      setState(() {
        _colorMode = tempColorMode;
        _sameColor = tempSameColor;
        _wishlistColor = tempWishlistColor;
        _showUnvisited = tempShowUnvisited;
        _showWishlist = tempShowWishlist;
        _byVisitRanges = tempByVisitRanges;
        _typeColors = tempTypeColors;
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
                  style: ElevatedButton.styleFrom(shape: const StadiumBorder()),
                  child:  Text(tr('Select')),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          );
        },
        child: Container(
          width: 28,
          height: 28,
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

                      ...UnescoColorMode.values.map((mode) {
                        String title;
                        switch(mode) {
                          case UnescoColorMode.sameColor: title = "Same Color"; break;
                          case UnescoColorMode.byVisits: title = "By Visits"; break;
                          case UnescoColorMode.byType: title = "By Type"; break;
                          case UnescoColorMode.byRating: title = "By Rating"; break;
                          case UnescoColorMode.byContinent: title = "By Continent"; break;
                          case UnescoColorMode.wishlist: title = "Wishlist Only"; break;
                        }

                        return RadioListTile<UnescoColorMode>(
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

                      if (tempColorMode == UnescoColorMode.sameColor)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(child: Text(tr('Visited Color'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins())),
                            buildColorPicker(tempSameColor, (c) => setStateDialog(() => tempSameColor = c))
                          ],
                        ),

                      if (tempColorMode == UnescoColorMode.byVisits) ...[
                        const SizedBox(height: 8),
                        Text(tr('Visit Count Colors'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 8),
                        ...tempByVisitRanges.asMap().entries.map((entry) {
                          int index = entry.key;
                          var range = entry.value;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 50,
                                  child: TextField(
                                    controller: range.controller,
                                    keyboardType: TextInputType.number,
                                    style: GoogleFonts.poppins(fontSize: 13),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                      tr(index == tempByVisitRanges.length - 1 ? 'Visits +' : 'Visits'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(fontSize: 13)
                                  ),
                                ),
                                const Spacer(),
                                buildColorPicker(range.color, (newColor) {
                                  setStateDialog(() {
                                    range.color = newColor;
                                  });
                                }),
                              ],
                            ),
                          );
                        }).toList(),
                      ],

                      if (tempColorMode == UnescoColorMode.byType) ...[
                        const SizedBox(height: 8),
                        Text(tr('Type Colors'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 8),
                        ...tempTypeColors.entries.map((entry) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(child: Text(tr(entry.key), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))),
                                buildColorPicker(entry.value, (newColor) {
                                  setStateDialog(() {
                                    tempTypeColors[entry.key] = newColor;
                                  });
                                }),
                              ],
                            ),
                          );
                        }).toList(),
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
                      tempColorMode = UnescoColorMode.sameColor;
                      tempTypeColors = _defaultTypeColors();
                      tempSameColor = tempTypeColors['Cultural']!;
                      tempWishlistColor = _defaultWishlistColor;
                      tempShowUnvisited = false;
                      tempShowWishlist = false;
                      tempByVisitRanges = _defaultVisitRanges();
                    });
                    // The fields still hold the old controllers until the next frame.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      for (var range in oldRanges) range.controller.dispose();
                    });
                  },
                ),
                TextButton(
                  child: Text(tr('Cancel'), style: GoogleFonts.poppins(color: Colors.grey)),
                  onPressed: () {
                    for (var range in tempByVisitRanges) range.controller.dispose();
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
