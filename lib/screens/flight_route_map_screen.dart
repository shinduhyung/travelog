// lib/screens/flight_route_map_screen.dart

import 'package:jidoapp/widgets/new_tag.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart' show airlineOfLog;
import 'package:jidoapp/my_tile_layer.dart';
import 'package:jidoapp/flight_plus/flight_plus.dart';
import 'package:jidoapp/flight_plus/flight_replay.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jidoapp/providers/flight_map_settings_provider.dart';

// 이동할 화면 import
import 'package:jidoapp/screens/flight_log_list_screen.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/widgets/flight_design/design_picker.dart';
import 'package:jidoapp/widgets/flight_design/flight_design_prefs.dart';
import 'package:jidoapp/widgets/flight_design/route_styles.dart';

class MappedRoute {
  final String routeKey;
  final List<FlightLog> logs;
  final int totalTimes;
  final List<List<LatLng>> segments;

  MappedRoute({
    required this.routeKey,
    required this.logs,
    required this.totalTimes,
    required this.segments,
  });

  // 대표 로그: 정렬을 위해 가장 최근 로그를 반환
  FlightLog get representativeLog => logs.first;
}

class FlightRouteMapScreen extends StatefulWidget {
  const FlightRouteMapScreen({super.key});

  @override
  State<FlightRouteMapScreen> createState() => _FlightRouteMapScreenState();
}

