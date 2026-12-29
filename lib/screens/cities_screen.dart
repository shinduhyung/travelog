import 'package:jidoapp/widgets/city_tour_navigation.dart';
import 'package:jidoapp/widgets/city_detail_modal.dart' as city_detail
    show showCityDetailModal;
// lib/screens/cities_screen.dart

import 'dart:async';
import 'dart:math';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:collection/collection.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:country_flags/country_flags.dart';
import 'cities_map_share.dart';
import 'package:jidoapp/trips/trip_style.dart' show tripCount;
import 'package:jidoapp/widgets/city_looks.dart';
import 'package:jidoapp/widgets/drawn_globes.dart';
import 'package:jidoapp/widgets/drawn_map.dart';
import 'package:jidoapp/widgets/visited_globe.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/widgets/state_dex/city_districts.dart';

enum CitiesColorMode { byVisits, byDuration, byRating, byContinent, bySubregion, sameColor }
enum SizingMode { population, duration, visitCount }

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

class DurationRange {
  int fromDays;
  Color color;
  TextEditingController controller;

  DurationRange({required this.fromDays, required this.color})
      : controller = TextEditingController(text: fromDays.toString());

  DurationRange copyWith({int? fromDays, Color? color}) {
    return DurationRange(
      fromDays: fromDays ?? this.fromDays,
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

class CitiesScreen extends StatefulWidget {
  const CitiesScreen({super.key, this.initialCountryIsoA3});

  /// 나라 화면에서 열면 그 나라 도시만 보여준다.
  final String? initialCountryIsoA3;

  @override
  State<CitiesScreen> createState() => _CitiesScreenState();
}

class _CitiesScreenState extends State<CitiesScreen> {
  final MapController _mapController = MapController();
  List<City> _visibleCities = [];
  Timer? _debounce;
  final TextEditingController _searchController = TextEditingController();
  bool _isMapReady = false;

  /// 안쪽 디자인 단추로 고른 모습.
  CityLook _look = CityLook.clean;
  final _pinKey = GlobalKey<CityPinLayerState>();
  final _globeKey = GlobalKey<VisitedGlobeState>();

  /// 지도가 차지하는 높이의 비율. 판의 손잡이로 바꾼다.
  double _mapShare = .46;

  /// 모든 핀에 함께 곱하는 크기.
  double _pinScale = 1;

  final _pages = PageController(viewportFraction: .84);
  String? _highlightedCityName;
  String? _tappedCityNameForTag;

  CitiesColorMode _colorMode = CitiesColorMode.sameColor;
  List<VisitCountRange> _byVisitRanges = [];
  List<DurationRange> _byDurationRanges = [];
  List<RatingCategory> _byRatingRanges = [];

  Color _homeColor = Colors.black;
  Color _livedColor = Colors.brown;
  Color _sameColor = Colors.amber;
  Color _unknownDurationColor = Colors.grey;
  Color _unknownRatingColor = Colors.grey;

  Map<String, Color> _byContinentColors = {};
  Map<String, Color> _bySubregionColors = {};

  bool _showHome = true;
  bool _showLived = true;
  bool _showUnvisited = false;
  bool _showLegend = true;

  bool _showFlags = true;

  bool _filterVisited = false;
  bool _filterWishlist = false;
  bool _filterHome = false;
  bool _filterLived = false;
  RegionFilter _region = const RegionFilter();

  RegionPlace _placeOf(City city, CountryProvider countries) => (
    countries: [?countries.countriesByIso[city.countryIsoA2]],
    city: '',
  );

  void _setRegion(RegionFilter value) {
    setState(() => _region = value);
    _updateVisibleCities();
    if (value.isEmpty || !_isMapReady) return;
    final countries = context.read<CountryProvider>();
    final points = [
      for (final city in context.read<CityProvider>().allCities)
        if (value.matches(_placeOf(city, countries)))
          LatLng(city.latitude, city.longitude),
    ];
    if (points.isEmpty) return;
    if (_look.globe) {
      final box = LatLngBounds.fromPoints(points);
      _globeKey.currentState?.turnTo(box.center.latitude, box.center.longitude);
      return;
    }
    _mapController.fitCamera(CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(points),
      padding: const EdgeInsets.all(28),
      maxZoom: 9,
    ));
  }

  SizingMode? _sizingMode = SizingMode.population;
  double _fixedMarkerRadius = 2.5;
  bool _showWishlist = true;
  Color _wishlistColor = Colors.red;

  static const List<String> continentFullNames = ['Asia', 'Europe', 'Africa', 'North America', 'South America', 'Oceania'];
  static const Color unvisitedColor = Colors.transparent;

  LatLng? _tappedLocation;

  double _getMarkerRadius(City city, CityProvider cityProvider) => _ownRadius(city, cityProvider) * _pinScale;

  double _ownRadius(City city, CityProvider cityProvider) {
    if (_sizingMode == null) {
      return _fixedMarkerRadius;
    }

    const double minRadius = 1.0;
    const double maxRadius = 6.0;

    final detail = cityProvider.visitDetails[city.name];

    switch (_sizingMode!) {
      case SizingMode.population:
        if (city.population <= 0) return 0.5;
        double radius = 1.0 + 0.8 * (log(city.population / 50000));
        return radius.clamp(minRadius, maxRadius);

      case SizingMode.visitCount:
        final visitCount = detail?.visitDateRanges.length ?? 0;
        if (visitCount <= 0) return minRadius;
        final count = min(visitCount, 10);
        final k = 3.0 / sqrt(3);
        final radius = k * sqrt(count) * 1.3;
        return radius.clamp(minRadius, maxRadius);

      case SizingMode.duration:
        final durationInDays = detail?.totalDurationInDays() ?? 0;
        if (durationInDays <= 0) return minRadius;
        final duration = min(durationInDays, 1000);
        final logDuration = log(duration + 1);
        if (logDuration <= 0) return minRadius;
        final k = maxRadius / sqrt(log(1001));
        final radius = k * sqrt(logDuration) * 1.5;
        return radius.clamp(minRadius, maxRadius);
    }
  }


  @override
  void initState() {
    super.initState();
    if (widget.initialCountryIsoA3 != null) _region = RegionFilter(country: widget.initialCountryIsoA3);
    _searchController.addListener(_updateVisibleCities);
    _loadColorSettings();
    _loadFilterSettings();

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.bottom]);

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _pages.dispose();
    for (var range in _byVisitRanges) {
      range.controller.dispose();
    }
    for (var range in _byDurationRanges) {
      range.controller.dispose();
    }

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    super.dispose();
  }

