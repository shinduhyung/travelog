import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/main.dart' show isOnboardingActive, navigatorKey;
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/state_dex.dart' show StateDexRepository;
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/main_screen.dart';
import 'package:jidoapp/screens/top_picks_menu_screen.dart';
import 'package:jidoapp/screens/unesco_sites_screen.dart';
import 'package:jidoapp/widgets/direct_add_coach.dart';
import 'package:jidoapp/widgets/notices/design_coach.dart';
import 'package:jidoapp/widgets/notices/new_year_notices.dart';
import 'package:jidoapp/widgets/notices/update_intro_dialog.dart';
import 'package:jidoapp/screens/city_changes_screen.dart';
import 'package:jidoapp/screens/new_cities_screen.dart';
import 'package:jidoapp/screens/new_landmarks_screen.dart';
import 'package:jidoapp/screens/state_art_screen.dart' show StateArt;
import 'package:jidoapp/screens/top_landmarks_screen.dart';
import 'package:jidoapp/services/ad_service.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/return_visit_signal.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/notices/app_open_notice_dialogs.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Landmarks added in the December 2026 update, in `all_landmarks.json` names.
class NewLandmarks {
  NewLandmarks._();
  static const asset = 'assets/new_landmarks_2026_12.json';
  static const _openedKey = 'new_landmarks_2026_12_opened';

  /// Drives the NEW tags on Explore. True until the list has been opened once;
  /// never for people who just joined, to whom everything is new.
  static final ValueNotifier<bool> showNew = ValueNotifier(false);

  static Future<void> loadShowNew() async {
    final prefs = await SharedPreferences.getInstance();
    showNew.value = prefs.getBool(_openedKey) != true;
  }

  static Future<void> markOpened() async {
    if (ChristmasCampaign.preview == 'landmarks_popup') return; // debug only
    showNew.value = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_openedKey, true);
  }

  static Future<Set<String>> names() async =>
      (jsonDecode(await rootBundle.loadString(asset)) as List)
          .cast<String>()
          .toSet();

  /// Countries by ISO code, skipping entries without a flag (N. Cyprus shares
  /// CYP with Cyprus).
  static Map<String, Country> byIso(Iterable<Country> countries) => {
    // The app leaves Antarctica out of its country list, but it has landmarks.
    'ATA': _place('Antarctica', 'AQ', 'ATA'),
    for (final c in countries)
      if (c.isoA2.length == 2) c.isoA3: c,
  };

  static Country _place(String name, String isoA2, String isoA3) => Country(
    name: name,
    isoA2: isoA2,
    isoA3: isoA3,
    populationEst: 0,
    gdpMd: 0,
    polygonsData: const [],
    area: 0,
    avgTemp: 0,
    avgPrecipitation: 0,
    islandCount: 0,
    coastlineLength: 0,
    lakeCount: 0,
    elevationHighest: 0,
    elevationAverage: 0,
    centroidLat: 0,
    northLat: 0,
    southLat: 0,
    capitalLat: 0,
    isTerritory: true,
    countryPopularity: 0,
  );
}

/// One-time popups for people who already had the app. The New Year update goes
/// first and takes the place of the Christmas one for anyone who missed it: Trip
/// Logs, StateDex and Cities, each of which can simply be closed. Only the last
/// asks for a yes, and only when the traveller's own cities change.
///
/// The Christmas update popup: "no thanks" drops everything after it, otherwise the [_tour] of
/// what changed runs through, each popup waiting until the screen the one before
/// it led to has been left. On later starts, the new landmarks or the Christmas
/// sale popup, at most one. Each is shown only once per install, and anyone who
/// goes through onboarding never gets them ([skipForNewUser]).
class AppOpenNotices {
  AppOpenNotices._();

  static const landmarksKey = 'notice_new_landmarks_2026_12_seen';
  static const christmasKey = 'notice_christmas_2026_seen';
  static const newYearSaleKey = 'notice_newyear_sale_2027_seen';

