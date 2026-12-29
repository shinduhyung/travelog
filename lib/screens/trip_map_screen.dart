// lib/screens/trip_map_screen.dart

import 'dart:math';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter_map/flutter_map.dart'; // 이 단일 임포트만으로 모든 관련 클래스를 사용하도록 합니다.
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart'; // City 모델 임포트
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/trip_art.dart' show TripArt;
import 'package:jidoapp/trips/trip_facts.dart' show TripStop, daysBetween;
import 'package:jidoapp/trips/trip_items.dart' show TripFieldType, TripItemKind, followCities, followFlags, readLength, tripItems;
import 'package:jidoapp/trips/trip_globe_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart' show TripMapCredit, TripMapStyle, TripMapStyleButton, TripTiles;
import 'package:jidoapp/trips/trip_map.dart' show centredPoints, gatherPoints, unwrapRoute, wrapLongitude;
import 'package:jidoapp/trips/trip_pins.dart';
import 'package:jidoapp/trips/trip_pin_style.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart'; // 🆕 이 줄을 추가하세요.
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'dart:developer' as developer; // developer.log 사용을 위해 추가
import 'package:collection/collection.dart'; // firstWhereOrNull 사용을 위해 추가
import 'package:jidoapp/utils/trip_places.dart';

// 마커에 대한 원본 데이터를 저장하기 위한 내부 클래스 (파일 최상단으로 이동)
class _MarkerData {
  final LatLng point;
  final String? markerChar; // D, A, H, T 또는 null (일반 도시)
  final String duration; // 일반 도시의 경우 체류 기간
  final String cityDisplayName; // 표시될 도시/공항 이름
  final Color markerColor; // 마커 색상
  final String? countryIsoA2; // 국가 코드 (국기 표시용)
  final String? entryId; // 소속 TripLogEntry ID

  _MarkerData({
    required this.point,
    this.markerChar,
    required this.duration,
    required this.cityDisplayName,
    required this.markerColor,
    this.countryIsoA2,
    this.entryId,
  });

  // Equals와 hashCode를 오버라이드하여 Set에서 객체 비교가 가능하도록 함
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is _MarkerData &&
              runtimeType == other.runtimeType &&
              point == other.point &&
              markerChar == other.markerChar &&
              duration == other.duration &&
              cityDisplayName == other.cityDisplayName &&
              markerColor == other.markerColor &&
              countryIsoA2 == other.countryIsoA2 &&
              entryId == other.entryId;

  @override
  int get hashCode =>
      Object.hash(point, markerChar, duration, cityDisplayName, markerColor, countryIsoA2, entryId);
}

// TripLeg에 Key를 부여하여 선택 및 수정을 용이하게 함
class EditableTripLeg extends TripLeg {
  final Key key;
  final Color customColor;
  final bool colorPicked; // 사용자가 직접 고른 색
  final String lineStyle;
  final bool stylePicked; // 이 구간만 직접 고른 선 모양
  final int sequence; // 🆕 이 줄 추가!

  EditableTripLeg({
    required this.key,
    required LatLng originPoint,
    required LatLng destinationPoint,
    required String transportType,
    String? transportIdentifier,
    String? companyName,
    String? date,
    String? departureTime,
    String? arrivalTime,
    String? duration,
    Airport? originAirport,
    Airport? destinationAirport,
    String? originCityName,
    String? destinationCityName,
    Color? customColor,
    this.colorPicked = false,
    this.stylePicked = false,
    String? lineStyle,
    int? sequence,
    String? entryId,
  }) : customColor = customColor ?? Colors.blue,
        lineStyle = lineStyle ?? "solid",
        sequence = sequence ?? 0,
        super(
        originPoint: originPoint,
        destinationPoint: destinationPoint,
        transportType: transportType,
        transportIdentifier: transportIdentifier,
        companyName: companyName,
        date: date,
        departureTime: departureTime,
        arrivalTime: arrivalTime,
        duration: duration,
        originAirport: originAirport,
        destinationAirport: destinationAirport,
        originCityName: originCityName,
        destinationCityName: destinationCityName,
        entryId: entryId,
      );

  // EditableTripLeg의 속성을 변경하여 새로운 인스턴스를 생성하는 copyWith
  EditableTripLeg copyWith({
    LatLng? originPoint,
    LatLng? destinationPoint,
    String? transportType,
    String? transportIdentifier,
    String? companyName,
    String? date,
    String? departureTime,
    String? arrivalTime,
    String? duration,
    Airport? originAirport,
    Airport? destinationAirport,
    String? originCityName,
    String? destinationCityName,
    Color? customColor,
    bool? colorPicked,
    bool? stylePicked,
    String? lineStyle,
    int? sequence,
    String? entryId,
  }) {
    return EditableTripLeg(
      key: key,
      originPoint: originPoint ?? this.originPoint,
      destinationPoint: destinationPoint ?? this.destinationPoint,
      transportType: transportType ?? this.transportType,
      transportIdentifier: transportIdentifier ?? this.transportIdentifier,
      companyName: companyName ?? this.companyName,
      date: date ?? this.date,
      departureTime: departureTime ?? this.departureTime,
      arrivalTime: arrivalTime ?? this.arrivalTime,
      duration: duration ?? this.duration,
      originAirport: originAirport ?? this.originAirport,
      destinationAirport: destinationAirport ?? this.destinationAirport,
      originCityName: originCityName ?? this.originCityName,
      destinationCityName: destinationCityName ?? this.destinationCityName,
      customColor: customColor ?? this.customColor,
      colorPicked: colorPicked ?? this.colorPicked,
      stylePicked: stylePicked ?? (this.stylePicked || lineStyle != null),
      lineStyle: lineStyle ?? this.lineStyle,
      sequence: sequence ?? this.sequence,
      entryId: entryId ?? this.entryId,
    );
  }
}

// 도시 체류 정보를 담는 클래스
class CityStay {
  final LatLng point;
  final String cityName;
  final String arrivalDate;
  final String departureDate;
  final int durationDays;
  final Key key;

  CityStay({
    required this.point,
    required this.cityName,
    required this.arrivalDate,
    required this.departureDate,
    required this.durationDays,
    required this.key,
  });
}


List<City> _parseCities(String jsonStr) {
  final List<dynamic> parsedJson = json.decode(jsonStr);
  return parsedJson.map((json) => City.fromJson(json)).toList();
}

class TripLeg {
  final LatLng originPoint;
  final LatLng destinationPoint;
  final String transportType;
  final String? transportIdentifier;
  final String? companyName;
  final String? date;
  final String? departureTime;
  final String? arrivalTime;
  final String? duration;
  final Airport? originAirport;
  final Airport? destinationAirport;
  final String? originCityName;
  final String? destinationCityName;
  final int sequence; // 🆕 추가
  final String? entryId;


  bool isRoundTrip = false;
  int legIndex = 0;

  TripLeg({
    required this.originPoint,
    required this.destinationPoint,
    required this.transportType,
    this.transportIdentifier,
    this.companyName,
    this.date,
    this.departureTime,
    this.arrivalTime,
    this.duration,
    this.originAirport,
    this.destinationAirport,
    this.originCityName,
    this.destinationCityName,
    this.sequence = 0, // 🆕 기본값
    this.entryId,
  });

  Color get legColor {
    final colors = [
      Colors.cyan,
      Colors.orange,
      Colors.purple,
      Colors.green,
      Colors.pink,
      Colors.amber,
      Colors.indigo,
      Colors.teal,
    ];
    return colors[legIndex % colors.length];
  }
}

class TripMapScreen extends StatefulWidget {
  final AiSummary summary;
  final List<Map<String, dynamic>> matchedCitiesWithDetails;

  /// What the traveller kept of each city, for the pins.
  final Map<String, TripStopNote> notes;

  /// Owning trip ID(s) so Edit Mode changes persist via [TripLogProvider].
  final String? entryId;
  final List<TripLogEntry>? entries;

  const TripMapScreen({
    super.key,
    required this.summary,
    required this.matchedCitiesWithDetails,
    this.notes = const {},
    this.entryId,
    this.entries,
  });

  @override
  State<TripMapScreen> createState() => _TripMapScreenState();
}

