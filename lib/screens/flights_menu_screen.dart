// lib/screens/flights_menu_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/widgets/notices/design_coach.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/flight_plus/flight_detail.dart';
import 'package:jidoapp/flight_plus/flight_plus.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/next_flight_card.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'dart:typed_data';
import 'package:jidoapp/screens/airlines_list_screen.dart';
import 'package:jidoapp/screens/airports_screen.dart';
import 'package:jidoapp/screens/flight_hub_screen.dart';
import 'package:jidoapp/screens/flight_log_list_screen.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/widgets/flight_design/design_picker.dart';
import 'package:jidoapp/widgets/flight_design/flight_design_prefs.dart';
import 'package:jidoapp/widgets/flight_design/flight_globe.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:jidoapp/widgets/flight_design/menu_designs.dart';
import 'package:jidoapp/screens/flight_route_map_screen.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:provider/provider.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:latlong2/latlong.dart';
import 'dart:math' as math;

// 공유 기능 import 및 스크린샷 패키지
import 'package:jidoapp/screens/flights_share.dart';
import 'package:screenshot/screenshot.dart';

// MappedRoute 클래스는 flight_route_map_screen.dart에도 정의되어 있으므로
// 충돌 방지를 위해 이름을 변경하거나 공통 모델 파일로 분리하는 것이 좋으나,
// 여기서는 이 파일 내에서만 사용하는 클래스로 유지합니다.
class MenuMappedRoute {
  final String routeKey;
  final FlightLog representativeLog; // 대표 로그 (최신)
  final List<FlightLog> allLogs; // 이 노선에 포함된 모든 로그
  final List<List<LatLng>> segments;

  MenuMappedRoute({
    required this.routeKey,
    required this.representativeLog,
    required this.allLogs,
    required this.segments,
  });
}

class FlightsMenuScreen extends StatefulWidget {
  const FlightsMenuScreen({super.key});

  @override
  State<FlightsMenuScreen> createState() => _FlightsMenuScreenState();
}