class _FlightRouteMapScreenState extends State<FlightRouteMapScreen>
    with TickerProviderStateMixin {
  List<MappedRoute> _mappedRoutes = [];
  Map<String, Airport> _airportMap = {};

  bool _isLoading = true;

  AnimationController? _lineAnimationController;
  Animation<double>? _gradientOffset;

  AnimationController? _markerAnimationController;
  Animation<double>? _markerPulse;

  @override
  void initState() {
    super.initState();
    FlightDesignPrefs.load();

    _lineAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    _gradientOffset =
        Tween<double>(begin: 0.0, end: 1.0).animate(_lineAnimationController!)
          ..addListener(() {
            if (mounted) {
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

  // 데이터 로딩이 완료되거나 변경될 때마다 맵 데이터를 다시 준비
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final airlineProvider = Provider.of<AirlineProvider>(context);
    final airportProvider = Provider.of<AirportProvider>(context);

    if (!airlineProvider.isLoading && !airportProvider.isLoading) {
      _prepareMapData(airlineProvider, airportProvider);
    }
  }

  @override
  void dispose() {
    _lineAnimationController?.dispose();
    _markerAnimationController?.dispose();
    super.dispose();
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

  // ⭐️ [FlightLogListScreen과 동일한 색상 파싱 로직]
  Color _colorFromHex(String? hexString) {
    if (hexString == null || hexString.isEmpty) return Colors.grey;
    final buffer = StringBuffer();
    if (hexString.length == 6 || hexString.length == 7) buffer.write('ff');
    buffer.write(hexString.replaceFirst('#', ''));
    try {
      return Color(int.parse(buffer.toString(), radix: 16));
    } catch (e) {
      return Colors.grey;
    }
  }

  String _getIsoCode(String? countryCode) {
    if (countryCode == null || countryCode.isEmpty || countryCode == 'Unknown')
      return '';
    return countryCode.toUpperCase();
  }

  void _prepareMapData(
    AirlineProvider airlineProvider,
    AirportProvider airportProvider,
  ) {
    final airportMap = {
      for (var airport in airportProvider.allAirports)
        airport.iataCode: airport,
    };

    final allLogs = airlineProvider.allFlightLogs;
    final Map<String, List<FlightLog>> groupedRoutes = {};

    for (final log in allLogs) {
      if (log.isCanceled) continue;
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

    final List<MappedRoute> mappedRoutes = [];

    for (final entry in groupedRoutes.entries) {
      final routeKey = entry.key;
      final logs = entry.value;

      logs.sort((a, b) {
        final dateA = DateTime.tryParse(a.date) ?? DateTime(1900);
        final dateB = DateTime.tryParse(b.date) ?? DateTime(1900);
        return dateB.compareTo(dateA);
      });

      final totalTimes = logs.fold(0, (sum, log) => sum + log.times);

      final depIata = routeKey.split('-')[0];
      final arrIata = routeKey.split('-')[1];
      final Airport? depAirport = airportMap[depIata];
      final Airport? arrAirport = airportMap[arrIata];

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
          MappedRoute(
            routeKey: routeKey,
            logs: logs,
            totalTimes: totalTimes,
            segments: segments,
          ),
        );
      }
    }

    mappedRoutes.sort((a, b) {
      final logA = a.representativeLog;
      final logB = b.representativeLog;
      final dateA = DateTime.tryParse(logA.date);
      final dateB = DateTime.tryParse(logB.date);

      if (dateA != null && dateB != null) return dateB.compareTo(dateA);
      if (dateA != null && dateB == null) return -1;
      if (dateA == null && dateB != null) return 1;
      return a.routeKey.compareTo(b.routeKey);
    });

    if (mounted) {
      setState(() {
        _airportMap = airportMap;
        _mappedRoutes = mappedRoutes;
        _isLoading = false;
      });
    }
  }

  double _calculateStrokeWidth(int times, bool useThickness) {
    if (!useThickness) return 2.0;
    if (times <= 1) return 2.0;
    const double minWidth = 2.0;
    const double targetTimes = 10.0;
    const double maxWidth = 6.0;
    if (times >= targetTimes) return maxWidth;
    final double log10 = math.log(targetTimes);
    final double A = (maxWidth - minWidth) / log10;
    final double logThickness = A * math.log(times.toDouble()) + minWidth;
    return math.min(math.max(logThickness, minWidth), maxWidth);
  }

  Widget _buildColorPicker(
    Color currentColor,
    ValueChanged<Color> onColorChanged,
  ) {
    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              tr('Pick a color'),
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
            ),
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
                child: Text(tr('Select')),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      },
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: currentColor,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
      ),
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return Consumer<FlightMapSettingsProvider>(
          builder: (context, settingsProvider, child) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                tr('Map Settings'),
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SwitchListTile(
                      title: Text(
                        tr('Thicker lines for frequent routes'),
                        style: GoogleFonts.poppins(fontSize: 14),
                      ),
                      value: settingsProvider.useThicknessByFrequency,
                      activeColor: Colors.teal,
                      onChanged: (val) =>
                          settingsProvider.setThicknessByFrequency(val),
                    ),
                    const Divider(),
                    SwitchListTile(
                      title: Text(
                        tr('Highlight Hub Airports'),
                        style: GoogleFonts.poppins(fontSize: 14),
                      ),
                      value: settingsProvider.showHubs,
                      activeColor: Colors.teal,
                      onChanged: (val) => settingsProvider.setShowHubs(val),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 8.0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              tr('Route Gradient'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              _buildColorPicker(
                                settingsProvider.routeColor1,
                                (c) => settingsProvider.setRouteColor1(c),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8.0),
                                child: Icon(
                                  Icons.arrow_forward,
                                  size: 16,
                                  color: Colors.grey,
                                ),
                              ),
                              _buildColorPicker(
                                settingsProvider.routeColor2,
                                (c) => settingsProvider.setRouteColor2(c),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => settingsProvider.resetSettings(),
                  child: Text(
                    tr('Reset'),
                    style: GoogleFonts.poppins(color: Colors.redAccent),
                  ),
                ),
                TextButton(
                  child: Text(
                    tr('Close'),
                    style: GoogleFonts.poppins(color: Colors.grey),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final settings = Provider.of<FlightMapSettingsProvider>(context);
    final airlineProvider = Provider.of<AirlineProvider>(
      context,
    ); // ⭐️ Provider 추가
    final airportProvider = Provider.of<AirportProvider>(
      context,
      listen: false,
    );

    final List<Map<String, dynamic>> visibleRouteData = [];

    for (var route in _mappedRoutes) {
      final visibleLogs = route.logs
          .where((log) => !settings.isLogHidden(log.id))
          .toList();

      if (visibleLogs.isNotEmpty) {
        final visibleTotalTimes = visibleLogs.fold(
          0,
          (sum, log) => sum + log.times,
        );

        visibleRouteData.add({
          'route': route,
          'visibleLogs': visibleLogs,
          'visibleTotalTimes': visibleTotalTimes,
        });
      }
    }

    final visibleIataCodes = <String>{};
    for (final data in visibleRouteData) {
      final route = data['route'] as MappedRoute;
      if (route.representativeLog.departureIata != null)
        visibleIataCodes.add(route.representativeLog.departureIata!);
      if (route.representativeLog.arrivalIata != null)
        visibleIataCodes.add(route.representativeLog.arrivalIata!);
    }

    final List<Marker> visibleMarkers = visibleIataCodes
        .map((iata) {
          final airport = _airportMap[iata];
          if (airport == null || _markerPulse == null) return null;

          final bool isHubHighlighted =
              settings.showHubs && airportProvider.isHub(iata);

          final countryIso = _getIsoCode(airport.country);
          final tooltipMsg = countryIso.isNotEmpty
              ? '${airport.name} (${flagIata(airport.iataCode)}, $countryIso)'
              : '${airport.name} (${flagIata(airport.iataCode)})';

          return Marker(
            width: 20,
            height: 20,
            point: LatLng(airport.latitude, airport.longitude),
            child: Tooltip(
              message: tr(tooltipMsg),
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
                            border: Border.all(color: Colors.white, width: 1.0),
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

    final int totalGradientSteps = 20;
    final int chunkStepSize = 3;
    final double currentOffset = _gradientOffset?.value ?? 0.0;
    final int startStep = (currentOffset * totalGradientSteps).floor();

    final List<Color> animatedGradientColors = [];
    for (int i = 0; i < totalGradientSteps; i++) {
      bool isColor1 = false;
      for (int j = 0; j < chunkStepSize; j++) {
        if ((startStep + j) % totalGradientSteps == i) {
          isColor1 = true;
          break;
        }
      }
      animatedGradientColors.add(
        isColor1 ? settings.routeColor1 : settings.routeColor2,
      );
    }

    final List<Polyline> visiblePolylines = visibleRouteData.expand((data) {
      final route = data['route'] as MappedRoute;
      final visibleTotalTimes = data['visibleTotalTimes'] as int;

      final double strokeWidth = _calculateStrokeWidth(
        visibleTotalTimes,
        settings.useThicknessByFrequency,
      );

      return route.segments.map((segmentPoints) {
        return Polyline(
          points: segmentPoints,
          strokeWidth: strokeWidth,
          gradientColors: animatedGradientColors,
        );
      });
    }).toList();

    final lines = <RouteLine>[
      for (final data in visibleRouteData)
        () {
          final codes = (data['route'] as MappedRoute).routeKey.split('-');
          return RouteLine(
            _airportMap[codes[0]]!,
            _airportMap[codes[1]]!,
            data['visibleTotalTimes'] as int,
          );
        }(),
    ];
    final countries = context.watch<CountryProvider>().allCountries;
    final home =
        _airportMap[airportProvider.currentHubIata] ??
        (lines.isEmpty ? null : lines.first.from);

    RouteMapArt art(FlightRouteStyle style) => RouteMapArt(
      style: style,
      countries: countries,
      routes: lines,
      color1: settings.routeColor1,
      color2: settings.routeColor2,
      home: home,
      hubs: {
        if (settings.showHubs)
          for (final code in visibleIataCodes)
            if (airportProvider.isHub(code)) code,
      },
      thickness: settings.useThicknessByFrequency,
      airportLabel: (a) => '${flagIata(a.iataCode)} · ${a.name}',
    );

    return ListenableBuilder(
      listenable: Listenable.merge([
        FlightDesignPrefs.route,
        SubscriptionService.instance,
      ]),
      builder: (context, _) {
        final style = FlightDesignPrefs.shownRoute;
        final look = RouteLook.of(style);
        final dark = look.dark;
        final top = MediaQuery.paddingOf(context).top;

        Widget round(IconData icon, String tip, VoidCallback onTap, Key key) =>
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Material(
                color: dark ? const Color(0x99000000) : Colors.white,
                shape: const CircleBorder(),
                elevation: dark ? 0 : 2,
                child: IconButton(
                  key: key,
                  tooltip: tr(tip),
                  onPressed: onTap,
                  icon: Icon(
                    icon,
                    color: dark ? Colors.white : const Color(0xFF1F2430),
                  ),
                ),
              ),
            );

        Future<void> choose() async {
          final picked = await showDesignPicker(
            context,
            labels: [for (final s in FlightRouteStyle.values) s.label],
            selected: style.index,
            previewSize: const Size(360, 520),
            preview: (_, i) => art(FlightRouteStyle.values[i]),
            isLocked: (i) =>
                FlightDesignPrefs.isRouteLocked(FlightRouteStyle.values[i]),
          );
          if (picked != null) {
            await FlightDesignPrefs.setRoute(FlightRouteStyle.values[picked]);
          }
        }

        return Scaffold(
          backgroundColor: look.background,
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          style == FlightRouteStyle.street
                              ? _streetMap(visiblePolylines, visibleMarkers)
                              : art(style),
                          Positioned(
                            top: top + 6,
                            left: 8,
                            right: 12,
                            child: Row(
                              children: [
                                if (Navigator.canPop(context))
                                  round(
                                    Icons.arrow_back,
                                    'Back',
                                    () => Navigator.pop(context),
                                    const Key('route-back'),
                                  ),
                                const Spacer(),
                                if (kFlightPlus && lines.length > 1)
                                  round(
                                    Icons.play_arrow_rounded,
                                    'Replay every flight',
                                    () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => FlightReplayScreen(
                                          stats: PassportStats.of(
                                            airlineProvider.allFlightLogs,
                                            _airportMap,
                                            now: DateTime.now(),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Key('route-replay'),
                                  ),
                                NewTagged(
                                  id: 'route_design',
                                  top: -5,
                                  right: -6,
                                  child: round(
                                    Icons.palette_outlined,
                                    'Choose a design',
                                    () {
                                      NewTags.open('route_design');
                                      choose();
                                    },
                                    const Key('route-design'),
                                  ),
                                ),
                                round(
                                  Icons.add,
                                  'Add Flight Log',
                                  () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const AddFlightLogScreen(),
                                    ),
                                  ),
                                  const Key('route-add'),
                                ),
                                round(
                                  Icons.settings,
                                  'Map Settings',
                                  _showSettingsDialog,
                                  const Key('route-settings'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: _routeSheet(settings, airlineProvider, dark),
                    ),
                  ],
                ),
        );
      },
    );
  }

  /// The tile map with street-level zoom.
  Widget _streetMap(List<Polyline> lines, List<Marker> markers) => FlutterMap(
    options: MapOptions(
      interactionOptions: const InteractionOptions(
        flags:
            InteractiveFlag.drag |
            InteractiveFlag.pinchZoom |
            InteractiveFlag.doubleTapZoom,
      ),
      initialCenter: const LatLng(-5, 0),
      initialZoom: 0.5,
      minZoom: 0.5,
      maxZoom: 18.0,
      maxBounds: LatLngBounds(const LatLng(-90, -180), const LatLng(90, 180)),
    ),
    children: [
      MyTileLayer(),
      PolylineLayer(polylines: lines),
      MarkerLayer(markers: markers),
    ],
  );

  Widget _routeSheet(
    FlightMapSettingsProvider settings,
    AirlineProvider airlineProvider,
    bool dark,
  ) {
    final sheet = dark ? const Color(0xFF171E38) : Colors.white;
    final card = dark ? const Color(0xFF232B4A) : const Color(0xFFF4F5F8);
    final ink = dark ? const Color(0xFFE8ECF6) : const Color(0xFF1F2430);
    const grey = Color(0xFF8A8F9C);
    final visible = _mappedRoutes
        .where((r) => r.logs.any((l) => !settings.isLogHidden(l.id)))
        .length;

    Color airlineColor(FlightLog log) => _colorFromHex(
      (airlineOfLog(log, airlineProvider.airlines) ??
              Airline(name: 'Unknown', code: '', themeColorHex: '#6D4AE0'))
          .themeColorHex,
    );

    String known(String? value) =>
        value == null || value == 'Unknown' ? '' : value;

    return Material(
      color: sheet,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      clipBehavior: Clip.antiAlias,
      elevation: 8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr('My Routes'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6D4AE0).withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    tr('$visible Routes'),
                    style: TextStyle(
                      color: dark
                          ? const Color(0xFFB39DFF)
                          : const Color(0xFF6D4AE0),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.fromLTRB(14, 0, 14, 24 + MediaQuery.paddingOf(context).bottom),
              itemCount: _mappedRoutes.length,
              itemBuilder: (context, index) {
                final route = _mappedRoutes[index];
                final codes = route.routeKey.split('-');
                final shown = route.logs
                    .where((l) => !settings.isLogHidden(l.id))
                    .toList();
                final latest = route.representativeLog;
                final times = shown.fold(0, (sum, l) => sum + l.times);
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Material(
                    color: card,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: Theme(
                      data: Theme.of(
                        context,
                      ).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        key: PageStorageKey(route.routeKey),
                        iconColor: grey,
                        collapsedIconColor: grey,
                        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                        leading: Container(
                          width: 5,
                          height: 34,
                          decoration: BoxDecoration(
                            color: shown.isEmpty ? grey : airlineColor(latest),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        minTileHeight: 58,
                        title: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${flagIata(codes[0])}  →  ${flagIata(codes[1])}',
                            style: TextStyle(
                              color: shown.isEmpty ? grey : ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        subtitle: Text(
                          [
                            known(latest.airlineName),
                            if (times > 0) 'x$times',
                          ].where((s) => s.isNotEmpty).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: grey, fontSize: 12),
                        ),
                        children: [
                          for (final log in route.logs)
                            ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.only(
                                left: 16,
                                right: 8,
                              ),
                              minLeadingWidth: 8,
                              leading: CircleAvatar(
                                radius: 4,
                                backgroundColor: settings.isLogHidden(log.id)
                                    ? grey
                                    : airlineColor(log),
                              ),
                              title: Text(
                                '${known(log.airlineName)} ${known(log.flightNumber)}'
                                        .trim()
                                        .isEmpty
                                    ? '--'
                                    : '${known(log.airlineName)} ${known(log.flightNumber)}'
                                          .trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                tr(
                                  '${known(log.date).isEmpty ? '--' : log.date}  •  ${log.times} flight(s)',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: grey),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Transform.scale(
                                    scale: .8,
                                    child: Switch(
                                      value: !settings.isLogHidden(log.id),
                                      activeTrackColor: airlineColor(log),
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      onChanged: (value) => settings
                                          .toggleLogVisibility(log.id, value),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right,
                                    size: 18,
                                    color: grey,
                                  ),
                                ],
                              ),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FlightLogListScreen(
                                    highlightLogId: log.id,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