  void _onMapChanged(MapPosition position, bool hasGesture) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _updateVisibleCities);

    if (hasGesture) {
      setState(() {
        _highlightedCityName = null;
        _tappedCityNameForTag = null;
      });
    }
  }

  void _onMapTap(TapPosition tapPosition, LatLng latLng) {
    final at = tapPosition.relative;
    final spot = at == null ? null : _pinKey.currentState?.hit(_mapController.camera, at);
    // 여러 도시가 모인 핀을 누르면 다가가서 펼친다.
    if (spot != null && spot.count > 1 && _mapController.camera.zoom < 9) {
      _mapController.move(spot.pin.at, _mapController.camera.zoom + 1.6);
      return;
    }
    setState(() {
      _tappedLocation = spot == null ? latLng : null;
      _highlightedCityName = null;
      _tappedCityNameForTag = spot?.pin.city.name;
    });
  }

  void _onGlobeTap(PinSpot? spot) => setState(() => _tappedCityNameForTag = spot?.pin.city.name);

  /// 지도를 그 도시로 옮긴다.
  void _goTo(City city, double zoom) {
    if (_look.globe) {
      _globeKey.currentState?.turnTo(city.latitude, city.longitude);
    } else if (_isMapReady) {
      _mapController.move(LatLng(city.latitude, city.longitude), zoom);
    }
  }

  /// 안에서 고른 디자인은 다시 바꿀 때까지 이 화면에 남는다.
  Future<void> _setLook(CityLook look) async {
    if (look == _look) return;
    final visited = context.read<CityProvider>();
    setState(() {
      if (look.globe != _look.globe) _isMapReady = false;
      if (look.globe) _isMapReady = true;
      _look = look;
      _tappedCityNameForTag = _highlightedCityName = null;
      _tappedLocation = null;
      if (look.startsVisited && !_filterWishlist && !_filterHome && !_filterLived) {
        _filterVisited = visited.allCities.any((c) => visited.isVisited(c.name));
      }
    });
    _saveColorSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateVisibleCities());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(cityLookPrefKey, look.name);
  }

  void _updateVisibleCities() {
    if (!mounted || !_isMapReady) return;

    final cityProvider = Provider.of<CityProvider>(context, listen: false);
    // 지구본과 넘기는 카드는 지도에 보이는 곳과 상관없이 모두 보여 준다.
    final bounds = _look.globe || _look.row == CityRowKind.slide ? null : _mapController.camera.visibleBounds;
    final searchQuery = _searchController.text.toLowerCase();
    final countries = context.read<CountryProvider>();

    final newVisibleCities = cityProvider.allCities.where((city) {
      // A chosen region lists all its cities, wherever the map is looking.
      final isInBounds = _region.isEmpty
          ? bounds?.contains(LatLng(city.latitude, city.longitude)) ?? true
          : _region.matches(_placeOf(city, countries));
      final matchesSearch = cityNameContains(city.name, searchQuery);

      if (!isInBounds) return false;
      if (!matchesSearch) return false;

      final detail = cityProvider.visitDetails[city.name];
      final isVisited = cityProvider.isVisited(city.name);
      final isWishlisted = detail?.isWishlisted ?? false;
      final isHome = cityProvider.getCityHomeStatus(city.name);
      final hasLived = detail?.hasLived ?? false;

      if (_filterVisited && !isVisited) return false;

      if (_filterWishlist && !isWishlisted) return false;

      if (_filterHome && !isHome) return false;

      if (_filterLived && !hasLived) return false;

      return true;
    }).toList();

    newVisibleCities.sort((a, b) => b.population.compareTo(a.population));
    if (_look.row == CityRowKind.grouped) {
      // 나라끼리 모으고, 도시가 많은 나라부터.
      final by = newVisibleCities.groupListsBy((c) => c.countryIsoA2).values.sorted((a, b) => b.length.compareTo(a.length));
      newVisibleCities.setAll(0, by.flattened.toList());
    }

    if (mounted && !listEquals(_visibleCities, newVisibleCities)) {
      setState(() => _visibleCities = newVisibleCities);
    }
  }

  Future<void> _loadColorSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        final colorModeStr = prefs.getString('citiesColorMode');
        _colorMode = CitiesColorMode.values.firstWhere(
              (e) => e.toString() == 'CitiesColorMode.$colorModeStr',
          orElse: () => CitiesColorMode.sameColor,
        );

        final sizingModeStr = prefs.getString('citiesSizingMode');
        if (sizingModeStr == 'null') {
          _sizingMode = null;
        } else if (sizingModeStr != null) {
          _sizingMode = SizingMode.values.firstWhereOrNull(
                (e) => e.toString() == 'SizingMode.$sizingModeStr',
          );
        } else {
          _sizingMode = null;
        }

        _homeColor = Color(prefs.getInt('cityHomeColor') ?? Colors.black.value);
        _livedColor = Color(prefs.getInt('cityLivedColor') ?? Colors.brown.shade700.value);
        _sameColor = Color(prefs.getInt('citiesSameColor') ?? Colors.amber.value);
        _unknownDurationColor = Color(prefs.getInt('cityUnknownDurationColor') ?? Colors.grey.shade300.value);
        _unknownRatingColor = Color(prefs.getInt('cityUnknownRatingColor') ?? Colors.grey.shade300.value);
        _showHome = prefs.getBool('showCityHome') ?? true;
        _showLived = prefs.getBool('showCityLived') ?? true;
        _showUnvisited = prefs.getBool('showCityUnvisited') ?? false;
        _showLegend = prefs.getBool('showCitiesLegend') ?? true;
        _fixedMarkerRadius = prefs.getDouble('fixedMarkerRadius') ?? 2.5;
        _showWishlist = prefs.getBool('showCityWishlist') ?? true;
        _wishlistColor = Color(prefs.getInt('cityWishlistColor') ?? Colors.red.shade700.value);

        _showFlags = prefs.getBool('showCityFlags') ?? true;

        final visitRangesJson = prefs.getString('byCityVisitRanges');
        if (visitRangesJson != null) {
          final List<dynamic> decoded = json.decode(visitRangesJson);
          _byVisitRanges = decoded.map((e) => VisitCountRange(
            from: e['from'],
            color: Color(e['color']),
          )).toList();
          for (var range in _byVisitRanges) {
            range.controller = TextEditingController(text: range.from.toString());
          }
        } else {
          _byVisitRanges = [
            VisitCountRange(from: 1, color: const Color(0xFFADD8E6)),
            VisitCountRange(from: 2, color: const Color(0xFF87CEEB)),
            VisitCountRange(from: 3, color: const Color(0xFF1E90FF)),
            VisitCountRange(from: 4, color: const Color(0xFF4169E1)),
            VisitCountRange(from: 5, color: const Color(0xFF6A0DAD)),
          ];
        }

        final durationRangesJson = prefs.getString('byCityDurationRanges');
        if (durationRangesJson != null) {
          final List<dynamic> decoded = json.decode(durationRangesJson);
          _byDurationRanges = decoded.map((e) => DurationRange(
            fromDays: e['fromDays'],
            color: Color(e['color']),
          )).toList();
          for (var range in _byDurationRanges) {
            range.controller = TextEditingController(text: range.fromDays.toString());
          }
        } else {
          _byDurationRanges = [
            DurationRange(fromDays: 0, color: Colors.indigo.shade100),
            DurationRange(fromDays: 1, color: Colors.cyan.shade200),
            DurationRange(fromDays: 3, color: Colors.cyan.shade400),
            DurationRange(fromDays: 7, color: Colors.cyan.shade600),
            DurationRange(fromDays: 30, color: Colors.cyan.shade800),
            DurationRange(fromDays: 90, color: Colors.teal.shade900),
          ];
        }

        final ratingRangesJson = prefs.getString('byCityRatingRanges');
        if (ratingRangesJson != null) {
          final List<dynamic> decoded = json.decode(ratingRangesJson);
          _byRatingRanges = decoded.map((e) => RatingCategory(
            rating: (e['rating'] as num).toDouble(),
            color: Color(e['color']),
          )).toList();
        } else {
          _byRatingRanges = [
            RatingCategory(rating: 1.0, color: Colors.red.shade300),
            RatingCategory(rating: 2.0, color: Colors.orange.shade400),
            RatingCategory(rating: 3.0, color: Colors.yellow.shade600),
            RatingCategory(rating: 4.0, color: Colors.lightGreen.shade500),
            RatingCategory(rating: 4.5, color: Colors.green.shade700),
          ];
        }

        final continentColorsJson = prefs.getString('byContinentColors');
        if (continentColorsJson != null) {
          final Map<String, dynamic> decoded = json.decode(continentColorsJson);
          _byContinentColors = decoded.map((key, value) => MapEntry(key, Color(value)));
        } else {
          _byContinentColors = {
            'Europe': Colors.yellow.shade700,
            'Asia': Colors.pink.shade300,
            'Africa': Colors.brown.shade400,
            'North America': Colors.blue.shade400,
            'South America': Colors.green.shade400,
            'Oceania': Colors.purple.shade400,
          };
        }

        final subregionColorsJson = prefs.getString('bySubregionColors');
        if (subregionColorsJson != null) {
          final Map<String, dynamic> decoded = json.decode(subregionColorsJson);
          _bySubregionColors = decoded.map((key, value) => MapEntry(key, Color(value)));
        } else {
          _bySubregionColors = {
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
        }
      });
    }
  }

  Future<void> _loadFilterSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _look = CityLook.read(prefs.getString(cityLookPrefKey));
        if (_look.globe) _isMapReady = true;
        _pinScale = prefs.getDouble('cityPinScale') ?? 1;
        _filterVisited = prefs.getBool('filterVisited') ?? false;
        _filterWishlist = prefs.getBool('filterWishlist') ?? false;
        _filterHome = prefs.getBool('filterHome') ?? false;
        _filterLived = prefs.getBool('filterLived') ?? false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_isMapReady) _setRegion(_region);
      });
    }
  }

  Future<void> _saveColorSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('citiesColorMode', _colorMode.toString().split('.').last);
    await prefs.setString('citiesSizingMode', _sizingMode != null ? _sizingMode.toString().split('.').last : 'null');

    await prefs.setInt('cityHomeColor', _homeColor.value);
    await prefs.setInt('cityLivedColor', _livedColor.value);
    await prefs.setInt('citiesSameColor', _sameColor.value);
    await prefs.setInt('cityUnknownDurationColor', _unknownDurationColor.value);
    await prefs.setInt('cityUnknownRatingColor', _unknownRatingColor.value);
    await prefs.setBool('showCityHome', _showHome);
    await prefs.setBool('showCityLived', _showLived);
    await prefs.setBool('showCitiesLegend', _showLegend);
    await prefs.setBool('showCityUnvisited', _showUnvisited);
    await prefs.setDouble('fixedMarkerRadius', _fixedMarkerRadius);
    await prefs.setDouble('cityPinScale', _pinScale);
    await prefs.setBool('showCityWishlist', _showWishlist);
    await prefs.setInt('cityWishlistColor', _wishlistColor.value);

    await prefs.setBool('showCityFlags', _showFlags);

    await prefs.setBool('filterVisited', _filterVisited);
    await prefs.setBool('filterWishlist', _filterWishlist);
    await prefs.setBool('filterHome', _filterHome);
    await prefs.setBool('filterLived', _filterLived);

    final visitRangesJson = json.encode(_byVisitRanges.map((e) => {
      'from': int.tryParse(e.controller.text) ?? e.from,
      'color': e.color.value,
    }).toList());
    await prefs.setString('byCityVisitRanges', visitRangesJson);

    final durationRangesJson = json.encode(_byDurationRanges.asMap().entries.map((entry) {
      final e = entry.value;
      final fromDays = entry.key == 0 ? 0 : (int.tryParse(e.controller.text) ?? e.fromDays);
      return {
        'fromDays': fromDays,
        'color': e.color.value,
      };
    }).toList());
    await prefs.setString('byCityDurationRanges', durationRangesJson);

    final ratingRangesJson = json.encode(_byRatingRanges.map((e) => {
      'rating': e.rating,
      'color': e.color.value,
    }).toList());
    await prefs.setString('byCityRatingRanges', ratingRangesJson);

    final continentColorsJson = json.encode(_byContinentColors.map((key, value) => MapEntry(key, value.value)));
    await prefs.setString('byContinentColors', continentColorsJson);

    final subregionColorsJson = json.encode(_bySubregionColors.map((key, value) => MapEntry(key, value.value)));
    await prefs.setString('bySubregionColors', subregionColorsJson);
  }

  void _showAddCityDialog(BuildContext context) {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController latController = TextEditingController(text: _tappedLocation?.latitude.toStringAsFixed(4) ?? '');
    final TextEditingController lonController = TextEditingController(text: _tappedLocation?.longitude.toStringAsFixed(4) ?? '');
    final TextEditingController countryIsoController = TextEditingController();
    final TextEditingController populationController = TextEditingController();

    String? selectedContinent;
    String? selectedSubregion;

    final cityProvider = Provider.of<CityProvider>(context, listen: false);
    final countryProvider = Provider.of<CountryProvider>(context, listen: false);

    final List<String> continents = countryProvider.allCountries
        .map((c) => c.continent)
        .whereType<String>()
        .where((c) => continentFullNames.contains(c))
        .toSet()
        .toList()
      ..sort();

    List<String> getSubregionsForContinent(String continent) {
      return countryProvider.allCountries
          .where((c) => c.continent == continent)
          .map((c) => c.subregion)
          .whereType<String>()
          .toSet()
          .toList()
        ..sort();
    }


    void validateAndAddCity(StateSetter setStateDialog) async {
      var cityName = nameController.text.trim();
      final lat = double.tryParse(latController.text.trim());
      final lon = double.tryParse(lonController.text.trim());
      final population = populationController.text.trim().isEmpty ? 0 : (int.tryParse(populationController.text.trim()) ?? 0);
      final countryIsoA2 = countryIsoController.text.trim().toUpperCase();
      final continent = selectedContinent;

      if (cityName.isEmpty || lat == null || lon == null || countryIsoA2.isEmpty || continent == null) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text(tr('Please fill in all required fields (Name, Lat/Lon, ISO, Continent).'))),
        );
        return;
      }

      if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text(tr('Latitude must be between -90 and 90, and Longitude between -180 and 180.'))),
        );
        return;
      }

      // 방문 기록은 도시 이름을 키로 저장하므로 같은 이름을 또 만들면 기존 기록을 덮어쓴다.
      // 같은 곳이면 이미 있는 도시로 옮겨 가고, 다른 곳이면 앱의 동명 도시 방식(Name(1))을 따른다.
      final typedName = cityName.toLowerCase();
      final sameNamed = cityProvider.allCities
          .where((c) => cityProvider.getOriginalCityName(c.name).toLowerCase() == typedName)
          .toList();
      final existing = sameNamed.firstWhereOrNull((c) =>
          const Distance().as(LengthUnit.Kilometer, LatLng(c.latitude, c.longitude), LatLng(lat, lon)) < 50);
      if (existing != null) {
        _mapController.move(LatLng(existing.latitude, existing.longitude), max(7.0, _mapController.camera.zoom));
        setState(() {
          _highlightedCityName = existing.name;
          _tappedLocation = null;
        });
        Navigator.of(context).pop();
        return;
      }
      if (sameNamed.isNotEmpty || cityProvider.visitDetails.containsKey(cityName)) {
        final plainName = cityName;
        final usedNames = cityProvider.allCities.map((c) => c.name).toSet();
        for (int i = 1; usedNames.contains(cityName) || cityProvider.visitDetails.containsKey(cityName); i++) {
          cityName = '$plainName($i)';
        }
      }

      cityProvider.addCustomCity(cityName, lat, lon, countryIsoA2, continent, population);

      cityProvider.updateCityVisitDetail(cityName, CityVisitDetail(
        name: cityName,
        hasLived: false,
        isHome: false,
        isWishlisted: true,
        rating: 0.0,
        visitDateRanges: [],
        memo: 'Custom city added by user.',
        photos: [],
        arrivalDate: '', departureDate: '', duration: '',
        arrivalTime: null, departureTime: null,
      ));

      _updateVisibleCities();
      _mapController.move(LatLng(lat, lon), max(7.0, _mapController.camera.zoom));
      setState(() {
        _highlightedCityName = cityName;
        _tappedLocation = null;
      });

      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('City "${cityLabel(cityName)}" added successfully!', entities: [cityLabel(cityName)]))),
      );
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title:  Text(tr('Add New Custom City')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: nameController, decoration:  InputDecoration(labelText: tr('City Name'))),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: latController,
                            decoration:  InputDecoration(labelText: tr('Latitude')),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: lonController,
                            decoration:  InputDecoration(labelText: tr('Longitude')),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.touch_app, size: 18),
                        label:  Text(tr('Tap on map to select'), style: TextStyle(fontSize: 12)),
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                             SnackBar(content: Text(tr('Tap a location on the map, then re-open the Add City dialog.'))),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: countryIsoController,
                      decoration:  InputDecoration(labelText: tr('Country ISO A2 (e.g., US)'), counterText: ''),
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 2,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      borderRadius: BorderRadius.circular(16),
                      value: selectedContinent,
                      isExpanded: true,
                      decoration:  InputDecoration(labelText: tr('Continent'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                      hint:  Text(tr('Select Continent'), maxLines: 1, overflow: TextOverflow.ellipsis),
                      items: continents.map((continent) {
                        return DropdownMenuItem(value: continent, child: Text(tr(continent), maxLines: 1, overflow: TextOverflow.ellipsis));
                      }).toList(),
                      onChanged: (String? newValue) {
                        setStateDialog(() {
                          selectedContinent = newValue;
                          selectedSubregion = null;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      borderRadius: BorderRadius.circular(16),
                      value: selectedSubregion,
                      isExpanded: true,
                      decoration:  InputDecoration(labelText: tr('Subregion'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                      hint:  Text(tr('Select Subregion (Optional)'), maxLines: 1, overflow: TextOverflow.ellipsis),
                      items: selectedContinent != null
                          ? getSubregionsForContinent(selectedContinent!).map((subregion) {
                        return DropdownMenuItem(value: subregion, child: Text(tr(subregion), maxLines: 1, overflow: TextOverflow.ellipsis));
                      }).toList()
                          : [],
                      onChanged: selectedContinent != null
                          ? (String? newValue) {
                        setStateDialog(() {
                          selectedSubregion = newValue;
                        });
                      }
                          : null,
                      disabledHint:  Text(tr('Select a Continent first'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: populationController,
                      decoration:  InputDecoration(labelText: tr('Population (Leave blank for Unknown)')),
                      keyboardType: TextInputType.number,
                    ),
                     Padding(padding: EdgeInsets.only(top: 10), child: Text(tr('Unknown population will be set to 0 in data.'), style: TextStyle(fontSize: 12, color: Colors.grey))),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child:  Text(tr('Cancel'))),
                ElevatedButton(onPressed: () => validateAndAddCity(setStateDialog), child:  Text(tr('Add City'))),
              ],
            );
          },
        );
      },
    );
  }

  void _setFilter(String? only) {
    setState(() {
      _filterVisited = only == 'Visited';
      _filterWishlist = only == 'Wishlist';
      _filterHome = only == 'Home';
      _filterLived = only == 'Lived';
    });
    _saveColorSettings();
    _updateVisibleCities();
  }

  Widget _buildFilters() {
    final continents = _look.row == CityRowKind.poster;
    final all = !_filterVisited && !_filterWishlist && !_filterHome && !_filterLived;
    Widget chip(String label, bool on, VoidCallback onTap, {Color? dot}) => Padding(
      padding: const EdgeInsets.only(right: 7),
      child: Material(
        color: on ? _look.accent : _look.soft,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (dot != null) Container(width: 9, height: 9, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
              Text(tr(label), style: continents
                  ? _look.display(17, color: on ? _look.onAccent : _look.ink)
                  : TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? _look.onAccent : _look.mute)),
            ]),
          ),
        ),
      ),
    );
    // 이 디자인은 범례를 필터에 합쳤다.
    final dots = _look == CityLook.dots;
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 9, 10),
        children: [
          if (continents)
            for (final c in continentFullNames)
              chip(c, _region.continent == c, () => _setRegion(_region.continent == c ? const RegionFilter() : RegionFilter(continent: c))),
          chip('All', all, () => _setFilter(null)),
          chip('Visited', _filterVisited, () => _setFilter(_filterVisited ? null : 'Visited'), dot: dots ? _sameColor : null),
          chip('Wishlist', _filterWishlist, () => _setFilter(_filterWishlist ? null : 'Wishlist'), dot: dots ? _wishlistColor : null),
          chip('Home', _filterHome, () => _setFilter(_filterHome ? null : 'Home'), dot: dots ? _homeColor : null),
          chip('Lived', _filterLived, () => _setFilter(_filterLived ? null : 'Lived'), dot: dots ? _livedColor : null),
        ],
      ),
    );
  }

  Widget _buildInfoTag(City city, CityProvider cityProvider) {
    final Color tagColor = _getCircleColor(city, cityProvider);
    final Color tagTextColor = ThemeData.estimateBrightnessForColor(tagColor) == Brightness.dark
        ? Colors.white
        : Colors.black;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tagColor.withOpacity(0.95),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              cityLabel(city.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tagTextColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () {
              _showCityDetailsModal(city, cityProvider);
              setState(() {
                _tappedCityNameForTag = null;
              });
            },
            child: Icon(
              Icons.info_outline,
              color: tagTextColor,
              size: 16,
            ),
          ),
        ],
      ),
    );
  }


  PinDress get _dress => switch (_look.pins) {
    CityPinKind.user => _showFlags ? PinDress.flags : PinDress.dots,
    CityPinKind.dots => PinDress.dots,
    CityPinKind.photos => PinDress.photos,
    CityPinKind.none => PinDress.none,
  };

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final padding = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _look.top.computeLuminance() > .5 ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _look.sheet,
        resizeToAvoidBottomInset: false,
        body: Consumer2<CityProvider, CountryProvider>(
          builder: (context, cityProvider, countryProvider, child) {
            if (cityProvider.isLoading || countryProvider.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            final visited = [for (final c in cityProvider.allCities) if (cityProvider.isVisited(c.name)) c]
              ..sort((a, b) => b.population.compareTo(a.population));
            final slides = _look.row == CityRowKind.slide;
            return LayoutBuilder(builder: (context, box) {
              // 글자를 칠 때는 자판 위로 목록이 보이게 판을 올린다.
              final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
              final top = slides ? box.maxHeight : box.maxHeight * (typing ? .16 : _mapShare);
              final mapHeight = slides ? box.maxHeight : math.min(box.maxHeight, box.maxHeight * _mapShare + 26);
              return Stack(
                children: [
                  Positioned(left: 0, right: 0, top: 0, height: mapHeight, child: _buildMap(visited, cityProvider, countryProvider, padding)),
                  Positioned(left: 12, right: 12, top: padding.top + 8, child: _buildTopBar(visited, cityProvider, countryProvider)),
                  if (_showLegend && !(_look == CityLook.dots && _colorMode == CitiesColorMode.sameColor))
                    Positioned(
                      left: 12,
                      right: 12,
                      top: slides ? padding.top + 116 : null,
                      bottom: slides ? null : box.maxHeight - top + 8,
                      child: Align(alignment: slides ? Alignment.topLeft : Alignment.bottomLeft, child: _buildLegendWidget()),
                    ),
                  if (slides)
                    ..._buildSlides(cityProvider, countryProvider, padding)
                  else
                    Positioned(left: 0, right: 0, top: top, bottom: 0, child: _buildSheet(visited, cityProvider, countryProvider, box.maxHeight)),
                ],
              );
            });
          },
        ),
      ),
    );
  }

  Widget _buildTopBar(List<City> visited, CityProvider cityProvider, CountryProvider countryProvider) {
    Widget button(IconData icon, String tip, VoidCallback onTap) => IconButton(
      icon: Icon(icon, size: 20, color: _look.top),
      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      constraints: const BoxConstraints.tightFor(width: 40, height: 42),
      padding: EdgeInsets.zero,
      onPressed: onTap,
      tooltip: tr(tip),
    );
    Widget pill(List<Widget> children) => Material(
      color: _look.button,
      elevation: _look.dark || _look.button.a < .8 ? 0 : 2,
      shadowColor: const Color(0x55000000),
      borderRadius: BorderRadius.circular(21),
      clipBehavior: Clip.antiAlias,
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
    return Row(
      children: [
        if (Navigator.of(context).canPop()) ...[
          pill([button(Icons.arrow_back_rounded, 'Back', () => Navigator.of(context).maybePop())]),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(color: _look.button, borderRadius: BorderRadius.circular(21)),
              child: Text(tr('Cities'), maxLines: 1, overflow: TextOverflow.ellipsis, style: _look.display(17, color: _look.top)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        pill([
          button(Icons.palette_outlined, 'Map design', () => showCityLookPicker(context, selected: _look, onSelected: _setLook)),
          button(Icons.tune_rounded, 'Color Settings', _showColorSettingsDialog),
          button(_showLegend ? Icons.visibility_off_outlined : Icons.visibility_outlined, _showLegend ? 'Hide Legend' : 'Show Legend', () {
            setState(() => _showLegend = !_showLegend);
            _saveColorSettings();
          }),
          button(Icons.ios_share_rounded, 'Share Map', () => CitiesMapShare.share(
            context: context,
            visitedCities: visited,
            allCountries: countryProvider.allCountries,
            visitDetails: cityProvider.visitDetails,
            initialCenter: const LatLng(20, 0),
            initialZoom: 1.5,
            showFlags: true,
            visitedColor: Colors.amber,
            nonVisitedColor: Colors.grey,
            populationFactor: 1.0,
            stayFactor: 1.0,
          )),
          button(Icons.add_rounded, 'Add Custom City', () => _showAddCityDialog(context)),
        ]),
      ],
    );
  }

  Widget _buildMap(List<City> visited, CityProvider cityProvider, CountryProvider countryProvider, EdgeInsets padding) {
    final byName = {for (final c in cityProvider.allCities) c.name: c};
    City? named(String? name) => name == null ? null : byName[name];
    final pins = [
      if (_showWishlist)
        for (final d in cityProvider.visitDetails.values)
          if (d.isWishlisted && byName[d.name] != null)
            CityPin(byName[d.name]!, color: _wishlistColor, size: _getMarkerRadius(byName[d.name]!, cityProvider), heart: true),
      for (final c in visited) CityPin(c, color: _getCircleColor(c, cityProvider), size: _getMarkerRadius(c, cityProvider)),
    ];
    final painted = <String>{
      if (_look.paints)
        for (final c in visited) ?countryProvider.countriesByIso[c.countryIsoA2]?.isoA3,
    };
    final tagged = named(_tappedCityNameForTag);
    final marked = named(_highlightedCityName);

    if (_look.globe) {
      return Stack(
        children: [
          Positioned.fill(
            child: VisitedGlobe(
              key: _globeKey,
              look: _look.map,
              countries: countryProvider.allCountries,
              visited: painted,
              cities: [for (final c in visited) GlobeCity(c.name, c.latitude, c.longitude)],
              pins: pins,
              city: _look,
              dress: _dress,
              onTapPin: _onGlobeTap,
              marked: marked == null ? null : (marked.latitude, marked.longitude),
              centre: visited.isEmpty ? null : (visited.first.latitude.clamp(-40.0, 40.0), visited.first.longitude),
              overlayPadding: EdgeInsets.only(top: padding.top + 50, bottom: 26),
            ),
          ),
          if (tagged != null) Positioned(left: 40, right: 40, bottom: 40, child: Center(child: _buildInfoTag(tagged, cityProvider))),
        ],
      );
    }

    Marker pin(LatLng at, Color color, IconData icon) => Marker(
      width: 32,
      height: 32,
      point: at,
      child: Icon(icon, color: color, size: 32, shadows: const [Shadow(color: Colors.black54, blurRadius: 4)]),
    );
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: const LatLng(30, 10),
        // 세계가 화면 너비에 꼭 맞게 시작한다.
        initialZoom: math.max(0, math.log(MediaQuery.sizeOf(context).width / 256) / math.ln2),
        onPositionChanged: _onMapChanged,
        onMapReady: () {
          if (!mounted) return;
          setState(() => _isMapReady = true);
          _setRegion(_region);
        },
        cameraConstraint: CameraConstraint.unconstrained(),
        backgroundColor: _look.map.sea,
        onTap: _onMapTap,
      ),
      children: [
        DrawnGround(
          look: _look.map,
          countries: countryProvider.allCountries,
          visited: painted,
          // 어두운 지도에서는 국기가 돋보이게 나라는 조금만 밝힌다.
          tints: _look == CityLook.slate ? {for (final iso in painted) iso: const Color(0xFF5A6B82)} : const {},
        ),
        CityPinLayer(key: _pinKey, pins: pins, look: _look, dress: _dress),
        MarkerLayer(markers: [
          if (marked != null) pin(LatLng(marked.latitude, marked.longitude), _look.dark ? Colors.white : Colors.blueGrey, Icons.location_on),
          if (_tappedLocation != null) pin(_tappedLocation!, Colors.red, Icons.pin_drop),
          if (tagged != null)
            Marker(
              point: LatLng(tagged.latitude, tagged.longitude),
              width: 170,
              height: 34,
              alignment: Alignment.topCenter,
              child: Center(child: _buildInfoTag(tagged, cityProvider)),
            ),
        ]),
      ],
    );
  }

  Color _getCircleColor(City city, CityProvider cityProvider) {
    final details = cityProvider.visitDetails[city.name];
    final bool isVisited = details != null;
    final bool isHome = cityProvider.homeCityName == city.name;
    final bool hasLived = details?.hasLived ?? false;

    if (!isVisited) {
      return unvisitedColor;
    }

    if (_showHome && isHome) {
      return _homeColor;
    }

    if (_showLived && hasLived) {
      return _livedColor;
    }

    switch (_colorMode) {
      case CitiesColorMode.byVisits:
        return _byVisitRanges.lastWhere((r) => details!.visitDateRanges.length >= r.from, orElse: () => _byVisitRanges.first).color;
      case CitiesColorMode.byDuration:
        int totalDays = details.totalDurationInDays();

        if (totalDays < 0 || details!.visitDateRanges.any((range) => range.isDurationUnknown)) {
          return _unknownDurationColor;
        }

        DurationRange? selectedRange;

        for (int i = 0; i < _byDurationRanges.length; i++) {
          final current = _byDurationRanges[i];

          if (i == _byDurationRanges.length - 1) {
            if (totalDays >= current.fromDays) {
              selectedRange = current;
              break;
            }
          } else {
            final next = _byDurationRanges[i + 1];
            if (totalDays >= current.fromDays) {
              if (totalDays < next.fromDays) {
                selectedRange = current;
                break;
              }
            }
          }
        }
        return selectedRange?.color ?? _unknownDurationColor;


      case CitiesColorMode.byRating:
        // 예전 티어 화면은 별점을 10점 만점으로 저장했다.
        final rating = details!.rating > 5 ? details.rating / 2 : details.rating;
        if (rating == 0.0) return _unknownRatingColor;
        return _byRatingRanges.lastWhere((r) => rating >= r.rating, orElse: () => _byRatingRanges.first).color;
      case CitiesColorMode.byContinent:
        final continent = city.continent;
        return _byContinentColors[continent] ?? Colors.grey.shade500;
      case CitiesColorMode.bySubregion:
        final countryProvider = context.read<CountryProvider>();
        final country = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA2 == city.countryIsoA2);
        final subregion = country?.subregion;
        return _bySubregionColors[subregion] ?? Colors.grey.shade500;
      case CitiesColorMode.sameColor:
        return _sameColor;
    }
  }

  Widget _buildSearch(CityProvider cityProvider, CountryProvider countryProvider) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: Row(children: [
      Expanded(
        child: TextField(
          controller: _searchController,
          style: TextStyle(fontSize: 15.5, color: _look.ink),
          cursorColor: _look.ink,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: tr('Search Cities'),
            hintStyle: TextStyle(fontSize: 15.5, color: _look.mute),
            prefixIcon: Icon(Icons.search_rounded, color: _look.ink),
            filled: true,
            fillColor: _look.soft,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
            suffixIcon: ListenableBuilder(
              listenable: _searchController,
              builder: (context, _) => _searchController.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(icon: Icon(Icons.close_rounded, color: _look.mute), onPressed: _searchController.clear),
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      RegionFilterButton(
        filter: _region,
        accent: _look.accent,
        idle: _look.soft,
        idleInk: _look.ink,
        showCity: false,
        places: () => cityProvider.allCities.map((c) => _placeOf(c, countryProvider)),
        onChanged: _setRegion,
      ),
    ]),
  );

  /// 판 맨 위: 간 도시와 나라 수.
  Widget _buildHeading(List<City> visited, CityProvider cityProvider, CountryProvider countryProvider) {
    if (_look.row == CityRowKind.poster) {
      // 고른 대륙의 이름을 크게.
      visited = [for (final c in visited) if (_region.matches(_placeOf(c, countryProvider))) c];
    }
    final countries = {for (final c in visited) c.countryIsoA2}.length;
    final cities = tripCount(visited.length, '1 city', '{0} cities'), lands = tripCount(countries, '1 country', '{0} countries');
    if (_look.row == CityRowKind.poster) {
      final country = _region.country == null ? null : countryProvider.countriesByIso[_region.country]?.name;
      final name = country != null ? AppLocale.instance.countryName(country) : tr(_region.continent ?? 'World');
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
        child: Row(children: [
          Expanded(child: FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(name.toUpperCase(), style: _look.display(46)))),
          const SizedBox(width: 12),
          Text('$cities\n$lands', textAlign: TextAlign.right, style: _look.display(17)),
        ]),
      );
    }
    if (_look.row == CityRowKind.glass) {
      final days = visited.fold(0, (n, c) => n + (cityProvider.visitDetails[c.name]?.totalDurationInDays() ?? 0));
      Widget box(int n, String label) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 9),
          decoration: BoxDecoration(color: _look.soft, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(NumberFormat.decimalPattern().format(n), style: _look.display(22)),
            Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: _look.mute)),
          ]),
        ),
      );
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 11),
        child: Row(children: [box(visited.length, 'Cities'), box(countries, 'Countries'), box(days, 'Days')]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: cities, style: _look.row == CityRowKind.strip ? TextStyle(fontSize: 25, fontWeight: FontWeight.w700, color: _look.ink) : _look.display(25)),
            TextSpan(text: '   $lands', style: TextStyle(fontSize: 15, color: _look.mute)),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildSheet(List<City> visited, CityProvider cityProvider, CountryProvider countryProvider, double height) {
    void drag(DragUpdateDetails d) => setState(() => _mapShare = (_mapShare + d.primaryDelta! / height).clamp(.2, .78));
    final bottom = math.max(MediaQuery.paddingOf(context).bottom, MediaQuery.viewInsetsOf(context).bottom);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _look.sheet,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        gradient: _look == CityLook.glass
            ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE3E8F8), Color(0xFFF0EAF8), Color(0xFFFBE6EA)])
            : null,
        boxShadow: const [BoxShadow(color: Color(0x1A0F172A), blurRadius: 18, offset: Offset(0, -4))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: drag,
              child: Column(children: [
                Container(width: 40, height: 4, margin: const EdgeInsets.fromLTRB(0, 9, 0, 13), decoration: BoxDecoration(color: _look.ink.withValues(alpha: .2), borderRadius: BorderRadius.circular(2))),
                _buildHeading(visited, cityProvider, countryProvider),
              ]),
            ),
            _buildSearch(cityProvider, countryProvider),
            _buildFilters(),
            Expanded(
              child: _visibleCities.isEmpty
                  ? _buildEmpty()
                  : ListView.builder(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.only(bottom: bottom + 16),
                      itemCount: _visibleCities.length,
                      itemBuilder: (context, i) => _look.row == CityRowKind.grouped
                          ? _buildGrouped(i, cityProvider, countryProvider)
                          : _buildRow(_visibleCities[i], cityProvider, countryProvider),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(tr('No cities found'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: _look.mute)),
    ),
  );

  /// 나라별 묶음의 한 줄. 나라의 첫 도시 위에 나라 이름이 온다.
  Widget _buildGrouped(int i, CityProvider cityProvider, CountryProvider countryProvider) {
    final city = _visibleCities[i], iso = city.countryIsoA2;
    final first = i == 0 || _visibleCities[i - 1].countryIsoA2 != iso;
    final last = i == _visibleCities.length - 1 || _visibleCities[i + 1].countryIsoA2 != iso;
    final row = _buildRow(city, cityProvider, countryProvider);
    const round = Radius.circular(22);
    return Container(
      margin: EdgeInsets.fromLTRB(16, 0, 16, last ? 10 : 0),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: _look.soft, borderRadius: BorderRadius.vertical(top: first ? round : Radius.zero, bottom: last ? round : Radius.zero)),
      child: Material(
        type: MaterialType.transparency,
        child: !first ? Padding(padding: EdgeInsets.only(bottom: last ? 6 : 0), child: row) : Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 18, 6),
            child: Row(children: [
              SizedBox(width: 40, height: 40, child: ClipOval(child: CountryFlag.fromCountryCode(iso))),
              const SizedBox(width: 12),
              Expanded(child: Text(AppLocale.instance.countryName(city.country), maxLines: 1, overflow: TextOverflow.ellipsis, style: _look.display(16.5))),
              Text(tripCount(_visibleCities.where((c) => c.countryIsoA2 == iso).length, '1 city', '{0} cities'), style: TextStyle(fontSize: 13.5, color: _look.mute)),
            ]),
          ),
          Padding(padding: EdgeInsets.only(bottom: last ? 6 : 0), child: row),
        ]),
      ),
    );
  }

  /// 넘기는 큰 카드. 넘기면 지도도 그 도시로 간다.
  List<Widget> _buildSlides(CityProvider cityProvider, CountryProvider countryProvider, EdgeInsets padding) => [
    Positioned(left: 0, right: 0, top: padding.top + 58, child: _buildSearch(cityProvider, countryProvider)),
    Positioned(
      left: 0,
      right: 0,
      bottom: math.max(padding.bottom + 14, MediaQuery.viewInsetsOf(context).bottom + 8),
      child: Column(children: [
        _buildFilters(),
        SizedBox(
          height: 250,
          child: _visibleCities.isEmpty
              ? _buildEmpty()
              : PageView.builder(
                  key: ValueKey(Object.hash(_visibleCities.length, _visibleCities.first.name)),
                  controller: _pages,
                  itemCount: _visibleCities.length,
                  onPageChanged: (i) => _goTo(_visibleCities[i], math.max(3.6, _mapController.camera.zoom)),
                  itemBuilder: (context, i) => _buildRow(_visibleCities[i], cityProvider, countryProvider),
                ),
        ),
      ]),
    ),
  ];

  Widget _buildRow(City city, CityProvider cityProvider, CountryProvider countryProvider) {
    final visited = cityProvider.isVisited(city.name);
    return CityLookRow(
      key: ValueKey(city.name),
      look: _look,
      city: city,
      detail: cityProvider.visitDetails[city.name],
      visited: visited,
      wishColor: _wishlistColor,
      barColor: visited ? _getCircleColor(city, cityProvider) : Colors.transparent,
      showWish: _showWishlist,
      tint: _look.row == CityRowKind.tint ? DrawnShapes.of(countryProvider.allCountries).atlasColor(city.countryIsoA2, been: visited) : null,
      onTap: () => _showCityDetailsModal(city, cityProvider),
      onCenter: () {
        _goTo(city, _look.globe || !_isMapReady ? 7 : max(7.0, _mapController.camera.zoom));
        setState(() {
          _highlightedCityName = city.name;
          _tappedLocation = null;
        });
      },
      onWish: () => cityProvider.toggleCityWishlistStatus(city.name),
      onVisited: (value) => _setVisited(city, value),
    );
  }

  Future<void> _setVisited(City city, bool value) async {
    final provider = Provider.of<CityProvider>(context, listen: false);
    if (value) {
      provider.setVisitedStatus(city.name, true);
      return;
    }
    final visitDetails = provider.visitDetails[city.name];
    if (visitDetails == null || visitDetails.visitDateRanges.isEmpty) {
      provider.setVisitedStatus(city.name, false);
      return;
    }
    final int recordCount = visitDetails.visitDateRanges.length;
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(tr('Confirm Removal'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.black87)),
        content: Text(
            tr('Are you sure you want to remove all $recordCount visit records for ${cityLabel(city.name)}?', entities: [cityLabel(city.name)]),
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
    );
    if (confirm == true) provider.clearVisitHistory(city.name);
  }

  void _showCityDetailsModal(City city, CityProvider cityProvider) {
    _goTo(city, 5);
    setState(() {
      _highlightedCityName = null;
      _tappedLocation = null;
      _tappedCityNameForTag = null;
    });

    city_detail.showCityDetailModal(context, city);
  }


  Widget _buildLegendWidget() {
    if (_colorMode == CitiesColorMode.sameColor) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(color: _look.button, borderRadius: BorderRadius.circular(14)),
        child: Wrap(spacing: 12, children: [
          for (final (show, color, name) in [
            (_showHome, _homeColor, 'Home'), (_showLived, _livedColor, 'Lived'), (_showWishlist, _wishlistColor, 'Wishlist'), (true, _sameColor, 'Visited'),
          ])
            if (show) Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: _look.dark ? Border.all(color: Colors.white54, width: .7) : null)),
              const SizedBox(width: 5),
              Text(tr(name), style: TextStyle(fontSize: 12, color: _look.top)),
            ]),
        ]),
      );
    }
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(6.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_showHome) _legendRow(_homeColor, 'Home'),
            if (_showLived) _legendRow(_livedColor, 'Lived'),
            if (_showWishlist) _legendRow(_wishlistColor, 'Wishlist'),
            const Divider(height: 6, thickness: 0.5),
            _colorMode == CitiesColorMode.byVisits ? _buildVisitCountLegendContent() :
            _colorMode == CitiesColorMode.byDuration ? _buildDurationLegendContent() :
            _colorMode == CitiesColorMode.byRating ? _buildRatingLegendContent() :
            _colorMode == CitiesColorMode.byContinent ? _buildContinentLegendContent() :
            _colorMode == CitiesColorMode.bySubregion ? _buildSubregionLegendContent() :
            _colorMode == CitiesColorMode.sameColor ? _buildSameColorLegendContent() :
            const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }

  Widget _buildVisitCountLegendContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: _byVisitRanges.asMap().entries.map((entry) {
        final index = entry.key;
        final range = entry.value;
        String label;

        if (index == _byVisitRanges.length - 1) {
          label = '${range.from}+ Visits';
        } else {
          final nextRange = _byVisitRanges[index + 1];
          if (nextRange.from - 1 == range.from) {
            label = '${range.from} Visit${range.from > 1 ? 's' : ''}';
          } else {
            label = '${range.from}-${nextRange.from - 1} Visits';
          }
        }
        return _legendRow(range.color, label);
      }).toList(),
    );
  }

  Widget _buildDurationLegendContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _legendRow(_unknownDurationColor, 'Unknown / Invalid'),
        ..._byDurationRanges.asMap().entries.map((entry) {
          final index = entry.key;
          final range = entry.value;
          String label;

          if (index == _byDurationRanges.length - 1) {
            label = '${range.fromDays}+ Days';
          } else {
            final nextRange = _byDurationRanges[index + 1];
            if (nextRange.fromDays - 1 == range.fromDays) {
              label = '${range.fromDays} Day${range.fromDays > 1 ? 's' : ''}';
            } else {
              label = '${range.fromDays}-${nextRange.fromDays - 1} Days';
            }
          }
          return _legendRow(range.color, label);
        }).toList(),
      ],
    );
  }

  Widget _buildRatingLegendContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _legendRow(_unknownRatingColor, 'Unknown'),
        ..._byRatingRanges.asMap().entries.map((entry) {
          final index = entry.key;
          final category = entry.value;
          String label;
          if (index == _byRatingRanges.length - 1) {
            label = '${category.rating.toStringAsFixed(1)}+ Stars';
          } else {
            final nextCategory = _byRatingRanges[index + 1];
            label = '${category.rating.toStringAsFixed(1)} - ${(nextCategory.rating - 0.5).toStringAsFixed(1)} Stars';
          }
          return _legendRow(category.color, label);
        }).toList(),
      ],
    );
  }

  Widget _buildContinentLegendContent() {
    final countryProvider = context.read<CountryProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: countryProvider.allCountries
          .map((c) => c.continent)
          .whereType<String>()
          .toSet()
          .where((continent) => continentFullNames.contains(continent))
          .map((continent) {
        final color = _byContinentColors[continent] ?? Colors.grey.shade500;
        return _legendRow(color, continent);
      }).toList(),
    );
  }

  Widget _buildSubregionLegendContent() {
    final countryProvider = context.read<CountryProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: countryProvider.allCountries
          .map((c) => c.subregion)
          .whereType<String>()
          .toSet()
          .map((subregion) {
        final color = _bySubregionColors[subregion] ?? Colors.grey.shade500;
        return _legendRow(color, subregion);
      }).toList(),
    );
  }

  Widget _buildSameColorLegendContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _legendRow(_sameColor, 'Visited Cities'),
      ],
    );
  }

  Widget _legendRow(Color color, String name) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 12, height: 12, color: color),
          const SizedBox(width: 6),
          Text(tr(name), style: const TextStyle(fontSize: 10)),
        ],
      ),
    );
  }

  void _showColorSettingsDialog() {
    var tempSizingMode = _sizingMode;
    var tempFixedMarkerRadius = _fixedMarkerRadius;
    var tempPinScale = _pinScale;

    var tempColorMode = _colorMode;
    var tempHomeColor = _homeColor;
    var tempLivedColor = _livedColor;
    var tempSameColor = _sameColor;
    var tempUnknownDurationColor = _unknownDurationColor;
    var tempUnknownRatingColor = _unknownRatingColor;
    var tempShowHome = _showHome;
    var tempShowLived = _showLived;
    var tempShowUnvisited = _showUnvisited;
    var tempShowLegend = _showLegend;
    var tempShowWishlist = _showWishlist;
    var tempWishlistColor = _wishlistColor;

    var tempShowFlags = _showFlags;

    var tempByVisitRanges = _byVisitRanges.map((e) => e.copyWith(
        from: int.tryParse(e.controller.text) ?? e.from
    )).toList();
    for (var range in tempByVisitRanges) {
      range.controller = TextEditingController(text: range.from.toString());
    }

    var tempByDurationRanges = _byDurationRanges.asMap().entries.map((entry) {
      final e = entry.value;
      final fromDays = entry.key == 0 ? 0 : (int.tryParse(e.controller.text) ?? e.fromDays);
      return e.copyWith(fromDays: fromDays);
    }).toList();
    for (var range in tempByDurationRanges) {
      range.controller = TextEditingController(text: range.fromDays.toString());
    }


    var tempByRatingRanges = _byRatingRanges.map((e) => e.copyWith()).toList();
    var tempByContinentColors = Map<String, Color>.from(_byContinentColors);
    var tempBySubregionColors = Map<String, Color>.from(_bySubregionColors);

    void updateSizingMode(StateSetter setStateDialog, SizingMode mode, bool isEnabled) {
      setStateDialog(() {
        if (isEnabled) {
          tempSizingMode = mode;
        } else {
          if (tempSizingMode == mode) {
            tempSizingMode = null;
          }
        }
      });
    }

    void showInvalidInputError(String message) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title:  Text(tr('Invalid Input')),
          content: Text(tr(message)),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child:  Text(tr('OK')))],
        ),
      );
    }

    void validateAndSave() {
      if (tempColorMode == CitiesColorMode.byDuration) {
        if (tempByDurationRanges.length < 2 || tempByDurationRanges.length > 10) {
          showInvalidInputError('Visit duration categories must be between 2 and 10.');
          return;
        }

        for (int i = 1; i < tempByDurationRanges.length; i++) {
          final from = int.tryParse(tempByDurationRanges[i].controller.text);
          final prevFrom = int.tryParse(tempByDurationRanges[i - 1].controller.text);

          if (from == null || from < 1) {
            showInvalidInputError('Duration days must be a positive number (except for the fixed 0-day category).');
            return;
          }
          if (from <= (prevFrom ?? 0)) {
            showInvalidInputError('Duration days must be in strictly increasing order.');
            return;
          }
        }
      }

      if (tempColorMode == CitiesColorMode.byVisits) {
        if (tempByVisitRanges.length < 2 || tempByVisitRanges.length > 10) {
          showInvalidInputError('Visit count categories must be between 2 and 10.');
          return;
        }
        for (int i = 0; i < tempByVisitRanges.length; i++) {
          final from = int.tryParse(tempByVisitRanges[i].controller.text);
          if (from == null || from < 1) {
            showInvalidInputError('Visit count must be a positive number.');
            return;
          }
          if (i > 0) {
            final prevFrom = int.tryParse(tempByVisitRanges[i - 1].controller.text);
            if (from <= prevFrom!) {
              showInvalidInputError('Visit counts must be in increasing order.');
              return;
            }
          }
        }
      }
      if (tempColorMode == CitiesColorMode.byRating) {
        if (tempByRatingRanges.length < 2 || tempByRatingRanges.length > 10) {
          showInvalidInputError('Rating categories must be between 2 and 10.');
          return;
        }
        for (int i = 0; i < tempByRatingRanges.length; i++) {
          if (i > 0) {
            if (tempByRatingRanges[i].rating <= tempByRatingRanges[i - 1].rating) {
              showInvalidInputError('Ratings must be in increasing order.');
              return;
            }
          }
        }
      }


      setState(() {
        _sizingMode = tempSizingMode;
        _fixedMarkerRadius = tempFixedMarkerRadius;
        _pinScale = tempPinScale;

        _colorMode = tempColorMode;
        _homeColor = tempHomeColor;
        _livedColor = tempLivedColor;
        _sameColor = tempSameColor;
        _unknownDurationColor = tempUnknownDurationColor;
        _unknownRatingColor = tempUnknownRatingColor;
        _showHome = tempShowHome;
        _showLived = tempShowLived;
        _showUnvisited = tempShowUnvisited;
        _showLegend = tempShowLegend;
        _showWishlist = tempShowWishlist;
        _wishlistColor = tempWishlistColor;

        _showFlags = tempShowFlags;

        for (var range in _byVisitRanges) {
          range.controller.dispose();
        }
        for (var range in tempByVisitRanges) {
          range.from = int.tryParse(range.controller.text) ?? range.from;
        }
        _byVisitRanges = tempByVisitRanges;

        for (var range in _byDurationRanges) {
          range.controller.dispose();
        }
        for (int i = 0; i < tempByDurationRanges.length; i++) {
          final range = tempByDurationRanges[i];
          range.fromDays = i == 0 ? 0 : int.tryParse(range.controller.text) ?? range.fromDays;
        }
        _byDurationRanges = tempByDurationRanges;

        _byRatingRanges = tempByRatingRanges;
        _byContinentColors = tempByContinentColors;
        _bySubregionColors = tempBySubregionColors;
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
              title:  Text(tr('Pick a color')),
              content: SingleChildScrollView(
                child: ColorPicker(
                  pickerColor: currentColor,
                  onColorChanged: onColorChanged,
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
          width: 28,
          height: 28,
          margin: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            color: currentColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.grey.shade400, width: 1.5),
          ),
        ),
      );
    }

    Widget buildColorPickerRow(String label, Color currentColor, ValueChanged<Color> onColorChanged) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: Text(tr(label), maxLines: 2, overflow: TextOverflow.ellipsis)),
            buildColorPicker(currentColor, onColorChanged),
          ],
        ),
      );
    }

    Widget buildHomeLivedSettings(StateSetter setStateDialog) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
           Text(tr('Home & Lived Colors'), style: TextStyle(fontWeight: FontWeight.bold)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
               Flexible(child: Text(tr('Show Home Color'), maxLines: 2, overflow: TextOverflow.ellipsis)),
              Switch(
                value: tempShowHome,
                onChanged: (value) => setStateDialog(() => tempShowHome = value),
              ),
            ],
          ),
          if (tempShowHome)
            buildColorPickerRow('Home Color', tempHomeColor, (color) => setStateDialog(() => tempHomeColor = color)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
               Flexible(child: Text(tr('Show Lived Color'), maxLines: 2, overflow: TextOverflow.ellipsis)),
              Switch(
                value: tempShowLived,
                onChanged: (value) => setStateDialog(() => tempShowLived = value),
              ),
            ],
          ),
          if (tempShowLived)
            buildColorPickerRow('Lived Color', tempLivedColor, (color) => setStateDialog(() => tempLivedColor = color)),
          const Divider(),
           Text(tr('Wishlist'), style: TextStyle(fontWeight: FontWeight.bold)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
               Flexible(child: Text(tr('Show Wishlist'), maxLines: 2, overflow: TextOverflow.ellipsis)),
              Switch(
                value: tempShowWishlist,
                onChanged: (value) => setStateDialog(() => tempShowWishlist = value),
              ),
            ],
          ),
          if (tempShowWishlist)
            buildColorPickerRow('Wishlist Color', tempWishlistColor, (color) => setStateDialog(() => tempWishlistColor = color)),
          const Divider(),
        ],
      );
    }


    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title:  Text(tr('City Map Color Settings')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(tr('Pin size'), style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('${(tempPinScale * 100).round()}%'),
                      ],
                    ),
                    Slider(
                      value: tempPinScale,
                      min: .5,
                      max: 2.5,
                      divisions: 20,
                      label: '${(tempPinScale * 100).round()}%',
                      onChanged: (value) => setStateDialog(() => tempPinScale = value),
                    ),
                    const Divider(),
                     Text(tr('Marker Style'), style: TextStyle(fontWeight: FontWeight.bold)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                         Flexible(child: Text(tr('Show Flags instead of Dots'), maxLines: 2, overflow: TextOverflow.ellipsis)),
                        Switch(
                          value: tempShowFlags,
                          onChanged: (val) => setStateDialog(() => tempShowFlags = val),
                        ),
                      ],
                    ),
                    const Divider(),

                     Text(tr('Marker Sizing'), style: TextStyle(fontWeight: FontWeight.bold)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                         Flexible(child: Text(tr('By Population'), maxLines: 2, overflow: TextOverflow.ellipsis)),
                        Switch(
                          value: tempSizingMode == SizingMode.population,
                          onChanged: (val) => updateSizingMode(setStateDialog, SizingMode.population, val),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                         Flexible(child: Text(tr('By Duration'), maxLines: 2, overflow: TextOverflow.ellipsis)),
                        Switch(
                          value: tempSizingMode == SizingMode.duration,
                          onChanged: (val) => updateSizingMode(setStateDialog, SizingMode.duration, val),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                         Flexible(child: Text(tr('By Visit Count'), maxLines: 2, overflow: TextOverflow.ellipsis)),
                        Switch(
                          value: tempSizingMode == SizingMode.visitCount,
                          onChanged: (val) => updateSizingMode(setStateDialog, SizingMode.visitCount, val),
                        ),
                      ],
                    ),

                    if (tempSizingMode == null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          Text(tr('Fixed Marker Size: ${tempFixedMarkerRadius.toStringAsFixed(1)} (1.0 ~ 6.0)')),
                          Slider(
                            value: tempFixedMarkerRadius,
                            min: 1.0,
                            max: 6.0,
                            divisions: 50,
                            label: tempFixedMarkerRadius.toStringAsFixed(1),
                            onChanged: (double value) {
                              setStateDialog(() {
                                tempFixedMarkerRadius = value;
                              });
                            },
                          ),
                        ],
                      ),
                    const Divider(),
                    buildHomeLivedSettings(setStateDialog),
                     Text(tr('Color Mode'), style: TextStyle(fontWeight: FontWeight.bold)),
                    RadioListTile<CitiesColorMode>(
                      title:  Text(tr('Same Color')),
                      value: CitiesColorMode.sameColor,
                      groupValue: tempColorMode,
                      onChanged: (value) => setStateDialog(() => tempColorMode = value!),
                    ),
                    if (tempColorMode == CitiesColorMode.sameColor)
                      Padding(
                        padding: const EdgeInsets.only(left: 16.0, right: 8.0, top: 4.0),
                        child: buildColorPickerRow('Visited Cities Color', tempSameColor, (color) => setStateDialog(() => tempSameColor = color)),
                      ),
                    RadioListTile<CitiesColorMode>(
                      title:  Text(tr('By Visits')),
                      value: CitiesColorMode.byVisits,
                      groupValue: tempColorMode,
                      onChanged: (value) => setStateDialog(() => tempColorMode = value!),
                    ),
                    RadioListTile<CitiesColorMode>(
                      title:  Text(tr('By Duration')),
                      value: CitiesColorMode.byDuration,
                      groupValue: tempColorMode,
                      onChanged: (value) => setStateDialog(() => tempColorMode = value!),
                    ),
                    RadioListTile<CitiesColorMode>(
                      title:  Text(tr('By Rating')),
                      value: CitiesColorMode.byRating,
                      groupValue: tempColorMode,
                      onChanged: (value) => setStateDialog(() => tempColorMode = value!),
                    ),
                    RadioListTile<CitiesColorMode>(
                      title:  Text(tr('By Continent')),
                      value: CitiesColorMode.byContinent,
                      groupValue: tempColorMode,
                      onChanged: (value) => setStateDialog(() => tempColorMode = value!),
                    ),
                    RadioListTile<CitiesColorMode>(
                      title:  Text(tr('By Subregion')),
                      value: CitiesColorMode.bySubregion,
                      groupValue: tempColorMode,
                      onChanged: (value) => setStateDialog(() => tempColorMode = value!),
                    ),
                    const Divider(),
                    if (tempColorMode == CitiesColorMode.byVisits) ...[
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
                                ),
                              ),
                              const SizedBox(width: 10),
                               Expanded(flex: 2, child: Text(tr("Visits"))),
                              buildColorPicker(range.color, (newColor) => setStateDialog(() => range.color = newColor)),
                            ],
                          ),
                        );
                      }),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (tempByVisitRanges.length > 2)
                            IconButton(
                              icon: const Icon(Icons.remove_circle, color: Colors.red),
                              onPressed: () => setStateDialog(() {
                                tempByVisitRanges.removeLast();
                              }),
                            ),
                          Text(tr('${tempByVisitRanges.length} Categories')),
                          if (tempByVisitRanges.length < 10)
                            IconButton(
                              icon: const Icon(Icons.add_circle, color: Colors.green),
                              onPressed: () => setStateDialog(() {
                                final lastFrom = int.tryParse(tempByVisitRanges.last.controller.text) ?? tempByVisitRanges.last.from;
                                tempByVisitRanges.add(VisitCountRange(from: lastFrom + 1, color: Colors.primaries[Random().nextInt(Colors.primaries.length)]));
                              }),
                            ),
                        ],
                      ),
                    ],

                    if (tempColorMode == CitiesColorMode.byDuration) ...[
                       Text(tr('Visit Duration Ranges (in days)'), style: TextStyle(fontWeight: FontWeight.bold)),
                      buildColorPickerRow('Unknown / Invalid Duration', tempUnknownDurationColor, (color) => setStateDialog(() => tempUnknownDurationColor = color)),
                      const Divider(),
                      ...List.generate(tempByDurationRanges.length, (index) {
                        final range = tempByDurationRanges[index];
                        final isFixedZero = index == 0;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: range.controller,
                                  decoration: InputDecoration(
                                    labelText: tr(index < tempByDurationRanges.length - 1 ? 'From' : 'From (and up)'),
                                    isDense: true,
                                    filled: isFixedZero,
                                    fillColor: isFixedZero ? Colors.grey.shade200 : null,
                                  ),
                                  keyboardType: TextInputType.number,
                                  readOnly: isFixedZero,
                                ),
                              ),
                              const SizedBox(width: 10),
                               Expanded(flex: 2, child: Text(tr("Days"))),
                              buildColorPicker(range.color, (newColor) => setStateDialog(() => range.color = newColor)),
                            ],
                          ),
                        );
                      }),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (tempByDurationRanges.length > 2)
                            IconButton(
                              icon: const Icon(Icons.remove_circle, color: Colors.red),
                              onPressed: () => setStateDialog(() {
                                tempByDurationRanges.removeLast();
                              }),
                            ),
                          Text(tr('${tempByDurationRanges.length} Categories')),
                          if (tempByDurationRanges.length < 10)
                            IconButton(
                              icon: const Icon(Icons.add_circle, color: Colors.green),
                              onPressed: () => setStateDialog(() {
                                final lastRange = tempByDurationRanges.last;
                                final lastFrom = int.tryParse(lastRange.controller.text) ?? lastRange.fromDays;
                                tempByDurationRanges.add(DurationRange(fromDays: lastFrom + 1, color: Colors.primaries[Random().nextInt(Colors.primaries.length)]));
                              }),
                            ),
                        ],
                      ),
                    ],

                    if (tempColorMode == CitiesColorMode.byRating) ...[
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (tempByRatingRanges.length > 2)
                            IconButton(
                              icon: const Icon(Icons.remove_circle, color: Colors.red),
                              onPressed: () => setStateDialog(() {
                                tempByRatingRanges.removeLast();
                              }),
                            ),
                          Text(tr('${tempByRatingRanges.length} Categories')),
                          if (tempByRatingRanges.length < 10)
                            IconButton(
                              icon: const Icon(Icons.add_circle, color: Colors.green),
                              onPressed: () => setStateDialog(() {
                                final lastRating = tempByRatingRanges.last.rating;
                                tempByRatingRanges.add(RatingCategory(rating: min(lastRating + 0.5, 5.0), color: Colors.primaries[Random().nextInt(Colors.primaries.length)]));
                              }),
                            ),
                        ],
                      ),
                    ],
                    if (tempColorMode == CitiesColorMode.byContinent) ...[
                       Text(tr('Continent Colors'), style: TextStyle(fontWeight: FontWeight.bold)),
                      ...tempByContinentColors.entries.map((entry) => buildColorPickerRow(
                        entry.key,
                        entry.value,
                            (color) => setStateDialog(() => tempByContinentColors[entry.key] = color),
                      )).toList(),
                    ],

                    if (tempColorMode == CitiesColorMode.bySubregion) ...[
                       Text(tr('Subregion Colors'), style: TextStyle(fontWeight: FontWeight.bold)),
                      ...tempBySubregionColors.entries.map((entry) => buildColorPickerRow(
                        entry.key,
                        entry.value,
                            (color) => setStateDialog(() => tempBySubregionColors[entry.key] = color),
                      )).toList(),
                    ],
                  ],
                ),
              ),
              actions: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.0),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).buttonTheme.colorScheme?.secondary ?? Theme.of(context).primaryColor,
                            foregroundColor: Colors.white,
                          ),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Defaults'), maxLines: 1, style: TextStyle(fontSize: 8))),
                          onPressed: () {
                            setStateDialog(() {
                              tempSizingMode = SizingMode.population;
                              tempFixedMarkerRadius = 2.5;

                              tempColorMode = CitiesColorMode.sameColor;
                              tempSameColor = Colors.amber;
                              tempHomeColor = Colors.black;
                              tempLivedColor = Colors.brown.shade700;
                              tempUnknownDurationColor = Colors.grey.shade300;
                              tempUnknownRatingColor = Colors.grey.shade300;
                              tempShowHome = true;
                              tempShowLived = true;
                              tempShowUnvisited = false;
                              tempShowLegend = true;
                              tempShowWishlist = true;
                              tempWishlistColor = Colors.red.shade700;

                              tempShowFlags = true;

                              for (var range in tempByVisitRanges) {
                                range.controller.dispose();
                              }
                              tempByVisitRanges = [
                                VisitCountRange(from: 1, color: const Color(0xFFADD8E6)),
                                VisitCountRange(from: 2, color: const Color(0xFF87CEEB)),
                                VisitCountRange(from: 3, color: const Color(0xFF1E90FF)),
                                VisitCountRange(from: 4, color: const Color(0xFF4169E1)),
                                VisitCountRange(from: 5, color: const Color(0xFF6A0DAD)),
                              ];
                              for (var range in tempByVisitRanges) {
                                range.controller = TextEditingController(text: range.from.toString());
                              }

                              for (var range in tempByDurationRanges) {
                                range.controller.dispose();
                              }
                              tempByDurationRanges = [
                                DurationRange(fromDays: 0, color: Colors.indigo.shade100),
                                DurationRange(fromDays: 1, color: Colors.cyan.shade200),
                                DurationRange(fromDays: 3, color: Colors.cyan.shade400),
                                DurationRange(fromDays: 7, color: Colors.cyan.shade600),
                                DurationRange(fromDays: 30, color: Colors.cyan.shade800),
                                DurationRange(fromDays: 90, color: Colors.teal.shade900),
                              ];
                              for (var range in tempByDurationRanges) {
                                range.controller = TextEditingController(text: range.fromDays.toString());
                              }

                              tempByRatingRanges = [
                                RatingCategory(rating: 1.0, color: Colors.red.shade300),
                                RatingCategory(rating: 2.0, color: Colors.orange.shade400),
                                RatingCategory(rating: 3.0, color: Colors.yellow.shade600),
                                RatingCategory(rating: 4.0, color: Colors.lightGreen.shade500),
                                RatingCategory(rating: 4.5, color: Colors.green.shade700),
                              ];

                              tempByContinentColors = {
                                'Europe': Colors.yellow.shade700,
                                'Asia': Colors.pink.shade300,
                                'Africa': Colors.brown.shade400,
                                'North America': Colors.blue.shade400,
                                'South America': Colors.green.shade400,
                                'Oceania': Colors.purple.shade400,
                              };
                              tempBySubregionColors = {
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
                            });
                          },
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.0),
                        child: ElevatedButton(
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Cancel'), maxLines: 1, style: TextStyle(fontSize: 9))),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.0),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).primaryColor,
                            foregroundColor: Colors.white,
                          ),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Done'), maxLines: 1, style: TextStyle(fontSize: 9))),
                          onPressed: validateAndSave,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class CityVisitControlTile extends StatelessWidget {
  final City city;
  final String countryName;
  final VoidCallback onTap;
  final VoidCallback onCenterMap;
  final VoidCallback onToggleWishlist;
  final Function(bool) onToggleVisited;
  final bool isWishlisted;
  final Color wishlistColor;
  final bool showWishlistControls;

  const CityVisitControlTile({
    super.key,
    required this.city,
    required this.countryName,
    required this.onTap,
    required this.onCenterMap,
    required this.onToggleWishlist,
    required this.onToggleVisited,
    required this.isWishlisted,
    required this.wishlistColor,
    required this.showWishlistControls,
  });

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final cityProvider = context.watch<CityProvider>();
    final isVisited = cityProvider.isVisited(city.name);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: ClipOval(
                  child: CountryFlag.fromCountryCode(
                    city.countryIsoA2,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(cityLabel(city.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                        tr('$countryName  ${NumberFormat.compact().format(city.population)}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12)
                    ),
                  ],
                ),
              ),

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.explore, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: onCenterMap,
                    tooltip: tr('Center map'),
                  ),
                  if (showWishlistControls)
                    IconButton(
                      icon: Icon(
                        isWishlisted ? Icons.favorite : Icons.favorite_border,
                        color: isWishlisted ? wishlistColor : Colors.grey,
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: onToggleWishlist,
                      tooltip: tr(isWishlisted ? 'Remove from wishlist' : 'Add to wishlist'),
                    ),
                ],
              ),

              const SizedBox(width: 4),
              IconButton(
                icon: Icon(
                  isVisited ? Icons.check_circle : Icons.check_circle_outline,
                  color: isVisited ? Colors.amber : Colors.grey.shade400,
                  size: 24,
                ),
                onPressed: () => onToggleVisited(!isVisited),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The one city sheet of the app, as in Trip Logs.
void showExternalCityDetailsModal(BuildContext context, City city, {String? description}) =>
    city_detail.showCityDetailModal(context, city, description: description);