class _FlightsMenuScreenState extends State<FlightsMenuScreen>
    with TickerProviderStateMixin {
  final List<MenuMappedRoute> _mappedRoutes = [];
  Map<String, Airport> _airportMap = {};
  bool _isMapLoading = true;

  // 지도 캡처 및 공유 상태 관리 변수
  final ScreenshotController _mapScreenshotController = ScreenshotController();
  bool _isSharing = false;

  /// Draws a design for the picker from the figures on screen.
  Widget Function(BuildContext context, FlightMenuStyle style)? _preview;

  AnimationController? _lineAnimationController;
  Animation<double>? _gradientOffset;

  AnimationController? _markerAnimationController;
  Animation<double>? _markerPulse;

  @override
  void initState() {
    super.initState();
    FlightDesignPrefs.load();
    if (kFlightPlus) FlightExtras.instance.load();

    _lineAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    _gradientOffset =
        Tween<double>(begin: 0.0, end: 1.0).animate(_lineAnimationController!)
          ..addListener(() {
            if (mounted &&
                _mappedRoutes.isNotEmpty &&
                FlightDesignPrefs.shownMenu != FlightMenuStyle.globe) {
              setState(() {});
            }
          });

    _markerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: false);

    _markerPulse = Tween<double>(begin: 0.5, end: 2.0).animate(
      CurvedAnimation(
        parent: _markerAnimationController!,
        curve: Curves.easeOutQuad,
      ),
    );
  }

  @override
  void dispose() {
    _lineAnimationController?.dispose();
    _markerAnimationController?.dispose();
    super.dispose();
  }

  // 공유 버튼 핸들러
  Future<void> _handleShare(BuildContext context) async {
    if (_isSharing) return;

    setState(() => _isSharing = true);

    try {
      // 1. 현재 화면의 지도를 캡처합니다.
      final Uint8List? mapImage = await _mapScreenshotController.capture();

      if (mapImage == null) throw Exception("Failed to capture map");

      if (!mounted) return;

      final airlineProvider = context.read<AirlineProvider>();
      final airportProvider = context.read<AirportProvider>();
      final airportMap = {
        for (final a in airportProvider.allAirports) a.iataCode: a,
      };
      final now = DateTime.now();
      final flownLogs = airlineProvider.allFlightLogs
          .where(
            (log) =>
                !log.isCanceled &&
                !LoggedFlight(log, airportMap).timing.isUpcoming(now),
          )
          .toList();

      // 2. 분리된 파일(FlightsShare)의 기능을 호출하여 공유를 시작합니다.
      await FlightsShare.share(
        context: context,
        mapImage: mapImage,
        allLogs: flownLogs,
        allAirports: airportProvider.allAirports,
      );
    } catch (e) {
      debugPrint("Flights Menu Share Error: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Failed to generate share image: $e'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  static const _routeColor1 = Color(0xFFF06292);
  static const _routeColor2 = Color(0xFFCE93D8);

  double _calculateStrokeWidth(int times, bool useThickness) {
    if (!useThickness) return 1.5;
    if (times <= 1) return 1.5;
    const double minWidth = 1.5;
    const double targetTimes = 10.0;
    const double maxWidth = 4.0;
    if (times >= targetTimes) return maxWidth;
    final double log10 = math.log(targetTimes);
    final double A = (maxWidth - minWidth) / log10;
    final double logThickness = A * math.log(times.toDouble()) + minWidth;
    return math.min(math.max(logThickness, minWidth), maxWidth);
  }

  List<LatLng> _getGreatCirclePoints(
    LatLng start,
    LatLng end, {
    int steps = 20,
  }) {
    if (start == end) return [start];
    double lat1 = start.latitudeInRad;
    double lon1 = start.longitudeInRad;
    double lat2 = end.latitudeInRad;
    double lon2 = end.longitudeInRad;
    double d = math.acos(
      (math.sin(lat1) * math.sin(lat2) +
              math.cos(lat1) * math.cos(lat2) * math.cos(lon2 - lon1))
          .clamp(-1.0, 1.0),
    );
    if (d < 0.01) return [start, end];
    if ((math.pi - d).abs() < .001) {
      final dLon = ((end.longitude - start.longitude + 540) % 360) - 180;
      return [
        for (int i = 0; i <= steps; i++)
          LatLng(
            start.latitude + (end.latitude - start.latitude) * (i / steps),
            ((start.longitude + dLon * (i / steps) + 540) % 360) - 180,
          ),
      ];
    }
    List<LatLng> points = [];
    for (int i = 0; i <= steps; i++) {
      double f = i / steps;
      double a = math.sin((1 - f) * d) / math.sin(d);
      double b = math.sin(f * d) / math.sin(d);
      double x =
          a * math.cos(lat1) * math.cos(lon1) +
          b * math.cos(lat2) * math.cos(lon2);
      double y =
          a * math.cos(lat1) * math.sin(lon1) +
          b * math.cos(lat2) * math.sin(lon2);
      double z = a * math.sin(lat1) + b * math.sin(lat2);
      double lat = math.atan2(z, math.sqrt(x * x + y * y));
      double lon = math.atan2(y, x);
      points.add(LatLng(lat * 180 / math.pi, lon * 180 / math.pi));
    }
    return points;
  }

  List<List<LatLng>> _splitGreatCircleForAntiMeridian(
    LatLng start,
    LatLng end,
  ) {
    final allPoints = _getGreatCirclePoints(start, end, steps: 50);
    int splitIndex = -1;
    for (int i = 0; i < allPoints.length - 1; i++) {
      double lonDiff = (allPoints[i + 1].longitude - allPoints[i].longitude)
          .abs();
      if (lonDiff > 180) {
        splitIndex = i;
        break;
      }
    }
    if (splitIndex == -1) return [allPoints];
    final List<LatLng> segment1 = allPoints.sublist(0, splitIndex + 1);
    final List<LatLng> segment2 = allPoints.sublist(splitIndex + 1);
    // Both halves run to the date line, at the latitude where it is crossed.
    final last = segment1.last, first = segment2.first;
    final boundaryLon = last.longitude > 0 ? 180.0 : -180.0;
    final before = (boundaryLon - last.longitude).abs();
    final after = (-boundaryLon - first.longitude).abs();
    final t = before + after == 0 ? 0.0 : before / (before + after);
    final lat = last.latitude + (first.latitude - last.latitude) * t;
    segment1.add(LatLng(lat, boundaryLon));
    segment2.insert(0, LatLng(lat, -boundaryLon));
    return [segment1, segment2];
  }

  /// What the drawn routes were built from. Flights also change in other tabs
  /// and when the server copy arrives, so a new value redraws them.
  int? _mapSignature;

  int _signatureOf(AirlineProvider airlines, AirportProvider airports) =>
      Object.hashAll([
        airports.allAirports.length,
        for (final airline in airlines.airlines)
          for (final log in airline.logs)
            Object.hash(
              log.id,
              log.departureIata,
              log.arrivalIata,
              log.date,
              log.times,
              log.isCanceled,
            ),
      ]);

  void _prepareMapData() {
    if (!mounted) return;
    final airlineProvider = context.read<AirlineProvider>();
    final airportProvider = context.read<AirportProvider>();
    _mapSignature = _signatureOf(airlineProvider, airportProvider);

    if (airlineProvider.allFlightLogs.isEmpty ||
        airportProvider.allAirports.isEmpty) {
      if (mounted) {
        setState(() {
          _mappedRoutes.clear();
          _isMapLoading = false;
        });
      }
      return;
    }

    _airportMap = {
      for (var airport in airportProvider.allAirports)
        airport.iataCode: airport,
    };

    final allLogs = airlineProvider.allFlightLogs;
    final now = DateTime.now();

    final Map<String, List<FlightLog>> groupedRoutes = {};
    for (final log in allLogs) {
      if (log.isCanceled) continue;
      if (LoggedFlight(log, _airportMap).timing.isUpcoming(now)) continue;
      final depIata = log.departureIata;
      final arrIata = log.arrivalIata;
      if (depIata != null &&
          depIata.isNotEmpty &&
          arrIata != null &&
          arrIata.isNotEmpty) {
        final routeKey = '$depIata-$arrIata';
        groupedRoutes.putIfAbsent(routeKey, () => []).add(log);
      }
    }

    final List<MenuMappedRoute> mappedRoutes = [];

    for (final entry in groupedRoutes.entries) {
      final routeKey = entry.key;
      final logs = entry.value;

      logs.sort((a, b) {
        final dateA = DateTime.tryParse(a.date) ?? DateTime(1900);
        final dateB = DateTime.tryParse(b.date) ?? DateTime(1900);
        return dateB.compareTo(dateA);
      });
      final representativeLog = logs.first;

      final depIata = routeKey.split('-')[0];
      final arrIata = routeKey.split('-')[1];

      final Airport? depAirport = _airportMap[depIata];
      final Airport? arrAirport = _airportMap[arrIata];

      if (depAirport != null && arrAirport != null) {
        final LatLng depLatLng = LatLng(
          depAirport.latitude,
          depAirport.longitude,
        );
        final LatLng arrLatLng = LatLng(
          arrAirport.latitude,
          arrAirport.longitude,
        );
        final List<List<LatLng>> segments = _splitGreatCircleForAntiMeridian(
          depLatLng,
          arrLatLng,
        );

        mappedRoutes.add(
          MenuMappedRoute(
            routeKey: routeKey,
            representativeLog: representativeLog,
            allLogs: logs,
            segments: segments,
          ),
        );
      }
    }

    mappedRoutes.sort((a, b) {
      final dateA =
          DateTime.tryParse(a.representativeLog.date) ?? DateTime(1900);
      final dateB =
          DateTime.tryParse(b.representativeLog.date) ?? DateTime(1900);
      return dateB.compareTo(dateA);
    });

    if (mounted) {
      setState(() {
        _mappedRoutes.clear();
        _mappedRoutes.addAll(mappedRoutes);
        _isMapLoading = false;
      });
    }
  }

  LoggedFlight? _next;
  Object? _nextSeen;

  /// The next flight. This screen redraws on every frame of the map, so the
  /// logs are only searched again when they change or ten seconds have passed.
  LoggedFlight? _nextFlight(AirlineProvider airlines, AirportProvider airports) {
    if (!kFlightPlus) return null;
    final now = DateTime.now();
    final logs = airlines.allFlightLogs;
    final seen = Object.hash(
      now.millisecondsSinceEpoch ~/ 10000,
      airports.allAirports.length,
      Object.hashAll([
        for (final l in logs)
          Object.hash(l.id, l.date, l.scheduledDepartureTime, l.scheduledArrivalTime, l.delay, l.isCanceled, l.departureIata, l.arrivalIata),
      ]),
    );
    if (seen != _nextSeen) {
      _nextSeen = seen;
      _next = nextFlightOf(logs, {
        for (final a in airports.allAirports) a.iataCode: a,
      }, now);
    }
    return _next;
  }

  /// Opens a screen and redraws the routes afterwards: flights may have changed.
  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() => _isMapLoading = true);
  }

  // ⭐️ [디자인 개선] 숫자(Count)를 포함하는 카드로 수정
  // ⭐️ Hub 미등록 유저를 위한 검색 기반 Hub 등록 모달
  void _showHubSetupModal(
    BuildContext context,
    AirportProvider airportProvider,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return _HubSetupSheet(airportProvider: airportProvider);
      },
    );
  }

  void _syncMapAnimation(FlightMenuStyle style, bool hasRoutes) {
    final controller = _lineAnimationController;
    if (controller == null) return;
    final shouldAnimate = hasRoutes && style != FlightMenuStyle.globe;
    if (shouldAnimate && !controller.isAnimating) {
      controller.repeat();
    } else if (!shouldAnimate && controller.isAnimating) {
      controller.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);

    DesignCoach.flights.open = _pickDesign;
    return ListenableBuilder(
      listenable: Listenable.merge([
        FlightDesignPrefs.menu,
        SubscriptionService.instance,
      ]),
      builder: (context, _) {
        final style = FlightDesignPrefs.shownMenu;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: FlightsMenuView.isDark(style)
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: _scaffold(context, style),
        );
      },
    );
  }

  Widget _scaffold(BuildContext context, FlightMenuStyle style) {
    return Scaffold(
      backgroundColor: FlightsMenuView.backgroundOf(style),
      body: SafeArea(
        top: false,
        child: Consumer3<AirlineProvider, AirportProvider, CountryProvider>(
          builder:
              (
                context,
                airlineProvider,
                airportProvider,
                countryProvider,
                child,
              ) {
                if (airlineProvider.isLoading ||
                    airportProvider.isLoading ||
                    countryProvider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (_isMapLoading ||
                    _mapSignature !=
                        _signatureOf(airlineProvider, airportProvider)) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _prepareMapData();
                  });
                }

                final now = DateTime.now();
                final airportMap = _airportMap.isNotEmpty
                    ? _airportMap
                    : {
                        for (final a in airportProvider.allAirports)
                          a.iataCode: a,
                      };

                // 현재 보이는 로그들 (취소된 비행 및 미래 예정 비행 제외)
                final visibleLogs = airlineProvider.allFlightLogs
                    .where(
                      (log) =>
                          !log.isCanceled &&
                          !LoggedFlight(log, airportMap).timing.isUpcoming(now),
                    )
                    .toList();
                _syncMapAnimation(style, visibleLogs.isNotEmpty && _mappedRoutes.isNotEmpty);

                // 총 비행 횟수 (숨김 처리 반영)
                final int flightCount = visibleLogs.fold(
                  0,
                  (sum, log) => sum + log.times,
                );

                // ⭐️ [추가] 방문한 공항 수 계산 (숨김 로그 제외)
                final visitedAirportCodes = <String>{};
                for (var log in visibleLogs) {
                  if (isAirportCode(log.departureIata))
                    visitedAirportCodes.add(log.departureIata!);
                  if (isAirportCode(log.arrivalIata))
                    visitedAirportCodes.add(log.arrivalIata!);
                }
                final int visitedAirportsCount = visitedAirportCodes.length;

                // My Hub 및 최다 이용 공항 로직
                String mostUsedAirportName = "Select Your Hub";

                final currentHubIata = airportProvider.currentHubIata;

                if (currentHubIata != null) {
                  try {
                    mostUsedAirportName = airportProvider.allAirports
                        .firstWhere((a) => a.iataCode == currentHubIata)
                        .name;
                  } catch (_) {
                    mostUsedAirportName = currentHubIata;
                  }
                }

                // ⭐️ [추가] 탑승한 항공사 수 및 최다 이용 항공사 로직
                String mostUsedAirlineName = "-";
                final Map<String, int> airlineUsage = {};
                for (var log in visibleLogs) {
                  if (log.airlineName != null && log.airlineName != 'Unknown') {
                    airlineUsage[log.airlineName!] =
                        (airlineUsage[log.airlineName!] ?? 0) + log.times;
                  }
                }
                if (airlineUsage.isNotEmpty) {
                  mostUsedAirlineName = airlineUsage.entries
                      .reduce((a, b) => a.value > b.value ? a : b)
                      .key;
                }
                final int flownAirlinesCount = airlineUsage.length; // 이용한 항공사 수

                // 지도용 데이터 준비
                final List<Map<String, dynamic>> visibleRouteData = [];
                for (var route in _mappedRoutes) {
                  final visibleLogsInRoute = route.allLogs.toList();
                  if (visibleLogsInRoute.isNotEmpty) {
                    final visibleTotalTimes = visibleLogsInRoute.fold(
                      0,
                      (sum, log) => sum + log.times,
                    );
                    visibleRouteData.add({
                      'route': route,
                      'visibleTotalTimes': visibleTotalTimes,
                    });
                  }
                }

                final visibleIataCodes = <String>{};
                for (final data in visibleRouteData) {
                  final route = data['route'] as MenuMappedRoute;
                  if (route.representativeLog.departureIata != null) {
                    visibleIataCodes.add(
                      route.representativeLog.departureIata!,
                    );
                  }
                  if (route.representativeLog.arrivalIata != null) {
                    visibleIataCodes.add(route.representativeLog.arrivalIata!);
                  }
                }

                final airportMarkers = visibleIataCodes
                    .map((iata) {
                      final airport = _airportMap[iata];
                      if (airport == null || _markerPulse == null) return null;

                      final bool isHubHighlighted = airportProvider.isHub(iata);

                      return Marker(
                        width: 20,
                        height: 20,
                        point: LatLng(airport.latitude, airport.longitude),
                        child: Tooltip(
                          message: tr(
                            '${airport.name} (${flagIata(airport.iataCode)})',
                          ),
                          child: isHubHighlighted
                              ? Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    FadeTransition(
                                      opacity: ReverseAnimation(
                                        _markerAnimationController!,
                                      ),
                                      child: ScaleTransition(
                                        scale: _markerPulse!,
                                        child: Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.pink.withOpacity(0.5),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.pink,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 1.0,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : Center(
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.deepPurple,
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.8),
                                        width: 1.0,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      );
                    })
                    .whereType<Marker>()
                    .toList();

                final List<Color> animatedGradientColors = [];
                final int totalSteps = 20;
                final int chunkStepSize = 3;
                final double currentOffset = _gradientOffset?.value ?? 0.0;
                final int startStep = (currentOffset * totalSteps).floor();

                for (int i = 0; i < totalSteps; i++) {
                  bool isColor1 = false;
                  for (int j = 0; j < chunkStepSize; j++) {
                    if ((startStep + j) % totalSteps == i) {
                      isColor1 = true;
                      break;
                    }
                  }
                  animatedGradientColors.add(
                    isColor1 ? _routeColor1 : _routeColor2,
                  );
                }

                final visiblePolylines = visibleRouteData.expand((data) {
                  final route = data['route'] as MenuMappedRoute;
                  final visibleTotalTimes = data['visibleTotalTimes'] as int;

                  final double strokeWidth = _calculateStrokeWidth(
                    visibleTotalTimes,
                    true,
                  );
                  return route.segments.map(
                    (points) => Polyline(
                      points: points,
                      strokeWidth: strokeWidth,
                      gradientColors: animatedGradientColors,
                    ),
                  );
                }).toList();

                final routes = <(Airport, Airport)>[];
                for (final data in visibleRouteData) {
                  final log =
                      (data['route'] as MenuMappedRoute).representativeLog;
                  final from = _airportMap[log.departureIata];
                  final to = _airportMap[log.arrivalIata];
                  if (from != null && to != null) routes.add((from, to));
                }

                final totals = FlightTotals.of(visibleLogs, airportMap);

                var topAirlineCode = '-';
                for (final log in visibleLogs) {
                  if (log.airlineName == mostUsedAirlineName &&
                      (log.airlineCode?.isNotEmpty ?? false)) {
                    topAirlineCode = log.airlineCode!;
                    break;
                  }
                }

                final hubName = currentHubIata == null
                    ? mostUsedAirportName
                    : flagIata(currentHubIata);

                final menu = FlightsMenuData(
                  flights: flightCount,
                  kilometres: totals.kilometres,
                  hours: totals.hours,
                  airports: visitedAirportsCount,
                  airlines: flownAirlinesCount,
                  hubCode: currentHubIata,
                  hubName: hubName,
                  topAirline: mostUsedAirlineName,
                  topAirlineCode: topAirlineCode,
                  sharing: _isSharing,
                  onHub: () => _open(const FlightHubScreen()),
                  onLogs: () => _open(const FlightLogListScreen()),
                  onAdd: () => _open(const AddFlightLogScreen()),
                  onAirports: currentHubIata == null
                      ? () => _showHubSetupModal(context, airportProvider)
                      : () => _open(const AirportsScreen()),
                  onAirlines: () => _open(const AirlinesListScreen()),
                  onShare: () => _handleShare(context),
                  onOpenMap: () => _open(const FlightRouteMapScreen()),
                  onDesign: _pickDesign,
                );

                final next = _nextFlight(airlineProvider, airportProvider);
                final nextView = next == null
                    ? null
                    : FlightView(
                        log: next.log,
                        airline: airlineOfLog(
                          next.log,
                          airlineProvider.airlines,
                        ),
                        from: next.from,
                        to: next.to,
                      );
                Widget? ticket(FlightMenuStyle style) => next == null
                    ? null
                    : NextFlightCard(
                        style: style,
                        flight: next,
                        view: nextView!,
                        now: DateTime.now(),
                        onTap: () => _open(FlightDetailScreen(log: next.log)),
                      );

                _preview = (context, previewStyle) => _page(
                  previewStyle,
                  FlightsMenuView(
                    style: previewStyle,
                    data: menu,
                    next: ticket(previewStyle),
                    // Still maps: ten live ones would be heavy.
                    map: (look, height) => CustomPaint(
                      size: Size.infinite,
                      painter: RouteMapPainter(
                        world: worldPathOf(context),
                        routes: routes,
                        colors: [
                          for (var i = 0; i < routes.length; i++)
                            i.isEven ? _routeColor1 : _routeColor2,
                        ],
                        sea: look.sea,
                        land: look.land,
                        border: look.border,
                        wholeWorld: true,
                      ),
                    ),
                    globe: (background, size) =>
                        _globe(countryProvider, routes, background, size),
                  ),
                );

                return _page(
                  style,
                  FlightsMenuView(
                    style: style,
                    data: menu,
                    next: ticket(style),
                    designKey: DesignCoach.flights.key,
                    map: (look, height) => Screenshot(
                      controller: _mapScreenshotController,
                      child: FlutterMap(
                        key: ValueKey(style),
                        options: MapOptions(
                          initialCenter: const LatLng(25, 10),
                          initialZoom: 0.6,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none,
                          ),
                          backgroundColor: look.sea,
                        ),
                        children: [
                          PolygonLayer(
                            polygons: countryProvider.allCountries.expand((
                              country,
                            ) {
                              return country.polygonsData.map((polygonData) {
                                return Polygon(
                                  points: polygonData.first,
                                  holePointsList: polygonData.length > 1
                                      ? polygonData.sublist(1)
                                      : null,
                                  color: look.land,
                                  borderColor: look.border,
                                  borderStrokeWidth: 1.0,
                                  isFilled: true,
                                );
                              });
                            }).toList(),
                          ),
                          PolylineLayer(polylines: visiblePolylines),
                          MarkerLayer(markers: airportMarkers),
                        ],
                      ),
                    ),
                    globe: (background, size) => Screenshot(
                      controller: _mapScreenshotController,
                      child: _globe(
                        countryProvider,
                        routes,
                        background,
                        size,
                        centre: _airportMap[currentHubIata],
                      ),
                    ),
                  ),
                );
              },
        ),
      ),
    );
  }

  Widget _globe(
    CountryProvider countries,
    List<(Airport, Airport)> routes,
    Color background,
    double size, {
    Airport? centre,
  }) => FlightGlobe(
    countries: countries.allCountries,
    routes: routes,
    routeColor: _routeColor1,
    background: background,
    size: size,
    centre: centre,
  );

  Widget _page(FlightMenuStyle style, Widget view) => ColoredBox(
    color: FlightsMenuView.backgroundOf(style),
    child: SingleChildScrollView(
      child: Padding(padding: const EdgeInsets.only(bottom: 24), child: view),
    ),
  );

  Future<void> _pickDesign() async {
    final preview = _preview;
    if (preview == null) return;
    final picked = await showDesignPicker(
      context,
      labels: [for (final s in FlightMenuStyle.values) s.label],
      selected: FlightDesignPrefs.shownMenu.index,
      isLocked: (i) =>
          FlightDesignPrefs.isMenuLocked(FlightMenuStyle.values[i]),
      previewSize: const Size(390, 780),
      preview: (context, index) =>
          preview(context, FlightMenuStyle.values[index]),
    );
    if (picked != null) {
      await FlightDesignPrefs.setMenu(FlightMenuStyle.values[picked]);
    }
  }
}

