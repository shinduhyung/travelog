import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/main.dart' show isOnboardingActive, navigatorKey;
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/screens/new_landmarks_screen.dart';
import 'package:jidoapp/services/ad_service.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/notices/app_open_notice_dialogs.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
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

/// One-time popups for people who already had the app: new landmarks, then the
/// Christmas sale. At most one per app start, each only once per install.
/// Anyone who goes through onboarding never gets them ([skipForNewUser]).
class AppOpenNotices {
  AppOpenNotices._();

  static const landmarksKey = 'notice_new_landmarks_2026_12_seen';
  static const christmasKey = 'notice_christmas_2026_seen';
  static const _saleWait = Duration(seconds: 6);

  static Future<void> skipForNewUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(landmarksKey, true);
    await prefs.setBool(christmasKey, true);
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

  /// Returns true if a popup was shown, so nothing else opens on this start.
  static Future<bool> maybeShow() async {
    final prefs = await SharedPreferences.getInstance();
    final preview = ChristmasCampaign.preview;
    if (preview == 'landmarks_popup' ||
        prefs.getBool(landmarksKey) != true && preview != 'sale_popup') {
      return _showLandmarks(prefs);
    }
    if (prefs.getBool(christmasKey) != true || preview == 'sale_popup') {
      return _showChristmas(prefs);
    }
    return false;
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
      await navigatorKey.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => const NewLandmarksScreen()),
      );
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
    await _markSeen(prefs, christmasKey);
    if (!context.mounted) return false;
    final open = await _dialog(context, ChristmasSaleDialog(offer: offer));
    final home = navigatorKey.currentContext;
    if (open && home != null && home.mounted) {
      await SubscriptionSheet.show(home, triggerContext: 'christmas_popup');
    }
    return true;
  }

  static Future<bool> _dialog(BuildContext context, Widget dialog) async {
    AdService.instance.setUiOverlayActive();
    try {
      return await showDialog<bool>(
            context: context,
            builder: (_) => dialog,
          ) ??
          false;
    } finally {
      AdService.instance.clearUiOverlayActive();
    }
  }
}
