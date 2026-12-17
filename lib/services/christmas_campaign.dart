import 'dart:io';

import 'package:flutter/foundation.dart';

/// Christmas 2026: dates only, no UI and no store access.
///
/// * Theme (logo, home header): until the new year on the user's own clock.
/// * Sale (50% off Lifetime): 15 Dec 00:00 – 31 Dec 23:59:59 UTC.
///
/// The server also has an on/off switch (app_config/christmas_sale), so both
/// stores can open together once everything is approved.
/// Who may see the sale is decided in `SubscriptionService.christmasOffer`;
/// nothing else should show sale UI from these dates alone.
class ChristmasCampaign {
  ChristmasCampaign._();

  static final DateTime saleStartUtc = DateTime.utc(2026, 12, 15);

  /// Exclusive, so the last second on sale is 31 Dec 23:59:59 UTC.
  static final DateTime saleEndUtc = DateTime.utc(2027);

  /// Debug builds only. Write one of these to files/xmas_preview with
  /// `adb shell run-as` and restart the app: `sale`, `sale_popup` and
  /// `landmarks_popup` (sale, with that app-open popup every time), `free` (sale, shown as a
  /// non-subscriber), `lifetime` (Lifetime owner), `off` (after the season).
  static final String preview = kDebugMode ? _readPreview() : '';

  static String _readPreview() {
    try {
      return File(
        '/data/data/com.ahnlee.jidoapp/files/xmas_preview',
      ).readAsStringSync().trim();
    } catch (_) {
      return '';
    }
  }

  static bool isThemeOn(DateTime localNow) =>
      localNow.year == 2026 && localNow.month == 12;

  static bool isSaleOn(DateTime now) {
    final utc = now.toUtc();
    return !utc.isBefore(saleStartUtc) && utc.isBefore(saleEndUtc);
  }

  /// Travel-level icon (rookie ... legend): the Christmas version while the theme is on.
  static String levelImage(String level) {
    final k = level.toLowerCase();
    return themeActive ? 'assets/christmas/level_$k.png' : 'assets/badge_levels/$k.png';
  }

  static bool get themeActive =>
      preview == 'off' ? false : preview.isNotEmpty || isThemeOn(DateTime.now());

  @visibleForTesting
  static bool debugSaleActive = false;

  static bool get saleActive => preview == 'off'
      ? false
      : preview.isNotEmpty || debugSaleActive || isSaleOn(DateTime.now());

  /// Lifetime ownership must be a confirmed "no" from every source; anything
  /// unknown (offline, store error, server error) hides the sale.
  static bool mayOffer({
    required bool saleActive,
    required bool everOwnedLifetime,
    required bool? storeSaysOwned,
    required bool? serverSaysEligible,
  }) =>
      saleActive &&
      !everOwnedLifetime &&
      storeSaysOwned == false &&
      serverSaysEligible == true;
}
