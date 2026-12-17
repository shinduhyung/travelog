import 'package:flutter/foundation.dart';
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Looks of the flight log list. The order is the order in the picker.
enum FlightLogStyle {
  routeMap('Route Map'),
  boardingPass('Boarding Pass'),
  wallet('Wallet'),
  tracker('Flight Tracker'),
  board('Departures Board'),
  itinerary('Itinerary'),
  vintage('Vintage Ticket'),
  livery('Tail Livery'),
  sky('Sky'),
  logbook('Logbook');

  const FlightLogStyle(this.label);
  final String label;
}

/// Looks of the Flights tab. The order is the order in the picker.
enum FlightMenuStyle {
  nightSheet('Night Map'),
  globe('Globe'),
  bigNumbers('Big Numbers'),
  boarding('Boarding Pass'),
  terminal('Dark Terminal'),
  atlas('Vintage Atlas'),
  roundHub('Round Hub'),
  sky('Sky Gradient');

  const FlightMenuStyle(this.label);
  final String label;
}

/// Map looks of the Route Map. The order is the order in the picker.
enum FlightRouteStyle {
  nightSheet('Night Map'),
  globeNight('Night Globe'),
  globeDay('Blue Marble'),
  atlas('Vintage Atlas'),
  hemispheres('Twin Hemispheres'),
  radar('Home Radar'),
  dots('Dot Matrix'),
  neon('Neon Outline'),
  blueprint('Blueprint'),
  pastel('Pastel Countries'),
  metro('Metro Map'),
  street('Street Map');

  const FlightRouteStyle(this.label);
  final String label;
}

/// The chosen Flights designs, kept on this device.
class FlightDesignPrefs {
  FlightDesignPrefs._();

  static const _logKey = 'flight_log_style';
  static const _menuKey = 'flights_menu_style';
  static const _routeKey = 'flight_route_style';

  static final log = ValueNotifier(FlightLogStyle.routeMap);

  static final menu = ValueNotifier(FlightMenuStyle.nightSheet);

  static final route = ValueNotifier(FlightRouteStyle.nightSheet);

  /// The first four looks of the log list are free.
  static bool isLogLocked(FlightLogStyle style) =>
      !PremiumLock.subscribed && style.index >= 4;

  static const _paidMenus = {FlightMenuStyle.globe};
  static const _paidRoutes = {
    FlightRouteStyle.globeNight,
    FlightRouteStyle.globeDay,
    FlightRouteStyle.radar,
    FlightRouteStyle.dots,
    FlightRouteStyle.metro,
  };

  static bool isMenuLocked(FlightMenuStyle style) =>
      !PremiumLock.subscribed && _paidMenus.contains(style);

  static bool isRouteLocked(FlightRouteStyle style) =>
      !PremiumLock.subscribed && _paidRoutes.contains(style);

  /// What to draw: a saved subscriber design falls back to the default once
  /// the subscription is gone. The saved choice itself is kept.
  static FlightMenuStyle get shownMenu =>
      isMenuLocked(menu.value) ? FlightMenuStyle.nightSheet : menu.value;

  static FlightLogStyle get shownLog =>
      isLogLocked(log.value) ? FlightLogStyle.routeMap : log.value;

  static FlightRouteStyle get shownRoute =>
      isRouteLocked(route.value) ? FlightRouteStyle.nightSheet : route.value;

  static Future<void>? _loading;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    log.value =
        FlightLogStyle.values.asNameMap()[prefs.getString(_logKey)] ??
        log.value;
    menu.value =
        FlightMenuStyle.values.asNameMap()[prefs.getString(_menuKey)] ??
        menu.value;
    route.value =
        FlightRouteStyle.values.asNameMap()[prefs.getString(_routeKey)] ??
        route.value;
  }

  static Future<void> setLog(FlightLogStyle style) async {
    log.value = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_logKey, style.name);
  }

  static Future<void> setMenu(FlightMenuStyle style) async {
    menu.value = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_menuKey, style.name);
  }

  static Future<void> setRoute(FlightRouteStyle style) async {
    route.value = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_routeKey, style.name);
  }
}
