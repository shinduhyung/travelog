import 'package:jidoapp/widgets/new_tag.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
// lib/screens/countries_map_screen.dart

import 'package:jidoapp/widgets/direct_add_coach.dart';
import 'dart:ui'; // 글래스모피즘 효과
import 'package:flutter/material.dart';
import 'package:jidoapp/services/screen_tracking.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/widgets/drawn_globes.dart';
import 'package:jidoapp/widgets/drawn_map.dart';
import 'package:jidoapp/widgets/map_border_style.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/widgets/visited_world_map_layer.dart';
import 'package:jidoapp/widgets/themed_map_view.dart';
import 'package:jidoapp/widgets/visited_globe.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/country_selection_screen.dart';
import 'package:jidoapp/screens/country_detail_screen.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'dart:math';
import 'dart:convert';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

// -----------------------------------------------------------------------------
// Models & Enums
// -----------------------------------------------------------------------------

enum CountriesColorMode { byVisits, byDuration, byRating, byContinent, bySubregion, sameColor, wishlist }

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

class HighlightGroup {
  String name;
  Color color;
  List<String> countryCodes;
  bool ignoreVisitedOpacity;

  HighlightGroup({
    required this.name,
    required this.color,
    required this.countryCodes,
    this.ignoreVisitedOpacity = false,
  });
}

enum GroupBy { continent, subregion }

/// 시작값이 [value] 이하인 구간 중 가장 큰 구간. 최저 구간보다 작으면 첫 구간.
T mapColorRangeFor<T>(List<T> ranges, num value, num Function(T) startOf) {
  final sorted = [...ranges]..sort((a, b) => startOf(a).compareTo(startOf(b)));
  return sorted.lastWhere((r) => startOf(r) <= value, orElse: () => sorted.first);
}

// -----------------------------------------------------------------------------
// Main Screen
// -----------------------------------------------------------------------------

class CountriesMapScreen extends StatefulWidget {
  final String? region;
  final bool initialShowRegions;
  final List<HighlightGroup>? highlightGroups;

  /// Onboarding 'direct_add' step 2: spotlight the "+" button once the map is
  /// ready, and open the country picker when it is tapped.
  final bool showAddCoach;

  /// 메뉴에서 구경하는 디자인. 저장하지 않고, 나라를 더하거나 빼지도 않는다.
  final MapTheme? preview;

  const CountriesMapScreen({
    super.key,
    this.region,
    this.initialShowRegions = false,
    this.highlightGroups,
    this.showAddCoach = false,
    this.preview,
  });

  @override
  State<CountriesMapScreen> createState() => _CountriesMapScreenState();
}

class _CountriesMapScreenState extends State<CountriesMapScreen> {
  final MapController _mapController = MapController();
  bool _useWhiteBorders = false;
  MapBorderStyle _borderStyle = const MapBorderStyle();
  bool _showRegions = false;

  // --- 지도 테마 (세계 지도에서만) ---
  static const _mapThemeKey = mapThemePrefKey;
  MapTheme? _savedMapTheme;
  Set<String>? _countriesOnTheme; // 테마 지도에 그려진 나라. 불러오기 전엔 null
  String? _tappedIso;
  bool get _previewing => widget.preview != null;
  bool get _canUseThemes => widget.region == null && !_isHighlightMode;
  MapTheme? get _mapTheme => _canUseThemes && !_showRegions ? _savedMapTheme : null;

  // --- 색상 설정 관련 상태 변수 ---
  late CountriesColorMode _colorMode;
  late List<VisitCountRange> _byVisitRanges;
  late List<DurationRange> _byDurationRanges;
  late List<RatingCategory> _byRatingRanges;
  late Color _homeColor;
  late Color _nonHomeLivedColor;
  late Color _unknownDurationColor;
  late Color _unknownRatingColor;
  late Color _sameColor;
  late Color _wishlistColor;

  static Map<String, Color> _byContinentColors = {};
  static Map<String, Color> _bySubregionColors = {};

  bool _showLegend = true;
  bool _showUnvisited = true;
  bool _showHome = true;
  bool _showNonHomeLived = true;
  bool _showWishlist = true;
  bool _isFullScreen = false;

  late final bool _isHighlightMode;
  late List<HighlightGroup> _currentHighlightGroups;

  static final Map<String, Map<String, dynamic>> _continentData = {
    'Europe': {'bounds': LatLngBounds(const LatLng(34, -35), const LatLng(72, 50))},
    'Asia': {'bounds': LatLngBounds(const LatLng(-12, 15), const LatLng(82, 190))},
    'Africa': {'bounds': LatLngBounds(const LatLng(-40, -28), const LatLng(40, 75))},
    'North America': {'bounds': LatLngBounds(const LatLng(5, -175), const LatLng(85, -10))},
    'South America': {'bounds': LatLngBounds(const LatLng(-60, -105), const LatLng(15, -25))},
    'Oceania': {'bounds': LatLngBounds(const LatLng(-50, 110), const LatLng(15, 180))},
  };

  static Map<String, Color> get continentColors => _byContinentColors;
  static Map<String, Color> get subregionColors => _bySubregionColors;