  /// Each sale's popup is shown once, so it has its own key.
  static String get _saleKey => ChristmasCampaign.season == SaleSeason.newYear
      ? newYearSaleKey
      : christmasKey;
  static const topLandmarksKey = 'notice_top_landmarks_350_seen';
  static const citiesKey = 'notice_new_cities_2026_12_seen';
  static const topPicksKey = 'notice_top_picks_2026_12_seen';
  static const mapsKey = 'notice_world_maps_2026_12_seen';
  static const flightsKey = 'notice_flights_2026_12_seen';
  static const unescoKey = 'notice_unesco_2026_12_seen';
  static const introKey = 'notice_update_intro_2026_12_seen';

  /// The New Year 2027 update.
  static const newYearKey = 'notice_update_2027_01_seen';
  static const newYearTripsKey = 'notice_trip_logs_2027_01_seen';
  static const newYearStatesKey = 'notice_statedex_2027_01_seen';
  static const newYearCitiesKey = 'notice_city_list_2027_01_seen';
  static const _newYearKeys = [newYearKey, newYearTripsKey, newYearStatesKey, newYearCitiesKey];

  /// The New Year tour is for people who used the app before this day.
  static final newYearDay = DateTime(2027);
  static bool _running = false;

  /// First rank added when Top Landmarks grew from 250 to 350.
  static const topLandmarksFirstNewRank = 251;
  static const _saleWait = Duration(seconds: 6);

