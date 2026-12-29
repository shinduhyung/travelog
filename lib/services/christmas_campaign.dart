import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:jidoapp/services/new_year_theme.dart';

/// A Lifetime sale with its own store product. The percentage shown comes from
/// the store prices, so it is not written here.
enum SaleSeason {
  christmas('travelog_lifetime_christmas'),
  newYear('travelog_lifetime_newyear');

  const SaleSeason(this.productId);

  final String productId;
}

/// Seasonal campaigns: dates only, no UI and no store access.
///
/// * Christmas theme (logo, home header): until the new year on the user's own
///   clock. The New Year theme is [NewYearTheme].
/// * Christmas sale (50% off Lifetime): 15 Dec 2026 00:00 – 31 Dec 23:59:59 UTC.
/// * New Year sale (30% off Lifetime): 1 Jan 2027 00:00 – 31 Jan 23:59:59 UTC.
///
/// The server also has an on/off switch per sale (app_config/christmas_sale,
/// app_config/newyear_sale), so both stores can open together once everything is approved.
/// Who may see the sale is decided in `SubscriptionService.christmasOffer`;
/// nothing else should show sale UI from these dates alone.
class ChristmasCampaign {
  ChristmasCampaign._();

  static final DateTime saleStartUtc = DateTime.utc(2026, 12, 15);

  /// Exclusive, so the last second on sale is 31 Dec 23:59:59 UTC.
  static final DateTime saleEndUtc = DateTime.utc(2027);

  static final DateTime newYearSaleEndUtc = DateTime.utc(2027, 2);

  /// Debug builds only. Write one of these to files/xmas_preview with
  /// `adb shell run-as` and restart the app: `sale`, `sale_popup` and
  /// `landmarks_popup` (sale, with that app-open popup every time), `free` (sale, shown as a
  /// non-subscriber), `lifetime` (Lifetime owner), `off` (after the season),
  /// `newyear` (theme only), `newyear_sale` and `newyear_popup` (theme and sale),
  /// `newyear_free` (theme and sale, shown as a non-subscriber),
  /// `newyear_update_popup` (the New Year update tour).
  static final String preview = kDebugMode ? _readPreview() : '';

  /// Previews that treat the owner's phone as a non-subscriber's.
  static bool get previewAsFree => preview == 'free' || preview == 'newyear_free';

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

  static SaleSeason? seasonAt(DateTime now) {
    final utc = now.toUtc();
    if (utc.isBefore(saleStartUtc)) return null;
    if (utc.isBefore(saleEndUtc)) return SaleSeason.christmas;
    if (utc.isBefore(newYearSaleEndUtc)) return SaleSeason.newYear;
    return null;
  }

  static bool isSaleOn(DateTime now) => seasonAt(now) != null;

  /// The sale that is on, or null. Previews pick theirs by name.
  static SaleSeason? get season {
    if (preview == 'off' || preview == 'newyear') return null;
    if (preview.startsWith('newyear')) return SaleSeason.newYear;
    if (preview.isNotEmpty) return SaleSeason.christmas;
    return seasonAt(DateTime.now()) ??
        (debugSaleActive ? SaleSeason.christmas : null);
  }

  /// Travel-level icon (rookie ... legend): the Christmas version while the theme is on.
  static String levelImage(String level) {
    final k = level.toLowerCase();
    if (NewYearTheme.active) return 'assets/newyear/level_$k.png';
    return themeActive ? 'assets/christmas/level_$k.png' : 'assets/badge_levels/$k.png';
  }

  static bool get _notChristmas =>
      preview == 'off' || preview.startsWith('newyear');

  static bool get themeActive =>
      _notChristmas ? false : preview.isNotEmpty || isThemeOn(DateTime.now());

  @visibleForTesting
  static bool debugSaleActive = false;

  static bool get saleActive => season != null;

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