// ⭐️ Hub 검색 등록용 바텀시트
class _HubSetupSheet extends StatefulWidget {
  final AirportProvider airportProvider;

  const _HubSetupSheet({required this.airportProvider});

  @override
  State<_HubSetupSheet> createState() => _HubSetupSheetState();
}

class _HubSetupSheetState extends State<_HubSetupSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Airport> _filteredAirports() {
    final all = widget.airportProvider.allAirports;
    if (_query.trim().isEmpty) return const [];
    final q = _query.trim().toLowerCase();
    // 공항명 또는 IATA 코드로만 검색됨 (도시명 검색은 지원하지 않음 — 데이터에 도시 필드가 없음)
    final results = all.where((a) {
      return a.name.toLowerCase().contains(q) ||
          a.iataCode.toLowerCase().contains(q);
    }).toList();
    results.sort((a, b) {
      // IATA 코드가 정확히 일치하면 최상단
      final aExact = a.iataCode.toLowerCase() == q ? 0 : 1;
      final bExact = b.iataCode.toLowerCase() == q ? 0 : 1;
      if (aExact != bExact) return aExact.compareTo(bExact);
      return a.name.compareTo(b.name);
    });
    return results.take(30).toList();
  }

  String _getFlagEmoji(String countryCode) {
    if (countryCode.length != 2) return '🏳️';
    final int firstLetter =
        countryCode.toUpperCase().codeUnitAt(0) - 0x41 + 0x1F1E6;
    final int secondLetter =
        countryCode.toUpperCase().codeUnitAt(1) - 0x41 + 0x1F1E6;
    return String.fromCharCode(firstLetter) + String.fromCharCode(secondLetter);
  }

  void _selectHub(Airport airport) {
    widget.airportProvider.updateHubStatus(airport.iataCode, true);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final results = _filteredAirports();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.deepOrange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.add_location_alt,
                          color: Colors.deepOrange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('Set Your Hub'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              tr('Search by airport name or IATA code'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: tr('e.g. CDG, Charles de Gaulle'),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.grey[100],
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _query.trim().isEmpty
                      ? const _HubSetupEmptyState()
                      : results.isEmpty
                      ? const _HubSetupNoResults()
                      : ListView.separated(
                          controller: scrollController,
                          padding: EdgeInsets.fromLTRB(
                            12,
                            4,
                            12,
                            4 + MediaQuery.paddingOf(context).bottom,
                          ),
                          itemCount: results.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final airport = results[index];
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              leading: Container(
                                width: 44,
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.deepOrange.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  tr(_getFlagEmoji(airport.country)),
                                  style: const TextStyle(fontSize: 22),
                                ),
                              ),
                              title: Text(
                                airport.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(flagIata(airport.iataCode)),
                              onTap: () => _selectHub(airport),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HubSetupEmptyState extends StatelessWidget {
  const _HubSetupEmptyState();

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.travel_explore, size: 40, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text(
              tr('Start typing to find your airport'),
              style: TextStyle(color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubSetupNoResults extends StatelessWidget {
  const _HubSetupNoResults();

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, size: 40, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text(
              tr('No matching airports found'),
              style: TextStyle(color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }
}
