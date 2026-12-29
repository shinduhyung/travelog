// lib/main_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/services/new_year_theme.dart';
import 'package:jidoapp/ads/banner_ads.dart';
import 'package:jidoapp/services/screen_tracking.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/screens/cities_menu_screen.dart';
import 'package:jidoapp/screens/countries_menu_screen.dart';
import 'package:jidoapp/screens/explore_menu_screen.dart';
import 'package:jidoapp/screens/flights_menu_screen.dart';
import 'package:jidoapp/screens/my_trips_tab_screen.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/app_open_notices.dart';
import 'package:jidoapp/widgets/christmas/christmas_header.dart';
import 'package:jidoapp/widgets/new_tag.dart';

class MainScreen extends StatefulWidget {
  final int initialIndex;
  const MainScreen({super.key, this.initialIndex = 0});

  /// Set to a tab index to switch to it from outside (app-open popups).
  static final ValueNotifier<int?> tabRequest = ValueNotifier(null);

  /// The tab on screen.
  static int currentTab = 0;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _selectedIndex;

  List<Widget> get _pages => [
    // Pauses the header's snowfall while another tab is showing.
    TickerMode(
      enabled: _selectedIndex == 0,
      child: const MyTripsTabScreen(),
    ),
    CountriesMenuScreen(isActive: _selectedIndex == 1),
    const CitiesMenuScreen(),
    const ExploreMenuScreen(),
    FlightsMenuScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    MainScreen.currentTab = _selectedIndex;
    NewLandmarks.loadShowNew();
    NewTags.load();
    MainScreen.tabRequest.addListener(_onTabRequest);
  }

  @override
  void dispose() {
    MainScreen.tabRequest.removeListener(_onTabRequest);
    super.dispose();
  }

  void _onTabRequest() {
    final index = MainScreen.tabRequest.value;
    if (index == null) return;
    MainScreen.tabRequest.value = null;
    _onItemTapped(index);
  }

  void _onItemTapped(int index) {
    NewTags.open('tab_${_labels[index]}');
    MainScreen.currentTab = index;
    setState(() => _selectedIndex = index);
  }

  final List<IconData> _icons = [
    Icons.card_travel,
    Icons.public,
    Icons.add_location_alt_rounded,
    Icons.explore,
    Icons.flight_takeoff_rounded,
  ];

  final List<String> _labels = [
    'My Trips',
    'Countries',
    'Cities',
    'Explore',
    'Flights',
  ];

  Color get mintColor => NewYearTheme.active
      ? NewYearTheme.teal
      : ChristmasCampaign.themeActive
      ? ChristmasColors.red
      : const Color(0xFF3DDAD7);

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final Widget scaffold = Scaffold(
      // The status bar strip continues the winter sky of the My Trips header.
      backgroundColor: _selectedIndex != 0
          ? null
          : NewYearTheme.active
          ? NewYearTheme.night
          : ChristmasCampaign.themeActive
          ? ChristmasColors.skyTop
          : null,
      body: SafeArea(
        bottom: false,
        child: AnalyticsScreen(
          name: const ['my_trips_tab', 'countries_menu', 'cities_menu', 'explore_menu', 'flights_menu'][_selectedIndex],
          child: IndexedStack(index: _selectedIndex, children: _pages),
        ),
      ),
      // My Trips runs on behind the bar, so its rounded corners show the page and
      // not the night colour of the status bar strip.
      extendBody: _selectedIndex == 0,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AboveNavBannerSlot(),
              Padding(
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
            child: SizedBox(
              height: 70,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(_icons.length, (index) {
                  final isSelected = _selectedIndex == index;
                  return Flexible(
                    child: GestureDetector(
                    onTap: () => _onItemTapped(index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? mintColor.withOpacity(0.15)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                _icons[index],
                                size: isSelected ? 28 : 24,
                                color: isSelected ? mintColor : Colors.grey,
                              ),
                              if (_labels[index] == 'Explore' ||
                                  _labels[index] == 'Flights')
                                Positioned(
                                  top: -10,
                                  left: 14,
                                  child: IgnorePointer(child: NewTag('tab_${_labels[index]}')),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tr(_labels[index]),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isSelected ? mintColor : Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),
                  );
                }),
              ),
            ),
          ),
            ],
          ),
        ),
      ),
    );
    if (!NewYearTheme.active) return scaffold;
    // Light status bar icons over the night sky of the My Trips header.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _selectedIndex == 0 ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: scaffold,
    );
  }
}