class _TripMapScreenState extends State<TripMapScreen>
    with TickerProviderStateMixin {
  static const _stylesPrefsKey = 'trip_map_transport_styles_v1';

  final MapController _mapController = MapController();
  late AiSummary _activeSummary = widget.summary;
  late List<Map<String, dynamic>> _activeMatchedCities = [
    for (final m in widget.matchedCitiesWithDetails) Map<String, dynamic>.from(m),
  ];
  Map<String, List<Map<String, dynamic>>>? _cachedTransportData;


  Map<String, List<Map<String, dynamic>>> _processedTransportData = {};
  bool _isTransportDataProcessed = false;


  bool _isCityDataLoading = false;
  bool _showCitiesAirportsIcons = true; // New state for Cities/Airports Icons switch
  bool _showCitiesAirportsNames = true; // New state for Cities/Airports Names switch
  bool _showTransportation = true; // New state for Transportation switch
  Key? _selectedTransportId; // 선택된 교통편의 고유 ID
  double _markerIconSize = 1.0; // 아이콘 크기 배율 (0.5 ~ 2.0)
  double _markerNameSize = 1.0; // 이름 크기 배율 (0.5 ~ 2.0)
  double _transportationWidth = 1.0; // 경로 굵기 배율 (0.5 ~ 3.0)

  Widget _buildAnimationControlPanel() {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 64,
      left: 16,
      right: 16,
      child: Center(
        child: Material(
          color: Colors.white,
          elevation: 6,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (speed, label) in const [(.5, '0.5x'), (1.0, '1x'), (2.0, '2x')])
                  Semantics(
                    selected: _animationSpeedMultiplier == speed,
                    button: true,
                    label: '${tr('Speed:')} $label',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => setState(() {
                        _animationSpeedMultiplier = speed;
                        _updateAnimationSpeed();
                      }),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 60, minHeight: 40),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _animationSpeedMultiplier == speed ? tripInk : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(label, style: TripText.button.copyWith(color: _animationSpeedMultiplier == speed ? Colors.white : tripInk)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }


  Map<String, String> _transportLineStyles = {
    'flight': 'solid',
    'train': 'dotted',
    'bus': 'spring',
    'ferry': 'wavy',
    'car': 'shadow',
  };
  Map<String, int> _transportColors = {};
  bool _isStylePanelExpanded = false;

  String? get _primaryEntryId =>
      widget.entryId ?? widget.entries?.firstOrNull?.id;

  // 여기에 새 변수들 추가!
  bool _showLocationPanel = false;  // 위치 패널 표시 여부
  bool _showTransportPanel = false; // 이동수단 패널 표시 여부
  Set<String> _highlightedItems = {}; // 선택된 항목들

  // 애니메이션 관련 변수들
  Map<Key, AnimationController> _legAnimationControllers = {};
  Map<Key, Animation<double>> _legAnimations = {};
  bool _isAnimationPlaying = false;
  AnimationController? _pausedController; // 일시정지한 구간
  double _animationSpeedMultiplier = 1.0; // 기본 속도 (1시간당 2초)
  DateTime? _currentTripTime; // 🆕 이 줄을 추가하세요.



  bool _isEditMode = false; // 편집 모드 상태
  Set<Key> _selectedMarkerKeys = {}; // 선택된 마커의 키를 저장 (마커 데이터 자체를 참조)
  Set<Key> _selectedLegKeys = {}; // 선택된 경로의 키를 저장

  List<Marker> _currentLocationMarkers = [];
  List<EditableTripLeg> _currentTripLegs = []; // 이제 TripLeg 대신 EditableTripLeg 사용
  /// 처음에 지도에 그린 경로 (수단, 출발지, 도착지, 날짜)
  Set<(String, String?, String?, String?)> _placedLegs = {};
  List<CityStay> _cityStays = []; // 도시 체류 정보 리스트
  // 지도 클릭으로 새로운 마커를 추가할 때 임시로 저장될 위치
  LatLng? _newMarkerLatLng;

  // 새로운 경로 추가를 위한 임시 상태 변수
  bool _isAddingNewLeg = false;
  LatLng? _newLegOriginLatLng;
  LatLng? _newLegDestinationLatLng;

  late Future<List<TripLeg>> _tripLegsFuture;
  late Future<List<Marker>> _locationMarkersFuture;


  @override
  void initState() {
    super.initState();
    TripArt.loadStickers();
    TripPlayback.changes.addListener(_updateAnimationSpeed);
    _loadSavedTransportStyles();

    _tripLegsFuture = _loadTripLegs().then((legs) {
      if (!mounted) return legs;
      final savedRoutes = [
        ..._activeSummary.mapRoutes,
        if (widget.entries != null && widget.entries!.length > 1)
          for (final e in widget.entries!) ...?e.summary?.mapRoutes,
      ];
      setState(() {
        _placedLegs = {for (final leg in legs) (leg.transportType, leg.originCityName, leg.destinationCityName, leg.date)};
        // 기존 TripLegs를 EditableTripLegs로 변환하여 저장
        _currentTripLegs = legs.map((leg) {
          final saved = savedRoutes.firstWhereOrNull(
            (r) =>
                r['transportType'] == leg.transportType &&
                r['origin'] == leg.originCityName &&
                r['destination'] == leg.destinationCityName &&
                r['date'] == leg.date &&
                (r['identifier'] == null || r['identifier'] == leg.transportIdentifier),
          );
          final savedColorInt = saved?['color'] as int? ?? _transportColors[leg.transportType];
          final hasSavedColor = (saved?['colorPicked'] == true && saved?['color'] is int) ||
              _transportColors.containsKey(leg.transportType);
          final savedLineStyle = saved?['stylePicked'] == true ? (saved?['lineStyle'] as String?) : null;
          return EditableTripLeg(
            key: UniqueKey(), // 각 기존 TripLeg에 UniqueKey 부여
            originPoint: leg.originPoint,
            destinationPoint: leg.destinationPoint,
            transportType: leg.transportType,
            transportIdentifier: leg.transportIdentifier,
            companyName: leg.companyName,
            date: leg.date,
            departureTime: leg.departureTime,
            arrivalTime: leg.arrivalTime,
            duration: leg.duration,
            originAirport: leg.originAirport,
            destinationAirport: leg.destinationAirport,
            originCityName: leg.originCityName,
            destinationCityName: leg.destinationCityName,
            customColor: savedColorInt != null ? Color(savedColorInt) : leg.legColor,
            colorPicked: hasSavedColor,
            stylePicked: savedLineStyle != null,
            lineStyle: savedLineStyle ?? _getInitialLineStyle(leg.transportType),
            sequence: leg.sequence,
            entryId: leg.entryId ?? _primaryEntryId,
          );
        }).toList();
      });
      return legs;
    });
    _locationMarkersFuture = _loadLocationMarkers().then((markers) {
      if (!mounted) return markers;
      setState(() {
        _currentLocationMarkers = markers;
      });
      return markers;
    });

    _tripLegsFuture.then((_) {
      if (!mounted) return;
      // 체류 정보 로드
      _loadCityStays();
      // 경로 로드가 완료된 후 애니메이션 컨트롤러 생성
      _createAnimationControllers();
    });
  }

  Future<void> _loadSavedTransportStyles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_stylesPrefsKey);
      if (raw == null || !mounted) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      setState(() {
        if (decoded['lineStyles'] is Map) {
          for (final e in (decoded['lineStyles'] as Map).entries) {
            if (e.key is String && e.value is String) {
              _transportLineStyles[e.key as String] = e.value as String;
            }
          }
        }
        if (decoded['colors'] is Map) {
          _transportColors = {
            for (final e in (decoded['colors'] as Map).entries)
              if (e.key is String && e.value is num) e.key as String: (e.value as num).toInt(),
          };
        }
        if (decoded['strokeWidth'] is num) {
          _transportationWidth = (decoded['strokeWidth'] as num).toDouble().clamp(0.5, 3.0);
        }
        if (decoded['markerIconSize'] is num) {
          _markerIconSize = (decoded['markerIconSize'] as num).toDouble().clamp(0.5, 2.0);
        }
        if (decoded['markerNameSize'] is num) {
          _markerNameSize = (decoded['markerNameSize'] as num).toDouble().clamp(0.5, 2.0);
        }
        if (decoded['showIcons'] is bool) _showCitiesAirportsIcons = decoded['showIcons'] as bool;
        if (decoded['showNames'] is bool) _showCitiesAirportsNames = decoded['showNames'] as bool;
        if (decoded['showTransport'] is bool) _showTransportation = decoded['showTransport'] as bool;

        for (var i = 0; i < _currentTripLegs.length; i++) {
          final leg = _currentTripLegs[i];
          final nextStyle = leg.stylePicked ? leg.lineStyle : _getInitialLineStyle(leg.transportType);
          final customColorVal = _transportColors[leg.transportType];
          _currentTripLegs[i] = EditableTripLeg(
            key: leg.key,
            originPoint: leg.originPoint,
            destinationPoint: leg.destinationPoint,
            transportType: leg.transportType,
            transportIdentifier: leg.transportIdentifier,
            companyName: leg.companyName,
            date: leg.date,
            departureTime: leg.departureTime,
            arrivalTime: leg.arrivalTime,
            duration: leg.duration,
            originAirport: leg.originAirport,
            destinationAirport: leg.destinationAirport,
            originCityName: leg.originCityName,
            destinationCityName: leg.destinationCityName,
            customColor: !leg.colorPicked && customColorVal != null ? Color(customColorVal) : leg.customColor,
            colorPicked: leg.colorPicked || customColorVal != null,
            stylePicked: leg.stylePicked,
            lineStyle: nextStyle,
            sequence: leg.sequence,
            entryId: leg.entryId,
          );
        }
      });
    } catch (e) {
      developer.log('Failed to load saved transport styles: $e', name: 'TripMapScreen');
    }
  }

  Future<void> _saveTransportStyles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _stylesPrefsKey,
        jsonEncode({
          'lineStyles': _transportLineStyles,
          'colors': _transportColors,
          'strokeWidth': _transportationWidth,
          'markerIconSize': _markerIconSize,
          'markerNameSize': _markerNameSize,
          'showIcons': _showCitiesAirportsIcons,
          'showNames': _showCitiesAirportsNames,
          'showTransport': _showTransportation,
        }),
      );
    } catch (e) {
      developer.log('Failed to save transport styles: $e', name: 'TripMapScreen');
    }
  }

  String _getInitialLineStyle(String transportType) {
    return _transportLineStyles[transportType] ?? 'solid';
  }


  Future<List<TripLeg>> _loadTripLegs() async {
    final List<TripLeg> tripLegs = [];
    final airportProvider = Provider.of<AirportProvider>(context, listen: false);
    final cityProvider = Provider.of<CityProvider>(context, listen: false); // Use cityProvider

    // Create a map for quick lookup of city LatLng from matchedCitiesWithDetails
    // 이 맵에는 ai_summary_screen.dart에서 매칭된 도시 이름과 좌표가 포함됩니다.
    // AI가 제공한 이름과 Google Maps API를 통해 얻은 정확한 이름을 모두 포함할 수 있도록 합니다.
    final Map<String, LatLng> cityLatLngMap = {};
    for (var cityDetailMap in _activeMatchedCities) {
      final City city = cityDetailMap['city'] as City;
      // 매칭된 도시의 정확한 이름 (DB/Google Maps)
      cityLatLngMap[city.name.toLowerCase()] = LatLng(city.latitude, city.longitude);

      // AI가 제공한 원본 이름이 있다면, 그 이름도 맵에 추가하여 검색 가능하도록 합니다.
      // ai_summary_screen.dart에서 'aiProvidedName' 키를 통해 원본 AI 이름을 전달하도록 가정합니다.
      final String? aiProvidedName = cityDetailMap['aiProvidedName'] as String?;
      if (aiProvidedName != null && aiProvidedName.isNotEmpty) {
        // AI 제공 이름에서 괄호 안의 국가 코드 등을 제거한 cleaned 이름으로도 매핑 시도
        final aiCityMatch = RegExp(r'\s*\((.*?)\)$').firstMatch(aiProvidedName);
        String cleanedAiName = aiProvidedName;
        if (aiCityMatch != null) {
          cleanedAiName = aiProvidedName.replaceAll(aiCityMatch.group(0)!, '').trim();
        }
        cityLatLngMap[cleanedAiName.toLowerCase()] = LatLng(city.latitude, city.longitude);
        // AI가 제공한 이름 그대로도 매핑 (예: "Paris (FRA)")
        cityLatLngMap[aiProvidedName.toLowerCase()] = LatLng(city.latitude, city.longitude);
      }
    }
    for (final m in _activeSummary.mapMarkers) {
      if (m['name'] is String && m['lat'] is num && m['lng'] is num) {
        cityLatLngMap[(m['name'] as String).toLowerCase()] =
            LatLng((m['lat'] as num).toDouble(), (m['lng'] as num).toDouble());
      }
    }
    if (widget.entries != null && widget.entries!.length > 1) {
      for (final e in widget.entries!) {
        for (final m in e.summary?.mapMarkers ?? const <Map<String, dynamic>>[]) {
          if (m['name'] is String && m['lat'] is num && m['lng'] is num) {
            cityLatLngMap[(m['name'] as String).toLowerCase()] =
                LatLng((m['lat'] as num).toDouble(), (m['lng'] as num).toDouble());
          }
        }
      }
    }
    final allSavedRoutes = <Map<String, dynamic>>[
      ..._activeSummary.mapRoutes,
      if (widget.entries != null && widget.entries!.length > 1)
        for (final e in widget.entries!) ...?e.summary?.mapRoutes,
    ];
    (LatLng, LatLng)? savedRoutePoints(String type, String? origin, String? dest, String? date) {
      final hit = allSavedRoutes.firstWhereOrNull(
        (r) =>
            r['transportType'] == type &&
            r['origin'] == origin &&
            r['destination'] == dest &&
            r['date'] == date &&
            r['originLat'] is num &&
            r['originLng'] is num &&
            r['destLat'] is num &&
            r['destLng'] is num,
      );
      if (hit == null) return null;
      return (
        LatLng((hit['originLat'] as num).toDouble(), (hit['originLng'] as num).toDouble()),
        LatLng((hit['destLat'] as num).toDouble(), (hit['destLng'] as num).toDouble()),
      );
    }
    // Helper to get LatLng for a city name (공항 데이터베이스 검색 로직 제거)
    Future<LatLng?> _getCityCoordinates(String? cityName) async {
      if (cityName == null || cityName.isEmpty) {
        return null;
      }
      final normalizedCityName = cityName.toLowerCase();

      // 1. cityLatLngMap (matchedCitiesWithDetails에서 생성된 맵)에서 도시 이름으로 검색
      if (cityLatLngMap.containsKey(normalizedCityName)) {
        developer.log('Found city "$cityName" in cityLatLngMap.', name: 'TripMapScreen._getCityCoordinates');
        return cityLatLngMap[normalizedCityName];
      }

      // 2. cityProvider (통합된 cities.json) 에서 도시 이름으로 검색
      try {
        final foundCity = cityProvider.allCities.firstWhere(
              (c) => c.name.toLowerCase() == normalizedCityName,
        );
        developer.log('Found city "$cityName" in cityProvider.', name: 'TripMapScreen._getCityCoordinates');
        return LatLng(foundCity.latitude, foundCity.longitude);
      } catch (e) {
        developer.log('City "$cityName" not found in DB.', name: 'TripMapScreen._getCityCoordinates');
      }
      // 페트라처럼 도시는 아니지만 여행지로 고를 수 있는 곳
      if (TripPlaces.named(cityName) case final p?) return LatLng(p.latitude, p.longitude);

      return null;
    }


    int currentLegIndex = 0; // TripLeg 인덱스 초기화

    // Process Flights
    final List<FlightDetail> allFlights = _activeSummary.flights.expand((airlineLog) => airlineLog.flights).toList();
    final Set<String> transitAirportsFromSummary = _activeSummary.transitAirports.toSet(); // 경유 공항 목록 가져오기

    for (int i = 0; i < allFlights.length; i++) {
      final flightDetail = allFlights[i];
      Airport? originAirport;
      Airport? destinationAirport;
      LatLng? originCityPoint;
      LatLng? destinationCityPoint;


      // 1. IATA 코드로 공항 찾기
      if (_isAirportCode(flightDetail.origin)) {
        try {
          originAirport = airportProvider.allAirports.firstWhere(
                (a) => a.iataCode.toUpperCase() == flightDetail.origin.toUpperCase(),
          );
        } catch (e) {
          developer.log('Origin airport IATA ${flightDetail.origin} not found: $e', name: 'TripMapScreen._loadTripLegs');
        }
      }
      if (_isAirportCode(flightDetail.destination)) {
        try {
          destinationAirport = airportProvider.allAirports.firstWhere(
                (a) => a.iataCode.toUpperCase() == flightDetail.destination.toUpperCase(),
          );
        } catch (e) {
          developer.log('Destination airport IATA ${flightDetail.destination} not found: $e', name: 'TripMapScreen._loadTripLegs');
        }
      }

      final fallbackFlightPts = savedRoutePoints('flight', flightDetail.origin, flightDetail.destination, flightDetail.flightDate);
      // 2. 공항을 찾지 못했다면 도시 이름으로 좌표 찾기
      if (originAirport == null) {
        originCityPoint = await _getCityCoordinates(flightDetail.origin) ?? fallbackFlightPts?.$1;
        if (originCityPoint == null) {
          developer.log('Could not resolve origin city/airport for flight: ${flightDetail.origin}', name: 'TripMapScreen._loadTripLegs');
          continue; // 출발지 또는 목적지 불분명 시 건너뛰기
        }
      }
      if (destinationAirport == null) {
        destinationCityPoint = await _getCityCoordinates(flightDetail.destination) ?? fallbackFlightPts?.$2;
        if (destinationCityPoint == null) {
          developer.log('Could not resolve destination city/airport for flight: ${flightDetail.destination}', name: 'TripMapScreen._loadTripLegs');
          continue; // 출발지 또는 목적지 불분명 시 건너뛰기
        }
      }


      LatLng finalOriginPoint = originAirport != null ? LatLng(originAirport.latitude, originAirport.longitude) : originCityPoint!;
      LatLng finalDestinationPoint = destinationAirport != null ? LatLng(destinationAirport.latitude, destinationAirport.longitude) : destinationCityPoint!;

      // AI Summary의 duration이 유효한지 확인하는 함수
      bool _isValidDuration(String? duration) {
        if (duration == null || duration.isEmpty) return false;
        final lowerDuration = duration.toLowerCase();
        return !['unknown', 'n/a', 'null'].contains(lowerDuration);
      }

// 교통수단이 현재 애니메이션 중인지 확인하는 함수
      bool _isTransportItemAnimating(Map<String, dynamic> item) {
        for (final leg in _currentTripLegs) {
          if (leg.transportType != item['transportType']) continue;

          final itemTitle = item['title'] as String;
          final legTitle = '${leg.originCityName ?? ''} → ${leg.destinationCityName ?? ''}';

          if (itemTitle == legTitle) {
            final controller = _legAnimationControllers[leg.key];
            return controller != null && controller.isAnimating;
          }
        }
        return false;
      }

// 교통수단의 애니메이션 진행률 가져오는 함수
      double? _getTransportItemProgress(Map<String, dynamic> item) {
        for (final leg in _currentTripLegs) {
          if (leg.transportType != item['transportType']) continue;

          final itemTitle = item['title'] as String;
          final legTitle = '${leg.originCityName ?? ''} → ${leg.destinationCityName ?? ''}';

          if (itemTitle == legTitle) {
            final animation = _legAnimations[leg.key];
            return animation?.value;
          }
        }
        return null;
      }

// Flight duration 결정 로직
      // AI Summary의 duration을 그대로 사용
      String finalFlightDuration = flightDetail.duration ?? 'Unknown';

      TripLeg currentLeg = TripLeg(
        originPoint: finalOriginPoint,
        destinationPoint: finalDestinationPoint,
        transportType: 'flight',
        transportIdentifier: flightDetail.flightNumber,
        companyName: _activeSummary.flights.firstWhere((log) => log.flights.contains(flightDetail)).airlineName,
        date: flightDetail.flightDate,
        departureTime: flightDetail.departureTime,
        arrivalTime: flightDetail.arrivalTime,
        duration: finalFlightDuration, // 수정된 부분
        originAirport: originAirport,
        destinationAirport: destinationAirport,
        originCityName: flightDetail.origin,
        destinationCityName: flightDetail.destination,
        sequence: flightDetail.sequence,
        entryId: _findOwningEntryIdForLeg('flight', flightDetail.origin, flightDetail.destination, flightDetail.flightDate),
      );

      // 경유 항공편 처리 로직 (이전과 동일)
      if (originAirport != null && destinationAirport != null) { // IATA 코드로 찾은 경우에만 경유 로직 적용
        if (transitAirportsFromSummary.contains(currentLeg.originAirport!.iataCode) ||
            transitAirportsFromSummary.contains(currentLeg.destinationAirport!.iataCode)
        ) {
          if (tripLegs.isNotEmpty && tripLegs.last.transportType == 'flight' &&
              tripLegs.last.destinationAirport?.iataCode == currentLeg.originAirport?.iataCode &&
              transitAirportsFromSummary.contains(currentLeg.originAirport!.iataCode)) {
            currentLeg.legIndex = tripLegs.last.legIndex;
          } else {
            currentLegIndex++;
            currentLeg.legIndex = currentLegIndex;
          }
        } else {
          currentLegIndex++;
          currentLeg.legIndex = currentLegIndex;
        }
      } else { // IATA 코드가 없어 도시 이름으로 매칭된 항공편은 항상 새로운 색상 그룹
        currentLegIndex++;
        currentLeg.legIndex = currentLegIndex;
      }
      tripLegs.add(currentLeg);
    }
    // Process Trains
    for (final trainLog in _activeSummary.trains) {
      if (trainLog.origin == null || trainLog.destination == null) {
        developer.log('Skipping train log due to null origin or destination: ${trainLog.origin} -> ${trainLog.destination}', name: 'TripMapScreen._loadTripLegs');
        continue;
      }
      final fallbackPts = savedRoutePoints('train', trainLog.origin, trainLog.destination, trainLog.date);
      LatLng? originPoint = await _getCityCoordinates(trainLog.origin) ?? fallbackPts?.$1;
      LatLng? destinationPoint = await _getCityCoordinates(trainLog.destination) ?? fallbackPts?.$2;

      if (originPoint != null && destinationPoint != null) {
        String finalTrainDuration = trainLog.duration ?? 'Unknown';
        tripLegs.add(TripLeg(
          originPoint: originPoint,
          destinationPoint: destinationPoint,
          transportType: 'train',
          transportIdentifier: trainLog.trainNumber,
          companyName: trainLog.trainCompany,
          date: trainLog.date,
          departureTime: trainLog.departureTime,
          arrivalTime: trainLog.arrivalTime,
          duration: finalTrainDuration,
          originCityName: trainLog.origin,
          destinationCityName: trainLog.destination,
          sequence: trainLog.sequence,
          entryId: _findOwningEntryIdForLeg('train', trainLog.origin, trainLog.destination, trainLog.date),
        )..legIndex = currentLegIndex++);
      } else {
        developer.log('Skipping train log due to missing coordinates for: ${trainLog.origin} -> ${trainLog.destination}', name: 'TripMapScreen._loadTripLegs');
      }
    }

    // Process Buses
    for (final busLog in _activeSummary.buses) {
      if (busLog.origin == null || busLog.destination == null) {
        developer.log('Skipping bus log due to null origin or destination: ${busLog.origin} -> ${busLog.destination}', name: 'TripMapScreen._loadTripLegs');
        continue;
      }
      final fallbackPts = savedRoutePoints('bus', busLog.origin, busLog.destination, busLog.date);
      LatLng? originPoint = await _getCityCoordinates(busLog.origin) ?? fallbackPts?.$1;
      LatLng? destinationPoint = await _getCityCoordinates(busLog.destination) ?? fallbackPts?.$2;

      if (originPoint != null && destinationPoint != null) {
        String finalBusDuration = busLog.duration ?? 'Unknown';
        tripLegs.add(TripLeg(
          originPoint: originPoint,
          destinationPoint: destinationPoint,
          transportType: 'bus',
          companyName: busLog.busCompany,
          date: busLog.date,
          departureTime: busLog.departureTime,
          arrivalTime: busLog.arrivalTime,
          duration: finalBusDuration,
          originCityName: busLog.origin,
          destinationCityName: busLog.destination,
          sequence: busLog.sequence,
          entryId: _findOwningEntryIdForLeg('bus', busLog.origin, busLog.destination, busLog.date),
        )..legIndex = currentLegIndex++);
      } else {
        developer.log('Skipping bus log due to missing coordinates for: ${busLog.origin} -> ${busLog.destination}', name: 'TripMapScreen._loadTripLegs');
      }
    }

    // Process Ferries
    for (final ferryLog in _activeSummary.ferries) {
      if (ferryLog.origin == null || ferryLog.destination == null) {
        developer.log('Skipping ferry log due to null origin or destination: ${ferryLog.origin} -> ${ferryLog.destination}', name: 'TripMapScreen._loadTripLegs');
        continue;
      }
      final fallbackPts = savedRoutePoints('ferry', ferryLog.origin, ferryLog.destination, ferryLog.date);
      LatLng? originPoint = await _getCityCoordinates(ferryLog.origin) ?? fallbackPts?.$1;
      LatLng? destinationPoint = await _getCityCoordinates(ferryLog.destination) ?? fallbackPts?.$2;

      if (originPoint != null && destinationPoint != null) {
        String finalFerryDuration = ferryLog.duration ?? 'Unknown';

        tripLegs.add(TripLeg(
          originPoint: originPoint,
          destinationPoint: destinationPoint,
          transportType: 'ferry',
          companyName: ferryLog.ferryName,
          date: ferryLog.date,
          departureTime: ferryLog.departureTime,
          arrivalTime: ferryLog.arrivalTime,
          duration: finalFerryDuration,
          originCityName: ferryLog.origin,
          destinationCityName: ferryLog.destination,
          sequence: ferryLog.sequence,
          entryId: _findOwningEntryIdForLeg('ferry', ferryLog.origin, ferryLog.destination, ferryLog.date),
        )..legIndex = currentLegIndex++);
      } else {
        developer.log('Skipping ferry log due to missing coordinates for: ${ferryLog.origin} -> ${ferryLog.destination}', name: 'TripMapScreen._loadTripLegs');
      }
    }


    // Process Cars
    for (final carLog in _activeSummary.cars) {
      if (carLog.origin == null || carLog.destination == null) {
        developer.log('Skipping car log due to null origin or destination: ${carLog.origin} -> ${carLog.destination}', name: 'TripMapScreen._loadTripLegs');
        continue;
      }
      final fallbackPts = savedRoutePoints('car', carLog.origin, carLog.destination, carLog.date);
      LatLng? originPoint = await _getCityCoordinates(carLog.origin) ?? fallbackPts?.$1;
      LatLng? destinationPoint = await _getCityCoordinates(carLog.destination) ?? fallbackPts?.$2;

      if (originPoint != null && destinationPoint != null) {
        String finalCarDuration = carLog.duration ?? 'Unknown';
        tripLegs.add(TripLeg(
          originPoint: originPoint,
          destinationPoint: destinationPoint,
          transportType: 'car',
          companyName: carLog.carType,
          date: carLog.date,
          departureTime: carLog.departureTime,
          arrivalTime: carLog.arrivalTime,
          duration: finalCarDuration,
          originCityName: carLog.origin,
          destinationCityName: carLog.destination,
          sequence: carLog.sequence,
          entryId: _findOwningEntryIdForLeg('car', carLog.origin, carLog.destination, carLog.date),
        )..legIndex = currentLegIndex++);
      } else {
        developer.log('Skipping car log due to missing coordinates for: ${carLog.origin} -> ${carLog.destination}', name: 'TripMapScreen._loadTripLegs');
      }
    }
    List<TripLeg> _reorderSequenceNumbers(List<TripLeg> tripLegs) {
      developer.log('🔧 Starting sequence reordering for ${tripLegs.length} legs', name: 'TripMapScreen._reorderSequenceNumbers');

      // 원본 sequence 상태 로깅
      for (final leg in tripLegs) {
        developer.log('📋 ${leg.transportType}: ${leg.originCityName} → ${leg.destinationCityName}, Date: ${leg.date}, Original Sequence: ${leg.sequence}',
            name: 'TripMapScreen._reorderSequenceNumbers');
      }

      // 날짜별로 그룹화
      Map<String, List<TripLeg>> legsByDate = {};

      for (final leg in tripLegs) {
        final dateKey = leg.date ?? 'Unknown';
        if (!legsByDate.containsKey(dateKey)) {
          legsByDate[dateKey] = [];
        }
        legsByDate[dateKey]!.add(leg);
      }

      List<TripLeg> reorderedLegs = [];

      // 날짜순으로 정렬된 키 가져오기
      final sortedDateKeys = legsByDate.keys.toList()
        ..sort((a, b) {
          if (a == 'Unknown' && b == 'Unknown') return 0;
          if (a == 'Unknown') return 1;
          if (b == 'Unknown') return -1;
          return a.compareTo(b);
        });

      for (final dateKey in sortedDateKeys) {
        final legs = legsByDate[dateKey]!;

        // 기존 sequence 기준으로 정렬
        legs.sort((a, b) => a.sequence.compareTo(b.sequence));

        developer.log('📅 Date $dateKey: Original sequences: ${legs.map((l) => l.sequence).join(", ")}',
            name: 'TripMapScreen._reorderSequenceNumbers');

        // 빈 번호 찾기 및 연속된 sequence 번호로 재할당
        for (int i = 0; i < legs.length; i++) {
          final leg = legs[i];
          final newSequence = i + 1; // 1부터 시작하는 연속 번호

          // 새로운 TripLeg 인스턴스 생성 (sequence만 변경)
          final reorderedLeg = TripLeg(
            originPoint: leg.originPoint,
            destinationPoint: leg.destinationPoint,
            transportType: leg.transportType,
            transportIdentifier: leg.transportIdentifier,
            companyName: leg.companyName,
            date: leg.date,
            departureTime: leg.departureTime,
            arrivalTime: leg.arrivalTime,
            duration: leg.duration,
            originAirport: leg.originAirport,
            destinationAirport: leg.destinationAirport,
            originCityName: leg.originCityName,
            destinationCityName: leg.destinationCityName,
            sequence: newSequence, // 🆕 새로운 연속 번호
            entryId: leg.entryId,
          );

          // 기존 속성들 복사
          reorderedLeg.isRoundTrip = leg.isRoundTrip;
          reorderedLeg.legIndex = leg.legIndex;

          reorderedLegs.add(reorderedLeg);

          developer.log('🔄 ${leg.transportType}: ${leg.originCityName} → ${leg.destinationCityName}, Sequence: ${leg.sequence} → $newSequence',
              name: 'TripMapScreen._reorderSequenceNumbers');
        }

        developer.log('📅 Date $dateKey: New sequences: ${List.generate(legs.length, (index) => index + 1).join(", ")}',
            name: 'TripMapScreen._reorderSequenceNumbers');
      }

      developer.log('✅ Sequence reordering completed. Total legs: ${reorderedLegs.length}',
          name: 'TripMapScreen._reorderSequenceNumbers');

      return reorderedLegs;
    }


    // 모든 교통수단 처리 후 sequence 재정렬 실행
    final reorderedTripLegs = _reorderSequenceNumbers(tripLegs);

    developer.log('✅ Loaded ${reorderedTripLegs.length} trip legs with reordered sequences.', name: 'TripMapScreen._loadTripLegs');
    return reorderedTripLegs;
  }


  Future<List<Marker>> _loadLocationMarkers() async {
    final List<Marker> locationMarkers = [];
    final Set<(LatLng, String?)> addedLocationDetails = {}; // LatLng와 markerChar를 함께 저장

    final String? overallStartLocationName = _activeSummary.startLocation;
    final String? overallEndLocationName = _activeSummary.endLocation;
    final Set<String> transitAirportsFromSummary = _activeSummary.transitAirports.toSet();
    final savedMarkers = <Map<String, dynamic>>[
      ..._activeSummary.mapMarkers,
      if (widget.entries != null && widget.entries!.length > 1)
        for (final e in widget.entries!)
          for (final m in e.summary?.mapMarkers ?? const <Map<String, dynamic>>[])
            {...m, 'entryId': m['entryId'] ?? e.id},
    ];
    Map<String, dynamic>? findSavedMarker(String name, String? markerChar) =>
        savedMarkers.firstWhereOrNull(
          (m) =>
              m['markerChar'] == markerChar &&
              (m['name'] as String?)?.toLowerCase() == name.toLowerCase(),
        );

    developer.log('Overall Start Location from Summary: $overallStartLocationName', name: 'TripMapScreen._loadLocationMarkers');
    developer.log('Overall End Location from Summary: $overallEndLocationName', name: 'TripMapScreen._loadLocationMarkers');
    developer.log('Transit Airports from Summary: $transitAirportsFromSummary', name: 'TripMapScreen._loadLocationMarkers');

    LatLng? startPoint;
    String? startDisplayName;
    LatLng? endPoint;
    String? endDisplayName;

    final airportProvider = Provider.of<AirportProvider>(context, listen: false); // AirportProvider로 변경
    final cityProvider = Provider.of<CityProvider>(context, listen: false);
    final countryProvider = Provider.of<CountryProvider>(context, listen: false);

    // Overall Start Location Resolve
    if (overallStartLocationName != null && overallStartLocationName.toLowerCase() != 'unknown') {
      if (_isAirportCode(overallStartLocationName)) {
        try { // try-catch로 firstWhereOrNull 대체
          final airport = airportProvider.allAirports.firstWhere(
                  (a) => a.iataCode.toLowerCase() == overallStartLocationName.toLowerCase());
          if (airport != null) {
            startPoint = LatLng(airport.latitude, airport.longitude);
            startDisplayName = airport.iataCode;
            developer.log('Resolved Start Location (Airport): ${airport.iataCode}', name: 'TripMapScreen._loadLocationMarkers');
          }
        } catch (e) {
          developer.log('Start airport IATA ${overallStartLocationName} not found: $e', name: 'TripMapScreen._loadLocationMarkers');
        }
      }
      if (startPoint == null) {
        City? city = cityProvider.allCities.firstWhereOrNull(
                (c) => c.name.toLowerCase() == overallStartLocationName.toLowerCase());

        if (city != null) {
          startPoint = LatLng(city.latitude, city.longitude);
          startDisplayName = city.name;
          developer.log('Resolved Start Location (City): ${city.name}', name: 'TripMapScreen._loadLocationMarkers');
        }
      }
    }

    // Overall End Location Resolve
    if (overallEndLocationName != null && overallEndLocationName.toLowerCase() != 'unknown') {
      if (_isAirportCode(overallEndLocationName)) {
        try { // try-catch로 firstWhereOrNull 대체
          final airport = airportProvider.allAirports.firstWhere(
                  (a) => a.iataCode.toLowerCase() == overallEndLocationName.toLowerCase());
          if (airport != null) {
            endPoint = LatLng(airport.latitude, airport.longitude);
            endDisplayName = airport.iataCode;
            developer.log('Resolved End Location (Airport): ${airport.iataCode}', name: 'TripMapScreen._loadLocationMarkers');
          }
        } catch (e) {
          developer.log('End airport IATA ${overallEndLocationName} not found: $e', name: 'TripMapScreen._loadLocationMarkers');
        }
      }
      if (endPoint == null) {
        City? city = cityProvider.allCities.firstWhereOrNull(
                (c) => c.name.toLowerCase() == overallEndLocationName.toLowerCase());

        if (city != null) {
          endPoint = LatLng(city.latitude, city.longitude);
          endDisplayName = city.name;
          developer.log('Resolved End Location (City): ${city.name}', name: 'TripMapScreen._loadLocationMarkers');
        }
      }
    }

    // 일반 도시 마커 추가
    for (final cityDetailMap in _activeMatchedCities) {
      final City city = cityDetailMap['city'] as City;
      final String? duration = cityDetailMap['duration'] as String?;
      // LatLng와 markerChar를 결합한 고유 키 생성
      final (LatLng, String?) locationKey = (
        LatLng(city.latitude, city.longitude),
        null // 일반 도시는 특정 마커 문자 없음
      );

      // 해당 도시가 경유 공항이거나 시작/종료 지점이 아니라면 일반 도시 마커를 추가
      final bool isTransitAirport = transitAirportsFromSummary.contains(city.name.toUpperCase()) ||
          transitAirportsFromSummary.contains(city.countryIsoA2.toUpperCase());
      final bool isStartOrEndPoint = (startPoint != null && city.latitude == startPoint.latitude && city.longitude == startPoint.longitude) ||
          (endPoint != null && city.latitude == endPoint.latitude && city.longitude == endPoint.longitude);

      if (!isTransitAirport && !isStartOrEndPoint && !addedLocationDetails.contains(locationKey)) {
        addedLocationDetails.add(locationKey);
        final bool again = _activeMatchedCities.where((d) => d['city'] == city).length > 1;
        final saved = findSavedMarker(city.name, null);
        final String durationToDisplay = saved?['duration'] is String && (saved!['duration'] as String).isNotEmpty && saved['duration'] != '0'
            ? saved['duration'] as String
            : (again ? '0' : _formatDurationDays(duration));
        final Color markerColor = saved?['color'] is int ? Color(saved!['color'] as int) : tripAccent;
        locationMarkers.add(
          Marker(
            point: LatLng(city.latitude, city.longitude),
            width: 120,
            height: 120,
            key: ValueKey<_MarkerData>(_MarkerData(
              point: LatLng(city.latitude, city.longitude),
              markerChar: null,
              duration: durationToDisplay,
              cityDisplayName: city.name,
              markerColor: markerColor,
              countryIsoA2: city.countryIsoA2,
              entryId: (cityDetailMap['entryId'] as String?) ??
                  (saved?['entryId'] as String?) ??
                  _findOwningEntryIdForCity(city.name),
            )),
            child: const SizedBox.shrink(),
          ),
        );
      } else if (isTransitAirport) {
        developer.log('Skipping regular city marker for ${city.name} (${city.countryIsoA2}) as it is identified as a transit airport.', name: 'TripMapScreen._loadLocationMarkers');
      } else if (isStartOrEndPoint) {
        developer.log('Skipping regular city marker for ${city.name} (${city.countryIsoA2}) as it is a start/end point.', name: 'TripMapScreen._loadLocationMarkers');
      }
    }

    // D, A, H 마커를 별도로 추가
    if (startPoint != null && endPoint != null &&
        startPoint.latitude == endPoint.latitude && startPoint.longitude == endPoint.longitude) {
      final homeKey = (startPoint, 'H');
      if (!addedLocationDetails.contains(homeKey)) {
        addedLocationDetails.add(homeKey);
        final display = startDisplayName ?? overallStartLocationName!;
        final saved = findSavedMarker(display, 'H');
        locationMarkers.add(
          Marker(
            point: startPoint,
            width: 120,
            height: 120,
            key: ValueKey<_MarkerData>(_MarkerData(
              point: startPoint,
              markerChar: 'H',
              duration: '0',
              cityDisplayName: display,
              markerColor: saved?['color'] is int ? Color(saved!['color'] as int) : Colors.deepOrange[600]!,
              countryIsoA2: null,
              entryId: (saved?['entryId'] as String?) ?? _primaryEntryId,
            )),
            child: const SizedBox.shrink(),
          ),
        );
        developer.log('Added HOME (H) marker for $display.', name: 'TripMapScreen._loadLocationMarkers');
      }
    } else {
      if (startPoint != null) {
        final startKey = (startPoint, 'D');
        if (!addedLocationDetails.contains(startKey)) {
          addedLocationDetails.add(startKey);
          final display = startDisplayName ?? overallStartLocationName!;
          final saved = findSavedMarker(display, 'D');
          locationMarkers.add(
            Marker(
              point: startPoint,
              width: 120,
              height: 120,
              key: ValueKey<_MarkerData>(_MarkerData(
                point: startPoint,
                markerChar: 'D',
                duration: '0',
                cityDisplayName: display,
                markerColor: saved?['color'] is int ? Color(saved!['color'] as int) : Colors.blue[600]!,
                countryIsoA2: null,
                entryId: (saved?['entryId'] as String?) ?? _primaryEntryId,
              )),
              child: const SizedBox.shrink(),
            ),
          );
          developer.log('Added DEPARTURE (D) marker for $display.', name: 'TripMapScreen._loadLocationMarkers');
        }
      }
      if (endPoint != null) {
        final endKey = (endPoint, 'A');
        if (!addedLocationDetails.contains(endKey)) {
          addedLocationDetails.add(endKey);
          final display = endDisplayName ?? overallEndLocationName!;
          final saved = findSavedMarker(display, 'A');
          locationMarkers.add(
            Marker(
              point: endPoint,
              width: 120,
              height: 120,
              key: ValueKey<_MarkerData>(_MarkerData(
                point: endPoint,
                markerChar: 'A',
                duration: '0',
                cityDisplayName: display,
                markerColor: saved?['color'] is int ? Color(saved!['color'] as int) : Colors.purple[600]!,
                countryIsoA2: null,
                entryId: (saved?['entryId'] as String?) ?? _primaryEntryId,
              )),
              child: const SizedBox.shrink(),
            ),
          );
          developer.log('Added ARRIVAL (A) marker for $display.', name: 'TripMapScreen._loadLocationMarkers');
        }
      }
    }

    // 경유 공항 마커 추가
    for (final transitAirportIata in transitAirportsFromSummary) {
      final airport = airportProvider.allAirports.firstWhereOrNull(
              (a) => a.iataCode.toUpperCase() == transitAirportIata.toUpperCase()
      );
      if (airport != null) {
        final transitKey = (LatLng(airport.latitude, airport.longitude), 'T');
        if (!addedLocationDetails.contains(transitKey)) {
          addedLocationDetails.add(transitKey);
          final saved = findSavedMarker(airport.iataCode, 'T');
          locationMarkers.add(
            Marker(
              point: LatLng(airport.latitude, airport.longitude),
              width: 120,
              height: 120,
              key: ValueKey<_MarkerData>(_MarkerData(
                point: LatLng(airport.latitude, airport.longitude),
                markerChar: 'T',
                duration: '0',
                cityDisplayName: airport.iataCode,
                markerColor: saved?['color'] is int ? Color(saved!['color'] as int) : Colors.grey[600]!,
                countryIsoA2: null,
                entryId: (saved?['entryId'] as String?) ?? _primaryEntryId,
              )),
              child: const SizedBox.shrink(),
            ),
          );
          developer.log('Added TRANSIT (T) marker for ${airport.iataCode}.', name: 'TripMapScreen._loadLocationMarkers');
        } else {
          developer.log('Skipping TRANSIT (T) marker for ${airport.iataCode} as another special marker already exists at this location.', name: 'TripMapScreen._loadLocationMarkers');
        }
      }
    }

    // 수동 추가된 커스텀 위치 마커 복원 (DB 도시/공항에 매칭되지 않은 좌표 마커 포함)
    for (final m in savedMarkers) {
      final name = m['name'] as String?;
      final lat = m['lat'] as num?;
      final lng = m['lng'] as num?;
      if (name == null || lat == null || lng == null) continue;
      final char = m['markerChar'] as String?;
      final pt = LatLng(lat.toDouble(), lng.toDouble());
      final alreadyExists = locationMarkers.any((existing) {
        if (existing.key case ValueKey<_MarkerData>(value: final d)) {
          return d.markerChar == char &&
              (d.cityDisplayName.toLowerCase() == name.toLowerCase() ||
                  ((d.point.latitude - pt.latitude).abs() < 1e-4 &&
                      (d.point.longitude - pt.longitude).abs() < 1e-4));
        }
        return false;
      });
      if (alreadyExists) continue;
      addedLocationDetails.add((pt, char));
      locationMarkers.add(
        Marker(
          point: pt,
          width: 120,
          height: 120,
          key: ValueKey<_MarkerData>(_MarkerData(
            point: pt,
            markerChar: char,
            duration: (m['duration'] as String?) ?? '0',
            cityDisplayName: name,
            markerColor: m['color'] is int ? Color(m['color'] as int) : tripAccent,
            countryIsoA2: m['countryIsoA2'] as String?,
            entryId: (m['entryId'] as String?) ?? _primaryEntryId,
          )),
          child: const SizedBox.shrink(),
        ),
      );
    }

    return locationMarkers;
  }

  // 위치 문자열(도시 이름 또는 IATA 코드)을 City 객체로 변환하는 헬퍼 함수
  Future<City?> _resolveLocationToCity(String locationString) async {
    if (!mounted || locationString.isEmpty || locationString.toLowerCase() == 'unknown') {
      return null;
    }
    final normalizedLocation = locationString.toLowerCase();

    final cityProvider = Provider.of<CityProvider>(context, listen: false);
    final countryProvider = Provider.of<CountryProvider>(context, listen: false);
    final airportProvider = Provider.of<AirportProvider>(context, listen: false);

    // 1. CityProvider (통합된 cities.json)에서 도시 이름으로 찾기
    City? city = cityProvider.allCities.firstWhereOrNull(
            (c) => c.name.toLowerCase() == normalizedLocation
    );
    if (city != null) {
      developer.log('Resolved "$locationString" to city entry: ${city.name}', name: 'TripMapScreen._resolveLocationToCity');
      return city;
    }

    // 2. Airport Provider에서 IATA 코드로 찾기
    if (_isAirportCode(locationString)) {
      final Airport? airport = airportProvider.allAirports.firstWhereOrNull(
              (a) => a.iataCode.toLowerCase() == normalizedLocation
      );
      if (airport != null) {
        // 공항을 가상의 City 객체로 변환 (공항 이름 또는 해당 도시 이름으로)
        final airportCityName = airport.name.replaceAll(' International Airport', '').trim(); // municipality 필드는 원래 없었으므로 name에서 파싱
        final countryName = countryProvider.allCountries.firstWhereOrNull(
                (c) => c.isoA2.toLowerCase() == airport.country.toLowerCase() // 원래 country 필드 사용
        )?.name ?? 'Unknown';

        developer.log('Resolved "$locationString" to Airport entry: ${airport.name}', name: 'TripMapScreen._resolveLocationToCity');
        return City(
          name: airportCityName, country: countryName, countryIsoA2: airport.country, // 원래 country 필드 사용
          latitude: airport.latitude, longitude: airport.longitude,
          continent: 'Unknown', population: 0, capitalStatus: CapitalStatus.none,
          annualVisitors: 0, avgTemp: 0.0, avgPrecipitation: 0, altitude: 0, gdpNominal: 0.0, gdpPpp: 0.0,
        );
      }
    }
    if (TripPlaces.named(locationString) case final p?) return p;
    developer.log('Could not resolve "$locationString" to any known City or Airport.', name: 'TripMapScreen._resolveLocationToCity');
    return null;
  }

  bool _isAirportCode(String location) {
    return location.length == 3 && location.toUpperCase() == location; // 3글자 대문자 문자열이면 공항 코드로 간주
  }
  bool _isValidDuration(String? duration) {
    if (duration == null || duration.isEmpty) return false;
    final lowerDuration = duration.toLowerCase();
    return !['unknown', 'n/a', 'null'].contains(lowerDuration);
  }
  bool _isTransportItemAnimating(Map<String, dynamic> item) =>
      _legAnimationControllers[item['uniqueId']]?.isAnimating ?? false;

  // 교통수단의 애니메이션 진행률 가져오는 함수
  double? _getTransportItemProgress(Map<String, dynamic> item) =>
      _legAnimations[item['uniqueId']]?.value;


  // 도시 체류 정보 로드
  void _loadCityStays() {
    _cityStays.clear();

    for (final cityDetailMap in _activeMatchedCities) {
      final City city = cityDetailMap['city'] as City;
      final String? arrivalDate = cityDetailMap['arrivalDate'] as String?;
      final String? departureDate = cityDetailMap['departureDate'] as String?;
      final String? duration = cityDetailMap['duration'] as String?;

      if (arrivalDate != null && arrivalDate != 'Unknown' &&
          departureDate != null && departureDate != 'Unknown') {

        int durationDays = 0;
        if (duration != null) {
          final match = RegExp(r'(\d+)').firstMatch(duration);
          if (match != null) {
            durationDays = int.tryParse(match.group(1)!) ?? 0;
          }
        }

        _cityStays.add(CityStay(
          point: LatLng(city.latitude, city.longitude),
          cityName: city.name,
          arrivalDate: arrivalDate,
          departureDate: departureDate,
          durationDays: durationDays,
          key: UniqueKey(),
        ));
      }
    }

    developer.log('Loaded ${_cityStays.length} city stays', name: 'TripMapScreen._loadCityStays');
  }

  @override
  void dispose() {
    TripPlayback.changes.removeListener(_updateAnimationSpeed);
    // 애니메이션 컨트롤러들 정리
    for (var controller in _legAnimationControllers.values) {
      controller.dispose();
    }
    _legAnimationControllers.clear();
    _legAnimations.clear();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return FutureBuilder<List<Marker>>(
      future: _locationMarkersFuture, // 마커 로딩 퓨처를 감시
      builder: (context, locationMarkersSnapshot) {
        if (locationMarkersSnapshot.connectionState == ConnectionState.waiting) {
          // 마커 로딩 중이면 로딩 인디케이터 표시
          return Scaffold(
            backgroundColor: tripNavy,
            appBar: AppBar(backgroundColor: tripNavy, foregroundColor: Colors.white),
            body: const Center(child: CircularProgressIndicator(color: Colors.white)),
          );
        } else if (locationMarkersSnapshot.hasError) {
          // 에러 발생 시 에러 메시지 표시
          developer.log("Error loading location markers: ${locationMarkersSnapshot.error}", name: 'TripMapScreen.build');
          return Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(backgroundColor: Colors.white, foregroundColor: tripInk),
            body: Center(
              child: Text(tr('The map could not be loaded. Please try again.'), textAlign: TextAlign.center, style: TripText.body),
            ),
          );
        } else if (locationMarkersSnapshot.hasData) {
          // 마커 로딩 완료 및 데이터가 있을 경우 지도 표시
          // final List<Marker> locationMarkers = locationMarkersSnapshot.data!; // 이미 _currentLocationMarkers에 저장됨

          return Scaffold(
            backgroundColor: tripNavy,
            body: Stack(
              children: [
                Positioned.fill(
                    child: ValueListenableBuilder(
                      valueListenable: TripMapStyle.chosen,
                      // Places are picked on a flat map.
                      builder: (context, style, _) => style.globe && !_isEditMode ? _buildGlobe(style) : FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        // Opens on the trip instead of on the world.
                        onMapReady: () => _fitBounds(_currentLocationMarkers),
                        backgroundColor: tripNavy,
                        initialCenter: _currentLocationMarkers.isNotEmpty ?
                        _currentLocationMarkers.first.point : const LatLng(30, 0),
                        initialZoom: 2.5,
                        // 넓게 봐야 하는 장거리 여행도 담기도록 중심만 제한한다.
                        minZoom: 1,
                        cameraConstraint: CameraConstraint.containCenter(
                          bounds: LatLngBounds(const LatLng(-85, -180), const LatLng(85, 180)),
                        ),
                        onLongPress: _isEditMode ? (tap, _) => _pickLeg(tap.relative) : null,
                        // 편집 모드에서만 지도 탭을 통해 위치 선택 가능
                        onTap: _isEditMode ? (tapPosition, latLng) {
                          setState(() {
                            if (_isAddingNewLeg) {
                              if (_newLegOriginLatLng == null) {
                                _newLegOriginLatLng = latLng;
                                ScaffoldMessenger.of(context).showSnackBar(
                                   SnackBar(content: Text(tr('Origin selected. Tap destination on the map!'))),
                                );
                              } else if (_newLegDestinationLatLng == null) {
                                _newLegDestinationLatLng = latLng;
                                _isAddingNewLeg = false; // 선택 완료
                                _showAddLegDetailsDialog(
                                  originLatLng: _newLegOriginLatLng!,
                                  destinationLatLng: _newLegDestinationLatLng!,
                                );
                                _newLegOriginLatLng = null; // 초기화
                                _newLegDestinationLatLng = null; // 초기화
                              }
                            } else {
                              _newMarkerLatLng = latLng;
                              developer.log('Map tapped at: $latLng', name: 'TripMapScreen.onTap');
                              // 지도 탭 후 자동으로 정보 입력 다이얼로그 열기
                              if (_newMarkerLatLng != null) {
                                _showAddMarkerInfoDialog(initialLatLng: _newMarkerLatLng!);
                                _newMarkerLatLng = null; // 다이얼로그가 열렸으니 임시 위치 초기화
                              }
                            }
                          });
                        } : null,
                      ),
                      children: [
                        TripTiles(visited: {for (final c in _activeSummary.cities) ?context.tripPlaces.iso(c.countryName)}),
                        FutureBuilder<List<TripLeg>>(
                          future: _tripLegsFuture,
                          builder: (context, legs) => _buildPins(
                            legs.connectionState == ConnectionState.done && !legs.hasError,
                          ),
                        ),
                        MarkerLayer(
                          markers: [
                            // 새 마커 추가 시 임시로 표시될 마커 (사용자가 클릭한 위치)
                            // 이 마커는 사용자가 지도를 탭했을 때 즉시 나타남
                            if (_newMarkerLatLng != null && _isEditMode && !_isAddingNewLeg) // 새 마커 추가 모드일 때는 안 보여줌
                              Marker(
                                point: _newMarkerLatLng!,
                                width: 80,
                                height: 80,
                                child: Icon(
                                  Icons.add_location_alt, // 새 마커 선택 중임을 나타내는 아이콘
                                  color: Colors.lightGreenAccent[700],
                                  size: 40,
                                ),
                              ),
                            // 새로운 경로 추가 중일 때 출발지/도착지 표시
                            if (_isAddingNewLeg) ...[
                              if (_newLegOriginLatLng != null)
                                Marker(
                                  point: _newLegOriginLatLng!,
                                  width: 80,
                                  height: 80,
                                  child: Icon(
                                    Icons.fiber_manual_record,
                                    color: Colors.green[700],
                                    size: 20,
                                  ),
                                ),
                              if (_newLegDestinationLatLng != null)
                                Marker(
                                  point: _newLegDestinationLatLng!,
                                  width: 80,
                                  height: 80,
                                  child: Icon(
                                    Icons.flag,
                                    color: Colors.red[700],
                                    size: 20,
                                  ),
                                ),
                            ],
                          ],
                        ),
                        const SafeArea(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Padding(padding: EdgeInsets.fromLTRB(18, 8, 18, 102), child: TripMapCredit()),
                          ),
                        ),
                      ],
                    ),
                    ),
                ),
                _buildTopButtons(),
                if (!_isEditMode && !_showLocationPanel && !_showTransportPanel)
                  // One size for every label, also with large text.
                  MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: _buildBottomBar()),
                // 편집 모드에 따라 하단 패널 표시
                if (_isEditMode)
                  _buildTransportStylePanel(),
                if (_isEditMode)
                  MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: _showBottomEditPanel()),
                // 새로 추가되는 패널들
                if (_showLocationPanel)
                  _buildLocationPanel(),
                if (_showTransportPanel)
                  _buildTransportationPanel(),
                if (_isAnimationPlaying) // 애니메이션이 재생 중일 때만 속도 조절 패널을 보여줍니다.
                  _buildAnimationControlPanel(),

              ],
            ),
          );
        } else {
          // 데이터가 없지만 오류도 아닌 경우 (빈 리스트일 때 등)
          return Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(backgroundColor: Colors.white, foregroundColor: tripInk),
            body:  Center(
              child: Text(tr('No city information to display.')),
            ),
          );
        }
      },
    );
  }

  int _globeFits = 0;

  Widget _buildGlobe(TripMapStyle style) => TripGlobeMap(
    style: style,
    points: gatherPoints([for (final marker in _currentLocationMarkers) marker.point]),
    visited: {for (final c in _activeSummary.cities) ?context.tripPlaces.iso(c.countryName)},
    padding: const EdgeInsets.fromLTRB(44, 150, 44, 180),
    interactive: true,
    fits: _globeFits,
    child: Stack(
      fit: StackFit.expand,
      children: [
        FutureBuilder<List<TripLeg>>(
          future: _tripLegsFuture,
          builder: (context, legs) => _buildPins(legs.connectionState == ConnectionState.done && !legs.hasError),
        ),
        const SafeArea(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(padding: EdgeInsets.fromLTRB(18, 8, 18, 102), child: TripMapCredit()),
          ),
        ),
      ],
    ),
  );

  Widget _buildTopButtons() => PositionedDirectional(
    top: MediaQuery.paddingOf(context).top + 8,
    start: 16,
    end: 16,
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          style: tripMapButton,
          tooltip: tr('Back'),
          icon: const Icon(Icons.arrow_back_rounded, size: 22),
        ),
        const Spacer(),
        IconButton(
          onPressed: () => _fitBounds(_currentLocationMarkers),
          style: tripMapButton,
          tooltip: tr('Fit Bounds'),
          icon: const Icon(Icons.zoom_out_map_rounded, size: 21),
        ),
        const SizedBox(width: 8),
        const TripMapStyleButton(),
        const SizedBox(width: 8),
                  PopupMenuButton<int>(
                    onSelected: (item) {}, // No specific action needed for selection
                    itemBuilder: (context) => [
                      // Cities/Airports Icons
                      PopupMenuItem(
                        child: StatefulBuilder(
                          builder: (BuildContext context, StateSetter menuSetState) {
                            return Column(
                              children: [
                                SwitchListTile(
                                  title:  Text(
                                    tr('Cities/Airports Icons'),
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: tripInk),
                                  ),
                                  value: _showCitiesAirportsIcons,
                                  onChanged: (bool value) {
                                    menuSetState(() {
                                      setState(() {
                                        _showCitiesAirportsIcons = value;
                                      });
                                    });
                                    _saveTransportStyles();
                                  },
                                  activeTrackColor: tripInk,
                                ),
                                if (_showCitiesAirportsIcons)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                    child: Row(
                                      children: [
                                         Text(tr('Size:'), style: TripText.label),
                                        Expanded(
                                          child: Slider(
                                            activeColor: tripInk,
                                            value: _markerIconSize,
                                            min: 0.5,
                                            max: 2.0,
                                            divisions: 15,
                                            onChanged: (value) {
                                              menuSetState(() {
                                                setState(() {
                                                  _markerIconSize = value;
                                                });
                                              });
                                            },
                                            onChangeEnd: (_) => _saveTransportStyles(),
                                          ),
                                        ),
                                        Text(tr('${(_markerIconSize * 100).round()}%'),
                                            style: TripText.label),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      // Cities/Airports Names
                      PopupMenuItem(
                        child: StatefulBuilder(
                          builder: (BuildContext context, StateSetter menuSetState) {
                            return Column(
                              children: [
                                SwitchListTile(
                                  title:  Text(
                                    tr('Cities/Airports Names'),
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: tripInk),
                                  ),
                                  value: _showCitiesAirportsNames,
                                  onChanged: (bool value) {
                                    menuSetState(() {
                                      setState(() {
                                        _showCitiesAirportsNames = value;
                                      });
                                    });
                                    _saveTransportStyles();
                                  },
                                  activeTrackColor: tripInk,
                                ),
                                if (_showCitiesAirportsNames)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                    child: Row(
                                      children: [
                                         Text(tr('Size:'), style: TripText.label),
                                        Expanded(
                                          child: Slider(
                                            activeColor: tripInk,
                                            value: _markerNameSize,
                                            min: 0.5,
                                            max: 2.0,
                                            divisions: 15,
                                            onChanged: (value) {
                                              menuSetState(() {
                                                setState(() {
                                                  _markerNameSize = value;
                                                });
                                              });
                                            },
                                            onChangeEnd: (_) => _saveTransportStyles(),
                                          ),
                                        ),
                                        Text(tr('${(_markerNameSize * 100).round()}%'),
                                            style: TripText.label),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      // Transportation
                      PopupMenuItem(
                        child: StatefulBuilder(
                          builder: (BuildContext context, StateSetter menuSetState) {
                            return Column(
                              children: [
                                SwitchListTile(
                                  title:  Text(
                                    tr('Transportation'),
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: tripInk),
                                  ),
                                  value: _showTransportation,
                                  onChanged: (bool value) {
                                    menuSetState(() {
                                      setState(() {
                                        _showTransportation = value;
                                      });
                                    });
                                    _saveTransportStyles();
                                  },
                                  activeTrackColor: tripInk,
                                ),
                                if (_showTransportation)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                    child: Row(
                                      children: [
                                         Text(tr('Width:'), style: TripText.label),
                                        Expanded(
                                          child: Slider(
                                            activeColor: tripInk,
                                            value: _transportationWidth,
                                            min: 0.5,
                                            max: 3.0,
                                            divisions: 25,
                                            onChanged: (value) {
                                              menuSetState(() {
                                                setState(() {
                                                  _transportationWidth = value;
                                                });
                                              });
                                            },
                                            onChangeEnd: (_) => _saveTransportStyles(),
                                          ),
                                        ),
                                        Text(tr('${(_transportationWidth * 100).round()}%'),
                                            style: TripText.label),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                    icon: const Icon(Icons.tune_rounded, size: 22),
                    style: tripMapButton,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    tooltip: tr('Settings'),
                  ),
      ],
    ),
  );

  void _playOrPause() {
    if (!_isAnimationPlaying && _currentTripLegs.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(tr('No routes to play yet.')),
          ),
        );
      return;
    }
    setState(() {
      if (_isAnimationPlaying) {
        _pausedController = _legAnimationControllers.values.firstWhereOrNull((c) => c.isAnimating);
        for (final controller in _legAnimationControllers.values) {
          controller.stop();
        }
        _isAnimationPlaying = false;
      } else {
        _startAnimation();
      }
    });
  }

  void _stop() => setState(() {
    for (final controller in _legAnimationControllers.values) {
      controller.stop();
      controller.reset();
    }
    _pausedController = null;
    _isAnimationPlaying = false;
  });

  /// Play in the middle of what else there is to do.
  Widget _buildBottomBar() {
    Widget button(IconData icon, String label, VoidCallback onTap, {bool dimmed = false}) => Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: dimmed ? tripMuted : tripInk, size: 23),
              const SizedBox(height: 3),
              Opacity(
                opacity: dimmed ? 0.55 : 1,
                child: TripLabel(label, size: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
    return Positioned(
      left: 16,
      right: 16,
      bottom: MediaQuery.paddingOf(context).bottom + 16,
      child: Material(
        color: Colors.white,
        elevation: 8,
        shadowColor: Colors.black54,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              button(
                _isAnimationPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                _isAnimationPlaying ? tr('Pause') : trPlay(),
                _playOrPause,
                dimmed: !_isAnimationPlaying && _currentTripLegs.isEmpty,
              ),
              if (_isAnimationPlaying || _pausedController != null) button(Icons.stop_rounded, tr('Stop'), _stop),
              button(Icons.location_city_rounded, tr('Locations'), () => setState(() => _showLocationPanel = true)),
              button(Icons.route_rounded, tr('Transport'), () => setState(() => _showTransportPanel = true)),
              button(Icons.edit_outlined, tr('Edit'), () => setState(() => _isEditMode = true)),
            ],
          ),
        ),
      ),
    );
  }

  /// A white sheet at the bottom of the map.
  Widget _sheet({required String title, required VoidCallback onClose, required double height, required Widget child}) => Positioned(
    left: 0,
    right: 0,
    bottom: 0,
    height: height + MediaQuery.paddingOf(context).bottom,
    child: Material(
      color: Colors.white,
      elevation: 12,
      shadowColor: Colors.black,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(child: Text(tr(title), style: TripText.section)),
                  IconButton(onPressed: onClose, tooltip: tr('Close'), icon: const Icon(Icons.close_rounded, color: tripInk)),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );

  void _leaveEditMode() => setState(() {
    _isEditMode = false;
    _selectedMarkerKeys.clear();
    _selectedLegKeys.clear();
    _newMarkerLatLng = null;
    _isAddingNewLeg = false;
    _newLegOriginLatLng = null;
    _newLegDestinationLatLng = null;
  });

  static bool _isLength(Object? text) => RegExp(r'\d').hasMatch('${text ?? ''}');

  static String _dayName(String key) => DateTime.tryParse(key) == null ? tr('Dates not set') : tripDay(DateTime.parse(key));

  // 선택된 마커 개수에 따라 다른 하단 패널을 보여주는 위젯
  Widget _showBottomEditPanel() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: _selectedMarkerKeys.isNotEmpty || _selectedLegKeys.isNotEmpty
            ? Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Cancel 버튼 추가
            Flexible(child: FilledButton.icon(
              onPressed: () {
                setState(() {
                  _selectedMarkerKeys.clear();
                  _selectedLegKeys.clear();
                });
              },
              icon: const Icon(Icons.cancel),
              label: TripLabel(tr('Cancel'), size: 14.5),
              style: tripSecondary(height: 46),
            )),
            const SizedBox(width: 10),
            // 삭제 버튼 (텍스트 수정)
            Flexible(child: FilledButton.icon(
              onPressed: () {
                if (_selectedMarkerKeys.isNotEmpty) {
                  _deleteSelectedMarkers();
                } else if (_selectedLegKeys.isNotEmpty) {
                  _deleteSelectedLegs();
                }
              },
              icon: const Icon(Icons.delete),
              label: Text(
                  tr(_selectedMarkerKeys.isNotEmpty
                      ? 'Delete (${_selectedMarkerKeys.length})'
                      : 'Delete (${_selectedLegKeys.length})'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
              ),
              style: tripPrimary(height: 46),
            )),
            const SizedBox(width: 10),
            // 수정 버튼 (단일 선택 시 활성화)
            if (_selectedMarkerKeys.length == 1 || _selectedLegKeys.length == 1)
              Flexible(child: FilledButton.icon(
                onPressed: () {
                  if (_selectedMarkerKeys.length == 1) {
                    final Marker? selectedMarker = _currentLocationMarkers.firstWhereOrNull(
                            (m) => m.key == _selectedMarkerKeys.first);
                    if (selectedMarker != null) {
                      _showEditMarkerDialog(selectedMarker);
                    }
                  } else if (_selectedLegKeys.length == 1) {
                    final EditableTripLeg? selectedLeg = _currentTripLegs.firstWhereOrNull(
                            (leg) => leg.key == _selectedLegKeys.first);
                    if (selectedLeg != null) {
                      _showEditLegDialog(selectedLeg);
                    }
                  }
                },
                icon: const Icon(Icons.edit),
                label: TripLabel(tr('Edit'), size: 14.5),
                style: tripPrimary(height: 46),
              )),
          ],
        )
            : Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: _leaveEditMode,
              tooltip: tr('Close'),
              icon: const Icon(Icons.close_rounded, color: tripInk),
            ),
            // 새 마커 추가 버튼
            Flexible(child: FilledButton.icon(
              onPressed: () {
                // 'Add New Location' 버튼을 누르면 먼저 지도에서 위치 선택을 유도
                _newMarkerLatLng = null; // 새 추가 시작 시 기존 임시 위치 초기화
                ScaffoldMessenger.of(context).showSnackBar(
                   SnackBar(content: Text(tr('Tap on the map to select a location for a new marker!'))),
                );
                // 지도를 탭하여 위치를 선택하면 자동으로 _showAddMarkerInfoDialog가 열릴 것임
              },
              icon: const Icon(Icons.add_location_alt),
              label: TripLabel(tr('Add place'), size: 14.5),
              style: tripPrimary(height: 46),
            )),
            const SizedBox(width: 10),
            // 새 경로 추가 버튼
            Flexible(child: FilledButton.icon(
              onPressed: () {
                _startAddLegProcess();
              },
              icon: const Icon(Icons.alt_route),
              label: TripLabel(tr('Add route'), size: 14.5),
              style: tripSecondary(height: 46),
            )),
          ],
        ),
      ),
    );
  }

  // 선택된 마커 삭제 로직
  void _deleteSelectedMarkers() {
    setState(() {
      _currentLocationMarkers.removeWhere((marker) => _selectedMarkerKeys.contains(marker.key));
      _selectedMarkerKeys.clear(); // 선택 해제
      _isTransportDataProcessed = false;
    });
    unawaited(_persistMapEdits());
    developer.log('Deleted selected markers. Remaining: ${_currentLocationMarkers.length}', name: 'TripMapScreen._deleteSelectedMarkers');
  }

  // 선택된 경로 삭제 로직
  void _deleteSelectedLegs() {
    setState(() {
      _currentTripLegs.removeWhere((leg) => _selectedLegKeys.contains(leg.key));
      _createAnimationControllers();
      _selectedLegKeys.clear(); // 선택 해제
      _isTransportDataProcessed = false;
    });
    unawaited(_persistMapEdits());
    developer.log('Deleted selected legs. Remaining: ${_currentTripLegs.length}', name: 'TripMapScreen._deleteSelectedLegs');
  }

  // 마커 수정 다이얼로그 (StatefulWidget이 TextEditingController 수명주기를 관리)
  void _showEditMarkerDialog(Marker markerToEdit) {
    final _MarkerData? originalData = markerToEdit.key is ValueKey<_MarkerData>
        ? (markerToEdit.key as ValueKey<_MarkerData>).value
        : null;

    if (originalData == null) {
      developer.log('Error: Could not retrieve marker data for editing.', name: 'TripMapScreen._showEditMarkerDialog');
      return;
    }

    showDialog<void>(
      context: context,
      builder: (_) => _EditMarkerDialog(
        originalData: originalData,
        onCancel: () {
          if (mounted) {
            setState(() => _selectedMarkerKeys.clear());
          }
        },
        onSave: (newName, newDuration, selectedColor) async {
          final resolved = newName != originalData.cityDisplayName
              ? await _resolveLocationToCity(newName)
              : null;
          if (!mounted) return;
          final renamed = originalData.markerChar == null && newName != originalData.cityDisplayName
              ? (originalData.cityDisplayName, resolved?.name ?? newName)
              : null;
          setState(() {
            final int index = _currentLocationMarkers.indexOf(markerToEdit);
            if (index != -1) {
              final updatedPoint = resolved != null
                  ? LatLng(resolved.latitude, resolved.longitude)
                  : originalData.point;
              final updatedIso = resolved?.countryIsoA2 ??
                  originalData.countryIsoA2 ??
                  _countryIsoAt(updatedPoint);
              final _MarkerData updatedData = _MarkerData(
                point: updatedPoint,
                markerChar: originalData.markerChar,
                duration: newDuration,
                cityDisplayName: resolved?.name ?? newName,
                markerColor: selectedColor,
                countryIsoA2: originalData.markerChar == null ? updatedIso : null,
                entryId: originalData.entryId ?? _primaryEntryId,
              );
              _currentLocationMarkers[index] = Marker(
                point: updatedPoint,
                width: markerToEdit.width,
                height: markerToEdit.height,
                key: ValueKey<_MarkerData>(updatedData),
                child: const SizedBox.shrink(),
              );
              _selectedMarkerKeys.clear();
              _isTransportDataProcessed = false;
            }
          });
          await _persistMapEdits(renamed: renamed);
        },
      ),
    );
  }

  // 새 마커 추가 다이얼로그 (이 함수가 지도 탭 이벤트를 처리하고 정보 입력 다이얼로그를 띄움)
  void _showAddMarkerDialog() {
    _newMarkerLatLng = null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Tap on the map to select a location for a new marker!'))),
    );
  }

  // 새 마커 정보 입력 다이얼로그 (위치가 선택된 후 호출됨)
  void _showAddMarkerInfoDialog({required LatLng initialLatLng}) {
    showDialog<void>(
      context: context,
      builder: (_) => _AddMarkerDialog(
        initialLatLng: initialLatLng,
        entries: widget.entries,
        defaultEntryId: _primaryEntryId,
        onCancel: () {
          if (mounted) {
            setState(() => _newMarkerLatLng = null);
          }
        },
        onAdd: (markerChar, finalName, finalDuration, selectedColor, chosenEntryId) async {
          final resolved = await _resolveLocationToCity(finalName);
          if (!mounted) return;
          final iso = markerChar == null
              ? (resolved?.countryIsoA2 ?? _countryIsoAt(initialLatLng))
              : null;
          setState(() {
            final newMarkerData = _MarkerData(
              point: initialLatLng,
              markerChar: markerChar,
              duration: finalDuration,
              cityDisplayName: resolved?.name ?? finalName,
              markerColor: selectedColor,
              countryIsoA2: iso,
              entryId: chosenEntryId ?? _primaryEntryId,
            );
            _currentLocationMarkers.add(Marker(
              point: newMarkerData.point,
              width: 120,
              height: 120,
              key: ValueKey<_MarkerData>(newMarkerData),
              child: const SizedBox.shrink(),
            ));
            _newMarkerLatLng = null;
            _isTransportDataProcessed = false;
          });
          await _persistMapEdits();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('New marker added!'))),
          );
        },
      ),
    );
  }

  // 새로운 경로 추가 시작 함수
  void _startAddLegProcess() {
    setState(() {
      _isAddingNewLeg = true;
      _newLegOriginLatLng = null;
      _newLegDestinationLatLng = null;
      _selectedMarkerKeys.clear();
      _selectedLegKeys.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Tap on the map to select the origin for the new route!'))),
    );
  }

  Future<DateTime?> _pickLegDate(BuildContext context, DateTime? current) {
    final day = current ?? DateTime.now();
    final first = DateTime(math.min(1920, day.year));
    final last = DateTime(math.max(DateTime.now().year + 10, day.year + 5), 12, 31);
    return showAppDatePicker(
      context: context,
      initialDate: day.isBefore(first) ? first : day.isAfter(last) ? last : day,
      firstDate: first,
      lastDate: last,
    );
  }

  // 새 경로 정보 입력 다이얼로그 (출발지/도착지 선택 후 호출됨)
  void _showAddLegDetailsDialog({
    required LatLng originLatLng,
    required LatLng destinationLatLng,
  }) {
    int calculateNextSequenceNumber(String? selectedDate) {
      if (selectedDate == null) return 1;
      int maxSequence = 0;
      for (final leg in _currentTripLegs) {
        if (leg.date == selectedDate) {
          maxSequence = math.max(maxSequence, leg.sequence);
        }
      }
      return maxSequence + 1;
    }

    showDialog<void>(
      context: context,
      builder: (_) => _AddLegDialog(
        transportLineStyles: _transportLineStyles,
        transportColors: _transportColors,
        pickDate: _pickLegDate,
        entries: widget.entries,
        defaultEntryId: _primaryEntryId,
        onCancel: () {
          if (mounted) {
            setState(() {
              _isAddingNewLeg = false;
              _newLegOriginLatLng = null;
              _newLegDestinationLatLng = null;
            });
          }
        },
        onAdd: ({
          required String transportType,
          required String originName,
          required String destinationName,
          String? identifier,
          required String dateStr,
          required String durationStr,
          required Color selectedColor,
          required String selectedLineStyle,
          String? chosenEntryId,
        }) async {
          setState(() {
            final autoSequence = calculateNextSequenceNumber(dateStr);
            final newLeg = EditableTripLeg(
              key: UniqueKey(),
              originPoint: originLatLng,
              destinationPoint: destinationLatLng,
              transportType: transportType,
              sequence: autoSequence,
              transportIdentifier: identifier,
              originCityName: originName,
              destinationCityName: destinationName,
              date: dateStr,
              duration: durationStr,
              customColor: selectedColor,
              colorPicked: true,
              lineStyle: selectedLineStyle,
              stylePicked: selectedLineStyle != _getInitialLineStyle(transportType),
              entryId: chosenEntryId ?? _primaryEntryId,
            );
            _currentTripLegs.add(newLeg);
            _createAnimationControllers();
            _isAddingNewLeg = false;
            _newLegOriginLatLng = null;
            _newLegDestinationLatLng = null;
            _isTransportDataProcessed = false;
          });
          await _persistMapEdits();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('New route added!'))),
          );
        },
      ),
    );
  }

  // 경로 수정 다이얼로그
  void _showEditLegDialog(EditableTripLeg legToEdit) {
    showDialog<void>(
      context: context,
      builder: (_) => _EditLegDialog(
        legToEdit: legToEdit,
        pickDate: _pickLegDate,
        onCancel: () {
          if (mounted) {
            setState(() => _selectedLegKeys.clear());
          }
        },
        onSave: ({
          required String transportType,
          required String? originCityName,
          required String? destinationCityName,
          required bool originUnchanged,
          required bool destinationUnchanged,
          required String? identifier,
          required String? dateStr,
          required String durationStr,
          required Color selectedColor,
          required String selectedLineStyle,
        }) async {
          var nextOriginPoint = legToEdit.originPoint;
          var nextDestPoint = legToEdit.destinationPoint;
          Airport? nextOriginAirport = originUnchanged ? legToEdit.originAirport : null;
          Airport? nextDestAirport = destinationUnchanged ? legToEdit.destinationAirport : null;
          final airportProvider = Provider.of<AirportProvider>(context, listen: false);
          if (!originUnchanged && originCityName != null) {
            if (_isAirportCode(originCityName)) {
              nextOriginAirport = airportProvider.allAirports.firstWhereOrNull(
                (a) => a.iataCode.toUpperCase() == originCityName.toUpperCase(),
              );
            }
            if (nextOriginAirport != null) {
              nextOriginPoint = LatLng(nextOriginAirport.latitude, nextOriginAirport.longitude);
            } else if (await _resolveLocationToCity(originCityName) case final c?) {
              nextOriginPoint = LatLng(c.latitude, c.longitude);
            }
          }
          if (!destinationUnchanged && destinationCityName != null) {
            if (_isAirportCode(destinationCityName)) {
              nextDestAirport = airportProvider.allAirports.firstWhereOrNull(
                (a) => a.iataCode.toUpperCase() == destinationCityName.toUpperCase(),
              );
            }
            if (nextDestAirport != null) {
              nextDestPoint = LatLng(nextDestAirport.latitude, nextDestAirport.longitude);
            } else if (await _resolveLocationToCity(destinationCityName) case final c?) {
              nextDestPoint = LatLng(c.latitude, c.longitude);
            }
          }
          if (!mounted) return;
          setState(() {
            final int index = _currentTripLegs.indexOf(legToEdit);
            if (index != -1) {
              _currentTripLegs[index] = EditableTripLeg(
                key: legToEdit.key,
                originPoint: nextOriginPoint,
                destinationPoint: nextDestPoint,
                companyName: legToEdit.companyName,
                originAirport: nextOriginAirport,
                destinationAirport: nextDestAirport,
                sequence: legToEdit.sequence,
                departureTime: legToEdit.departureTime,
                arrivalTime: legToEdit.arrivalTime,
                colorPicked: legToEdit.colorPicked || selectedColor != legToEdit.customColor,
                transportType: transportType,
                transportIdentifier: identifier,
                originCityName: originCityName,
                destinationCityName: destinationCityName,
                date: dateStr,
                duration: durationStr,
                customColor: selectedColor,
                lineStyle: selectedLineStyle,
                stylePicked: legToEdit.stylePicked || selectedLineStyle != legToEdit.lineStyle,
                entryId: legToEdit.entryId ?? _primaryEntryId,
              );
              _createAnimationControllers();
              _selectedLegKeys.clear();
              _isTransportDataProcessed = false;
            }
          });
          await _persistMapEdits();
        },
      ),
    );
  }


  // Helper for generating wavy/curvy paths

  // Helper for generating spring-like paths

  // Helper for generating zigzag paths (unused for car now, but kept for reference)
  List<LatLng> _generateZigzagPath(LatLng p1, LatLng p2, double amplitude, double frequency, int numSegments) {
    final List<LatLng> points = [];
    final double dx = p2.longitude - p1.longitude;
    final double dy = p2.latitude - p1.latitude;
    final double length = sqrt(dx * dx + dy * dy);

    if (length < 0.000001) {
      return [p1, p2];
    }

    final double perpDx = -dy / length;
    final double perpDy = dx / length;

    for (int i = 0; i <= numSegments; i++) {
      double t = i / numSegments;
      double lat = p1.latitude + t * (p2.latitude - p1.latitude);
      double lng = p1.longitude + t * (p2.longitude - p1.longitude);

      // Simple sawtooth wave for zigzag
      // Triangle wave from -1 to 1, scaled by amplitude
      double zigzagFactor;
      double localT = t * frequency;
      double fractionalPart = localT - localT.floor(); // 0.0 to 1.0 within each cycle

      if (fractionalPart < 0.5) {
        zigzagFactor = 2 * fractionalPart; // Rises from 0 to 1
      } else {
        zigzagFactor = 2 * (1 - fractionalPart); // Falls from 1 to 0
      }
      zigzagFactor = zigzagFactor * 2 - 1; // Scale to -1 to 1

      double offsetAmount = amplitude * zigzagFactor;

      final double zigzagLat = lat + offsetAmount * perpDy;
      final double zigzagLng = lng + offsetAmount * perpDx;

      points.add(LatLng(zigzagLat, zigzagLng));
    }
    return points;
  }