  static Future<void> skipForNewUser() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in [..._newYearKeys, introKey, landmarksKey, _saleKey, ..._tour.keys]) {
      await prefs.setBool(key, true);
    }
    await NewLandmarks.markOpened();
  }

  /// The home screen, when nothing else (tutorial, screen, dialog) is in front.
  static BuildContext? _home() {
    if (isOnboardingActive || AdService.instance.isTutorialActive) return null;
    final nav = navigatorKey.currentState;
    final context = navigatorKey.currentContext;
    if (nav == null || context == null || !context.mounted || nav.canPop()) {
      return null;
    }
    return context;
  }

  /// The update tour, in the order shown.
  static final Map<String, Future<bool> Function(SharedPreferences)> _tour = {
    topLandmarksKey: _showTopLandmarks,
    topPicksKey: _showTopPicks,
    mapsKey: _showMaps,
    flightsKey: _showFlights,
    unescoKey: _showUnesco,
    citiesKey: _showCities,
  };

  /// Returns true if a popup was shown, so nothing else opens on this start.
  static Future<bool> maybeShow() async {
    if (_running) return true;
    _running = true;
    try {
      return await _show();
    } finally {
      _running = false;
    }
  }

  static Future<bool> _show() async {
    final prefs = await SharedPreferences.getInstance();
    final preview = ChristmasCampaign.preview;
    if (preview == 'top_popup') return _showTopLandmarks(prefs);
    if (preview == 'cities_popup') return _showCities(prefs);
    if (preview == 'city_changes_popup') return _showCityUpdate(prefs);
    if (preview == 'newyear_update_popup') return _showNewYear(prefs);
    if (preview == 'landmarks_popup') return _showLandmarks(prefs);
    if (preview == 'sale_popup' || preview == 'newyear_popup') {
      return _showChristmas(prefs);
    }

    if (await _showNewYear(prefs)) return true;

    var shown = false;
    if (prefs.getBool(introKey) != true) {
      final context = _home();
      if (context == null) return false;
      // Everything counts as seen before the popup opens, so it can never come
      // back, even if the app is closed while it is up. Saying yes puts the
      // tour back.
      for (final key in [introKey, landmarksKey, ..._tour.keys]) {
        await _markSeen(prefs, key);
      }
      if (!context.mounted) return false;
      if (!await _dialog(context, const UpdateIntroDialog(), dismissible: false)) {
        return true;
      }
      for (final key in _tour.keys) {
        await prefs.remove(key);
      }
      shown = true;
    }
    for (final MapEntry(:key, value: show) in _tour.entries) {
      if (prefs.getBool(key) == true) continue;
      if (shown) await _waitForHome();
      // False when its data is not loaded: it stays unseen for the next start.
      if (await show(prefs)) shown = true;
    }
    if (shown) return true;

    if (prefs.getBool(landmarksKey) != true) return _showLandmarks(prefs);
    if (prefs.getBool(_saleKey) != true) return _showChristmas(prefs);
    return false;
  }

  /// Until the user is back from wherever the last popup took them.
  static Future<void> _waitForHome() async {
    do {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    } while (_home() == null);
  }

  static Future<void> _push(Widget screen) async {
    await navigatorKey.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  /// The `*_popup` debug previews repeat and leave the real state alone.
  static Future<void> _markSeen(SharedPreferences prefs, String key) async {
    if (!ChristmasCampaign.preview.endsWith('_popup')) {
      await prefs.setBool(key, true);
    }
  }

  static Future<bool> _showLandmarks(SharedPreferences prefs) async {
    final names = await NewLandmarks.names();
    final context = _home();
    if (context == null) return false;
    await _markSeen(prefs, landmarksKey);
    if (!context.mounted) return false;
    final open = await _dialog(context, NewLandmarksDialog(names: names));
    if (open) {
      await _push(const NewLandmarksScreen());
    }
    return true;
  }

  static Future<bool> _showTopLandmarks(SharedPreferences prefs) async {
    final context = _home();
    if (context == null) return false;
    final ranked = context.read<LandmarksProvider>().allLandmarks.where((l) => l.global_rank > 0);
    final total = ranked.length;
    final added = ranked.where((l) => l.global_rank >= topLandmarksFirstNewRank).length;
    if (added == 0) return false; // landmark data not loaded yet
    await _markSeen(prefs, topLandmarksKey);
    if (!context.mounted) return false;
    final open = await _dialog(context, TopLandmarksAddedDialog(added: added, total: total));
    if (open) {
      await _push(
        TopLandmarksScreen(
          minRank: topLandmarksFirstNewRank,
          title: tr('New in Top Landmarks'),
        ),
      );
    }
    return true;
  }

  static Future<bool> _showCities(SharedPreferences prefs) async {
    final entries = await NewCities.entries();
    final context = _home();
    if (context == null) return false;
    final cities = NewCities.match(entries, context.read<CityProvider>().allCities);
    if (cities.isEmpty) return false; // city data not loaded yet
    await _markSeen(prefs, citiesKey);
    if (!context.mounted) return false;
    final open = await _dialog(context, NewCitiesDialog(cities: cities));
    if (open) {
      await _push(const NewCitiesScreen());
    }
    return true;
  }

  static bool _wasHereBeforeNewYear(SharedPreferences prefs) {
    DateTime? created;
    try {
      created = FirebaseAuth.instance.currentUser?.metadata.creationTime;
    } catch (_) {} // no Firebase: the first launch on this device decides
    return ReturnVisitSignal.openedBefore(newYearDay, prefs, accountCreated: created);
  }

  /// The New Year tour, for people who had the app before the New Year, on one
  /// start only: closing the app in the middle of it drops the rest too. The
  /// city list is the exception: everyone gets it, even after a skip, and it
  /// comes back on the next start until it has been on the screen.
  static Future<bool> _showNewYear(SharedPreferences prefs) async {
    final preview = ChristmasCampaign.preview == 'newyear_update_popup';
    if (StateDexRepository.enabled) StateArt.countries(); // 뒤에 뜰 알림창의 Art Map 나라 수(기다리지 않는다)
    final seen = prefs.getBool(newYearKey) == true;
    if (!preview && (seen || !_wasHereBeforeNewYear(prefs))) {
      // Skipped, or the app was closed, before the cities came up.
      final owed = seen && prefs.getBool(newYearCitiesKey) != true;
      return _showCityUpdate(prefs, askOnly: !owed);
    }
    if (_home() == null) return false;
    // All of it but the cities counts as seen before anything opens, so it can
    // never come back.
    for (final key in [..._newYearKeys, introKey, landmarksKey, ..._tour.keys]) {
      if (key == newYearCitiesKey) continue;
      await _markSeen(prefs, key);
    }
    for (final dialog in <Widget>[
      NewYearIntroDialog(states: StateDexRepository.enabled, cities: cityListV2Enabled || cityListV2Active),
      const TripLogsNoticeDialog(),
      const TripVideoNoticeDialog(),
      if (StateDexRepository.enabled) const StateDexNoticeDialog(),
    ]) {
      if (_home() == null) await _waitForHome();
      final context = _home();
      if (context == null || !context.mounted) return true;
      if (await _choose(context, dialog) == NoticeChoice.next) continue;
      break; // skipped: the cities still follow
    }
    await _waitForHome();
    await _showCityUpdate(prefs);
    return true;
  }

  static Future<NoticeChoice> _choose(BuildContext context, Widget dialog) async {
    AdService.instance.setUiOverlayActive();
    try {
      return await showDialog<NoticeChoice>(
            context: context,
            barrierDismissible: false,
            builder: (_) => dialog,
          ) ??
          NoticeChoice.close;
    } finally {
      AdService.instance.clearUiOverlayActive();
    }
  }

  /// Two pages: what is new in the city list, then, for those with such cities
  /// in their record, what it changes for them. The second needs their yes, which is kept
  /// with the account; until then both come back on the next start. With
  /// [askOnly], nothing is shown to those it changes nothing for.
  static Future<bool> _showCityUpdate(SharedPreferences prefs, {bool askOnly = false}) async {
    if (!cityListV2Enabled && CityListV2.current == null) return false;
    final context = _home();
    if (context == null) return false;
    final cities = context.read<CityProvider>();
    // A long record on a slow line still has to be asked about today.
    for (var i = 0; i < 200 && cities.isLoading; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (cities.isLoading) return false;
    final list = CityListV2.current;
    if (list == null) return false;
    final preview = ChristmasCampaign.preview.endsWith('_popup');
    final changes = cities.cityChanges;
    final ask = changes != null && (preview || !changes.seen);
    if (!ask && askOnly) return false;

    // Wherever they went while it loaded, they still see it.
    if (_home() == null) await _waitForHome();
    var home = _home();
    if (home == null) return false;
    await _markSeen(prefs, newYearCitiesKey);
    if (!home.mounted) return false;
    await _choose(
      home,
      CityListNoticeDialog(
        cities: list.cities.length,
        places: {for (final c in list.cities) c.iso}.length,
        more: ask,
      ),
    );
    if (!ask) return true;

    home = navigatorKey.currentContext;
    if (home == null || !home.mounted) return true;
    final bool agreed;
    if (cityChangesNeedConsent(changes)) {
      agreed = await agreeToCityChanges(home, changes);
    } else {
      // Only names: nothing to agree to.
      agreed = !await _dialog(
        home,
        CityChangesDialog(
          changes: changes,
          now: cities.totalVisitedCount,
          isoOf: (key) => cities.getCityDetail(key)?.countryIsoA2,
        ),
      );
    }
    if (agreed) {
      if (!preview) await cities.markCityChangesSeen();
    } else {
      await _push(const CityChangesScreen());
    }
    return true;
  }

  static Future<bool> _showChristmas(SharedPreferences prefs) async {
    final sub = SubscriptionService.instance;
    // The offer needs the store and the server; it stays null for Lifetime
    // owners and whenever either of them has not said the sale is allowed.
    final deadline = DateTime.now().add(_saleWait);
    while (sub.christmasOffer == null) {
      if (!ChristmasCampaign.saleActive ||
          sub.christmasRuledOut ||
          DateTime.now().isAfter(deadline)) {
        return false;
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    final context = _home();
    final offer = sub.christmasOffer;
    if (context == null || offer == null) return false;
    await _markSeen(
      prefs,
      offer.season == SaleSeason.newYear ? newYearSaleKey : christmasKey,
    );
    if (!context.mounted) return false;
    final open = await _dialog(context, ChristmasSaleDialog(offer: offer));
    final home = navigatorKey.currentContext;
    if (open && home != null && home.mounted) {
      await SubscriptionSheet.show(home, triggerContext: 'christmas_popup');
    }
    return true;
  }

  static Future<bool> _showTopPicks(SharedPreferences prefs) async {
    final context = _home();
    if (context == null) return false;
    await _markSeen(prefs, topPicksKey);
    if (!context.mounted) return false;
    if (await _dialog(context, const TopPicksUpdatedDialog())) {
      await _push(const TopPicksMenuScreen());
    }
    return true;
  }

  static Future<bool> _showMaps(SharedPreferences prefs) async {
    final context = _home();
    if (context == null) return false;
    await _markSeen(prefs, mapsKey);
    if (!context.mounted) return false;
    if (await _dialog(context, const WorldMapsDialog())) {
      await _coachDesignButton(
        tab: 1,
        target: DesignCoach.countries,
        emoji: '🗺️',
        title: tr('New world maps'),
        body: tr('Tap the palette button to see the new maps.'),
      );
    }
    return true;
  }

  static Future<bool> _showFlights(SharedPreferences prefs) async {
    final context = _home();
    if (context == null) return false;
    await _markSeen(prefs, flightsKey);
    if (!context.mounted) return false;
    if (await _dialog(context, const FlightsUpdatedDialog())) {
      await _coachDesignButton(
        tab: 4,
        target: DesignCoach.flights,
        emoji: '✈️',
        title: tr('New flight designs'),
        body: tr('Tap the palette button to see the new designs.'),
      );
    }
    return true;
  }

  /// Switches to [tab], points at its design button and, if tapped, opens the
  /// picker. Returns once the picker has closed or, when it was not tapped,
  /// once the user has left the tab, so the next popup never covers it.
  static Future<void> _coachDesignButton({
    required int tab,
    required DesignTarget target,
    required String emoji,
    required String title,
    required String body,
  }) async {
    MainScreen.tabRequest.value = tab;
    // The tab may still be loading its data.
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (target.key.currentContext != null) break;
    }
    final context = _home();
    var tapped = false;
    AdService.instance.setUiOverlayActive();
    try {
      tapped = context != null && true == await DirectAddCoach.spotlight(
        context,
        targetKey: target.key,
        step: 1,
        totalSteps: 1,
        emoji: emoji,
        title: title,
        body: body,
      );
      if (tapped) await target.open?.call();
    } finally {
      AdService.instance.clearUiOverlayActive();
    }
    while (!tapped && MainScreen.currentTab == tab) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  static Future<bool> _showUnesco(SharedPreferences prefs) async {
    final context = _home();
    if (context == null) return false;
    final sites = context.read<UnescoProvider>().allSites;
    if (sites.isEmpty) return false; // site data not loaded yet
    await _markSeen(prefs, unescoKey);
    if (!context.mounted) return false;
    if (await _dialog(context, UnescoUpdatedDialog(sites: sites))) {
      await _push(const UnescoSitesScreen());
    }
    return true;
  }

  static Future<bool> _dialog(
    BuildContext context,
    Widget dialog, {
    bool dismissible = true,
  }) async {
    AdService.instance.setUiOverlayActive();
    try {
      return await showDialog<bool>(
            context: context,
            barrierDismissible: dismissible,
            builder: (_) => dialog,
          ) ??
          false;
    } finally {
      AdService.instance.clearUiOverlayActive();
    }
  }
}
