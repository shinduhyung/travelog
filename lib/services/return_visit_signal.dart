import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ad-optimization proxy for "likely subscriber": the user comes back and
/// cold-starts the app again 2–48 hours after their very first launch.
///
/// Subscriptions are too rare (a handful a week) for Meta/Google to optimize
/// on directly. In our 11/02–23 data, every new-device buyer had come back
/// within this window, and these users bought ~8x more often than average,
/// while ~13–15% of installs fire it — enough volume for ad optimization.
///
/// Sent once per install, to Meta (as a standard event so it can be picked
/// in Ads Manager) and to Firebase (importable into Google Ads).
class ReturnVisitSignal {
  static const _prefFirstOpenMs = 'return_visit_first_open_ms';
  static const _prefDone = 'return_visit_signal_done';
  static const minGap = Duration(hours: 2);
  static const maxGap = Duration(hours: 48);

  /// Firebase event name; mark it as a key event in GA4 for Google Ads.
  static const firebaseEvent = 'return_visit_48h';

  /// Meta standard event used as the container for this signal.
  static const metaEvent = 'fb_mobile_achievement_unlocked';

  /// Whether this person had already opened the app before [day]: by the age of
  /// the account, or by the first launch noted on this device. An install with
  /// no first launch noted is older than this signal (December 2026).
  static bool openedBefore(DateTime day, SharedPreferences prefs, {DateTime? accountCreated}) {
    if (accountCreated != null && accountCreated.isBefore(day)) return true;
    final first = prefs.getInt(_prefFirstOpenMs);
    if (first != null) return DateTime.fromMillisecondsSinceEpoch(first).isBefore(day);
    return prefs.getBool(_prefDone) == true;
  }

  /// Call once per cold start, after the device's first-launch state is known.
  static Future<void> onAppStart({
    required bool isFirstLaunch,
    DateTime? now,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefDone) == true) return;
      final at = now ?? DateTime.now();
      final firstMs = prefs.getInt(_prefFirstOpenMs);

      if (firstMs == null) {
        if (isFirstLaunch) {
          await prefs.setInt(_prefFirstOpenMs, at.millisecondsSinceEpoch);
        } else {
          // Existing user updating the app: not a new install, never fire.
          await prefs.setBool(_prefDone, true);
        }
        return;
      }

      final gap = at.difference(DateTime.fromMillisecondsSinceEpoch(firstMs));
      if (gap < minGap) return;
      await prefs.setBool(_prefDone, true);
      if (gap >= maxGap) return;

      final hours = gap.inMinutes / 60.0;
      try {
        await FacebookAppEvents().logEvent(
          name: metaEvent,
          parameters: {
            'fb_description': firebaseEvent,
            'hours_since_first_open': hours.round(),
          },
        );
      } catch (e) {
        debugPrint('[ReturnVisitSignal] Meta error: $e');
      }
      try {
        await FirebaseAnalytics.instance.logEvent(
          name: firebaseEvent,
          parameters: {'hours_since_first_open': hours.round()},
        );
      } catch (e) {
        debugPrint('[ReturnVisitSignal] Firebase error: $e');
      }
      debugPrint('[ReturnVisitSignal] sent after ${hours.toStringAsFixed(1)}h');
    } catch (e) {
      debugPrint('[ReturnVisitSignal] error: $e');
    }
  }
}
