import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'screen_tracking.dart';

typedef AffiliateClickSink = FutureOr<void> Function(Map<String, Object> data);

/// Records taps that open an affiliate partner's site, one `affiliate_clicks`
/// document per tap. The revenue dashboard ranks cities from these; partners do
/// not report the city. Holds no user or device identifier. How often each link
/// was on screen is in `affiliate_views` ([AffiliateViews]).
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

  /// Short name of the link itself, the same for the view and the tap:
  /// "getyourguide|t181448", "airalo|meraki-mobile-in-7days-5gb",
  /// "hotels_com|Parthenon Hotel Athens, Athens". Null when not a partner's site.
  static String? linkKey(Uri uri) {
    final partner = partnerOf(uri);
    if (partner == null) return null;
    // Tracking links carry the real page in a parameter.
    final inner = uri.queryParameters['u'] ?? uri.queryParameters['landingPage'];
    final page = (inner == null ? null : Uri.tryParse(inner)) ?? uri;
    final path = page.pathSegments.where((s) => s.isNotEmpty).toList();
    final last = path.isEmpty ? 'home' : path.last;
    final name = switch (partner) {
      'getyourguide' => RegExp(r't\d+$').stringMatch(last) ?? last,
      'hotels_com' || 'vrbo' => page.queryParameters['destination'] ?? last,
      'trip_com' => path.isEmpty ? 'home' : path.first,
      'bounce' => 'storage',
      _ => last,
    };
    final key = '$partner|$name';
    return key.length > 100 ? key.substring(0, 100) : key;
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
      'link': linkKey(uri)!,
      'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
      'day': dayOf(DateTime.now()),
    };
    _send('affiliate_clicks', data, debugSink);
  }

  static void _send(String collection, Map<String, Object> data, AffiliateClickSink? test) {
    final sink = test ?? (d) => _firestore(collection, d);
    unawaited(Future<void>.sync(() => sink(data)).catchError((Object e) {
      if (kDebugMode) debugPrint('[AffiliateClick] $e');
    }));
  }

  static Future<void> _firestore(String collection, Map<String, Object> data) async {
    if (kDebugMode) {
      debugPrint('[$collection] $data'); // Our own test builds must not count.
      return;
    }
    if (kIsWeb || !ScreenTracking.enabled) return;
    await FirebaseFirestore.instance
        .collection(collection)
        .add({...data, 'createdAt': FieldValue.serverTimestamp()});
  }
}

/// Counts the partner links a person really saw during one visit to a screen:
/// at least half of the link on screen for a second. Each link counts once per
/// visit, and a visit is one `affiliate_views` document (`links` = link keys), so
/// views of a link = documents that contain its key.
///
/// Create it when the screen opens and [dispose] it when the screen closes. It is
/// also sent when the app goes to the background, which is what tapping a link does.
class AffiliateViews with WidgetsBindingObserver {
  AffiliateViews({required this.city, required this.source}) {
    WidgetsBinding.instance.addObserver(this);
  }

  final String city;
  final String source;
  final _sent = <String>{};
  final _waiting = <String>{};

  @visibleForTesting
  static AffiliateClickSink? debugSink;

  void seen(String url) {
    final uri = Uri.tryParse(url);
    final key = uri == null ? null : AffiliateClick.linkKey(uri);
    if (key != null && !_sent.contains(key)) _waiting.add(key);
  }

  void flush() {
    if (city.isEmpty) return;
    while (_waiting.isNotEmpty) {
      final links = _waiting.take(100).toList(); // firestore.rules limit
      _waiting.removeAll(links);
      _sent.addAll(links);
      AffiliateClick._send('affiliate_views', {
        'city': city.length > 100 ? city.substring(0, 100) : city,
        'source': source,
        'links': links,
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        'day': AffiliateClick.dayOf(DateTime.now()),
      }, debugSink);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) flush();
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    flush();
  }
}