// Transportation Panel에서 선택된 교통편이 지도의 경로와 매칭되는지 확인
  bool _isLegSelectedInTransportPanel(EditableTripLeg leg) => _selectedTransportId == leg.key;
  // 왕복 경로인지 확인하는 함수
  bool _isRoundTrip(EditableTripLeg leg1, EditableTripLeg leg2) {
    return leg1.originPoint.latitude == leg2.destinationPoint.latitude &&
        leg1.originPoint.longitude == leg2.destinationPoint.longitude &&
        leg1.destinationPoint.latitude == leg2.originPoint.latitude &&
        leg1.destinationPoint.longitude == leg2.originPoint.longitude;
  }

// 왕복 경로용 오프셋된 좌표 생성 함수
  List<LatLng> _getOffsetPoints(LatLng origin, LatLng destination, double offsetDistance) {
    // 두 점 사이의 중점 계산
    final midLat = (origin.latitude + destination.latitude) / 2;
    final midLng = (origin.longitude + destination.longitude) / 2;

    // 수직 방향으로 오프셋 계산 (위도 기준)
    final latOffset = offsetDistance * 0.15; // 0.01에서 0.5로 크게 증가

    return [
      LatLng(origin.latitude + latOffset, origin.longitude),
      LatLng(destination.latitude + latOffset, destination.longitude)
    ];
  }

  static const _pinIcons = {
    'D': Icons.flight_takeoff_rounded,
    'A': Icons.flight_land_rounded,
    'H': Icons.home_rounded,
    'T': Icons.connecting_airports_rounded,
  };

  static IconData _legIcon(String type) => switch (type) {
    'flight' => Icons.flight_rounded,
    'train' => Icons.train_rounded,
    'bus' => Icons.directions_bus_rounded,
    'ferry' => Icons.directions_boat_rounded,
    _ => Icons.directions_car_rounded,
  };

  /// Nights at a place: what was typed on this map, else what the dates say.
  int _nightsAt(_MarkerData data) {
    if (int.tryParse(data.duration) case final n? when n > 0) return n;
    var nights = 0;
    for (final detail in _activeMatchedCities) {
      if ((detail['city'] as City).name != data.cityDisplayName) continue;
      final from = DateTime.tryParse('${detail['arrivalDate']}'), to = DateTime.tryParse('${detail['departureDate']}');
      if (from != null && to != null && to.isAfter(from)) nights += (to.difference(from).inHours / 24).round();
    }
    return nights;
  }

  List<EditableTripLeg> _legsInOrder() {
    final order = {for (final (i, leg) in _currentTripLegs.indexed) leg: i};
    return [..._currentTripLegs]..sort((a, b) {
      final day = (a.date ?? '9999').compareTo(b.date ?? '9999');
      if (day != 0) return day;
      return a.sequence != b.sequence ? a.sequence.compareTo(b.sequence) : order[a]!.compareTo(order[b]!);
    });
  }

  Widget _buildPins(bool legsReady) {
    final legs = _showTransportation && legsReady ? _legsInOrder() : const <EditableTripLeg>[];
    final playing = _isAnimationPlaying || _pausedController != null;
    // 날짜변경선을 넘는 여행도 한 덩어리로 보이게 한다.
    final points = gatherPoints([for (final marker in _currentLocationMarkers) marker.point]);
    final staying = {
      for (final stay in _cityStays)
        if (_legAnimationControllers[stay.key]?.isAnimating ?? false) stay.point,
    };
    final media = MediaQuery.paddingOf(context);
    final turns = _turns();
    return TripPins(
      playing: playing,
      scale: _markerIconSize,
      nameScale: _markerNameSize,
      pictures: _showCitiesAirportsIcons,
      names: _showCitiesAirportsNames,
      safe: EdgeInsets.fromLTRB(0, media.top + 60, 0, media.bottom + 104),
      routes: [
        if (_showTransportation && legsReady) ..._links(legs),
        for (final (i, leg) in legs.indexed)
          () {
            final ends = unwrapRoute([leg.originPoint, leg.destinationPoint]);
            final running = _legAnimationControllers[leg.key];
            return PinRoute(
              from: ends[0],
              to: ends[1],
              icon: _legIcon(leg.transportType),
              style: leg.lineStyle,
              own: leg.stylePicked,
              width: _transportationWidth,
              selected: _selectedLegKeys.contains(leg.key) || _isLegSelectedInTransportPanel(leg),
              // While the trip plays, each leg fills as it is travelled.
              progress: playing && running != null ? running.value : 1,
              track: true,
              color: leg.colorPicked ? leg.customColor : null,
              fromName: leg.originAirport?.iataCode ?? _shortName(leg.originCityName),
              toName: leg.destinationAirport?.iataCode ?? _shortName(leg.destinationCityName),
              start: i / legs.length,
              end: (i + 1) / legs.length,
            );
          }(),
      ],
      spots: [
        for (final (i, marker) in _currentLocationMarkers.indexed)
          if (marker.key case ValueKey<_MarkerData>(value: final data))
            () {
              final nights = _nightsAt(data);
              return PinSpot(
                id: data,
                point: points[i],
                name: data.cityDisplayName,
                note: nights > 0 ? tripCount(nights, '1 night', '{0} nights') : null,
                weight: nights,
                turn: turns[marker.point],
                icon: _pinIcons[data.markerChar],
                images: data.markerChar != null
                    ? const []
                    : () {
                        final stop = TripStop(name: data.cityDisplayName, iso: data.countryIsoA2, point: marker.point);
                        return [...TripArt.pin(stop, widget.notes[data.cityDisplayName]), ...TripArt.sights(stop)];
                      }(),
                flag: data.markerChar == null ? data.countryIsoA2 : null,
                color: data.markerColor,
                selected: _selectedMarkerKeys.contains(marker.key) || staying.contains(marker.point),
                onLongPress: _isEditMode
                    ? () => setState(() {
                        if (!_selectedMarkerKeys.remove(marker.key)) _selectedMarkerKeys.add(marker.key!);
                      })
                    : null,
              );
            }(),
      ],
    );
  }

  /// Which cities of the trip a place was, by the dates: "1", or "1·4".
  Map<LatLng, String> _turns() {
    final onMap = {
      for (final marker in _currentLocationMarkers)
        if (marker.key case ValueKey<_MarkerData>(value: final data) when data.markerChar == null) marker.point,
    };
    final stays = [
      for (final (i, detail) in _activeMatchedCities.indexed)
        if (detail['city'] case final City city when onMap.contains(LatLng(city.latitude, city.longitude)))
          (LatLng(city.latitude, city.longitude), DateTime.tryParse('${detail['arrivalDate']}'), i),
    ];
    if (stays.every((s) => s.$2 != null)) {
      stays.sort((a, b) => a.$2!.compareTo(b.$2!) == 0 ? a.$3.compareTo(b.$3) : a.$2!.compareTo(b.$2!));
    }
    final turns = <LatLng, String>{};
    for (final (i, stay) in stays.indexed) {
      turns.update(stay.$1, (t) => '$t·${i + 1}', ifAbsent: () => '${i + 1}');
    }
    // Places put on the map by hand come after.
    var next = stays.length;
    for (final p in onMap) {
      turns.putIfAbsent(p, () => '${++next}');
    }
    return turns;
  }

  static String? _shortName(String? name) => name == null || name.isEmpty ? null : placeName(name);

  /// Faint lines between places that follow each other without a known ride.
  Iterable<PinRoute> _links(List<EditableTripLeg> legs) sync* {
    final onMap = {
      for (final marker in _currentLocationMarkers)
        if (marker.key case ValueKey<_MarkerData>(value: final data) when data.markerChar == null) marker.point,
    };
    final stays = [
      for (final detail in _activeMatchedCities)
        if (detail['city'] case final City city when onMap.contains(LatLng(city.latitude, city.longitude)))
          (LatLng(city.latitude, city.longitude), DateTime.tryParse('${detail['arrivalDate']}')),
    ];
    if (stays.every((s) => s.$2 != null)) stays.sort((a, b) => a.$2!.compareTo(b.$2!));
    // An airport lies outside its city.
    bool near(LatLng a, LatLng b) => (a.latitude - b.latitude).abs() < .7 && (a.longitude - b.longitude).abs() < .9;
    for (var i = 0; i + 1 < stays.length; i++) {
      final ends = unwrapRoute([stays[i].$1, stays[i + 1].$1]);
      if (ends[0] == ends[1]) continue;
      if (legs.any((l) => near(l.originPoint, stays[i].$1) && near(l.destinationPoint, stays[i + 1].$1))) continue;
      yield PinRoute(from: ends[0], to: ends[1], style: 'link', width: _transportationWidth);
    }
  }

  /// In edit mode a long press picks the leg under the finger.
  void _pickLeg(Offset? at) {
    if (at == null) return;
    final camera = _mapController.camera;
    EditableTripLeg? nearest;
    var best = 26.0;
    for (final leg in _currentTripLegs) {
      final ends = unwrapRoute([leg.originPoint, leg.destinationPoint]);
      for (final copy in worldCopies(ends)) {
        final [a, b] = [
          for (final p in ends) onScreen(camera, LatLng(p.latitude, p.longitude + copy)),
        ];
        for (final metric in routePath(a, b, own: leg.stylePicked).computeMetrics()) {
          for (var i = 0; i <= 80; i++) {
            final away = (metric.getTangentForOffset(metric.length * i / 80)!.position - at).distance;
            if (away < best) {
              best = away;
              nearest = leg;
            }
          }
        }
      }
    }
    if (nearest case final leg?) {
      setState(() {
        if (!_selectedLegKeys.remove(leg.key)) _selectedLegKeys.add(leg.key);
      });
    }
  }

  // _buildTopStatsPanel 및 _buildBottomInfoPanel은 사용자 요청에 따라 제거되었습니다.
  Widget _buildTopStatsPanel(List<TripLeg> tripLegs, Set<String> stayCityNames) {
    return const SizedBox.shrink();
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return const SizedBox.shrink();
  }

  Widget _buildBottomInfoPanel(List<TripLeg> tripLegs) {
    return const SizedBox.shrink();
  }



  // 기존 _buildPathLines 대신 _buildAnimatedRouteLayers가 경로를 그림
  // List<Polyline> _buildPathLines(List<TripLeg> tripLegs) { return []; }


  // _buildTransportInfoMarkers 및 _buildDirectionalTransportMarkers는 사용자 요청에 따라 제거되었습니다.
  List<Marker> _buildTransportInfoMarkers(List<TripLeg> tripLegs) {
    return [];
  }

  List<Marker> _buildDirectionalTransportMarkers(List<TripLeg> tripLegs) {
    return [];
  }


  double _getRotationAngle(String transportType, double baseAngle) {
    // For flights, make them point along the curve or generally upwards
    if (transportType == 'flight') {
      return -pi / 2; // Pointing upwards (adjust as needed)
    }
    // For other transport types, rotate based on direction of travel
    return baseAngle;
  }


  IconData _getTransportIcon(String transportType, String? transportIdentifier) {
    switch (transportType) {
      case 'flight':
        return Icons.airplanemode_active;
      case 'train':
        return Icons.train;
      case 'bus':
        return Icons.directions_bus;
      case 'ferry':
        return Icons.directions_boat;
      case 'car':
        return Icons.directions_car;
      default:
        return Icons.help;
    }
  }



  Widget _buildTransportInfoTextContent(TripLeg leg) {
    String info = '';
    if (leg.transportType == 'flight' && leg.transportIdentifier != null) {
      info = leg.transportIdentifier!;
    } else if (leg.companyName != null) {
      info = leg.companyName!;
    } else {
      info = leg.transportType;
    }
    return Text(
      tr(info),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
      textAlign: TextAlign.center,
      overflow: TextOverflow.ellipsis,
    );
  }

  void _fitBounds(List<Marker> markers) {
    if (markers.isEmpty) return;
    if (TripMapStyle.chosen.value.globe && !_isEditMode) {
      setState(() => _globeFits++);
      return;
    }

    final to = CameraFit.coordinates(
      coordinates: centredPoints([
        for (final p in gatherPoints([for (final marker in markers) marker.point])) ...[
          LatLng(max(p.latitude - 1, -85), p.longitude - 1),
          LatLng(min(p.latitude + 1, 85), p.longitude + 1),
        ],
      ]),
      padding: const EdgeInsets.fromLTRB(44, 150, 44, 180),
    ).fit(_mapController.camera);
    _mapController.move(LatLng(to.center.latitude, wrapLongitude(to.center.longitude)), to.zoom);
  }


  List<LatLng> _getBezierCurvePoints(LatLng p0, LatLng p1, LatLng p2, int numPoints) {
    final List<LatLng> points = [];
    for (int i = 0; i <= numPoints; i++) {
      double t = i / numPoints;
      double u = 1 - t;
      double tt = t * t;
      double uu = u * u;

      double x = uu * p0.longitude + 2 * u * t * p1.longitude + tt * p2.longitude;
      double y = uu * p0.latitude + 2 * u * t * p1.latitude + tt * p2.latitude;
      points.add(LatLng(y, x));
    }
    return points;
  }

  String? _getCityNameFromLatLng(LatLng point) {
    return null; // 더 이상 사용되지 않음
  }

  String _getShortLocationName(LatLng point) {
    final airportProvider = Provider.of<AirportProvider>(context, listen: false);
    try {
      final foundAirport = airportProvider.allAirports.firstWhere(
            (a) => (a.latitude - point.latitude).abs() < 0.1 && (a.longitude - point.longitude).abs() < 0.1,
      );
      return foundAirport.iataCode;
    } catch (e) {
      return '${point.latitude.toStringAsFixed(1)},${point.longitude.toStringAsFixed(1)}';
    }
  }

  String _formatDurationDays(String? duration) {
    if (duration == null || duration.isEmpty || duration.toLowerCase() == 'unknown') {
      return '0';
    }
    final match = RegExp(r'(\d+)\s*days?').firstMatch(duration.toLowerCase());
    if (match != null) {
      return match.group(1)!;
    }
    final int? days = int.tryParse(duration.trim());
    if (days != null) {
      return days.toString();
    }
    return '0';
  }

  String _formatDuration(String? duration) {
    if (duration == null || duration.isEmpty || duration.toLowerCase() == 'unknown') {
      return 'Unknown';
    }

    final minutes = int.tryParse(duration) ?? readLength(duration);
    if (minutes == null) return duration;
    final days = minutes ~/ 1440, hours = minutes % 1440 ~/ 60, rest = minutes % 60;
    return [
      if (days > 0) '$days${tr('d')}',
      if (hours > 0) '$hours${tr('h')}',
      if (rest > 0) '$rest${tr('min')}',
    ].join(' ');
  }

  String _calculateApproximateDuration(String? departureTime, String? arrivalTime) {
    if (departureTime == null || arrivalTime == null || departureTime == 'Unknown' || arrivalTime == 'Unknown') {
      return 'Unknown';
    }

    try {
      final depParts = departureTime.split(':').map(int.parse).toList();
      final arrParts = arrivalTime.split(':').map(int.parse).toList();

      final depHour = depParts[0];
      final depMinute = depParts[1];
      final arrHour = arrParts[0];
      final arrMinute = arrParts[1];

      int durationMinutes = (arrHour * 60 + arrMinute) - (depHour * 60 + depMinute);

      if (durationMinutes < 0) {
        durationMinutes += 24 * 60;
      }

      if (durationMinutes == 0) return '0m';

      final hours = durationMinutes ~/ 60;
      final minutes = durationMinutes % 60;

      String result = '';
      if (hours > 0) result += '${hours}h';
      if (minutes > 0) result += '${minutes}m';

      return result.isEmpty ? 'Unknown' : result;
    } catch (e) {
      developer.log('Error calculating approximate duration: $e', name: 'TripMapScreen._calculateApproximateDuration');
      return 'Unknown';
    }
  } // ← _calculateApproximateDuration 함수 끝

