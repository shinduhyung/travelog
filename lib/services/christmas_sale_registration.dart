import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/ad_service.dart';

/// Asks the server whether this person has ever bought Lifetime (on any
/// platform, by account or device) and, when notifications are on, registers
/// this device for the single sale push. The server re-checks before sending.
class ChristmasSaleRegistration {
  ChristmasSaleRegistration._();

  /// true = confirmed no Lifetime, false = owns Lifetime, null = unknown.
  static Future<bool?> sync({required bool ownsLifetime}) async {
    try {
      // AdService loads the device ID a little after the store check starts.
      // Without it the server can't match guest purchases, so don't guess.
      for (var i = 0; i < 40 && AdService.instance.deviceId == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      if (AdService.instance.deviceId == null) return null;
      String? token;
      try {
        final settings = await FirebaseMessaging.instance
            .getNotificationSettings();
        if (settings.authorizationStatus == AuthorizationStatus.authorized ||
            ownsLifetime) {
          token = await FirebaseMessaging.instance.getToken();
        }
      } catch (_) {}
      final result = await FirebaseFunctions.instance
          .httpsCallable(
            'christmasSaleStatus',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 15)),
          )
          .call<Object?>({
            'ownsLifetime': ownsLifetime,
            'deviceId': AdService.instance.deviceId,
            'token': token,
            'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
            'lang': AppLocale.instance.code,
            // Only people who had the app before the sale get the push. A
            // device without a saved date predates date tracking.
            'installedAtMs':
                AdService.instance.assignedAt?.millisecondsSinceEpoch ?? 1,
          });
      final data = result.data;
      return data is Map && data['eligible'] is bool
          ? data['eligible'] as bool
          : null;
    } catch (e) {
      debugPrint('[christmas] status unavailable: ${e.runtimeType}');
      return null;
    }
  }
}
