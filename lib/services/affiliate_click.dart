import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'screen_tracking.dart';

typedef AffiliateClickSink = FutureOr<void> Function(Map<String, Object> data);

/// Records taps that open an affiliate partner's site, one `affiliate_clicks`
/// document per tap. The revenue dashboard ranks cities from these; partners do
/// not report the city. Holds no user or device identifier.
class AffiliateClick {
  // Keep the values in step with firestore.rules and the dashboard.
  static const _partners = <String, String>{
    'airalo.pxf.io': 'airalo',
    'airalo.com': 'airalo',
    'omio.sjv.io': 'omio',
    'omio.com': 'omio',
    'getyourguide.com': 'getyourguide',
    'trip.com': 'trip_com',
    'hotels.com': 'hotels_com',
    'vrbo.com': 'vrbo',
    'bounce.com': 'bounce',
  };

  @visibleForTesting
  static AffiliateClickSink? debugSink;

  /// Partner of [uri], or null when it is not a partner's site. Matches whole
  /// domains only: "helsingintuomiokirkko.fi" is not Omio.
  static String? partnerOf(Uri uri) {
    final host = uri.host.toLowerCase();
    for (final e in _partners.entries) {
      if (host == e.key || host.endsWith('.${e.key}')) return e.value;
    }
    return null;
  }

  /// The dashboard's calendar day (Korea time), whatever the phone's time zone.
  @visibleForTesting
  static String dayOf(DateTime t) =>
      t.toUtc().add(const Duration(hours: 9)).toIso8601String().substring(0, 10);

  /// [source] is the screen name. Never throws: recording must not affect the link.
  static void log(Uri uri, {required String city, required String source}) {
    final partner = partnerOf(uri);
    if (partner == null || city.isEmpty) return;
    final data = <String, Object>{
      'city': city.length > 100 ? city.substring(0, 100) : city,
      'partner': partner,
      'source': source,
      'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
      'day': dayOf(DateTime.now()),
    };
    final sink = debugSink ?? _firestore;
    unawaited(Future<void>.sync(() => sink(data)).catchError((Object e) {
      if (kDebugMode) debugPrint('[AffiliateClick] $e');
    }));
  }

  static Future<void> _firestore(Map<String, Object> data) async {
    if (kIsWeb || !ScreenTracking.enabled) return;
    await FirebaseFirestore.instance
        .collection('affiliate_clicks')
        .add({...data, 'createdAt': FieldValue.serverTimestamp()});
  }
}