// 이동시간을 초 단위로 변환하는 함수 (새로 추가)
  int _parseDurationToSeconds(String? duration) {
    if (duration == null) return 3600; // 기본값: 1시간
    // 숫자만 있으면 분 단위
    final minutes = int.tryParse(duration) ?? readLength(duration) ?? 0;
    return minutes > 0 ? minutes * 60 : 3600;
  }

  /// 1시간당 2초, 최소 1초. 속도 버튼의 배율을 반영한다.
  Duration _playTime(TripLeg leg) => Duration(
      milliseconds: max(1000, ((_parseDurationToSeconds(leg.duration) / 3600) * 2000 / _animationSpeedMultiplier / TripPlayback.speed.value).round())
  );

// 경로별 애니메이션 컨트롤러 생성 (새로 추가)
  // 경로별 애니메이션 컨트롤러 생성
  // ## 1. 이 메서드 전체를 복사해서 기존 코드를 덮어쓰세요. ##

  void _createAnimationControllers() {
    // 기존 컨트롤러들 정리
    for (var controller in _legAnimationControllers.values) {
      controller.dispose();
    }
    _legAnimationControllers.clear();
    _legAnimations.clear();
    _pausedController = null;
    _isAnimationPlaying = false;

    // 날짜순으로 정렬
    final sortedLegs = _legsInOrder();

    // 첫 번째 경로의 날짜로 현재 시간 초기화
    if (sortedLegs.isNotEmpty && sortedLegs.first.date != null) {
      _currentTripTime = DateTime.tryParse(sortedLegs.first.date!);
    }

    // 각 경로별로 애니메이션 컨트롤러 생성
    for (int i = 0; i < sortedLegs.length; i++) {
      final leg = sortedLegs[i];

      final animationDuration = _playTime(leg);
      // 애니메이션 컨트롤러 생성
      final controller = AnimationController(
        duration: animationDuration,
        vsync: this,
      );

      // 애니메이션 값 생성 (0.0에서 1.0까지)
      final animation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: controller,
        curve: Curves.linear, // 일정한 속도로 이동
      ));

      // 애니메이션 완료 시 다음 애니메이션 시작
      controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() {
            // 다음 애니메이션이 있으면 시작
            if (i + 1 < sortedLegs.length) {
              final nextLeg = sortedLegs[i + 1];
              final nextController = _legAnimationControllers[nextLeg.key];
              if (nextController != null) {
                nextController.forward();
              }
            } else {
              // 모든 애니메이션 완료
              _isAnimationPlaying = false;
            }
          });
        }
      });

      _legAnimationControllers[leg.key] = controller;
      _legAnimations[leg.key] = animation;
    }

    // 도시 체류 애니메이션 컨트롤러 생성
    for (final stay in _cityStays) {
      final animationDuration = Duration(
        milliseconds: max(
          500,
          (stay.durationDays * 2000 / _animationSpeedMultiplier / TripPlayback.speed.value).round(),
        ),
      );

      final controller = AnimationController(
        duration: animationDuration,
        vsync: this,
      );

      final animation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: controller,
        curve: Curves.linear,
      ));

      animation.addListener(() {
        if (mounted && controller.isAnimating) {
          try {
            final stayStartDate = DateTime.parse(stay.arrivalDate);
            final totalStaySeconds = stay.durationDays * 24 * 3600;
            final elapsedSeconds = (totalStaySeconds * animation.value).toInt();

            setState(() {
              _currentTripTime = stayStartDate.add(Duration(seconds: elapsedSeconds));
            });
          } catch (e) {
            developer.log('Error updating stay time: $e', name: 'TripMapScreen');
          }
        }
      });

      _legAnimationControllers[stay.key] = controller;
      _legAnimations[stay.key] = animation;
    }

    // 각 애니메이션에 리스너 추가 (실시간 업데이트)
    for (int i = 0; i < sortedLegs.length; i++) {
      final leg = sortedLegs[i];
      final animation = _legAnimations[leg.key];
      if (animation != null) {
        animation.addListener(() {
          if (mounted) {
            try {
              final controller = _legAnimationControllers[leg.key];
              if (controller == null || !controller.isAnimating) return;

              if (DateTime.tryParse(leg.date ?? '') == null) {
                setState(() {}); // 날짜가 없어도 움직임은 보여 준다
                return;
              }

              // AI Summary에서 해당 leg의 출발 시간 찾기
              DateTime legStartDateTime;

              // Flight 정보에서 시간 찾기
              if (leg.transportType == 'flight') {
                final flightDetail = _activeSummary.flights
                    .expand((log) => log.flights)
                    .firstWhereOrNull((f) =>
                f.origin == leg.originCityName &&
                    f.destination == leg.destinationCityName &&
                    f.flightDate == leg.date);

                if (flightDetail != null && flightDetail.departureTime != null && flightDetail.departureTime != 'Unknown') {
                  // "HH:mm" 형식의 시간을 파싱
                  final timeParts = flightDetail.departureTime!.split(':');
                  if (timeParts.length == 2) {
                    final hour = int.tryParse(timeParts[0]) ?? 0;
                    final minute = int.tryParse(timeParts[1]) ?? 0;
                    legStartDateTime = DateTime.parse(leg.date!).add(Duration(hours: hour, minutes: minute));
                  } else {
                    legStartDateTime = DateTime.parse(leg.date!);
                  }
                } else {
                  legStartDateTime = DateTime.parse(leg.date!);
                }
              } else {
                // 다른 교통수단은 날짜만 사용 (시간 정보 없음)
                legStartDateTime = DateTime.parse(leg.date!);
              }

              // leg의 총 소요 시간 (초 단위)
              final totalLegDurationInSeconds = _parseDurationToSeconds(leg.duration);

              // 애니메이션 진행률에 따른 경과 시간 (초 단위)
              final elapsedSeconds = (totalLegDurationInSeconds * animation.value).toInt();

              setState(() {
                // 시작 시간에 경과 시간을 더해 현재 시간 업데이트
                _currentTripTime = legStartDateTime.add(Duration(seconds: elapsedSeconds));
              });
            } catch (e) {
              developer.log('Error updating trip time: $e', name: 'TripMapScreen._createAnimationControllers');
              if (_currentTripTime == null && leg.date != null) {
                setState(() {
                  _currentTripTime = DateTime.tryParse(leg.date!);
                });
              }
            }
          }
        });
      }
    }
  }
  // 애니메이션 마커들 생성

  Widget _buildTransportStylePanel() {
    if (!_isStylePanelExpanded) {
      return Positioned(
        left: 16,
        bottom: MediaQuery.paddingOf(context).bottom + 104,
        child: Material(
          color: Colors.white,
          elevation: 6,
          shadowColor: Colors.black38,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: () => setState(() => _isStylePanelExpanded = true),
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.palette_outlined, color: tripInk, size: 19),
                  const SizedBox(width: 8),
                  Text(
                    tr('Transport Styles'),
                    style: TripText.button.copyWith(fontSize: 13.5, color: tripInk),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.expand_less_rounded, color: tripInk, size: 18),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Positioned(
      left: 16,
      bottom: MediaQuery.paddingOf(context).bottom + 104,
      child: Container(
        width: 230,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => setState(() => _isStylePanelExpanded = false),
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Transport Styles'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: tripInk,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded, color: tripInk, size: 20),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ..._transportLineStyles.entries.map((entry) {
              return _buildTransportStyleItem(entry.key, entry.value);
            }),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(tr('Width:'), style: TripText.label),
                Expanded(
                  child: Slider(
                    activeColor: tripInk,
                    value: _transportationWidth,
                    min: 0.5,
                    max: 3.0,
                    divisions: 25,
                    onChanged: (value) {
                      setState(() => _transportationWidth = value);
                    },
                    onChangeEnd: (_) => _saveTransportStyles(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  // 위치 패널 (국가/도시)
  // 위치 패널 (국가/도시)
  Widget _buildLocationPanel() {
    // 날짜별로 데이터 정리
    Map<String, List<Map<String, dynamic>>> groupedData = {};

    // 도시 정보에서 날짜 가져오기
    // 도시 정보에서 날짜 가져오기 (머무는 모든 날짜에 표시)
    for (final cityDetailMap in _activeMatchedCities) {
      final City city = cityDetailMap['city'] as City;
      final String? duration = cityDetailMap['duration'] as String?;
      final String? aiProvidedName = cityDetailMap['aiProvidedName'] as String?;
      final String? arrivalDate = cityDetailMap['arrivalDate'] as String?;
      final String? departureDate = cityDetailMap['departureDate'] as String?;

      // 도착일과 출발일이 모두 있으면 머무는 모든 날짜에 추가
      if (arrivalDate != null && arrivalDate != 'Unknown' &&
          departureDate != null && departureDate != 'Unknown') {
        try {
          final arrival = DateTime.parse(arrivalDate);
          final departure = DateTime.parse(departureDate);

          // 도착일부터 출발일까지 모든 날짜에 추가
          final int nights = daysBetween(arrival, departure);
          for (int i = 0; i <= nights; i++) {
            final currentDate = DateTime(arrival.year, arrival.month, arrival.day + i);
            final dateKey = currentDate.toIso8601String().split('T')[0]; // YYYY-MM-DD

            if (!groupedData.containsKey(dateKey)) {
              groupedData[dateKey] = [];
            }

            // 각 날짜에 해당 도시 정보 추가
            groupedData[dateKey]!.add({
              'type': 'city',
              'name': city.name,
              'duration': duration,
              'arrivalDate': arrivalDate,
              'departureDate': departureDate,
              'stayInfo': i == 0 ? 'Arrival' : (i == nights ? 'Departure' : 'Stay'),
              'point': LatLng(city.latitude, city.longitude),
            });
          }
        } catch (e) {
          // 날짜 파싱 실패 시 기존 방식으로 폴백
          String dateKey = arrivalDate;
          if (!groupedData.containsKey(dateKey)) {
            groupedData[dateKey] = [];
          }
          groupedData[dateKey]!.add({
            'type': 'city',
            'name': city.name,
            'duration': duration,
            'arrivalDate': arrivalDate,
            'departureDate': departureDate,
            'stayInfo': 'Stay',
            'point': LatLng(city.latitude, city.longitude),
          });
        }
      } else {
        // 날짜 정보가 불완전한 경우 기존 방식
        String dateKey = arrivalDate ?? 'Unknown Date';
        if (!groupedData.containsKey(dateKey)) {
          groupedData[dateKey] = [];
        }
        groupedData[dateKey]!.add({
          'type': 'city',
          'name': city.name,
          'duration': duration,
          'arrivalDate': arrivalDate,
          'departureDate': departureDate,
          'stayInfo': 'Stay',
          'point': LatLng(city.latitude, city.longitude),
        });
      }
    }
    // 날짜순으로 정렬
    var sortedEntries = groupedData.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));





    return _sheet(
      title: 'Locations',
      height: MediaQuery.sizeOf(context).height * .5,
      onClose: () => setState(() => _showLocationPanel = false),
      child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: sortedEntries.map((entry) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 날짜 헤더
                      Text(
                        _dayName(entry.key),
                        style: TripText.meta.copyWith(color: tripAccent, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      // 해당 날짜의 항목들
                      ...entry.value.map((item) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: tripPaper,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.location_city_rounded, color: tripInk, size: 21),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      placeName(item['name']),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TripText.title.copyWith(fontSize: 16),
                                    ),
                                    if (item['duration'] != null)
                                      Text(
                                        [tr(item['stayInfo'] as String), if (_isLength(item['duration'])) _formatDuration(item['duration'])].join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TripText.label,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      const SizedBox(height: 16),
                    ],
                  );
                }).toList(),
              ),
    );
  }

  // 이동수단 패널
  // 이동수단 패널
  // 이동수단 패널 (O버전 스타일)
  // 이동수단 패널 (O버전과 동일한 스타일)
  Widget _buildTransportationPanel() {
    //print('🔄 _buildTransportationPanel 호출됨');
    //print('📊 _isTransportDataProcessed: $_isTransportDataProcessed');
    //print('📦 _processedTransportData.isEmpty: ${_processedTransportData.isEmpty}');



    if (_isTransportDataProcessed && _processedTransportData.isNotEmpty) {
      final sortedTransportEntries = _processedTransportData.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));

      // 일단 빈 공간으로 둠 (나중에 처리)
    }



    // 날짜별로 이동수단 데이터 정리
    Map<String, List<Map<String, dynamic>>> groupedTransportData = {};


    void addItem(String? date, Map<String, dynamic> item) =>
        (groupedTransportData[date ?? 'Unknown Date'] ??= []).add(item);

    // 지도에 있는 경로: 추가·수정·삭제한 내용이 그대로 보인다
    for (final leg in _currentTripLegs) {
      addItem(leg.date, {
        'title': '${leg.originCityName ?? 'Custom Origin'} → ${leg.destinationCityName ?? 'Custom Destination'}',
        'company': leg.companyName,
        'identifier': leg.transportIdentifier ?? leg.companyName,
        'duration': leg.duration,
        'transportType': leg.transportType,
        'sequence': leg.sequence,
        'uniqueId': leg.key,
      });
    }
    // 위치를 찾지 못해 지도에 그리지 못한 이동수단
    for (final kind in const [TripItemKind.flight, TripItemKind.train, TripItemKind.bus, TripItemKind.ferry, TripItemKind.car]) {
      for (final (i, item) in tripItems(_activeSummary, kind).indexed) {
        final date = item.data[kind.dateKey] as String?;
        final origin = item.data['origin'] as String?, destination = item.data['destination'] as String?;
        if (_placedLegs.contains((kind.name, origin, destination, date))) continue;
        final company = item.data[kind.fields.firstWhere((f) => f.type == TripFieldType.airline || f.type == TripFieldType.text).key] as String?;
        addItem(date, {
          'title': '${origin ?? 'Unknown'} → ${destination ?? 'Unknown'}',
          'company': company,
          'identifier': item.data['flightNumber'] ?? company,
          'duration': item.data['duration'],
          'transportType': kind.name,
          'sequence': item.data['sequence'],
          'uniqueId': ValueKey('${kind.name}_$i'),
        });
      }
    }
    groupedTransportData.forEach((dateKey, items) {
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
      }
    });


    _cachedTransportData = groupedTransportData;
    groupedTransportData.forEach((dateKey, items) {
      items.sort((a, b) {
        final sequenceA = a['sequence'] as int? ?? 0;
        final sequenceB = b['sequence'] as int? ?? 0;
        return sequenceA.compareTo(sequenceB);
      });
    });

    var sortedTransportEntries = groupedTransportData.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    _processedTransportData = groupedTransportData;
    _isTransportDataProcessed = true;
    //print('💾 캐시에 데이터 저장 완료');
    return _sheet(
      title: 'Transportation',
      height: 236,
      onClose: () => setState(() => _showTransportPanel = false),
              child: sortedTransportEntries.isEmpty
                  ?  Center(
                child: Text(
                  tr('No transportation data available'),
                  style: TripText.meta,
                ),
              )
                  : ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                itemCount: sortedTransportEntries.length,
                itemBuilder: (context, dateIndex) {
                  final entry = sortedTransportEntries[dateIndex];

                  return Container(
                    margin: const EdgeInsets.only(right: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 날짜 헤더
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            _dayName(entry.key),
                            style: TripText.meta.copyWith(color: tripAccent, fontWeight: FontWeight.w600),
                          ),
                        ),
                        // 해당 날짜의 교통수단 카드들
                        Expanded(
                          child: Row(
                            children: entry.value.map((item) {
                              final index = entry.value.indexOf(item);
                              final bool isAnimating = _isTransportItemAnimating(item);
                              final double? animationProgress = _getTransportItemProgress(item);
                              return _buildTransportCard(item, index, isAnimating, animationProgress);
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
    );
  }

// 2단계: 개별 이동수단 카드 위젯 생성 (X버전 스타일)
  Widget _buildTransportCard(Map<String, dynamic> item, int index, bool isAnimating, double? animationProgress) {
    final Key? itemId = item['uniqueId'] as Key?;
    final isSelected = _selectedTransportId == itemId;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedTransportId = isSelected ? null : itemId;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? tripAccent.withValues(alpha: .10)
              : isAnimating
              ? tripAccent.withValues(alpha: .18)
              : tripPaper,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? tripAccent
                : isAnimating
                ? tripAccent
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_getTransportIcon(item['transportType'], null), size: 20, color: tripAccent),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    (item['title'] as String).split(' → ').map(placeName).join(' → '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TripText.title.copyWith(fontSize: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // 메인 식별자 (항공편 번호, 기차/버스 회사, 페리 이름)
            Text(
              tr(item['identifier'] ?? item['company'] ?? item['transportType']),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TripText.meta,
            ),
            // 이동 시간 정보
            // 이동 시간 정보
            if (_isLength(item['duration']))
              Text(
                tr(_formatDuration(item['duration'])),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TripText.label,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassMorphicCard({
    required String title,
    required String imagePath,
    required List<Color> gradient,
    required IconData icon,
    String? company,
    String? identifier,
    String? duration,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradient,
            ),
            boxShadow: [
              BoxShadow(
                color: gradient[0].withOpacity(0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
                spreadRadius: 2,
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.3),
                    Colors.black.withOpacity(0.8),
                  ],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    bottom: 16,
                    left: 16,
                    right: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: Icon(
                            icon,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr(title),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.5,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                offset: Offset(1, 1),
                                blurRadius: 3,
                              ),
                            ],
                          ),
                        ),
                        if (company != null || identifier != null)
                          Text(
                            tr('${company ?? ""}${identifier != null ? " $identifier" : ""}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        if (duration != null && duration != 'Unknown')
                          Text(
                            tr(duration),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white60,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

// 이동수단별 그라디언트 색상 (O버전과 동일)
  List<Color> _getTransportGradient(String transportType) {
    switch (transportType) {
      case 'flight':
        return [const Color(0xFF6B73FF), const Color(0xFF9B59B6)];
      case 'train':
        return [const Color(0xFF11998E), const Color(0xFF38EF7D)];
      case 'bus':
        return [const Color(0xFFFF9A8B), const Color(0xFFA8E6CF)];
      case 'ferry':
        return [const Color(0xFF48CAE4), const Color(0xFF0077B6)];
      case 'car':
        return [const Color(0xFF834D9B), const Color(0xFFD04ED6)];
      default:
        return [const Color(0xFF667EEA), const Color(0xFF764BA2)];
    }
  }

// 이동수단별 색상 반환 헬퍼 함수
  Color _getTransportColor(String transportType) {
    switch (transportType) {
      case 'flight':
        return Colors.blue;
      case 'train':
        return Colors.green;
      case 'bus':
        return Colors.orange;
      case 'ferry':
        return Colors.teal;
      case 'car':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

// 각 교통수단별 스타일 아이템
  Widget _buildTransportStyleItem(String transportType, String currentStyle) {
    // 교통수단 아이콘 매핑
    IconData getIcon() {
      switch (transportType) {
        case 'flight': return Icons.airplanemode_active;
        case 'train': return Icons.train;
        case 'bus': return Icons.directions_bus;
        case 'ferry': return Icons.directions_boat;
        case 'car': return Icons.directions_car;
        default: return Icons.help;
      }
    }

    // 선 스타일 한글명 매핑
    String getStyleName(String style) {
      switch (style) {
        case 'solid': return 'Solid';
        case 'dotted': return 'Dotted';
        case 'spring': return 'Spring';
        case 'wavy': return 'Wavy';
        case 'shadow': return 'Shadow';
        default: return 'Solid';
      }
    }

    final customTint = _transportColors[transportType];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(getIcon(), color: customTint != null ? Color(customTint) : tripInk, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr(transportType[0].toUpperCase() + transportType.substring(1)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TripText.meta,
            ),
          ),
          GestureDetector(
            onTap: () {
              _showStyleChangeDialog(transportType, currentStyle);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: tripPaper,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (customTint != null) ...[
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: Color(customTint), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    tr(getStyleName(currentStyle)),
                    style: TripText.label.copyWith(color: tripInk),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

// 스타일 변경 다이얼로그
  void _showStyleChangeDialog(String transportType, String currentStyle) {
    final Map<String, String> styleOptions = {
      'Solid': 'solid',
      'Dotted': 'dotted',
      'Spring': 'spring',
      'Wavy': 'wavy',
      'Shadow': 'shadow',
    };
    final List<(String, Color?)> colorOptions = [
      ('Default', null),
      ('Cyan', Colors.cyan),
      ('Orange', Colors.orange),
      ('Purple', Colors.purple),
      ('Green', Colors.green),
      ('Pink', Colors.pink),
      ('Amber', Colors.amber),
      ('Indigo', Colors.indigo),
      ('Teal', Colors.teal),
    ];
    String chosenStyle = currentStyle;
    int? chosenColorInt = _transportColors[transportType];

    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(tr('Change ${transportType.toUpperCase()} Line Style')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...styleOptions.entries.map((entry) {
                      return ListTile(
                        dense: true,
                        title: Text(tr(entry.key)),
                        leading: Radio<String>(
                          value: entry.value,
                          groupValue: chosenStyle,
                          onChanged: (String? value) {
                            if (value != null) {
                              setDialogState(() => chosenStyle = value);
                            }
                          },
                        ),
                        onTap: () => setDialogState(() => chosenStyle = entry.value),
                      );
                    }),
                    const SizedBox(height: 10),
                    Text(tr('Route Color'), style: TripText.label),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (name, color) in colorOptions)
                          InkWell(
                            onTap: () => setDialogState(() => chosenColorInt = color?.toARGB32()),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: (chosenColorInt == color?.toARGB32()) ? tripInk : tripPaper,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (color != null) ...[
                                    Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    tr(name),
                                    style: TripText.label.copyWith(
                                      color: (chosenColorInt == color?.toARGB32()) ? Colors.white : tripInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child: Text(tr('Cancel')),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
                TextButton(
                  child: Text(tr('Save')),
                  onPressed: () {
                    setState(() {
                      _transportLineStyles[transportType] = chosenStyle;
                      if (chosenColorInt == null) {
                        _transportColors.remove(transportType);
                      } else {
                        _transportColors[transportType] = chosenColorInt!;
                      }
                      for (int i = 0; i < _currentTripLegs.length; i++) {
                        final leg = _currentTripLegs[i];
                        if (leg.transportType == transportType) {
                          _currentTripLegs[i] = EditableTripLeg(
                            key: leg.key,
                            originPoint: leg.originPoint,
                            destinationPoint: leg.destinationPoint,
                            transportType: leg.transportType,
                            transportIdentifier: leg.transportIdentifier,
                            companyName: leg.companyName,
                            date: leg.date,
                            departureTime: leg.departureTime,
                            arrivalTime: leg.arrivalTime,
                            duration: leg.duration,
                            originAirport: leg.originAirport,
                            destinationAirport: leg.destinationAirport,
                            originCityName: leg.originCityName,
                            destinationCityName: leg.destinationCityName,
                            customColor: chosenColorInt != null ? Color(chosenColorInt!) : leg.customColor,
                            colorPicked: chosenColorInt != null ? true : leg.colorPicked,
                            stylePicked: false,
                            lineStyle: chosenStyle,
                            sequence: leg.sequence,
                            entryId: leg.entryId,
                          );
                        }
                      }
                    });
                    unawaited(_saveTransportStyles());
                    Navigator.of(dialogContext).pop();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // 애니메이션 속도 업데이트 함수
  void _updateAnimationSpeed() {
    if (!mounted) return;
    for (final leg in _currentTripLegs) {
      final controller = _legAnimationControllers[leg.key];
      if (controller == null) continue;
      controller.duration = _playTime(leg);
      // 움직이는 중이면 지금 위치에서 새 속도로 이어 간다.
      if (controller.isAnimating) controller.forward();
    }
    for (final stay in _cityStays) {
      final controller = _legAnimationControllers[stay.key];
      if (controller == null) continue;
      controller.duration = Duration(
        milliseconds: max(
          500,
          (stay.durationDays * 2000 / _animationSpeedMultiplier / TripPlayback.speed.value).round(),
        ),
      );
      if (controller.isAnimating) controller.forward();
    }
  }

  String? _findOwningEntryIdForCity(String cityName) {
    final entries = widget.entries;
    if (entries == null || entries.isEmpty) return widget.entryId;
    if (entries.length == 1) return entries.first.id;
    final lower = cityName.toLowerCase();
    for (final e in entries) {
      final s = e.summary;
      if (s == null) continue;
      for (final g in s.cities) {
        for (final c in g.cities) {
          final parsed = c.name.split('|').first.trim().toLowerCase();
          if (parsed == lower || c.name.toLowerCase() == lower) return e.id;
        }
      }
      if (s.mapMarkers.any((m) => (m['name'] as String?)?.toLowerCase() == lower)) {
        return e.id;
      }
    }
    return entries.first.id;
  }

  String? _findOwningEntryIdForLeg(String type, String? origin, String? dest, String? date) {
    final entries = widget.entries;
    if (entries == null || entries.isEmpty) return widget.entryId;
    if (entries.length == 1) return entries.first.id;
    final kind = switch (type) {
      'flight' => TripItemKind.flight,
      'train' => TripItemKind.train,
      'bus' => TripItemKind.bus,
      'ferry' => TripItemKind.ferry,
      _ => TripItemKind.car,
    };
    for (final e in entries) {
      final s = e.summary;
      if (s == null) continue;
      for (final item in tripItems(s, kind)) {
        if (item.data['origin'] == origin &&
            item.data['destination'] == dest &&
            (date == null || item.data[kind.dateKey] == date)) {
          return e.id;
        }
      }
    }
    return entries.first.id;
  }

  String? _countryIsoAt(LatLng point) {
    final countries = Provider.of<CountryProvider>(context, listen: false).allCountries;
    bool inRing(List<LatLng> ring, double lng, double lat) {
      var inside = false;
      for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
        final xi = ring[i].longitude, yi = ring[i].latitude;
        final xj = ring[j].longitude, yj = ring[j].latitude;
        if ((yi > lat) != (yj > lat) &&
            lng < (xj - xi) * (lat - yi) / (yj - yi) + xi) {
          inside = !inside;
        }
      }
      return inside;
    }

    final wrappedLng = wrapLongitude(point.longitude);
    for (final country in countries) {
      for (final poly in country.polygonsData) {
        if (poly.isEmpty || poly.first.length < 3) continue;
        if (inRing(poly.first, wrappedLng, point.latitude) &&
            !poly.skip(1).any((hole) => hole.length >= 3 && inRing(hole, wrappedLng, point.latitude))) {
          return country.isoA2.toUpperCase();
        }
      }
    }
    return null;
  }

  AiSummary _buildUpdatedSummaryForEntry({
    required AiSummary baseSummary,
    required List<_MarkerData> markers,
    required List<EditableTripLeg> legs,
    (String, String)? renamed,
  }) {
    final places = context.tripPlaces;
    final cityProvider = Provider.of<CityProvider>(context, listen: false);
    final cityMarkers = [for (final m in markers) if (m.markerChar == null) m];
    final homeMarker = markers.firstWhereOrNull((m) => m.markerChar == 'H');
    final depMarker = markers.firstWhereOrNull((m) => m.markerChar == 'D');
    final arrMarker = markers.firstWhereOrNull((m) => m.markerChar == 'A');
    final transitMarkers = [for (final m in markers) if (m.markerChar == 'T') m];

    final nextStartLocation = homeMarker?.cityDisplayName ?? depMarker?.cityDisplayName;
    final nextEndLocation = homeMarker?.cityDisplayName ?? arrMarker?.cityDisplayName;
    final nextTransitAirports = [for (final t in transitMarkers) t.cityDisplayName];

    final activeCityNames = {
      for (final m in cityMarkers) m.cityDisplayName.toLowerCase(),
    };
    final matchedExistingNames = <String>{};
    final nextCityGroups = <CitiesInCountry>[];

    for (final g in baseSummary.cities) {
      for (final c in g.cities) {
        var (parsedName, parsedIso, _) = places.stay(g.countryName, c.name);
        var groupName = g.countryName;
        if (renamed != null &&
            (parsedName.toLowerCase() == renamed.$1.toLowerCase() ||
                c.name.toLowerCase() == renamed.$1.toLowerCase())) {
          parsedName = renamed.$2;
          final foundCity = cityProvider.allCities.firstWhereOrNull(
                (city) => city.name.toLowerCase() == parsedName.toLowerCase(),
              ) ??
              TripPlaces.named(parsedName);
          if (foundCity != null) {
            parsedIso = foundCity.countryIsoA2.toUpperCase();
            final countryObj = places.country(parsedIso);
            groupName = '${countryObj?.name ?? foundCity.country}($parsedIso)';
          }
        }
        if (!activeCityNames.contains(parsedName.toLowerCase())) continue;
        matchedExistingNames.add(parsedName.toLowerCase());
        final marker = cityMarkers.firstWhereOrNull(
          (m) => m.cityDisplayName.toLowerCase() == parsedName.toLowerCase(),
        );
        var updatedCity = c.copyWith(name: parsedName);
        final typedDays = int.tryParse(marker?.duration ?? '') ?? 0;
        if (typedDays > 0) {
          final arr = DateTime.tryParse(c.arrivalDate);
          final nextDep = arr != null
              ? DateTime.utc(arr.year, arr.month, arr.day + typedDays).toIso8601String().split('T')[0]
              : c.departureDate;
          updatedCity = updatedCity.copyWith(
            departureDate: nextDep,
            duration: '${typedDays * 24} hours',
          );
        }
        if (nextCityGroups.isNotEmpty && nextCityGroups.last.countryName == groupName) {
          nextCityGroups.last.cities.add(updatedCity);
        } else {
          nextCityGroups.add(CitiesInCountry(countryName: groupName, cities: [updatedCity]));
        }
      }
    }

    for (final m in cityMarkers) {
      if (matchedExistingNames.contains(m.cityDisplayName.toLowerCase())) continue;
      final foundCity = cityProvider.allCities.firstWhereOrNull(
            (city) => city.name.toLowerCase() == m.cityDisplayName.toLowerCase(),
          ) ??
          TripPlaces.named(m.cityDisplayName);
      final iso = (foundCity?.countryIsoA2 ?? m.countryIsoA2 ?? _countryIsoAt(m.point))?.toUpperCase();
      final countryObj = places.country(iso);
      final groupName = countryObj != null
          ? '${countryObj.name}(${countryObj.isoA2.toUpperCase()})'
          : (iso != null && iso.isNotEmpty ? '($iso)' : 'Unknown');
      final days = int.tryParse(m.duration) ?? 0;
      final detail = CityVisitDetail(
        name: foundCity?.name ?? m.cityDisplayName,
        arrivalDate: 'Unknown',
        departureDate: 'Unknown',
        duration: days > 0 ? '${days * 24} hours' : 'Unknown',
      );
      if (nextCityGroups.isNotEmpty && nextCityGroups.last.countryName == groupName) {
        nextCityGroups.last.cities.add(detail);
      } else {
        nextCityGroups.add(CitiesInCountry(countryName: groupName, cities: [detail]));
      }
    }

    // Preserve unplaced transport items (those without map coordinates initially)
    final airlinesMap = <String, List<FlightDetail>>{};
    for (final al in baseSummary.flights) {
      for (final f in al.flights) {
        if (!_placedLegs.contains(('flight', f.origin, f.destination, f.flightDate))) {
          (airlinesMap[al.airlineName.isEmpty ? 'Unknown Airline' : al.airlineName] ??= []).add(f);
        }
      }
    }
    final nextTrains = <TrainLog>[
      for (final t in baseSummary.trains)
        if (!_placedLegs.contains(('train', t.origin, t.destination, t.date))) t,
    ];
    final nextBuses = <BusLog>[
      for (final b in baseSummary.buses)
        if (!_placedLegs.contains(('bus', b.origin, b.destination, b.date))) b,
    ];
    final nextFerries = <FerryLog>[
      for (final f in baseSummary.ferries)
        if (!_placedLegs.contains(('ferry', f.origin, f.destination, f.date))) f,
    ];
    final nextCars = <CarLog>[
      for (final c in baseSummary.cars)
        if (!_placedLegs.contains(('car', c.origin, c.destination, c.date))) c,
    ];

    for (final leg in legs) {
      final origin = leg.originCityName ?? leg.originAirport?.iataCode ?? 'Unknown';
      final dest = leg.destinationCityName ?? leg.destinationAirport?.iataCode ?? 'Unknown';
      switch (leg.transportType) {
        case 'flight':
          final airline = (leg.companyName != null && leg.companyName!.isNotEmpty)
              ? leg.companyName!
              : 'Unknown Airline';
          (airlinesMap[airline] ??= []).add(FlightDetail(
            flightNumber: leg.transportIdentifier ?? '',
            origin: origin,
            destination: dest,
            flightDate: leg.date,
            departureTime: leg.departureTime,
            arrivalTime: leg.arrivalTime,
            duration: leg.duration,
            sequence: leg.sequence,
          ));
        case 'train':
          nextTrains.add(TrainLog(
            trainCompany: leg.companyName,
            trainNumber: leg.transportIdentifier,
            origin: origin,
            destination: dest,
            date: leg.date,
            departureTime: leg.departureTime,
            arrivalTime: leg.arrivalTime,
            duration: leg.duration,
            sequence: leg.sequence,
          ));
        case 'bus':
          nextBuses.add(BusLog(
            busCompany: leg.companyName ?? leg.transportIdentifier,
            origin: origin,
            destination: dest,
            date: leg.date,
            departureTime: leg.departureTime,
            arrivalTime: leg.arrivalTime,
            duration: leg.duration,
            sequence: leg.sequence,
          ));
        case 'ferry':
          nextFerries.add(FerryLog(
            ferryName: leg.companyName ?? leg.transportIdentifier,
            origin: origin,
            destination: dest,
            date: leg.date,
            departureTime: leg.departureTime,
            arrivalTime: leg.arrivalTime,
            duration: leg.duration,
            sequence: leg.sequence,
          ));
        default:
          nextCars.add(CarLog(
            carType: leg.companyName ?? leg.transportIdentifier,
            origin: origin,
            destination: dest,
            date: leg.date,
            departureTime: leg.departureTime,
            arrivalTime: leg.arrivalTime,
            duration: leg.duration,
            sequence: leg.sequence,
          ));
      }
    }

    final nextAirports = [...baseSummary.airports];
    for (final code in nextTransitAirports) {
      if (_isAirportCode(code) &&
          !nextAirports.any((a) => a.iataCode.toUpperCase() == code.toUpperCase())) {
        nextAirports.add(AirportLog(iataCode: code.toUpperCase(), name: code.toUpperCase(), isTransit: true));
      }
    }

    final nextMapMarkers = <Map<String, dynamic>>[
      for (final m in markers)
        {
          'name': m.cityDisplayName,
          'lat': m.point.latitude,
          'lng': m.point.longitude,
          if (m.markerChar != null) 'markerChar': m.markerChar,
          'duration': m.duration,
          'color': m.markerColor.toARGB32(),
          if (m.countryIsoA2 != null) 'countryIsoA2': m.countryIsoA2,
          if (m.entryId != null) 'entryId': m.entryId,
        },
    ];
    final nextMapRoutes = <Map<String, dynamic>>[
      for (final leg in legs)
        {
          'transportType': leg.transportType,
          'origin': leg.originCityName,
          'destination': leg.destinationCityName,
          'date': leg.date,
          'sequence': leg.sequence,
          if (leg.transportIdentifier != null) 'identifier': leg.transportIdentifier,
          'originLat': leg.originPoint.latitude,
          'originLng': leg.originPoint.longitude,
          'destLat': leg.destinationPoint.latitude,
          'destLng': leg.destinationPoint.longitude,
          if (leg.colorPicked) 'color': leg.customColor.toARGB32(),
          'colorPicked': leg.colorPicked,
          if (leg.stylePicked) 'lineStyle': leg.lineStyle,
          'stylePicked': leg.stylePicked,
          if (leg.entryId != null) 'entryId': leg.entryId,
        },
    ];

    final rawNext = AiSummary(
      countries: baseSummary.countries,
      cities: nextCityGroups,
      airports: nextAirports,
      flights: [
        for (final e in airlinesMap.entries) AirlineLog(airlineName: e.key, flights: e.value),
      ],
      trains: nextTrains,
      buses: nextBuses,
      ferries: nextFerries,
      cars: nextCars,
      landmarks: baseSummary.landmarks,
      dayTrips: baseSummary.dayTrips,
      dayNotes: baseSummary.dayNotes,
      transitAirports: nextTransitAirports,
      startLocation: nextStartLocation,
      endLocation: nextEndLocation,
      mapMarkers: nextMapMarkers,
      mapRoutes: nextMapRoutes,
    );
    return followCities(baseSummary, rawNext, places);
  }

  List<Map<String, dynamic>> _matchedCitiesFromSummary(AiSummary summary, List<_MarkerData> markers) {
    final places = context.tripPlaces;
    final byName = {
      for (final m in markers)
        if (m.markerChar == null) m.cityDisplayName.toLowerCase(): m,
    };
    final out = <Map<String, dynamic>>[];
    for (final g in summary.cities) {
      for (final c in g.cities) {
        final (name, iso, found) = places.stay(g.countryName, c.name);
        City? city = found;
        final m = byName[name.toLowerCase()] ?? byName[c.name.toLowerCase()];
        if (city == null && m != null) {
          city = City(
            name: name,
            country: g.countryName,
            countryIsoA2: iso ?? m.countryIsoA2 ?? '',
            continent: '',
            population: 0,
            latitude: m.point.latitude,
            longitude: m.point.longitude,
          );
        }
        if (city != null) {
          out.add({
            'city': city,
            'duration': c.duration,
            'aiProvidedName': name,
            'arrivalDate': c.arrivalDate,
            'departureDate': c.departureDate,
            if (m?.entryId != null) 'entryId': m!.entryId,
          });
        }
      }
    }
    return out;
  }

  Future<void> _persistMapEdits({(String, String)? renamed}) async {
    if (!mounted) return;
    final allMarkers = [
      for (final m in _currentLocationMarkers)
        if (m.key case ValueKey<_MarkerData>(value: final data)) data,
    ];
    final allLegs = [..._currentTripLegs];
    final provider = Provider.of<TripLogProvider?>(context, listen: false);
    final places = context.tripPlaces;

    if (widget.entries != null && widget.entries!.length > 1) {
      final fallbackId = widget.entries!.first.id;
      final mergedCities = <Map<String, dynamic>>[];
      for (final entry in widget.entries!) {
        final current = provider?.entryById(entry.id) ?? entry;
        final base = current.summary ?? AiSummary();
        final entryMarkers = [
          for (final m in allMarkers)
            if ((m.entryId ?? fallbackId) == entry.id) m,
        ];
        final entryLegs = [
          for (final l in allLegs)
            if ((l.entryId ?? fallbackId) == entry.id) l,
        ];
        final nextSummary = _buildUpdatedSummaryForEntry(
          baseSummary: base,
          markers: entryMarkers,
          legs: entryLegs,
          renamed: renamed,
        );
        mergedCities.addAll(_matchedCitiesFromSummary(nextSummary, entryMarkers));
        if (provider != null) {
          await provider.updateEntrySummary(
            entry.id,
            nextSummary,
            renamed: renamed,
            flags: followFlags(current.flags, base, nextSummary, places),
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _activeSummary = _buildUpdatedSummaryForEntry(
          baseSummary: _activeSummary,
          markers: allMarkers,
          legs: allLegs,
          renamed: renamed,
        );
        _activeMatchedCities = mergedCities;
        _placedLegs = {
          for (final leg in allLegs)
            (leg.transportType, leg.originCityName, leg.destinationCityName, leg.date),
        };
        _loadCityStays();
      });
      return;
    }

    final targetId = _primaryEntryId;
    final currentEntry = (provider != null && targetId != null) ? provider.entryById(targetId) : null;
    final baseSummary = currentEntry?.summary ?? _activeSummary;
    final nextSummary = _buildUpdatedSummaryForEntry(
      baseSummary: baseSummary,
      markers: allMarkers,
      legs: allLegs,
      renamed: renamed,
    );
    if (mounted) {
      setState(() {
        _activeSummary = nextSummary;
        _activeMatchedCities = _matchedCitiesFromSummary(nextSummary, allMarkers);
        _placedLegs = {
          for (final leg in allLegs)
            (leg.transportType, leg.originCityName, leg.destinationCityName, leg.date),
        };
        _loadCityStays();
      });
    }
    if (provider != null && targetId != null) {
      await provider.updateEntrySummary(
        targetId,
        nextSummary,
        renamed: renamed,
        flags: currentEntry == null ? null : followFlags(currentEntry.flags, baseSummary, nextSummary, places),
      );
    }
  }

  void _startAnimation() {
    // 일시정지했으면 멈춘 곳에서 이어 간다.
    if (_pausedController case final paused?) {
      _pausedController = null;
      _isAnimationPlaying = true;
      paused.forward();
      return;
    }
    for (var controller in _legAnimationControllers.values) {
      controller.reset();
    }

    final firstLeg = _legsInOrder().firstOrNull;
    final firstController = firstLeg == null ? null : _legAnimationControllers[firstLeg.key];
    if (firstController != null) {
      firstController.forward();
      _isAnimationPlaying = true;
    }
  }
}





// ─── Dialog StatefulWidgets (dispose all TextEditingControllers safely) ────

Map<String, Color> _markerPalette() => {
  'Red': tripAccent,
  'Orange': Colors.orange[600]!,
  'Yellow': Colors.yellow[600]!,
  'Green': Colors.green[600]!,
  'Blue': Colors.blue[600]!,
  'Purple': Colors.purple[600]!,
  'Pink': Colors.pink[600]!,
  'Brown': Colors.brown[600]!,
  'Grey': Colors.grey[600]!,
  'Black': Colors.black,
};

const Map<String, Color> _routePalette = {
  'Cyan': Colors.cyan,
  'Orange': Colors.orange,
  'Purple': Colors.purple,
  'Green': Colors.green,
  'Pink': Colors.pink,
  'Amber': Colors.amber,
  'Indigo': Colors.indigo,
  'Teal': Colors.teal,
};

const Map<String, String> _lineStyleOptions = {
  'Solid': 'solid',
  'Dotted': 'dotted',
  'Spring': 'spring',
  'Wavy': 'wavy',
  'Shadow': 'shadow',
};

class _EditMarkerDialog extends StatefulWidget {
  const _EditMarkerDialog({
    required this.originalData,
    required this.onCancel,
    required this.onSave,
  });

  final _MarkerData originalData;
  final VoidCallback onCancel;
  final Future<void> Function(String name, String duration, Color color) onSave;

  @override
  State<_EditMarkerDialog> createState() => _EditMarkerDialogState();
}

class _EditMarkerDialogState extends State<_EditMarkerDialog> {
  late final String _shownName = placeName(widget.originalData.cityDisplayName);
  late final TextEditingController _nameController = TextEditingController(text: _shownName);
  late final TextEditingController _durationController =
      TextEditingController(text: widget.originalData.duration);
  late final Map<String, Color> _colors = _markerPalette();
  late Color _selectedColor = widget.originalData.markerColor;
  late String? _colorName = _colors.entries
      .firstWhereOrNull((e) => e.value.toARGB32() == _selectedColor.toARGB32())
      ?.key;

  @override
  void dispose() {
    _nameController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCity = widget.originalData.markerChar == null;
    return AlertDialog(
      title: Text(tr('Edit Location')),
      content: SingleChildScrollView(
        child: ListBody(
          children: [
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(labelText: tr('Location Name')),
            ),
            if (isCity)
              TextFormField(
                controller: _durationController,
                decoration: InputDecoration(labelText: tr('Duration (days)')),
                keyboardType: TextInputType.number,
              ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _colorName,
              decoration: InputDecoration(labelText: tr('Marker Color')),
              items: _colors.keys.map((colorName) {
                return DropdownMenuItem<String>(
                  value: colorName,
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(color: _colors[colorName], shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                      Flexible(child: Text(tr(colorName), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedColor = _colors[newValue]!;
                    _colorName = newValue;
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onCancel();
          },
          child: Text(tr('Cancel')),
        ),
        TextButton(
          onPressed: () {
            final typed = _nameController.text.trim();
            final newName = typed == _shownName
                ? widget.originalData.cityDisplayName
                : (typed.isEmpty ? widget.originalData.cityDisplayName : typed);
            final newDuration = isCity ? _durationController.text.trim() : '0';
            Navigator.of(context).pop();
            unawaited(widget.onSave(newName, newDuration.isEmpty ? '0' : newDuration, _selectedColor));
          },
          child: Text(tr('Save')),
        ),
      ],
    );
  }
}

class _AddMarkerDialog extends StatefulWidget {
  const _AddMarkerDialog({
    required this.initialLatLng,
    required this.entries,
    required this.defaultEntryId,
    required this.onCancel,
    required this.onAdd,
  });

  final LatLng initialLatLng;
  final List<TripLogEntry>? entries;
  final String? defaultEntryId;
  final VoidCallback onCancel;
  final Future<void> Function(
    String? markerChar,
    String name,
    String duration,
    Color color,
    String? entryId,
  ) onAdd;

  @override
  State<_AddMarkerDialog> createState() => _AddMarkerDialogState();
}

class _AddMarkerDialogState extends State<_AddMarkerDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _durationController = TextEditingController();
  late final Map<String, Color> _colors = _markerPalette();
  String? _selectedMarkerType;
  Color _selectedColor = tripAccent;
  String? _colorName = 'Red';
  late String? _selectedEntryId = widget.defaultEntryId;

  @override
  void dispose() {
    _nameController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locationText =
        'Selected: ${widget.initialLatLng.latitude.toStringAsFixed(3)}, ${widget.initialLatLng.longitude.toStringAsFixed(3)}';
    final multiEntries = widget.entries != null && widget.entries!.length > 1;
    return AlertDialog(
      title: Text(tr('Add New Location Details')),
      content: SingleChildScrollView(
        child: ListBody(
          children: [
            Text(tr(locationText)),
            if (multiEntries) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                borderRadius: BorderRadius.circular(16),
                isExpanded: true,
                value: _selectedEntryId,
                decoration: InputDecoration(labelText: tr('Trip')),
                items: [
                  for (final e in widget.entries!)
                    DropdownMenuItem<String>(
                      value: e.id,
                      child: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _selectedEntryId = v),
              ),
            ],
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _selectedMarkerType,
              hint: Text(tr('Select Marker Type'), maxLines: 1, overflow: TextOverflow.ellipsis),
              items: [
                DropdownMenuItem(value: 'city', child: Text(tr('City (Normal)'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'D', child: Text(tr('Departure (D)'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'A', child: Text(tr('Arrival (A)'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'H', child: Text(tr('Home/Round Trip (H)'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'T', child: Text(tr('Transit (T)'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (newValue) {
                setState(() {
                  _selectedMarkerType = newValue;
                  if (_selectedMarkerType != 'city') {
                    _durationController.text = '0';
                  }
                });
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(labelText: tr('Location Name')),
            ),
            if (_selectedMarkerType == 'city' || _selectedMarkerType == null)
              TextFormField(
                controller: _durationController,
                decoration: InputDecoration(labelText: tr('Duration (days)')),
                keyboardType: TextInputType.number,
              ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _colorName,
              decoration: InputDecoration(labelText: tr('Marker Color')),
              items: _colors.keys.map((colorName) {
                return DropdownMenuItem<String>(
                  value: colorName,
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(color: _colors[colorName], shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                      Flexible(child: Text(tr(colorName), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedColor = _colors[newValue]!;
                    _colorName = newValue;
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onCancel();
          },
          child: Text(tr('Cancel')),
        ),
        TextButton(
          onPressed: () {
            final type = _selectedMarkerType ?? 'city';
            final char = type == 'city' ? null : type;
            final duration = type == 'city' ? _durationController.text.trim() : '0';
            final typedName = _nameController.text.trim();
            final finalName = typedName.isNotEmpty ? typedName : 'New Location';
            Navigator.of(context).pop();
            unawaited(widget.onAdd(char, finalName, duration.isEmpty ? '0' : duration, _selectedColor, _selectedEntryId));
          },
          child: Text(tr('Add')),
        ),
      ],
    );
  }
}

class _AddLegDialog extends StatefulWidget {
  const _AddLegDialog({
    required this.transportLineStyles,
    required this.transportColors,
    required this.pickDate,
    required this.entries,
    required this.defaultEntryId,
    required this.onCancel,
    required this.onAdd,
  });

  final Map<String, String> transportLineStyles;
  final Map<String, int> transportColors;
  final Future<DateTime?> Function(BuildContext, DateTime?) pickDate;
  final List<TripLogEntry>? entries;
  final String? defaultEntryId;
  final VoidCallback onCancel;
  final Future<void> Function({
    required String transportType,
    required String originName,
    required String destinationName,
    String? identifier,
    required String dateStr,
    required String durationStr,
    required Color selectedColor,
    required String selectedLineStyle,
    String? chosenEntryId,
  }) onAdd;

  @override
  State<_AddLegDialog> createState() => _AddLegDialogState();
}

class _AddLegDialogState extends State<_AddLegDialog> {
  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _hoursController = TextEditingController();
  final TextEditingController _minutesController = TextEditingController();

  String? _selectedTransportType;
  Color _selectedColor = Colors.cyan;
  String? _colorName = 'Cyan';
  String _selectedLineStyle = 'solid';
  String _lineStyleName = 'Solid';
  DateTime? _selectedDate;
  String? _errorMessage;
  late String? _selectedEntryId = widget.defaultEntryId;

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    _identifierController.dispose();
    _hoursController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final multiEntries = widget.entries != null && widget.entries!.length > 1;
    return AlertDialog(
      title: Text(tr('Add New Route Details')),
      content: SingleChildScrollView(
        child: ListBody(
          children: [
            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  border: Border.all(color: Colors.red),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  tr(_errorMessage!),
                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                ),
              ),
            if (multiEntries) ...[
              DropdownButtonFormField<String>(
                borderRadius: BorderRadius.circular(16),
                isExpanded: true,
                value: _selectedEntryId,
                decoration: InputDecoration(labelText: tr('Trip')),
                items: [
                  for (final e in widget.entries!)
                    DropdownMenuItem<String>(
                      value: e.id,
                      child: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _selectedEntryId = v),
              ),
              const SizedBox(height: 10),
            ],
            TextFormField(
              controller: _originController,
              decoration: InputDecoration(
                labelText: tr('Origin'),
                hintText: tr('e.g., ICN, Seoul, Paris'),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _destinationController,
              decoration: InputDecoration(
                labelText: tr('Destination'),
                hintText: tr('e.g., CDG, Tokyo, London'),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _identifierController,
              decoration: InputDecoration(
                labelText: tr('Flight Number / Train Name'),
                hintText: tr('e.g., KE901, TGV, optional'),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () async {
                final picked = await widget.pickDate(context, _selectedDate);
                if (picked != null && mounted) {
                  setState(() => _selectedDate = picked);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        tr(_selectedDate != null
                            ? '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}'
                            : 'Select Date'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _selectedDate != null ? Colors.black : Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _hoursController,
                    decoration: InputDecoration(labelText: tr('Hours'), hintText: tr('0')),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Text(tr('h')),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _minutesController,
                    decoration: InputDecoration(labelText: tr('Minutes'), hintText: tr('0')),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Text(tr('m')),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _selectedTransportType,
              hint: Text(tr('Select Transport Type'), maxLines: 1, overflow: TextOverflow.ellipsis),
              items: [
                DropdownMenuItem(value: 'flight', child: Text(tr('Flight'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'train', child: Text(tr('Train'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'bus', child: Text(tr('Bus'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'ferry', child: Text(tr('Ferry'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'car', child: Text(tr('Car'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (newValue) {
                setState(() {
                  _selectedTransportType = newValue;
                  if (newValue != null) {
                    _selectedLineStyle = widget.transportLineStyles[newValue] ?? 'solid';
                    _lineStyleName = _lineStyleOptions.entries
                            .firstWhereOrNull((e) => e.value == _selectedLineStyle)
                            ?.key ??
                        'Solid';
                    if (widget.transportColors[newValue] case final c?) {
                      _selectedColor = Color(c);
                      _colorName = _routePalette.entries
                          .firstWhereOrNull((e) => e.value.toARGB32() == c)
                          ?.key;
                    }
                  }
                });
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _colorName,
              decoration: InputDecoration(labelText: tr('Route Color')),
              items: _routePalette.keys.map((colorName) {
                return DropdownMenuItem<String>(
                  value: colorName,
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(color: _routePalette[colorName], shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                      Flexible(child: Text(tr(colorName), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedColor = _routePalette[newValue]!;
                    _colorName = newValue;
                  });
                }
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _lineStyleName,
              decoration: InputDecoration(labelText: tr('Line Style')),
              items: _lineStyleOptions.keys.map((styleName) {
                return DropdownMenuItem<String>(
                  value: styleName,
                  child: Text(tr(styleName), maxLines: 1, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: (newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedLineStyle = _lineStyleOptions[newValue]!;
                    _lineStyleName = newValue;
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onCancel();
          },
          child: Text(tr('Cancel')),
        ),
        TextButton(
          onPressed: () {
            if (_selectedTransportType == null) {
              setState(() => _errorMessage = 'Please select a transport type.');
              return;
            }
            if (_originController.text.trim().isEmpty) {
              setState(() => _errorMessage = 'Please enter origin.');
              return;
            }
            if (_destinationController.text.trim().isEmpty) {
              setState(() => _errorMessage = 'Please enter destination.');
              return;
            }
            if (_selectedDate == null) {
              setState(() => _errorMessage = 'Please select a date.');
              return;
            }
            final hours = int.tryParse(_hoursController.text) ?? 0;
            final minutes = int.tryParse(_minutesController.text) ?? 0;
            if (hours == 0 && minutes == 0) {
              setState(() => _errorMessage = 'Please enter duration (hours or minutes).');
              return;
            }
            var calculatedDuration = '';
            if (hours > 0) calculatedDuration += '${hours}h';
            if (minutes > 0) calculatedDuration += '${minutes}m';
            if (calculatedDuration.isEmpty) calculatedDuration = 'Unknown';
            final dateStr =
                '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}';
            final idText = _identifierController.text.trim();
            final originText = _originController.text.trim();
            final destText = _destinationController.text.trim();
            Navigator.of(context).pop();
            unawaited(widget.onAdd(
              transportType: _selectedTransportType!,
              originName: originText,
              destinationName: destText,
              identifier: idText.isNotEmpty ? idText : null,
              dateStr: dateStr,
              durationStr: calculatedDuration,
              selectedColor: _selectedColor,
              selectedLineStyle: _selectedLineStyle,
              chosenEntryId: _selectedEntryId,
            ));
          },
          child: Text(tr('Add Route')),
        ),
      ],
    );
  }
}

class _EditLegDialog extends StatefulWidget {
  const _EditLegDialog({
    required this.legToEdit,
    required this.pickDate,
    required this.onCancel,
    required this.onSave,
  });

  final EditableTripLeg legToEdit;
  final Future<DateTime?> Function(BuildContext, DateTime?) pickDate;
  final VoidCallback onCancel;
  final Future<void> Function({
    required String transportType,
    required String? originCityName,
    required String? destinationCityName,
    required bool originUnchanged,
    required bool destinationUnchanged,
    required String? identifier,
    required String? dateStr,
    required String durationStr,
    required Color selectedColor,
    required String selectedLineStyle,
  }) onSave;

  @override
  State<_EditLegDialog> createState() => _EditLegDialogState();
}

class _EditLegDialogState extends State<_EditLegDialog> {
  late final String _shownOrigin = placeName(widget.legToEdit.originCityName ?? '');
  late final String _shownDestination = placeName(widget.legToEdit.destinationCityName ?? '');
  late final TextEditingController _originController = TextEditingController(text: _shownOrigin);
  late final TextEditingController _destinationController = TextEditingController(text: _shownDestination);
  late final TextEditingController _identifierController =
      TextEditingController(text: widget.legToEdit.transportIdentifier ?? '');
  late final TextEditingController _hoursController = TextEditingController();
  late final TextEditingController _minutesController = TextEditingController();

  late String _selectedTransportType = widget.legToEdit.transportType;
  late Color _selectedColor = widget.legToEdit.customColor;
  late String _selectedLineStyle = widget.legToEdit.lineStyle;
  late String? _colorName = _routePalette.entries
      .firstWhereOrNull((e) => e.value.toARGB32() == _selectedColor.toARGB32())
      ?.key;
  late String? _lineStyleName = _lineStyleOptions.entries
      .firstWhereOrNull((e) => e.value == _selectedLineStyle)
      ?.key;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    if (widget.legToEdit.date != null) {
      _selectedDate = DateTime.tryParse(widget.legToEdit.date!);
    }
    if (widget.legToEdit.duration != null) {
      final duration = widget.legToEdit.duration!;
      final length = int.tryParse(duration) ?? readLength(duration) ?? 0;
      if (length >= 60) _hoursController.text = '${length ~/ 60}';
      if (length % 60 > 0) _minutesController.text = '${length % 60}';
    }
  }

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    _identifierController.dispose();
    _hoursController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('Edit Route')),
      content: SingleChildScrollView(
        child: ListBody(
          children: [
            TextFormField(
              controller: _originController,
              decoration: InputDecoration(
                labelText: tr('Origin'),
                hintText: tr('e.g., ICN, Seoul, Paris'),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _destinationController,
              decoration: InputDecoration(
                labelText: tr('Destination'),
                hintText: tr('e.g., CDG, Tokyo, London'),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _identifierController,
              decoration: InputDecoration(
                labelText: tr('Flight Number / Train Name'),
                hintText: tr('e.g., KE901, TGV, optional'),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () async {
                final picked = await widget.pickDate(context, _selectedDate);
                if (picked != null && mounted) {
                  setState(() => _selectedDate = picked);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        tr(_selectedDate != null
                            ? '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}'
                            : 'Select Date'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _selectedDate != null ? Colors.black : Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _hoursController,
                    decoration: InputDecoration(labelText: tr('Hours'), hintText: tr('0')),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Text(tr('h')),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _minutesController,
                    decoration: InputDecoration(labelText: tr('Minutes'), hintText: tr('0')),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Text(tr('m')),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _selectedTransportType,
              decoration: InputDecoration(labelText: tr('Transport Type')),
              items: [
                DropdownMenuItem(value: 'flight', child: Text(tr('Flight'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'train', child: Text(tr('Train'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'bus', child: Text(tr('Bus'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'ferry', child: Text(tr('Ferry'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: 'car', child: Text(tr('Car'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (newValue) {
                if (newValue != null) {
                  setState(() => _selectedTransportType = newValue);
                }
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _colorName,
              decoration: InputDecoration(labelText: tr('Route Color')),
              items: _routePalette.keys.map((colorName) {
                return DropdownMenuItem<String>(
                  value: colorName,
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(color: _routePalette[colorName], shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                      Flexible(child: Text(tr(colorName), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedColor = _routePalette[newValue]!;
                    _colorName = newValue;
                  });
                }
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              borderRadius: BorderRadius.circular(16),
              isExpanded: true,
              value: _lineStyleName,
              decoration: InputDecoration(labelText: tr('Line Style')),
              items: _lineStyleOptions.keys.map((styleName) {
                return DropdownMenuItem<String>(
                  value: styleName,
                  child: Text(tr(styleName), maxLines: 1, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: (newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedLineStyle = _lineStyleOptions[newValue]!;
                    _lineStyleName = newValue;
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onCancel();
          },
          child: Text(tr('Cancel')),
        ),
        TextButton(
          onPressed: () {
            var calculatedDuration = '';
            final hours = int.tryParse(_hoursController.text) ?? 0;
            final minutes = int.tryParse(_minutesController.text) ?? 0;
            if (hours > 0) calculatedDuration += '${hours}h';
            if (minutes > 0) calculatedDuration += '${minutes}m';
            if (calculatedDuration.isEmpty) calculatedDuration = 'Unknown';

            final originTyped = _originController.text.trim();
            final destTyped = _destinationController.text.trim();
            final originUnchanged = originTyped == _shownOrigin;
            final destUnchanged = destTyped == _shownDestination;
            final nextOrigin = originUnchanged
                ? widget.legToEdit.originCityName
                : (originTyped.isNotEmpty ? originTyped : null);
            final nextDest = destUnchanged
                ? widget.legToEdit.destinationCityName
                : (destTyped.isNotEmpty ? destTyped : null);
            final idTyped = _identifierController.text.trim();
            final dateStr = _selectedDate != null
                ? '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}'
                : null;
            Navigator.of(context).pop();
            unawaited(widget.onSave(
              transportType: _selectedTransportType,
              originCityName: nextOrigin,
              destinationCityName: nextDest,
              originUnchanged: originUnchanged,
              destinationUnchanged: destUnchanged,
              identifier: idTyped.isNotEmpty ? idTyped : null,
              dateStr: dateStr,
              durationStr: calculatedDuration,
              selectedColor: _selectedColor,
              selectedLineStyle: _selectedLineStyle,
            ));
          },
          child: Text(tr('Save')),
        ),
      ],
    );
  }
}

// Color Extension (Triplog_entry.dart에 이어서 추가)
extension ColorExtension on Color {
  Color darker([int percent = 10]) {
    assert(percent >= 0 && percent <= 100);
    final p = percent / 100.0;
    return Color.fromARGB(
      alpha,
      (red * (1.0 - p)).round(),
      (green * (1.0 - p)).round(),
      (blue * (1.0 - p)).round(),
    );
  }
}