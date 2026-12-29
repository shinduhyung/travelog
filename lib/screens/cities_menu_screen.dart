// lib/screens/cities_menu_screen.dart

import 'dart:math';
import 'dart:typed_data';

import 'package:jidoapp/widgets/new_tag.dart';
import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/ads/banner_ads.dart' show NavBarBottomSpacer;
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/cities_screen.dart';
import 'package:jidoapp/screens/city_changes_screen.dart';
import 'package:jidoapp/screens/city_map_gallery_screen.dart';
import 'package:jidoapp/screens/cities_share.dart';
import 'package:jidoapp/screens/city_geography_screen.dart';
import 'package:jidoapp/screens/city_overview_stats_screen.dart';
import 'package:jidoapp/screens/city_society_screen.dart';
import 'package:jidoapp/screens/city_specials_screen.dart';
import 'package:jidoapp/screens/top_cities_screen.dart';
import 'package:jidoapp/screens/tourism_screen.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:screenshot/screenshot.dart';

// [추가] 로딩 로고 위젯 임포트

import 'package:jidoapp/services/home_widget_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/screens/login_prompt_screen.dart';
import 'package:jidoapp/utils/premium_access_manager.dart';
import 'package:jidoapp/widgets/bordered_polygon_layer.dart';
import 'package:jidoapp/widgets/map_border_style.dart';

class CitiesMenuScreen extends StatefulWidget {
  const CitiesMenuScreen({super.key});

  @override
  State<CitiesMenuScreen> createState() => _CitiesMenuScreenState();
}

class _CitiesMenuScreenState extends State<CitiesMenuScreen> {
  int _selectedStatIndex = 0;

  // ⭐️ 지도 캡처 컨트롤러
  final ScreenshotController _mapScreenshotController = ScreenshotController();
  bool _isSharing = false;
  bool _widgetUpdated = false;
  int _widgetRetries = 0;