  @override
  void initState() {
    super.initState();
    _savedMapTheme = widget.preview;
    _showRegions = widget.initialShowRegions;
    if (widget.showAddCoach) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _coachAddWhenReady());
    }

    _isHighlightMode = widget.highlightGroups != null && widget.highlightGroups!.isNotEmpty;
    if (_isHighlightMode) {
      _currentHighlightGroups = widget.highlightGroups!.map((g) => HighlightGroup(
          name: g.name, color: g.color, countryCodes: g.countryCodes, ignoreVisitedOpacity: g.ignoreVisitedOpacity
      )).toList();
    }

    _loadBorderSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 디자인 지도에는 이 카메라가 없다.
      if (mounted && _mapTheme == null) {
        final isWorldView = widget.region == null;
        final worldBounds = LatLngBounds(const LatLng(-85, -180), const LatLng(85, 180));
        final boundsToFit = isWorldView ? worldBounds : _continentData[widget.region]!['bounds'] as LatLngBounds;

        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: boundsToFit,
            padding: const EdgeInsets.all(25.0),
          ),
        );
      }
    });

    _colorMode = CountriesColorMode.byContinent;
    _setDefaultColors();

    _loadColorSettings();
  }

  void _setDefaultColors() {
    _sameColor = Colors.blue.shade300;
    _wishlistColor = Colors.red.shade700;
    _homeColor = Colors.black;
    _nonHomeLivedColor = Colors.brown.shade700;
    _unknownDurationColor = Colors.grey.shade300;
    _unknownRatingColor = Colors.grey.shade300;

    // 기본 방문 횟수별 색상
    _byVisitRanges = [
      VisitCountRange(from: 1, color: const Color(0xFFADD8E6)), // 1회
      VisitCountRange(from: 2, color: const Color(0xFF87CEEB)), // 2회
      VisitCountRange(from: 3, color: const Color(0xFF1E90FF)), // 3회
      VisitCountRange(from: 4, color: const Color(0xFF4169E1)), // 4회
      VisitCountRange(from: 5, color: const Color(0xFF6A0DAD)), // 5회
    ];

    _byDurationRanges = [
      DurationRange(fromDays: 1, color: Colors.cyan.shade200),
      DurationRange(fromDays: 7, color: Colors.cyan.shade400),
      DurationRange(fromDays: 30, color: Colors.cyan.shade600),
      DurationRange(fromDays: 90, color: Colors.cyan.shade800),
      DurationRange(fromDays: 365, color: Colors.teal.shade900),
    ];
    _byRatingRanges = [
      RatingCategory(rating: 1.0, color: Colors.red.shade300),
      RatingCategory(rating: 2.0, color: Colors.orange.shade400),
      RatingCategory(rating: 3.0, color: Colors.yellow.shade600),
      RatingCategory(rating: 4.0, color: Colors.lightGreen.shade500),
      RatingCategory(rating: 4.5, color: Colors.green.shade700),
    ];
    _byContinentColors = {
      'Europe': Colors.yellow.shade700,
      'Asia': Colors.pink.shade300,
      'Africa': Colors.brown.shade400,
      'North America': Colors.blue.shade400,
      'South America': Colors.green.shade400,
      'Oceania': Colors.purple.shade400,
      'Antarctica': Colors.lightBlue.shade100,
    };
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

  @override
  void dispose() {
    if (!_isHighlightMode) {
      for (var range in _byVisitRanges) {
        range.controller.dispose();
      }
      for (var range in _byDurationRanges) {
        range.controller.dispose();
      }
    }


    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _toggleFullScreen() {
    setState(() {
      _isFullScreen = !_isFullScreen;
    });

    if (_isFullScreen) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _loadBorderSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _useWhiteBorders = prefs.getBool('useWhiteBorders') ?? false;
        _borderStyle = MapBorderStyle.read(prefs);
        _savedMapTheme = widget.preview ?? MapTheme.usable(prefs.getString(_mapThemeKey));
        _readThemeSettings(prefs, _savedMapTheme);
      });
    }
  }

  Future<void> _loadColorSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        final mode = prefs.getString('countriesColorMode');
        _colorMode = CountriesColorMode.values.firstWhere(
              (e) => e.toString() == 'CountriesColorMode.$mode',
          orElse: () => CountriesColorMode.byContinent,
        );
        _sameColor = Color(prefs.getInt('countriesSameColor') ?? Colors.blue.shade300.value);
        _wishlistColor = Color(prefs.getInt('countryWishlistColor') ?? Colors.red.shade700.value);
        _homeColor = Color(prefs.getInt('homeColor') ?? Colors.black.value);
        _nonHomeLivedColor = Color(prefs.getInt('nonHomeLivedColor') ?? Colors.brown.shade700.value);
        _unknownDurationColor = Color(prefs.getInt('unknownDurationColor') ?? Colors.grey.shade300.value);
        _unknownRatingColor = Color(prefs.getInt('unknownRatingColor') ?? Colors.grey.shade300.value);
        _showHome = prefs.getBool('showHome') ?? true;
        _showNonHomeLived = prefs.getBool('showNonHomeLived') ?? true;
        _showWishlist = prefs.getBool('showCountryWishlist') ?? true;
        _showLegend = prefs.getBool('showCountriesLegend') ?? true;
        _showUnvisited = prefs.getBool('showUnvisited') ?? true;

        final visitRangesJson = prefs.getString('byVisitRanges');
        if (visitRangesJson != null) {
          final List<dynamic> decoded = json.decode(visitRangesJson);
          _byVisitRanges = decoded.map((e) => VisitCountRange(
            from: e['from'],
            color: Color(e['color']),
          )).toList();
          for (var range in _byVisitRanges) {
            range.controller = TextEditingController(text: range.from.toString());
          }
        }

        final durationRangesJson = prefs.getString('byDurationRanges');
        if (durationRangesJson != null) {
          final List<dynamic> decoded = json.decode(durationRangesJson);
          _byDurationRanges = decoded.map((e) => DurationRange(
            fromDays: e['fromDays'],
            color: Color(e['color']),
          )).toList();
          for (var range in _byDurationRanges) {
            range.controller = TextEditingController(text: range.fromDays.toString());
          }
        }
        final ratingRangesJson = prefs.getString('byRatingRanges');
        if (ratingRangesJson != null) {
          final List<dynamic> decoded = json.decode(ratingRangesJson);
          _byRatingRanges = decoded.map((e) => RatingCategory(
            rating: (e['rating'] as num).toDouble(),
            color: Color(e['color']),
          )).toList();
        }

        final continentColorsJson = prefs.getString('byContinentColors');
        if (continentColorsJson != null) {
          final Map<String, dynamic> decoded = json.decode(continentColorsJson);
          _byContinentColors = decoded.map((key, value) => MapEntry(key, Color(value)));
        }

        final subregionColorsJson = prefs.getString('bySubregionColors');
        if (subregionColorsJson != null) {
          final Map<String, dynamic> decoded = json.decode(subregionColorsJson);
          _bySubregionColors = decoded.map((key, value) => MapEntry(key, Color(value)));
        }
      });
    }
  }

  Future<void> _saveColorSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('countriesColorMode', _colorMode.toString().split('.').last);
    await prefs.setInt('countriesSameColor', _sameColor.value);
    await prefs.setInt('countryWishlistColor', _wishlistColor.value);
    await prefs.setInt('homeColor', _homeColor.value);
    await prefs.setInt('nonHomeLivedColor', _nonHomeLivedColor.value);
    await prefs.setInt('unknownDurationColor', _unknownDurationColor.value);
    await prefs.setInt('unknownRatingColor', _unknownRatingColor.value);
    await prefs.setBool('showHome', _showHome);
    await prefs.setBool('showNonHomeLived', _showNonHomeLived);
    await prefs.setBool('showCountryWishlist', _showWishlist);
    await prefs.setBool('showCountriesLegend', _showLegend);
    await prefs.setBool('showUnvisited', _showUnvisited);

    final visitRangesJson = json.encode(_byVisitRanges.map((e) => {
      'from': int.tryParse(e.controller.text) ?? e.from,
      'color': e.color.value,
    }).toList());
    await prefs.setString('byVisitRanges', visitRangesJson);

    final durationRangesJson = json.encode(_byDurationRanges.map((e) => {
      'fromDays': int.tryParse(e.controller.text) ?? e.fromDays,
      'color': e.color.value,
    }).toList());
    await prefs.setString('byDurationRanges', durationRangesJson);

    final ratingRangesJson = json.encode(_byRatingRanges.map((e) => {
      'rating': e.rating,
      'color': e.color.value,
    }).toList());
    await prefs.setString('byRatingRanges', ratingRangesJson);

    final continentColorsJson = json.encode(_byContinentColors.map((key, value) => MapEntry(key, value.value)));
    await prefs.setString('byContinentColors', continentColorsJson);

    final subregionColorsJson = json.encode(_bySubregionColors.map((key, value) => MapEntry(key, value.value)));
    await prefs.setString('bySubregionColors', subregionColorsJson);
  }

  // 🔥 [수정됨] 색상 결정 로직 개선
  Color _getPolygonColor(Country country, CountryProvider provider, {bool forceVisited = false}) {
    final details = provider.visitDetails[country.name];
    final bool isVisited = forceVisited || (details?.isVisited ?? false);
    final bool isWishlisted = details?.isWishlisted ?? false;
    final bool isHome = provider.homeCountryIsoA3 == country.isoA3;
    final bool hasLived = details?.hasLived ?? false;

    // 1. Home / Lived 우선 (설정된 경우)
    if (_showHome && isHome) {
      return _homeColor;
    }
    if (_showNonHomeLived && hasLived) {
      return _nonHomeLivedColor;
    }

    // 2. Wishlist Mode: 방문 여부 무시, 오직 위시리스트 여부만 체크
    if (_colorMode == CountriesColorMode.wishlist) {
      if (forceVisited || isWishlisted) {
        return _wishlistColor;
      }
      return Colors.grey.withOpacity(0.35);
    }

    // 3. 방문한 국가 처리
    if (isVisited) {
      Color baseColor;
      switch (_colorMode) {
        case CountriesColorMode.byVisits:
          final count = details?.visitCount ?? 1;
          baseColor = mapColorRangeFor(_byVisitRanges, count, (r) => r.from).color;
          break;
        case CountriesColorMode.byDuration:
          if (details == null || details.visitDateRanges.any((range) => range.isDurationUnknown)) {
            baseColor = _unknownDurationColor;
          } else {
            int totalDays = details.totalDurationInDays();
            // 날짜를 넣지 않은 방문만 있으면 기간을 모르는 것으로 본다.
            baseColor = totalDays <= 0
                ? _unknownDurationColor
                : mapColorRangeFor(_byDurationRanges, totalDays, (r) => r.fromDays).color;
          }
          break;
        case CountriesColorMode.byRating:
          final rating = details?.rating ?? 0.0;
          if (rating == 0.0) {
            baseColor = _unknownRatingColor;
          } else {
            baseColor = mapColorRangeFor(_byRatingRanges, rating, (r) => r.rating).color;
          }
          break;
        case CountriesColorMode.byContinent:
          baseColor = _byContinentColors[country.continent] ?? Colors.grey.shade500;
          break;
        case CountriesColorMode.bySubregion:
          final subregionForColoring = (country.name == 'Iran') ? 'Western Asia' : country.subregion;
          baseColor = _bySubregionColors[subregionForColoring] ?? Colors.grey.shade500;
          break;
        case CountriesColorMode.sameColor:
          baseColor = _sameColor;
          break;
        default:
          baseColor = Colors.grey.shade500;
      }
      return baseColor;
    }

    // 4. 방문은 안 했지만 위시리스트인 경우 (다른 모드 사용 중일 때 오버레이)
    if (_showWishlist && isWishlisted) {
      return _wishlistColor;
    }

    // 5. 그 외 (미방문). 'Show All' 스위치는 대륙·소지역 색 모드에서만 보인다.
    if (!_showUnvisited &&
        (_colorMode == CountriesColorMode.byContinent || _colorMode == CountriesColorMode.bySubregion)) {
      return Colors.transparent;
    }
    return Colors.grey.withOpacity(0.35);
  }

  void _showHighlightColorSettingsDialog() {
    List<HighlightGroup> tempGroups = _currentHighlightGroups.map((g) => HighlightGroup(
        name: g.name, color: g.color, countryCodes: g.countryCodes, ignoreVisitedOpacity: g.ignoreVisitedOpacity
    )).toList();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text(tr('Legend Color Settings'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(tempGroups.length, (index) {
                    final group = tempGroups[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(tr(group.name), style: GoogleFonts.notoSansKr(), overflow: TextOverflow.ellipsis)),
                          GestureDetector(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  title: Text(tr('Pick a color'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                                  content: SingleChildScrollView(
                                    child: ColorPicker(
                                      pickerColor: group.color,
                                      onColorChanged: (newColor) {
                                        setStateDialog(() {
                                          tempGroups[index].color = newColor;
                                        });
                                      },
                                      displayThumbColor: true,
                                      enableAlpha: false,
                                      paletteType: PaletteType.hsvWithHue,
                                    ),
                                  ),
                                  actions: [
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
                              width: 36, height: 36,
                              decoration: BoxDecoration(
                                color: group.color,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0, 2))],
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(tr('Cancel'), style: GoogleFonts.poppins(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(shape: const StadiumBorder()),
                  onPressed: () {
                    setState(() {
                      _currentHighlightGroups = tempGroups;
                    });
                    Navigator.of(context).pop();
                  },
                  child: Text(tr('Done'), style: GoogleFonts.poppins()),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _setMapTheme(MapTheme? theme) async {
    final prefs0 = await SharedPreferences.getInstance();
    setState(() {
      if (theme?.id != _savedMapTheme?.id) _countriesOnTheme = null;
      _savedMapTheme = theme;
      if (theme?.isGlobe ?? false) _countriesOnTheme = null;
      _readThemeSettings(prefs0, theme);
      _tappedIso = null;
      _showRegions = false;
    });
    if (_previewing) return;
    final prefs = await SharedPreferences.getInstance();
    if (theme == null) {
      await prefs.remove(_mapThemeKey);
    } else {
      await prefs.setString(_mapThemeKey, theme.id);
    }
  }

  /// 테마 지도에서 칠할 나라: 방문, 거주, 고향.
  Set<String> _themeVisited(CountryProvider provider) => {
    for (final country in provider.allCountries)
      if ((provider.visitDetails[country.name]?.isVisited ?? false) ||
          (provider.visitDetails[country.name]?.hasLived ?? false) ||
          provider.homeCountryIsoA3 == country.isoA3)
        country.isoA3,
  };

  /// 테마 지도 아래쪽 카드: 누른 나라(국기, 이름, 방문 여부) 또는 이 지도에서의 진행률.
  Widget _buildThemeInfo(CountryProvider provider, MapTheme theme) {
    final visited = _themeVisited(provider);
    final onMap = theme.isLive ? {for (final c in provider.allCountries) c.isoA3} : _countriesOnTheme;
    final dark = Colors.black.withOpacity(0.72);
    Widget card(Widget child) => ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            color: dark,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          child: child,
        ),
      ),
    );
    final white = GoogleFonts.poppins(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600);
    final dim = GoogleFonts.poppins(color: Colors.white70, fontSize: 12);

    if (_tappedIso case final iso?) {
      final match = provider.allCountries.where((c) => c.isoA3 == iso);
      if (match.isNotEmpty) {
        final country = match.first;
        final been = visited.contains(iso);
        return card(Row(
          children: [
            Text(_flagEmoji(country.isoA2), style: const TextStyle(fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(AppLocale.instance.countryName(country.name), style: white, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            // + 화면처럼: 방문 표시 / CountryDex
            if (!_previewing) IconButton(
              icon: Icon(
                been ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: been ? const Color(0xFF5EE0A0) : Colors.white70,
                size: 26,
              ),
              tooltip: tr(been ? 'Visited' : 'Mark as visited'),
              onPressed: () => _toggleVisitedFromMap(provider, country, !been),
            ),
            IconButton(
              icon: const Icon(Icons.book, color: Colors.white70, size: 22),
              tooltip: tr('Details'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => CountryDetailScreen(country: country)),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
              onPressed: () => setState(() => _tappedIso = null),
              tooltip: tr('Close'),
            ),
          ],
        ));
      }
    }
    if (onMap == null) return const SizedBox.shrink();
    final total = onMap.length;
    final done = visited.intersection(onMap).length;
    final missing = visited.length - done;
    final title = theme.isOld ? '${tr(theme.name)} · ${theme.year}' : tr(theme.name);
    return card(Row(
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: total == 0 ? 0 : done / total,
                strokeWidth: 4,
                backgroundColor: Colors.white.withOpacity(0.15),
                valueColor: const AlwaysStoppedAnimation(Color(0xFF5EE0A0)),
              ),
              Text(total == 0 ? '0%' : '${(done * 100 / total).round()}%',
                  style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: white, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (theme.about case final about?) ...[
                const SizedBox(height: 3),
                Text(tr(about), style: dim.copyWith(color: Colors.white70, fontSize: 11.5, height: 1.3)),
                const SizedBox(height: 4),
              ] else
                const SizedBox(height: 2),
              Text(tr('{0} / {1} countries on this map').replaceAll('{0}', '$done').replaceAll('{1}', '$total'), style: dim, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (missing > 0)
                Text(tr('{0} of your countries are not on it').replaceAll('{0}', '$missing'),
                    style: dim.copyWith(color: Colors.white54, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const SizedBox(width: 4),
      ],
    ));
  }

  /// 지도 카드의 방문 버튼. 방문 기록이 있는 나라를 빼면 + 화면과 같은 확인을 거친다.
  Future<void> _toggleVisitedFromMap(CountryProvider provider, Country country, bool visit) async {
    if (visit) {
      provider.setVisitedStatus(country.name, true);
      return;
    }
    final records = provider.visitDetails[country.name]?.visitDateRanges.length ?? 0;
    if (records > 0) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(tr('Confirm Removal'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          content: Text(tr('Are you sure you want to remove all $records visit records for ${country.name}?'),
              style: GoogleFonts.poppins(color: Colors.black54)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('Yes, Remove'), style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
      if (confirm != true) return;
      provider.clearVisitHistory(country.name);
    }
    provider.setVisitedStatus(country.name, false);
  }

  static String _flagEmoji(String isoA2) {
    if (isoA2.length != 2) return '🏳️';
    const base = 0x1F1E6 - 0x41;
    final c = isoA2.toUpperCase().codeUnits;
    return String.fromCharCode(base + c[0]) + String.fromCharCode(base + c[1]);
  }

  final _themeMapKey = GlobalKey<ThemedMapViewState>();
  final _globeKey = GlobalKey<VisitedGlobeState>();
  final _flatKey = GlobalKey<DrawnWorldMapState>();

  List<GlobeCity> _cities = const [];
  int _citiesFrom = -1;

  /// 간 도시들(불빛·스티커 지구본). 도시 수가 바뀔 때만 새로 만든다.
  List<GlobeCity> _globeCities() {
    final cities = Provider.of<CityProvider?>(context);
    if (cities == null) return const [];
    final names = {for (final e in cities.visitDetails.entries) if (cities.isVisited(e.key)) e.key};
    final key = Object.hashAllUnordered(names) ^ cities.allCities.length;
    if (key != _citiesFrom) {
      _citiesFrom = key;
      _cities = [for (final c in cities.allCities) if (names.contains(c.name)) GlobeCity(c.name, c.latitude, c.longitude)];
    }
    return _cities;
  }

  /// 지구본이 처음 바라볼 곳: 고향, 없으면 아시아 쪽.
  (double, double)? _globeCentre(CountryProvider provider) {
    final home = provider.allCountries.where((c) => c.isoA3 == provider.homeCountryIsoA3);
    if (home.isEmpty || home.first.polygonsData.isEmpty) return null;
    var best = home.first.polygonsData.first.first;
    for (final p in home.first.polygonsData) {
      if (p.first.length > best.length) best = p.first;
    }
    var la = 0.0, lo = 0.0;
    for (final q in best) {
      la += q.latitude;
      lo += q.longitude;
    }
    return (la / best.length, lo / best.length);
  }

  // 테마 지도 색칠: 'default'(테마 색), 'continent'(대륙별), 'single'(한 가지 색)
  // 색·국경선 설정은 지도마다 따로: 키 뒤에 테마 id를 붙인다.
  static const _themeColorModeKey = 'mapThemeColorMode';
  static const _themeColorKey = 'mapThemeColor';
  static const _themeBordersKey = 'mapThemeBorders';
  String _themeColorMode = 'default';
  Color _themeColor = const Color(0xFFE5484D);
  bool _themeBorders = true;

  void _readThemeSettings(SharedPreferences prefs, MapTheme? theme) {
    // 메뉴에서 구경할 때는 안에서 바꾼 색을 따라가지 않는다.
    if (_previewing) return;
    final id = theme?.id ?? '';
    _themeColorMode = prefs.getString('${_themeColorModeKey}_$id') ?? 'default';
    _themeColor = Color(prefs.getInt('${_themeColorKey}_$id') ?? 0xFFE5484D);
    _themeBorders = prefs.getBool('${_themeBordersKey}_$id') ?? true;
  }

  Map<String, Color> _themeTints(CountryProvider provider, Set<String> visited) {
    if (_themeColorMode == 'default') return const {};
    final tints = <String, Color>{};
    for (final c in provider.allCountries) {
      if (!visited.contains(c.isoA3)) continue;
      final color = _themeColorMode == 'single' ? _themeColor : provider.continentColors[c.continent];
      if (color != null) tints[c.isoA3] = color;
    }
    return tints;
  }

  Future<void> _saveThemeColors() async {
    final prefs = await SharedPreferences.getInstance();
    final id = _mapTheme?.id ?? '';
    await prefs.setString('${_themeColorModeKey}_$id', _themeColorMode);
    await prefs.setInt('${_themeColorKey}_$id', _themeColor.toARGB32());
    await prefs.setBool('${_themeBordersKey}_$id', _themeBorders);
  }

  void _showThemeColorSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) {
          void pick(String mode) {
            setState(() => _themeColorMode = mode);
            setSheet(() {});
            _saveThemeColors();
          }

          Widget option(String mode, IconData icon, String title, String subtitle, {Widget? trailing}) => ListTile(
            leading: Icon(icon, color: _themeColorMode == mode ? Colors.teal : Colors.grey.shade600),
            title: Text(tr(title), style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 15)),
            subtitle: Text(tr(subtitle), style: GoogleFonts.poppins(fontSize: 12)),
            trailing: trailing ?? (_themeColorMode == mode ? const Icon(Icons.check_rounded, color: Colors.teal) : null),
            onTap: () => pick(mode),
          );

          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(tr('Map colors'), style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                option('default', Icons.auto_awesome_outlined, 'Theme default', 'The colors this map was designed with'),
                option('continent', Icons.public_rounded, 'By continent', 'Each continent in its own color'),
                option(
                  'single',
                  Icons.format_color_fill_rounded,
                  'One color',
                  'Paint every visited country the same',
                  trailing: GestureDetector(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(tr('Pick a color'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                        content: SingleChildScrollView(
                          child: ColorPicker(
                            pickerColor: _themeColor,
                            onColorChanged: (color) {
                              setState(() {
                                _themeColor = color;
                                _themeColorMode = 'single';
                              });
                              setSheet(() {});
                            },
                            enableAlpha: false,
                            paletteType: PaletteType.hsvWithHue,
                          ),
                        ),
                        actions: [
                          ElevatedButton(
                            onPressed: () {
                              _saveThemeColors();
                              Navigator.of(dialogContext).pop();
                            },
                            child: Text(tr('Select')),
                          ),
                        ],
                      ),
                    ),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: _themeColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: _themeColorMode == 'single' ? Colors.teal : Colors.grey.shade300, width: 3),
                      ),
                    ),
                  ),
                ),
                const Divider(height: 20),
                SwitchListTile(
                  secondary: Icon(Icons.border_all_rounded, color: _themeBorders ? Colors.teal : Colors.grey.shade600),
                  title: Text(tr('Country borders'), style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 15)),
                  subtitle: Text(tr('Show the lines between countries'), style: GoogleFonts.poppins(fontSize: 12)),
                  value: _themeBorders,
                  activeThumbColor: Colors.teal,
                  onChanged: (v) {
                    setState(() => _themeBorders = v);
                    setSheet(() {});
                    _saveThemeColors();
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }
  bool _sharingTheme = false;
  bool _backOpenedPicker = false;

  Future<void> _shareTheme(CountryProvider provider, MapTheme theme) async {
    if (_sharingTheme) return;
    final onMap = theme.isLive ? {for (final c in provider.allCountries) c.isoA3} : _countriesOnTheme;
    final visited = _themeVisited(provider);
    final done = onMap == null ? visited.length : visited.intersection(onMap).length;
    final title = theme.isOld ? '${tr(theme.name)} (${theme.year})' : tr(theme.name);
    final box = context.findRenderObject() as RenderBox?;
    setState(() => _sharingTheme = true);
    try {
      final card = ShareCard(
        kicker: theme.isOld ? '${tr('Historic map')} · ${theme.year}' : tr('My travel map'),
        title: tr(theme.name),
        about: theme.about == null ? null : tr(theme.about!),
        done: done,
        total: onMap?.length ?? 0,
        dark: !theme.isOld,
        style: ShareStyle.of(theme.id, old: theme.isOld),
      );
      final png = theme.isGlobe
          ? await _globeKey.currentState?.exportPng(card)
          : theme.look != null
          ? await _flatKey.currentState?.exportPng(card)
          : await _themeMapKey.currentState?.exportPng(card);
      if (png == null) return;
      final dir = await getTemporaryDirectory();
      final file = await File('${dir.path}/travelog_${theme.id}.png').writeAsBytes(png);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '$title · Travelog',
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (e) {
      debugPrint('Theme share failed: $e');
    } finally {
      if (mounted) setState(() => _sharingTheme = false);
    }
  }

  Widget _buildBlurContainer({required Widget child, double borderRadius = 16.0}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.75),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final seamlessBackgroundColor = const Color(0xfff5f5f5);
    final provider = Provider.of<CountryProvider>(context);

    return PopScope(
      // 메뉴에서 구경하다가 뒤로: 지도 선택 창으로. 거기서 닫고 한 번 더 뒤로면 화면을 나간다.
      // 안에서 고른 디자인은 계속 적용된 것이라 뒤로 가면 바로 나간다.
      canPop: !_previewing || _backOpenedPicker,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _backOpenedPicker = true;
        showMapThemePicker(context, shelf: MapThemeShelf.menu, selected: _mapTheme, onSelected: (theme) {
          _backOpenedPicker = false;
          _setMapTheme(theme);
        }).whenComplete(() {
          if (mounted) setState(() {});
        });
      },
      child: Scaffold(
      backgroundColor: seamlessBackgroundColor,
      body: provider.isLoading
          ? Center(child: CircularProgressIndicator(color: Colors.teal.shade300))
          : Stack(
        children: [
          if (_mapTheme case final theme? when theme.isGlobe)
            Positioned.fill(
              child: VisitedGlobe(
                key: _globeKey,
                countries: provider.allCountries,
                visited: _themeVisited(provider),
                tints: _themeTints(provider, _themeVisited(provider)),
                borders: _themeBorders,
                look: theme.look,
                cities: _globeCities(),
                selectedIso: _tappedIso,
                centre: _globeCentre(provider),
                overlayPadding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 64,
                  bottom: MediaQuery.of(context).padding.bottom + 130,
                ),
                onTapCountry: (iso) => setState(() => _tappedIso = iso),
              ),
            )
          else if (_mapTheme case MapTheme(:final look?))
            Positioned.fill(
              child: DrawnWorldMap(
                key: _flatKey,
                look: look,
                countries: provider.allCountries,
                visited: _themeVisited(provider),
                tints: _themeTints(provider, _themeVisited(provider)),
                borders: _themeBorders,
                selectedIso: _tappedIso,
                onTapCountry: (iso) => setState(() => _tappedIso = iso),
              ),
            )
          else if (_mapTheme case final theme?)
            Positioned.fill(
              child: ThemedMapView(
                key: _themeMapKey,
                theme: theme,
                visited: _themeVisited(provider),
                tints: _themeTints(provider, _themeVisited(provider)),
                borders: _themeBorders,
                selectedIso: _tappedIso,
                overlayPadding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 64,
                  bottom: MediaQuery.of(context).padding.bottom + 96,
                ),
                onCountriesLoaded: (codes) => setState(() => _countriesOnTheme = codes),
                onTapCountry: (iso) => setState(() => _tappedIso = iso),
              ),
            )
          else
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              // 테마 지도에서 돌아와 새로 만들어질 때도 세계(또는 대륙)에 맞춰 연다(기본값은 키이우 확대).
              initialCameraFit: CameraFit.bounds(
                bounds: widget.region == null
                    ? LatLngBounds(const LatLng(-85, -180), const LatLng(85, 180))
                    : _continentData[widget.region]!['bounds'] as LatLngBounds,
                padding: const EdgeInsets.all(25.0),
              ),
              backgroundColor: Colors.transparent,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom,
              ),
            ),
            children: [
              Builder(
                builder: (context) {
                  final Map<String, HighlightGroup> highlightMap = _isHighlightMode ? { for (var g in _currentHighlightGroups) for (var c in g.countryCodes) c: g } : {};

                  final isWorldView = widget.region == null;
                  final countriesForThisView = isWorldView ? provider.allCountries : provider.allCountries.where((c) => c.continent == widget.region).toList();
                  if (_showRegions) {
                    return VisitedWorldMapLayer(
                      countries: countriesForThisView,
                      visitedCountries: provider.visitedCountries,
                      continentColors: provider.continentColors,
                      showRegions: true,
                      borderColor: _borderStyle.color(white: _useWhiteBorders),
                      countryBorderWidth: _borderStyle.countryWidth(white: _useWhiteBorders),
                      regionBorderWidth: _borderStyle.regionWidth(white: _useWhiteBorders),
                      unvisitedColor: _showUnvisited ? Colors.grey.withValues(alpha: 0.35) : Colors.transparent,
                      showUnvisitedRegions: _showUnvisited,
                      regionColor: (country) => _isHighlightMode
                          ? highlightMap[country.isoA3]?.color ?? Colors.grey
                          : _getPolygonColor(country, provider, forceVisited: true),
                    );
                  }
                  final List<Polygon> polygonsToDraw = [];

                  for (var country in countriesForThisView) {
                    Color polygonColor;

                    if (_isHighlightMode) {
                      final highlightGroup = highlightMap[country.isoA3];
                      if (highlightGroup != null) {
                        final isVisited = provider.visitedCountries.contains(country.name);
                        if (!highlightGroup.ignoreVisitedOpacity && !isVisited) {
                          polygonColor = highlightGroup.color.withOpacity(0.35);
                        } else {
                          polygonColor = highlightGroup.color;
                        }
                      } else {
                        polygonColor = Colors.grey.withOpacity(0.2);
                      }
                    } else {
                      polygonColor = _getPolygonColor(country, provider);
                    }

                    for (var polygonData in country.polygonsData) {
                      polygonsToDraw.add(Polygon(
                        points: polygonData.first,
                        holePointsList: polygonData.length > 1 ? polygonData.sublist(1) : null,
                        color: polygonColor,
                        borderColor: _borderStyle.color(white: _useWhiteBorders),
                        borderStrokeWidth: _borderStyle.countryWidth(white: _useWhiteBorders),
                        isFilled: true,
                      ));
                    }
                  }
                  return PolygonLayer(polygons: polygonsToDraw);
                },
              ),
            ],
          ),

          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 24,
            left: 16,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width - 32),
              child: _mapTheme != null
                  ? SizedBox(
                      width: MediaQuery.of(context).size.width - 32 - (_previewing ? 0 : 72),
                      child: _buildThemeInfo(provider, _mapTheme!),
                    )
                  : _isHighlightMode
                  ? _buildHighlightLegend(_currentHighlightGroups)
                  : (_showLegend ? _buildLegendWidget() : const SizedBox.shrink()),
            ),
          ),

          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            right: 16,
            child: SafeArea(
              child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width - 32),
              child: _buildBlurContainer(
                borderRadius: 30,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_mapTheme == null && !_isHighlightMode && (_colorMode == CountriesColorMode.byContinent || _colorMode == CountriesColorMode.bySubregion))
                        Flexible(
                          child: Padding(
                          padding: const EdgeInsets.only(left: 4, right: 12.0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(child: Text(tr('Show All'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500))),
                              const SizedBox(width: 12),
                              SizedBox(
                                height: 24,
                                width: 36,
                                child: Switch(
                                  value: _showUnvisited,
                                  onChanged: (value) {
                                    setState(() {
                                      _showUnvisited = value;
                                      _saveColorSettings();
                                    });
                                  },
                                  activeColor: Colors.teal,
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ),

                      if (_mapTheme == null) Container(width: 1, height: 20, color: Colors.grey.withOpacity(0.3), margin: const EdgeInsets.symmetric(horizontal: 4)),

                      if (_canUseThemes && !_previewing)
                        NewTagged(
                          id: 'countries_map_design',
                          top: -6,
                          right: -8,
                          child: _buildIconButton(
                            icon: Icons.palette_outlined,
                            selected: _mapTheme != null,
                            onPressed: () {
                              NewTags.open('countries_map_design');
                              showMapThemePicker(context, selected: _mapTheme, onSelected: _setMapTheme, shelf: MapThemeShelf.inside);
                            },
                            tooltip: tr('Map themes'),
                          ),
                        ),
                      if (_mapTheme case final theme?) ...[
                        _buildIconButton(
                          icon: Icons.ios_share_rounded,
                          onPressed: () => _shareTheme(provider, theme),
                          tooltip: tr('Share'),
                        ),
                      ],
                      // 테마 지도에는 세부 지역 보기가 없으므로 전환 버튼을 숨긴다.
                      if (_mapTheme == null) _buildIconButton(
                        icon: Icons.swap_horiz_rounded,
                        selected: _showRegions,
                        onPressed: () => setState(() => _showRegions = !_showRegions),
                        tooltip: tr(_showRegions ? 'Show visited countries' : 'Show visited regions'),
                      ),
                      if (!_previewing) _buildIconButton(
                        icon: Icons.settings_rounded,
                        selected: _mapTheme != null && _themeColorMode != 'default',
                        onPressed: _mapTheme != null
                            ? _showThemeColorSheet
                            : _isHighlightMode ? _showHighlightColorSettingsDialog : _showColorSettingsDialog,
                        tooltip: tr('Settings'),
                      ),
                      if (_mapTheme == null && !_isHighlightMode)
                        _buildIconButton(
                          icon: _showLegend ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                          onPressed: () => setState(() => _showLegend = !_showLegend),
                          tooltip: tr(_showLegend ? 'Hide Legend' : 'Show Legend'),
                        ),
                      _buildIconButton(
                        icon: _isFullScreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                        onPressed: _toggleFullScreen,
                        tooltip: tr(_isFullScreen ? 'Exit Fullscreen' : 'Fullscreen'),
                      ),
                    ],
                  ),
                ),
              ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _previewing ? null : FloatingActionButton(
        key: _addButtonKey,
        backgroundColor: const Color(0xFF2C3E50),
        foregroundColor: Colors.white,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: provider.isLoading ? null : () => _openAddSheet(provider),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
    ));
  }

  final GlobalKey _addButtonKey = GlobalKey(debugLabel: 'map_add_button');

  Future<void> _coachAddWhenReady() async {
    final provider = Provider.of<CountryProvider>(context, listen: false);
    for (var i = 0; i < 50 && mounted && provider.isLoading; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    // Let the route transition finish before measuring the button.
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted || provider.isLoading) return;
    final tapped = await DirectAddCoach.spotlight(
      context,
      targetKey: _addButtonKey,
      step: 2,
      totalSteps: 2,
      emoji: '✈️',
      title: tr('Pick your countries'),
      body: tr('Tap + and check every country you have been to.'),
    );
    if (tapped == null || !mounted) return;
    DirectAddCoach.log(12, 'direct_map_add', tapped ? 'complete' : 'skip');
    if (tapped) _openAddSheet(provider);
  }

  Future<void> _openAddSheet(CountryProvider provider) async {
          List<Country> countriesForSelection;
          if (widget.highlightGroups != null && widget.highlightGroups!.isNotEmpty) {
            final allHighlightedCodes = widget.highlightGroups!.expand((group) => group.countryCodes).toSet();
            countriesForSelection = provider.allCountries.where((country) => allHighlightedCodes.contains(country.isoA3)).toList();
          } else {
            final isWorldView = widget.region == null;
            countriesForSelection = isWorldView ? provider.allCountries : provider.allCountries.where((c) => c.continent == widget.region).toList();
          }

          await showModalBottomSheet(
            context: context, isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => DraggableScrollableSheet(
              expand: false, initialChildSize: 0.8, maxChildSize: 0.9, minChildSize: 0.5,
              builder: (BuildContext context, ScrollController scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: AnalyticsScreen(
                    name: 'country_selection',
                    child: CountrySelectionScreen(
                      allCountries: countriesForSelection,
                      mapCountries: _mapTheme == null ? null : _countriesOnTheme,
                      mapName: _mapTheme == null ? null : tr(_mapTheme!.name),
                      groupBy: widget.region == null ? GroupBy.continent : GroupBy.subregion,
                      scrollController: scrollController,
                    ),
                  ),
                );
              },
            ),
          );
  }

  Widget _buildIconButton({required IconData icon, required VoidCallback onPressed, required String tooltip, bool selected = false}) {
    return IconButton(
      icon: Icon(icon, size: 22, color: selected ? Colors.teal : Colors.grey.shade800),
      onPressed: onPressed,
      tooltip: tr(tooltip),
      padding: EdgeInsets.zero,
      // 아이콘이 다섯 개라 좁은 화면에서 'Show All'이 잘리지 않게 폭을 줄인다.
      constraints: const BoxConstraints.tightFor(width: 34, height: 40),
      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      splashRadius: 20,
    );
  }

  Widget _buildLegendWidget() {
    Widget content;

    switch (_colorMode) {
      case CountriesColorMode.byVisits:
        content = _buildVisitCountLegendContent();
        break;
      case CountriesColorMode.byDuration:
        content = _buildDurationLegendContent();
        break;
      case CountriesColorMode.byRating:
        content = _buildRatingLegendContent();
        break;
      case CountriesColorMode.byContinent:
      case CountriesColorMode.bySubregion:
        content = _buildColorModeLegendContent();
        break;
      case CountriesColorMode.sameColor:
        content = _buildSameColorLegendContent();
        break;
      case CountriesColorMode.wishlist:
        content = _buildWishlistLegendContent();
        break;
      default:
        content = const SizedBox.shrink();
    }

    return _buildBlurContainer(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: ConstrainedBox(
            // 소지역처럼 항목이 많으면 지도를 다 덮지 않고 안에서 스크롤한다.
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.55),
            child: SingleChildScrollView(child: content),
          ),
        )
    );
  }

  Widget _buildWishlistLegendContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _legendRow(_wishlistColor, 'Wishlist'),
      ],
    );
  }

  Widget _buildColorModeLegendContent() {
    final Set<String> addedLegendItems = {};
    final List<Widget> legendItems = [];

    _addCommonLegendItems(legendItems, addedLegendItems);

    if (_colorMode == CountriesColorMode.byContinent) {
      legendItems.addAll(_byContinentColors.entries
          .where((entry) => !addedLegendItems.contains(entry.key) && entry.key != 'Antarctica')
          .map((entry) => _legendRow(entry.value, entry.key))
          .toList());
    }
    if (_colorMode == CountriesColorMode.bySubregion) {
      legendItems.addAll(_bySubregionColors.entries
          .where((entry) => !addedLegendItems.contains(entry.key) && entry.key != 'Antarctica')
          .map((entry) => _legendRow(entry.value, entry.key))
          .toList());
    }

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: legendItems
    );
  }

  Widget _buildHighlightLegend(List<HighlightGroup> groups) {
    return _buildBlurContainer(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: groups.map((group) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 3.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 14, height: 14,
                  decoration: BoxDecoration(color: group.color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Flexible(child: Text(tr(group.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500))),
              ],
            ),
          )).toList(),
        ),
      ),
    );
  }

  Widget _buildVisitCountLegendContent() {
    final Set<String> addedLegendItems = {};
    final List<Widget> legendItems = [];
    _addCommonLegendItems(legendItems, addedLegendItems);

    legendItems.addAll(_byVisitRanges.asMap().entries.map((entry) {
      final index = entry.key;
      final range = entry.value;
      String label;
      if (index == _byVisitRanges.length - 1) {
        label = '${range.from}+';
      } else {
        final nextRange = _byVisitRanges[index + 1];
        if (range.from == nextRange.from - 1) {
          label = '${range.from}';
        } else {
          label = '${range.from}-${nextRange.from - 1}';
        }
      }
      return _legendRow(range.color, label, suffix: " Visits");
    }).toList());

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: legendItems
    );
  }

  Widget _buildDurationLegendContent() {
    final Set<String> addedLegendItems = {};
    final List<Widget> legendItems = [];
    _addCommonLegendItems(legendItems, addedLegendItems);

    legendItems.add(_legendRow(_unknownDurationColor, 'Unknown'));
    legendItems.addAll(_byDurationRanges.asMap().entries.map((entry) {
      final index = entry.key;
      final range = entry.value;
      String label;
      if (index == _byDurationRanges.length - 1) {
        label = '${range.fromDays}+';
      } else {
        final nextRange = _byDurationRanges[index + 1];
        if (range.fromDays == nextRange.fromDays - 1) {
          label = '${range.fromDays}';
        } else {
          label = '${range.fromDays}-${nextRange.fromDays - 1}';
        }
      }
      return _legendRow(range.color, label, suffix: " Days");
    }).toList());

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: legendItems
    );
  }

  Widget _buildRatingLegendContent() {
    final Set<String> addedLegendItems = {};
    final List<Widget> legendItems = [];
    _addCommonLegendItems(legendItems, addedLegendItems);

    legendItems.add(_legendRow(_unknownRatingColor, 'Unknown'));
    legendItems.addAll(_byRatingRanges.asMap().entries.map((entry) {
      final index = entry.key;
      final category = entry.value;
      String label;
      if (index == _byRatingRanges.length - 1) {
        label = '${category.rating}+';
      } else {
        final nextCategory = _byRatingRanges[index + 1];
        label = '${category.rating} - ${(nextCategory.rating - 0.5)}';
      }
      return _legendRow(category.color, label, suffix: " Stars");
    }).toList());

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: legendItems
    );
  }

  Widget _buildSameColorLegendContent() {
    final Set<String> addedLegendItems = {};
    final List<Widget> legendItems = [];
    _addCommonLegendItems(legendItems, addedLegendItems);

    legendItems.add(_legendRow(_sameColor, 'Visited'));
    legendItems.add(_legendRow(Colors.grey.withOpacity(0.35), 'Not Visited'));

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: legendItems
    );
  }

  void _addCommonLegendItems(List<Widget> legendItems, Set<String> addedLegendItems) {
    bool added = false;
    if (_showHome && !addedLegendItems.contains('Home')) {
      legendItems.add(_legendRow(_homeColor, 'Home'));
      addedLegendItems.add('Home');
      added = true;
    }
    if (_showNonHomeLived && !addedLegendItems.contains('Lived')) {
      legendItems.add(_legendRow(_nonHomeLivedColor, 'Lived'));
      addedLegendItems.add('Lived');
      added = true;
    }
    if (_showWishlist && !addedLegendItems.contains('Wishlist')) {
      legendItems.add(_legendRow(_wishlistColor, 'Wishlist'));
      addedLegendItems.add('Wishlist');
      added = true;
    }
    if (added) {
      legendItems.add(const Padding(
        padding: EdgeInsets.symmetric(vertical: 4.0),
        child: Divider(height: 1, thickness: 0.5),
      ));
    }
  }

  Widget _legendRow(Color color, String name, {String? suffix}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12, height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: RichText(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            text: TextSpan(
              text: tr(name),
              style: GoogleFonts.poppins(color: Colors.black87, fontSize: 12, fontWeight: FontWeight.w500),
              children: suffix != null ? [
                TextSpan(text: tr(suffix), style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 11))
              ] : [],
            ),
          ),
          ),
        ],
      ),
    );
  }

  void _showColorSettingsDialog() {
    var tempColorMode = _colorMode;
    var tempHomeColor = _homeColor;
    var tempNonHomeLivedColor = _nonHomeLivedColor;
    var tempUnknownDurationColor = _unknownDurationColor;
    var tempUnknownRatingColor = _unknownRatingColor;
    var tempSameColor = _sameColor;
    var tempWishlistColor = _wishlistColor;
    var tempShowHome = _showHome;
    var tempShowNonHomeLived = _showNonHomeLived;
    var tempShowWishlist = _showWishlist;
    var tempShowLegend = _showLegend;
    var tempShowUnvisited = _showUnvisited;

    var tempByVisitRanges = _byVisitRanges.map((e) => VisitCountRange(
      from: int.tryParse(e.controller.text) ?? e.from,
      color: e.color,
    )).toList();
    for (var range in tempByVisitRanges) {
      range.controller = TextEditingController(text: range.from.toString());
    }

    var tempByDurationRanges = _byDurationRanges.map((e) => DurationRange(
      fromDays: int.tryParse(e.controller.text) ?? e.fromDays,
      color: e.color,
    )).toList();
    for (var range in tempByDurationRanges) {
      range.controller = TextEditingController(text: range.fromDays.toString());
    }

    var tempByRatingRanges = _byRatingRanges.map((e) => e.copyWith()).toList();

    var tempByContinentColors = Map<String, Color>.from(_byContinentColors);
    var tempBySubregionColors = Map<String, Color>.from(_bySubregionColors);

    void validateAndSave() {
      // 텍스트 필드 값 int로 반영
      for (var range in tempByVisitRanges) {
        range.from = int.tryParse(range.controller.text) ?? range.from;
      }
      for (var range in tempByDurationRanges) {
        range.fromDays = int.tryParse(range.controller.text) ?? range.fromDays;
      }

      // 기존 컨트롤러 dispose
      for (var range in _byVisitRanges) range.controller.dispose();
      for (var range in _byDurationRanges) range.controller.dispose();

      setState(() {
        _colorMode = tempColorMode;
        _sameColor = tempSameColor;
        _wishlistColor = tempWishlistColor;
        _homeColor = tempHomeColor;
        _nonHomeLivedColor = tempNonHomeLivedColor;
        _unknownDurationColor = tempUnknownDurationColor;
        _unknownRatingColor = tempUnknownRatingColor;
        _showHome = tempShowHome;
        _showNonHomeLived = tempShowNonHomeLived;
        _showWishlist = tempShowWishlist;
        _showLegend = tempShowLegend;
        _showUnvisited = tempShowUnvisited;
        _byContinentColors = tempByContinentColors;
        _bySubregionColors = tempBySubregionColors;

        _byVisitRanges = tempByVisitRanges;
        _byDurationRanges = tempByDurationRanges;
        _byRatingRanges = tempByRatingRanges;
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
                      // ----- 기본 설정 -----
                      if (widget.highlightGroups == null) ...[
                        Text(tr('Home, Lived & Wishlist'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 8),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(child: Text(tr('Show Home'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins())),
                            Switch(
                                value: tempShowHome,
                                onChanged: (v) => setStateDialog(() => tempShowHome = v),
                                activeColor: Colors.teal
                            ),
                          ],
                        ),
                        if (tempShowHome)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8.0, left: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [Flexible(child: Text(tr('Home Color'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))), buildColorPicker(tempHomeColor, (c) => setStateDialog(() => tempHomeColor = c))],
                            ),
                          ),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(child: Text(tr('Show Lived'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins())),
                            Switch(
                                value: tempShowNonHomeLived,
                                onChanged: (v) => setStateDialog(() => tempShowNonHomeLived = v),
                                activeColor: Colors.teal
                            ),
                          ],
                        ),
                        if (tempShowNonHomeLived)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8.0, left: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [Flexible(child: Text(tr('Lived Color'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))), buildColorPicker(tempNonHomeLivedColor, (c) => setStateDialog(() => tempNonHomeLivedColor = c))],
                            ),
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
                              children: [Flexible(child: Text(tr('Wishlist Color'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))), buildColorPicker(tempWishlistColor, (c) => setStateDialog(() => tempWishlistColor = c))],
                            ),
                          ),

                        const Divider(height: 24),
                        Text(tr('Color Mode'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14)),

                        ...CountriesColorMode.values.map((mode) {
                          String title = mode.toString().split('.').last;
                          if(mode == CountriesColorMode.byVisits) title = "By Visits";
                          else if(mode == CountriesColorMode.byDuration) title = "By Duration";
                          else if(mode == CountriesColorMode.byRating) title = "By Rating";
                          else if(mode == CountriesColorMode.byContinent) title = "By Continent";
                          else if(mode == CountriesColorMode.bySubregion) title = "By Subregion";
                          else if(mode == CountriesColorMode.sameColor) title = "Same Color";
                          else if(mode == CountriesColorMode.wishlist) title = "Wishlist Only";

                          return RadioListTile<CountriesColorMode>(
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

                        // 1. Same Color 모드
                        if (tempColorMode == CountriesColorMode.sameColor)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: Text(tr('Visited Color'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins())),
                              buildColorPicker(tempSameColor, (c) => setStateDialog(() => tempSameColor = c))
                            ],
                          ),

                        // 2. By Visits 모드
                        if (tempColorMode == CountriesColorMode.byVisits) ...[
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

                        // 3. By Duration 모드
                        if (tempColorMode == CountriesColorMode.byDuration) ...[
                          const SizedBox(height: 8),
                          Text(tr('Duration Colors (Days)'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 8),
                          ...tempByDurationRanges.asMap().entries.map((entry) {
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
                                        tr(index == tempByDurationRanges.length - 1 ? 'Days +' : 'Days'),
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
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: Text(tr('Unknown Duration'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))),
                              buildColorPicker(tempUnknownDurationColor, (c) => setStateDialog(() => tempUnknownDurationColor = c))
                            ],
                          )
                        ],

                        // 4. By Rating 모드
                        if (tempColorMode == CountriesColorMode.byRating) ...[
                          const SizedBox(height: 8),
                          Text(tr('Rating Colors'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 8),
                          ...tempByRatingRanges.asMap().entries.map((entry) {
                            int index = entry.key;
                            var category = entry.value;
                            String label;
                            if (index == tempByRatingRanges.length - 1) {
                              label = '${category.rating}+ Stars';
                            } else {
                              final nextCategory = tempByRatingRanges[index + 1];
                              label = '${category.rating} - ${(nextCategory.rating - 0.5)} Stars';
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(child: Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))),
                                  buildColorPicker(category.color, (newColor) {
                                    setStateDialog(() {
                                      category.color = newColor;
                                    });
                                  }),
                                ],
                              ),
                            );
                          }).toList(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: Text(tr('No Rating'), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))),
                              buildColorPicker(tempUnknownRatingColor, (c) => setStateDialog(() => tempUnknownRatingColor = c))
                            ],
                          )
                        ],

                        // 5. By Continent 모드
                        if (tempColorMode == CountriesColorMode.byContinent)
                          ExpansionTile(
                            title: Text(tr('Continent Colors'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
                            initiallyExpanded: false,
                            tilePadding: EdgeInsets.zero,
                            children: tempByContinentColors.entries.map((entry) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(child: Text(tr(entry.key), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13))),
                                    buildColorPicker(entry.value, (newColor) {
                                      setStateDialog(() {
                                        tempByContinentColors[entry.key] = newColor;
                                      });
                                    }),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),

                        // 6. By Subregion 모드
                        if (tempColorMode == CountriesColorMode.bySubregion)
                          ExpansionTile(
                            title: Text(tr('Subregion Colors'), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
                            initiallyExpanded: false,
                            tilePadding: EdgeInsets.zero,
                            children: tempBySubregionColors.entries.map((entry) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: Text(tr(entry.key), style: GoogleFonts.poppins(fontSize: 13))),
                                    buildColorPicker(entry.value, (newColor) {
                                      setStateDialog(() {
                                        tempBySubregionColors[entry.key] = newColor;
                                      });
                                    }),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  child: Text(tr('Reset'), style: GoogleFonts.poppins(color: Colors.redAccent)),
                  onPressed: () {
                    setState(_setDefaultColors);
                    _saveColorSettings();
                    Navigator.pop(context);
                  },
                ),
                TextButton(
                  child: Text(tr('Cancel'), style: GoogleFonts.poppins(color: Colors.grey)),
                  onPressed: () {
                    for (var range in tempByVisitRanges) range.controller.dispose();
                    for (var range in tempByDurationRanges) range.controller.dispose();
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
