import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'package:jidoapp/ads/ad_revenue_logger.dart';
import 'package:jidoapp/services/ad_service.dart';
import 'package:jidoapp/services/subscription_service.dart';

enum RewardedUnlockResult { unlocked, unavailable, dismissed }

/// Locked statistics stay open for the rest of the app session once the user
/// has watched a rewarded video for them. Nothing is persisted on purpose:
/// the unlock is a taste of premium, not a permanent entitlement.
class RewardedUnlockService extends ChangeNotifier {
  RewardedUnlockService._();

  static final RewardedUnlockService instance = RewardedUnlockService._();

  // rewarded_main — separate units for Android and iOS.
  static const String _androidAdUnitId =
      'ca-app-pub-3945470636956441/3552803597';
  static const String _iosAdUnitId = 'ca-app-pub-3945470636956441/7035398704';

  // Google's test rewarded ads, so debug/profile builds never request live ads.
  static const String _androidTestAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _iosTestAdUnitId =
      'ca-app-pub-3940256099942544/1712485313';

  static String get _adUnitId {
    if (!kReleaseMode) {
      return Platform.isIOS ? _iosTestAdUnitId : _androidTestAdUnitId;
    }
    return Platform.isIOS ? _iosAdUnitId : _androidAdUnitId;
  }

  /// False when this platform has no rewarded unit configured.
  static bool get isSupported => _adUnitId.isNotEmpty;

  final Set<String> _unlocked = {};
  RewardedAd? _ad;
  DateTime? _adLoadedAt;
  bool _loading = false;
  bool _waitingForConsent = false;
  int _retryAttempt = 0;
  Timer? _retryTimer;
  static const List<int> _retryDelaysSec = [10, 30, 60];

  bool get isReady => _ad != null;
  bool get isLoading => _loading;

  /// True only while an ad request is actively in flight (not during idle
  /// retry backoff timers), so callers can immediately offer a retry or
  /// fallback when offline or on no-fill.
  bool get isWaiting => _loading;

  // Same limit as the interstitials: an older ad may fail to show.
  static const Duration _maxAdAge = Duration(minutes: 50);

  void _discardStaleAd() {
    if (_ad == null ||
        _adLoadedAt == null ||
        DateTime.now().difference(_adLoadedAt!) <= _maxAdAge) {
      return;
    }
    _ad!.dispose();
    _ad = null;
  }

  bool isUnlocked(String statKey) =>
      SubscriptionService.instance.isPremium || _unlocked.contains(statKey);

  /// Starts loading the next rewarded ad if none is ready. Safe to call often.
  void preload() {
    if (!isSupported) return;
    if (SubscriptionService.instance.isPremium) return;
    _discardStaleAd();
    if (_ad != null || _loading) return;
    // Consent (UMP) and MobileAds.initialize must finish before any request.
    if (!AdService.instance.adsInitialized) {
      if (_waitingForConsent) return;
      _waitingForConsent = true;
      notifyListeners();
      AdService.instance.consentFlowDone.then((_) {
        _waitingForConsent = false;
        if (AdService.instance.adsInitialized) preload();
        notifyListeners();
      });
      return;
    }

    _loading = true;
    _retryTimer?.cancel();
    notifyListeners();

    RewardedAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _ad = ad;
          _adLoadedAt = DateTime.now();
          _loading = false;
          _retryAttempt = 0;
          notifyListeners();
        },
        onAdFailedToLoad: (error) {
          _ad = null;
          _loading = false;
          debugPrint('[RewardedUnlock] failed to load: $error');
          if (_retryAttempt < _retryDelaysSec.length) {
            _retryTimer = Timer(
              Duration(seconds: _retryDelaysSec[_retryAttempt++]),
              preload,
            );
          }
          notifyListeners();
        },
      ),
    );
  }

  /// Shows the rewarded ad and unlocks [statKey] if the user earns the reward.
  Future<RewardedUnlockResult> watchToUnlock(String statKey) async {
    _discardStaleAd();
    final ad = _ad;
    if (ad == null) {
      _retryAttempt = 0;
      preload();
      return RewardedUnlockResult.unavailable;
    }
    _ad = null;

    final completer = Completer<RewardedUnlockResult>();
    var earned = false;

    ad.onPaidEvent = (ad, valueMicros, precision, currencyCode) =>
        AdRevenueLogger.fromPaidEvent(
          ad,
          valueMicros,
          precision,
          currencyCode,
          format: AdRevenueLogger.formatRewarded,
          placement: statKey,
        );

    // Keep the timed interstitial from firing on top of the rewarded video.
    AdService.instance.setUiOverlayActive();
    var overlayActive = true;
    Timer? limit;
    void clearOverlay() {
      limit?.cancel();
      if (!overlayActive) return;
      overlayActive = false;
      AdService.instance.clearUiOverlayActive();
    }

    // The SDK may never report the end: stop waiting like the game ads do.
    limit = Timer(const Duration(minutes: 3), () {
      clearOverlay();
      if (!completer.isCompleted) {
        completer.complete(
          earned
              ? RewardedUnlockResult.unlocked
              : RewardedUnlockResult.dismissed,
        );
      }
    });

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        clearOverlay();
        preload();
        if (!completer.isCompleted) {
          completer.complete(
            earned
                ? RewardedUnlockResult.unlocked
                : RewardedUnlockResult.dismissed,
          );
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('[RewardedUnlock] failed to show: $error');
        ad.dispose();
        clearOverlay();
        preload();
        if (!completer.isCompleted) {
          completer.complete(RewardedUnlockResult.unavailable);
        }
      },
    );

    try {
      await ad.show(
        onUserEarnedReward: (_, __) {
          earned = true;
          _unlocked.add(statKey);
          notifyListeners();
        },
      );
    } catch (_) {
      ad.dispose();
      clearOverlay();
      preload();
      if (!completer.isCompleted)
        completer.complete(
          earned
              ? RewardedUnlockResult.unlocked
              : RewardedUnlockResult.unavailable,
        );
    }
    return completer.future;
  }

  @visibleForTesting
  void unlockForTest(String statKey) {
    _unlocked.add(statKey);
    notifyListeners();
  }

  @visibleForTesting
  void resetForTest() {
    _unlocked.clear();
    notifyListeners();
  }
}