  // 화면별 최초 1회 열람 여부 캐시 (prefs 키: stats_viewed_cities_<index>)
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 3000), _captureAndUpdateWidget);
  }

  /// stats 화면 진입 공통 처리
  Future<void> _handleStatNavigation(BuildContext context) async {
    final index = _selectedStatIndex;
    final isPremiumTier = index >= 3;

    if (isPremiumTier) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.user == null) {
        if (!mounted) return;
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => const LoginPromptScreen(),
        );
        return;
      }
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => statisticsItems[index]['screen']),
    );
  }

  final List<Map<String, dynamic>> statisticsItems = [
    {
      'icon': Icons.emoji_events,
      'title': 'Top Cities',
      'description': 'View detailed statistics',
      'screen': const TopCitiesScreen(),
    },
    {
      'icon': Icons.insights,
      'title': 'General',
      'description': 'View detailed statistics',
      'screen': const CityOverviewStatsScreen(),
    },
    {
      'icon': Icons.groups,
      'title': 'Culture',
      'description': 'View detailed statistics',
      'screen': const CitySocietyScreen(),
    },
    {
      'icon': Icons.tour,
      'title': 'Travel',
      'description': 'View detailed statistics',
      'screen': TourismScreen(),
    },
    {
      'icon': Icons.terrain,
      'title': 'Geography',
      'description': 'View detailed statistics',
      'screen': const CityGeographyStatsScreen(),
    },
    {
      'icon': Icons.auto_awesome,
      'title': 'Specials',
      'description': 'View detailed statistics',
      'screen': const CitySpecialsScreen(),
    },
  ];

  final Map<String, Color> _countryColorMap = {
    'IN': const Color(0xFFFF9933),
    'CN': const Color(0xFFEE1C25),
    'US': const Color(0xFF002868),
    'ID': const Color(0xFFCE1126),
    'PK': const Color(0xFF006643),
    'NG': const Color(0xFF008751),
    'BR': const Color(0xFF009B3A),
    'BD': const Color(0xFF006A4E),
    'RU': const Color(0xFFD52B1E),
    'MX': const Color(0xFF006847),
    'JP': const Color(0xFFBC002D),
    'PH': const Color(0xFF0038A8),
    'CD': const Color(0xFF00A9CE),
    'ET': const Color(0xFF078930),
    'EG': const Color(0xFFCE1126),
    'VN': const Color(0xFFDA251D),
    'IR': const Color(0xFF239F40),
    'TR': const Color(0xFFE30A17),
    'DE': const Color(0xFFDD0000),
    'FR': const Color(0xFF0055A4),
    'GB': const Color(0xFF012169),
    'TZ': const Color(0xFF1EB53A),
    'TH': const Color(0xFF2D2A4A),
    'ZA': const Color(0xFFFFB612),
    'IT': const Color(0xFF009246),
    'KE': const Color(0xFF000000),
    'CO': const Color(0xFFFCD116),
    'SD': const Color(0xFFD21034),
    'MM': const Color(0xFFFECB00),
    'KR': const Color(0xFF0047A0),
    'ES': const Color(0xFFAA151B),
    'DZ': const Color(0xFF006633),
    'AR': const Color(0xFF75AADB),
    'IQ': const Color(0xFFCE1126),
    'UG': const Color(0xFF000000),
    'UA': const Color(0xFF005BBB),
    'CA': const Color(0xFFFF0000),
    'PL': const Color(0xFFDC143C),
    'MA': const Color(0xFFC1272D),
    'UZ': const Color(0xFF0072CE),
    'SA': const Color(0xFF006C35),
    'PE': const Color(0xFFD91023),
    'AF': const Color(0xFF000000),
    'VE': const Color(0xFFFCD116),
    'MY': const Color(0xFF0032A0),
    'GH': const Color(0xFFCF0921),
    'NP': const Color(0xFFDC143C),
    'YE': const Color(0xFFCE1126),
    'AO': const Color(0xFFCE1126),
    'MZ': const Color(0xFF009736),
    'AU': const Color(0xFF00008B),
    'SY': const Color(0xFFCE1126),
    'CI': const Color(0xFFF77F00),
    'MG': const Color(0xFFFC3D32),
    'CM': const Color(0xFF007A5E),
    'NE': const Color(0xFFE05206),
    'ML': const Color(0xFF14B53A),
    'TW': const Color(0xFF000095),
    'BF': const Color(0xFFDE0000),
    'LK': const Color(0xFFFF5F00),
    'EC': const Color(0xFFFFDD00),
    'KZ': const Color(0xFF00AFCA),
    'CL': const Color(0xFFDA291C),
    'RO': const Color(0xFF002B7F),
    'NL': const Color(0xFFFF6700),
    'MW': const Color(0xFF000000),
    'GT': const Color(0xFF4997D0),
    'SO': const Color(0xFF4189DD),
    'TD': const Color(0xFF002664),
    'SN': const Color(0xFF00853F),
    'KH': const Color(0xFF032EA1),
    'ZW': const Color(0xFF009530),
    'RW': const Color(0xFF2060A3),
    'BJ': const Color(0xFF008850),
    'BO': const Color(0xFFD93025),
    'BE': const Color(0xFF000000),
    'CU': const Color(0xFF00529B),
    'TN': const Color(0xFFE70013),
    'HT': const Color(0xFF00209F),
    'GR': const Color(0xFF0D5EAF),
    'CZ': const Color(0xFFD7141A),
    'SE': const Color(0xFF006AA7),
    'PT': const Color(0xFFDA291C),
    'AZ': const Color(0xFF0092BC),
    'DO': const Color(0xFF002D62),
    'HN': const Color(0xFF00BCE4),
    'BI': const Color(0xFF1DB954),
    'AE': const Color(0xFFFF0000),
    'AT': const Color(0xFFED2939),
    'CH': const Color(0xFFFF0000),
    'BG': const Color(0xFF00966E),
    'KG': const Color(0xFFFF0000),
    'TJ': const Color(0xFFCD2027),
    'SL': const Color(0xFF1EB53A),
    'LA': const Color(0xFFCE1126),
    'PG': const Color(0xFFCE1126),
    'SV': const Color(0xFF0047AB),
    'LY': const Color(0xFFE70013),
    'SG': const Color(0xFFED2939),
    'DK': const Color(0xFFC8102E),
    'FI': const Color(0xFF002F6C),
    'NO': const Color(0xFFBA0C2F),
    'IE': const Color(0xFF169B62),
    'OM': const Color(0xFFDC143C),
    'KW': const Color(0xFF007A3D),
    'GE': const Color(0xFFFF0000),
    'HR': const Color(0xFFFF0000),
    'ER': const Color(0xFF1DB954),
    'PA': const Color(0xFF002868),
    'UY': const Color(0xFF75AADB),
    'MN': const Color(0xFFDA2032),
    'QA': const Color(0xFF8A1538),
    'NZ': const Color(0xFF00247D),
    'SK': const Color(0xFF0B4EA2),
    'LB': const Color(0xFFED1C24),
    'PS': const Color(0xFF009639),
    'PR': const Color(0xFFED1C24),
    'LT': const Color(0xFFFDB913),
    'AL': const Color(0xFFDA291C),
    'JO': const Color(0xFF007A3D),
    'EE': const Color(0xFF4891D9),
    'CY': const Color(0xFFD47600),
    'FJ': const Color(0xFF62B5E5),
    'LU': const Color(0xFF00A1DE),
    'IS': const Color(0xFF02529C),
    'MT': const Color(0xFFCF142B),
    'MV': const Color(0xFFD21034),
    'BZ': const Color(0xFF003F87),
    'BH': const Color(0xFFCE1126),
    'GQ': const Color(0xFF3E9A00),
    'GA': const Color(0xFF009F6B),
    'GM': const Color(0xFF1DBE5E),
    'NA': const Color(0xFF003580),
    'BW': const Color(0xFF75AADB),
    'GN': const Color(0xFFCE1126),
    'CF': const Color(0xFF0038A8),
    'CG': const Color(0xFF009543),
    '民間': const Color(0xFF6AB2E7),
    'KM': const Color(0xFF3A75C4),
    'LS': const Color(0xFF00209F),
    'SZ': const Color(0xFF3E5EB8),
    'CV': const Color(0xFF003893),
    'SB': const Color(0xFF0051BA),
    'VU': const Color(0xFF009543),
    'WS': const Color(0xFFCE1126),
    'TO': const Color(0xFFC10000),
    'FM': const Color(0xFF6797D6),
    'KI': const Color(0xFF0032A0),
    'NR': const Color(0xFF002B7F),
    'PW': const Color(0xFF4AADD6),
    'MH': const Color(0xFF0033A0),
    'TV': const Color(0xFF68BBE2),
    'SM': const Color(0xFF74C0E3),
    'LI': const Color(0xFF002B7F),
    'MC': const Color(0xFFCE1126),
    'VA': const Color(0xFFFFE000),
    'AD': const Color(0xFF10069F),
    'IM': const Color(0xFFC8102E),
    'JE': const Color(0xFFDA291C),
    'GG': const Color(0xFFE8112D),
    'FK': const Color(0xFF012169),
    'GL': const Color(0xFFD00C33),
    'AX': const Color(0xFF0064AE),
    'PN': const Color(0xFF012169),
    'WF': const Color(0xFFEF4135),
    'NC': const Color(0xFF0036A7),
    'PF': const Color(0xFFCE1126),
    'PM': const Color(0xFF00267F),
    'BL': const Color(0xFF0055A4),
    'MF': const Color(0xFF0055A4),
    'CW': const Color(0xFF002B7F),
    'SX': const Color(0xFF002B7F),
    'AW': const Color(0xFF4189DD),
    'BM': const Color(0xFFCF142B),
    'VG': const Color(0xFF012169),
    'KY': const Color(0xFF012169),
    'TC': const Color(0xFF012169),
    'VI': const Color(0xFF002868),
    'MS': const Color(0xFF012169),
    'AG': const Color(0xFFCE1126),
    'GD': const Color(0xFFCE1126),
    'LC': const Color(0xFF65C6E8),
    'VC': const Color(0xFF002868),
    'BB': const Color(0xFF00267F),
    'DM': const Color(0xFF006B3F),
    'KN': const Color(0xFF009E49),
    'AI': const Color(0xFF012169),
    'NF': const Color(0xFF008751),
    'CK': const Color(0xFF00247D),
    'NU': const Color(0xFFFCD116),
    'AS': const Color(0xFF002868),
    'GU': const Color(0xFF003C71),
    'MP': const Color(0xFF65C6E8),
    'HK': const Color(0xFFDE2910),
    'MO': const Color(0xFF006747),
    'MU': const Color(0xFFEA2839),
    'FO': const Color(0xFF00559B),
    'SC': const Color(0xFF003F87),
    'CR': const Color(0xFF002B7F),
    'NI': const Color(0xFF0067C6),
    'BS': const Color(0xFF00ABC9),
    'TT': const Color(0xFFE00000),
    'JM': const Color(0xFF009B3A),
    'IL': const Color(0xFF0038B8),
    'KP': const Color(0xFFED1C27),
    'BT': const Color(0xFFFF9933),
    'AM': const Color(0xFFD90012),
    'TL': const Color(0xFFDC241F),
    'BN': const Color(0xFFFCE300),
    'TM': const Color(0xFF009736),
    'SR': const Color(0xFF377E3F),
    'GY': const Color(0xFF009E49),
    'PY': const Color(0xFF0038A8),
    'SS': const Color(0xFF000000),
    'EH': const Color(0xFF00822B),
    'ZM': const Color(0xFF198D00),
    'LR': const Color(0xFF002868),
    'TG': const Color(0xFF006A44),
    'GW': const Color(0xFF009E49),
    'MR': const Color(0xFF00A95C),
    'ST': const Color(0xFF12AD2B),
    'BY': const Color(0xFFCF101A),
    'LV': const Color(0xFF9E3039),
    'MK': const Color(0xFFD20000),
    'XK': const Color(0xFF244AA5),
    'HU': const Color(0xFFCD2A3E),
    'RS': const Color(0xFFC6363C),
    'SI': const Color(0xFF005DAA),
    'ME': const Color(0xFFC40308),
    'BA': const Color(0xFF002395),
    'MD': const Color(0xFF0047AB),
  };

  // ⭐️ 공유 버튼 클릭 시 실행
  Future<void> _handleShare(
    BuildContext context,
    CityProvider cityProvider,
  ) async {
    if (_isSharing) return;

    setState(() => _isSharing = true);

    try {
      // 1. 현재 화면의 지도를 캡처합니다.
      final Uint8List? mapImage = await _mapScreenshotController.capture();
      if (mapImage == null) throw Exception("Failed to capture map");

      // 2. 방문 도시 데이터를 가져옵니다.
      final visitedCities = cityProvider.allCities.where((city) {
        return cityProvider.isVisited(city.name);
      }).toList();

      if (!mounted) return;

      // 3. CitiesShare의 기능을 호출하여 공유를 시작합니다.
      await CitiesShare.share(
        context: context,
        mapImage: mapImage,
        visitedCities: visitedCities,
      );
    } catch (e) {
      debugPrint("Cities Share Error: $e");
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  Future<void> _captureAndUpdateWidget() async {
    if (!HomeWidgetService.isSupported) return;
    if (!mounted || _widgetUpdated) return;
    try {
      final cityProvider = context.read<CityProvider>();
      final visitedCities = cityProvider.allCities
          .where((city) => cityProvider.isVisited(city.name))
          .toList();
      final mapImage = await _mapScreenshotController.capture();
      if (mapImage == null) {
        _retryWidgetUpdate();
        return;
      }
      if (!mounted) return;
      final continentStats = CitiesShare.calculateContinentStats(visitedCities);
      final widgetImage = await ScreenshotController().captureFromWidget(
        CitiesShare.buildStatsLayout(
          context,
          mapImage,
          visitedCities,
          continentStats,
        ),
        context: context,
        pixelRatio: 2.0,
      );
      await HomeWidgetService.updateWidget(
        widgetImage: widgetImage,
        widgetType: WidgetType.cities,
      );
      _widgetUpdated = true;
    } catch (e) {
      debugPrint('❌ cities 위젯 캡처 실패: $e');
      _retryWidgetUpdate();
    }
  }

  // 지도가 아직 준비되지 않았으면 잠시 뒤 다시 시도한다.
  void _retryWidgetUpdate() {
    if (_widgetRetries++ < 5) {
      Future.delayed(const Duration(milliseconds: 3000), _captureAndUpdateWidget);
    }
  }

  Widget _buildStatCategoryChip(BuildContext context, int index) {
    final item = statisticsItems[index];
    final isSelected = _selectedStatIndex == index;
    final primaryColor = Colors.amber;

    return GestureDetector(
      onTap: () => setState(() => _selectedStatIndex = index),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isSelected ? primaryColor : Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Icon(
              item['icon'],
              color: isSelected ? Colors.white : Colors.grey.shade500,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary({
    required int visitedCount,
    required Map<String, int> continentCounts,
    required Color Function(String) continentColor,
    required List<({String iso, String name, int count})> topCountries,
  }) {
    final continents = continentCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    // A continent with very few cities still gets a slice wide enough to tap.
    final minFlex = (continents.fold<int>(0, (sum, e) => sum + e.value) * 0.07).ceil();

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 30, offset: const Offset(0, 10)),
          ],
        ),
        // Same height as the header on the Countries screen, so both maps line up.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.0,
          child: SizedBox(
          height: 149,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(
                height: 88,
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          tr('Cities'),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.grey.shade600, height: 1.1),
                        ),
                        const SizedBox(height: 2),
                        TweenAnimationBuilder<double>(
                          duration: const Duration(milliseconds: 1500),
                          curve: Curves.easeOutExpo,
                          tween: Tween<double>(begin: 0, end: visitedCount.toDouble()),
                          builder: (context, value, child) => Text(
                            tr('${value.toInt()}'),
                            style: TextStyle(
                              fontSize: 60,
                              fontWeight: FontWeight.w900,
                              color: Colors.amber.shade700,
                              height: 1.0,
                              letterSpacing: -2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    // Flags of the countries with the most visited cities, most first.
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (rank, country) in topCountries.indexed)
                              _buildInfoTip(
                                message: '#${rank + 1}  ${tr(country.name)} · ${country.count}',
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 6, top: 10, bottom: 10),
                                  child: Container(
                                    width: 34,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(color: Colors.black.withOpacity(0.1)),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: CountryFlag.fromCountryCode(country.iso),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Visited cities split by continent; tap a slice to see which.
              SizedBox(
                height: 40,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (continents.isEmpty)
                      Expanded(child: Center(child: _barSlice(Colors.grey.shade100, first: true, last: true)))
                    else
                      for (final (i, entry) in continents.indexed)
                        Expanded(
                          flex: entry.value < minFlex ? minFlex : entry.value,
                          child: _buildInfoTip(
                            message: '${tr(entry.key)} · ${entry.value}',
                            child: Container(
                              color: Colors.transparent,
                              alignment: Alignment.center,
                              padding: EdgeInsets.only(right: i == continents.length - 1 ? 0 : 2),
                              child: _barSlice(continentColor(entry.key), first: i == 0, last: i == continents.length - 1),
                            ),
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
    );
  }

  Widget _buildInfoTip({required String message, required Widget child}) {
    return Tooltip(
      message: message,
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 2),
      preferBelow: false,
      verticalOffset: 20,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      textStyle: Theme.of(context)
          .textTheme
          .bodyMedium!
          .copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
      decoration: BoxDecoration(color: const Color(0xFF111827), borderRadius: BorderRadius.circular(10)),
      child: child,
    );
  }

  Widget _barSlice(Color color, {required bool first, required bool last}) {
    const round = Radius.circular(8);
    return Container(
      height: 16,
      width: double.infinity,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.horizontal(left: first ? round : Radius.zero, right: last ? round : Radius.zero),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    const primaryColor = Colors.amber;
    const backgroundColor = Colors.white;

    const double citiesScreenBaseRadius = 2.5;
    final double menuScreenRadius = (citiesScreenBaseRadius * 0.7) / 2;

    return Theme(
      data: Theme.of(context).copyWith(
        primaryColor: primaryColor,
        colorScheme: ColorScheme.fromSwatch(
          primarySwatch: Colors.amber,
        ).copyWith(secondary: Colors.amberAccent),
      ),
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: 0.3,
                child: Image.asset(
                  'assets/icons/app_wallpaper.webp',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Consumer2<CityProvider, CountryProvider>(
                builder: (context, cityProvider, countryProvider, child) {
                  // [수정] Provider 로딩 상태일 때 -> 꽉 찬 비디오 로딩 화면 출력
                  // 이 화면에서 바로 Top Cities 등 통계 화면으로 이동하므로,
                  // 핵심 데이터(isLoading)뿐 아니라 부가 통계(isStatsLoading)까지
                  // 다 끝난 뒤에 보여준다. (그래야 통계 화면에서 0/0으로 안 보임)
                  if (cityProvider.isLoading ||
                      cityProvider.isStatsLoading ||
                      countryProvider.isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final visitedCount = cityProvider.totalVisitedCount;

                  Map<String, int> countryCityCounts = {};

                  cityProvider.visitDetails.forEach((cityName, detail) {
                    final city = cityProvider.getCityDetail(cityName);
                    if (city != null && city.countryIsoA2.isNotEmpty) {
                      final iso = city.countryIsoA2.toUpperCase();
                      countryCityCounts[iso] =
                          (countryCityCounts[iso] ?? 0) + 1;

                    }
                  });

                  final countryNames = {
                    for (final c in countryProvider.allCountries) c.isoA2.toUpperCase(): c.name,
                  };
                  final topCountries = (countryCityCounts.entries.toList()
                        ..sort((a, b) => b.value.compareTo(a.value)))
                      .take(5)
                      .map((e) {
                        final fromCity = cityProvider.allCities
                            .firstWhereOrNull((c) => c.countryIsoA2.toUpperCase() == e.key)
                            ?.country;
                        final name = countryNames[e.key] ??
                            (fromCity == null || fromCity == 'Unknown' ? e.key : fromCity);
                        return (iso: e.key, name: name, count: e.value);
                      })
                      .toList();

                  Map<String, int> continentCounts = {};
                  cityProvider.visitDetails.forEach((cityName, detail) {
                    final city = cityProvider.getCityDetail(cityName);
                    if (city != null) {
                      continentCounts[city.continent] =
                          (continentCounts[city.continent] ?? 0) + 1;
                    }
                  });

                  Color getContinentColor(String continent) {
                    switch (continent) {
                      case 'North America':
                        return Colors.blue.shade400;
                      case 'South America':
                        return Colors.green.shade400;
                      case 'Africa':
                        return Colors.brown.shade400;
                      case 'Europe':
                        return Colors.yellow.shade700;
                      case 'Asia':
                        return Colors.pink.shade300;
                      case 'Oceania':
                        return Colors.purple.shade400;
                      default:
                        return Colors.grey.shade500;
                    }
                  }

                  final visitedCityMarkers = cityProvider.visitedCities
                      .map((cityName) {
                        final cityData = cityProvider.getCityDetail(cityName);
                        if (cityData != null) {
                          return LatLng(cityData.latitude, cityData.longitude);
                        }
                        return null;
                      })
                      .whereType<LatLng>()
                      .toList();

                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Container(
                            clipBehavior: Clip.hardEdge,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.08),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                _buildSummary(
                                  visitedCount: visitedCount,
                                  continentCounts: continentCounts,
                                  continentColor: getContinentColor,
                                  topCountries: topCountries,
                                ),
                                SizedBox(
                                  height: 250,
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        top: 20,
                                        left: -50,
                                        right: -50,
                                        bottom: -80,
                                        child: Screenshot(
                                          controller: _mapScreenshotController,
                                          child: IgnorePointer(
                                            child: FlutterMap(
                                              options: const MapOptions(
                                                initialCenter: LatLng(0, 0),
                                                initialZoom: 0.3,
                                                interactionOptions:
                                                    InteractionOptions(
                                                      flags:
                                                          InteractiveFlag.none,
                                                    ),
                                                backgroundColor: Colors.white,
                                              ),
                                              children: [
                                                BorderedPolygonLayer(
                                                  maxScale: MapBorderStyle.previewMapScale,
                                                  polygons: countryProvider
                                                      .allCountries
                                                      .expand((country) {
                                                        return country.polygonsData.map((
                                                          polygonData,
                                                        ) {
                                                          return Polygon(
                                                            points: polygonData
                                                                .first,
                                                            holePointsList:
                                                                polygonData
                                                                        .length >
                                                                    1
                                                                ? polygonData
                                                                      .sublist(
                                                                        1,
                                                                      )
                                                                : null,
                                                            color: Colors.grey
                                                                .withOpacity(
                                                                  0.15,
                                                                ),
                                                            borderColor:
                                                                Colors.white,
                                                            borderStrokeWidth:
                                                                0.5,
                                                            isFilled: true,
                                                          );
                                                        });
                                                      })
                                                      .toList(),
                                                ),
                                                CircleLayer(
                                                  circles: visitedCityMarkers
                                                      .map(
                                                        (point) => CircleMarker(
                                                          point: point,
                                                          color: primaryColor,
                                                          borderColor:
                                                              primaryColor
                                                                  .withOpacity(
                                                                    0.7,
                                                                  ),
                                                          borderStrokeWidth:
                                                              0.5,
                                                          radius:
                                                              menuScreenRadius,
                                                        ),
                                                      )
                                                      .toList(),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 16,
                                        right: 16,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            GestureDetector(
                                              onTap: () => _handleShare(
                                                context,
                                                cityProvider,
                                              ),
                                              child: Container(
                                                padding: const EdgeInsets.all(
                                                  12,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  shape: BoxShape.circle,
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: Colors.black
                                                          .withOpacity(0.1),
                                                      blurRadius: 12,
                                                      offset: const Offset(
                                                        0,
                                                        4,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                child: _isSharing
                                                    ? const SizedBox(
                                                        width: 26,
                                                        height: 26,
                                                        child: CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          valueColor:
                                                              AlwaysStoppedAnimation<
                                                                Color
                                                              >(Colors.amber),
                                                        ),
                                                      )
                                                    : const Icon(
                                                        Icons.share_rounded,
                                                        color: Colors.amber,
                                                        size: 26,
                                                      ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            // 디자인 구경·공유. 도시 지도 화면에 적용된 디자인과는 따로다.
                                            NewTagged(
                                              id: 'cities_design',
                                              child: GestureDetector(
                                                onTap: () {
                                                  NewTags.open('cities_design');
                                                  openCityMapGallery(context);
                                                },
                                                child: Semantics(
                                                  button: true,
                                                  label: tr('Map design'),
                                                  child: Container(
                                                    padding: const EdgeInsets.all(12),
                                                    decoration: BoxDecoration(
                                                      color: primaryColor.withOpacity(0.15),
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: Icon(Icons.palette_outlined, color: primaryColor, size: 26),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            GestureDetector(
                                                onTap: () {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) => const CitiesScreen(),
                                                    ),
                                                  );
                                                },
                                              child: Container(
                                                padding: const EdgeInsets.all(
                                                  12,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: primaryColor,
                                                  shape: BoxShape.circle,
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: primaryColor
                                                          .withOpacity(0.4),
                                                      blurRadius: 12,
                                                      offset: const Offset(
                                                        0,
                                                        4,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                child: const Icon(
                                                  Icons.add_rounded,
                                                  color: Colors.white,
                                                  size: 26,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (cityProvider.cityChanges != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                            child: Material(
                              color: const Color(0xFFFFF4E5),
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                dense: true,
                                leading: const Icon(Icons.published_with_changes_rounded, color: Color(0xFFF08A24)),
                                title: Text(
                                  tr('City list update'),
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                                ),
                                subtitle: Text(tr('See what changed in your cities')),
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(builder: (_) => const CityChangesScreen()),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 32),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: List.generate(
                                  statisticsItems.length,
                                  (i) => Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: _buildStatCategoryChip(context, i))),
                                ),
                              ),
                              const SizedBox(height: 16),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                transitionBuilder: (child, animation) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0.05, 0),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  );
                                },
                                child: Container(
                                  key: ValueKey<int>(_selectedStatIndex),
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.06),
                                        blurRadius: 16,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: primaryColor.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: Icon(
                                          statisticsItems[_selectedStatIndex]['icon'],
                                          color: primaryColor,
                                          size: 24,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tr(statisticsItems[_selectedStatIndex]['title']),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              tr(statisticsItems[_selectedStatIndex]['description']),
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.grey.shade500,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: primaryColor,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: IconButton(
                                          icon: const Icon(
                                            Icons.arrow_forward_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                          onPressed: () =>
                                              _handleStatNavigation(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const NavBarBottomSpacer(), // nav bar (+ banner) clearance
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
