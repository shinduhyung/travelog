import 'dart:io';
import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:jidoapp/services/ad_service.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/christmas_sale_registration.dart';

/// A user's current premium tier, for UI theming purposes (see
/// [SubscriptionService.activePlanKind]).
enum PremiumPlanKind { none, monthly, yearly, lifetime }

/// The Christmas Lifetime deal: the half-price product and the regular one it
/// is compared with. Both prices come from the store.
class ChristmasOffer {
  const ChristmasOffer({
    required this.sale,
    required this.regular,
    this.season = SaleSeason.christmas,
  });

  final SaleSeason season;

  final ProductDetails sale;
  final ProductDetails regular;

  String get untilLabel =>
      season == SaleSeason.newYear ? 'Until Jan 31' : 'Until Dec 31';

  String get disclosure => season == SaleSeason.newYear
      ? 'One-time payment. No recurring charges. New Year price ends Jan 31, 23:59 UTC.'
      : 'One-time payment. No recurring charges. Christmas price ends Dec 31, 23:59 UTC.';

  int get percentOff =>
      ((1 - sale.rawPrice / regular.rawPrice) * 100).round();
}

class SubscriptionService extends ChangeNotifier {
  SubscriptionService._();

  static final SubscriptionService instance = SubscriptionService._();

  // ─── Product IDs ──────────────────────────────────────────────────────
  // Legacy yearly is kept forever so existing subscribers keep renewing at
  // their original price — the store auto-renews them on this SKU with no
  // migration needed. New users never see this product; they see kYearlyId.
  static const String kLegacyYearlyId = 'travelog_premium_yearly';
  static const String kYearlyId = 'travelog_premium_yearly_v2';
  static const String kMonthlyId = 'travelog_premium_monthly';
  static const String kLifetimeId = 'travelog_lifetime';

  /// Same entitlement as [kLifetimeId] at half price, sold only during the
  /// Christmas sale. Keep recognising it forever: buyers own it.
  static const String kLifetimeChristmasId = 'travelog_lifetime_christmas';

  /// The New Year sale's product; same rule, recognised forever.
  static const String kLifetimeNewYearId = 'travelog_lifetime_newyear';

  static const Set<String> lifetimeIds = {
    kLifetimeId,
    kLifetimeChristmasId,
    kLifetimeNewYearId,
  };

  static const String _prefKeyIsPremium = 'is_premium';
  static const String _prefKeyHasEverBeenPremium = 'has_ever_been_premium';
  static const String _prefKeyActiveProductId = 'active_product_id';
  static const String _prefKeyIsLifetime = 'is_lifetime';

  /// Set once Lifetime has been seen on this device and never cleared, so the
  /// sale stays hidden even if the entitlement later can't be read.
  static const String _prefKeyEverLifetime = 'ever_owned_lifetime';

  static const bool _debugForceNonPremium =
      false; // [디버깅용] true로 두면 실제 구독 상태와 무관하게 항상 비구독으로 취급됨. 프리미엄 뱃지 잠금 UI 테스트 끝나면 반드시 false로 되돌릴 것.

  // TikTok Android Native SDK와 연결하는 통로
  static const MethodChannel _tiktokChannel = MethodChannel(
    'com.ahnlee.jidoapp/tiktok_events',
  );

  final InAppPurchase _iap = InAppPurchase.instance;

  final FacebookAppEvents _facebookAppEvents = FacebookAppEvents();

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  StreamSubscription<User?>? _saleAuthSubscription;
  String? _saleCheckedUid;
  SaleSeason? _saleCheckedSeason;

  bool _isPremium = false;
  bool _hasEverBeenPremium = false;
  bool _isLifetime = false;
  String? _activeProductId;
  bool _isLoading = false;
  bool _isAvailable = false;

  /// Queried product details keyed by product id. Replaces the old single
  /// `_productDetails` field now that there are up to 3 purchasable
  /// products visible to any one user (yearly-or-legacy, monthly, lifetime).
  final Map<String, ProductDetails> _productDetailsById = {};

  bool get isPremium => !ChristmasCampaign.previewAsFree && _isPremium;

  bool get hasEverBeenPremium =>
      !ChristmasCampaign.previewAsFree && _hasEverBeenPremium;

  bool get isLifetime => !ChristmasCampaign.previewAsFree && _isLifetime;

  bool _everOwnedLifetime = false;

  /// What the store said about Lifetime this session; null = not confirmed.
  bool? _storeSaysLifetimeOwned;

  /// What the server's order records say; null = not confirmed.
  bool? _serverSaysSaleEligible;

  /// The sale is certainly not for this user, so there is no point waiting.
  bool get christmasRuledOut =>
      _isLifetime ||
      _everOwnedLifetime ||
      _storeSaysLifetimeOwned == true ||
      _serverSaysSaleEligible == false;

  /// The seasonal deal, or null when it must not be shown. This is the ONLY
  /// gate for sale UI: it needs a confirmed "no Lifetime" from this device,
  /// the store and the server, so owners never see it, even for a moment
  /// after a reinstall or while offline.
  ChristmasOffer? get christmasOffer {
    if (isLifetime) return null;
    if (const {'sale', 'sale_popup', 'landmarks_popup', 'free'}.contains(ChristmasCampaign.preview)) {
      return _previewOffer(SaleSeason.christmas, 34.99);
    }
    if (const {'newyear_sale', 'newyear_popup', 'newyear_free'}.contains(ChristmasCampaign.preview)) {
      return _previewOffer(SaleSeason.newYear, 48.99);
    }
    if (ChristmasCampaign.saleActive) {
      final activeSeason = ChristmasCampaign.season;
      if (activeSeason != null &&
          (!_productDetailsById.containsKey(activeSeason.productId) ||
              _saleCheckedSeason != activeSeason) &&
          !_saleCheckRunning) {
        unawaited(
          ensureStoreLoaded().then((_) => refreshChristmasEligibility()),
        );
      }
    }
    if (!ChristmasCampaign.mayOffer(
      saleActive: ChristmasCampaign.saleActive,
      everOwnedLifetime: _everOwnedLifetime,
      storeSaysOwned: _storeSaysLifetimeOwned,
      serverSaysEligible: _serverSaysSaleEligible,
    )) {
      return null;
    }
    final season = ChristmasCampaign.season!;
    final sale = _productDetailsById[season.productId];
    final regular = _productDetailsById[kLifetimeId];
    if (sale == null || regular == null) return null;
    if (sale.currencyCode != regular.currencyCode ||
        sale.rawPrice >= regular.rawPrice) {
      return null;
    }
    return ChristmasOffer(sale: sale, regular: regular, season: season);
  }

  // Placeholder prices for screenshots, debug builds only.
  static ChristmasOffer _previewOffer(SaleSeason season, double price) => ChristmasOffer(
    season: season,
    sale: ProductDetails(
      id: season.productId,
      title: '',
      description: '',
      price: '\$$price',
      rawPrice: price,
      currencyCode: 'USD',
    ),
    regular: ProductDetails(
      id: kLifetimeId,
      title: '',
      description: '',
      price: r'$69.99',
      rawPrice: 69.99,
      currencyCode: 'USD',
    ),
  );

  bool _saleCheckRunning = false;

  /// Whether the store lists a Lifetime purchase; null when it can't say.
  Future<bool?> _storeOwnsLifetime() async {
    if (Platform.isAndroid) {
      final past = await _iap
          .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
          .queryPastPurchases();
      if (past.error != null) return null;
      return past.pastPurchases.any((p) => lifetimeIds.contains(p.productID));
    }
    if (!Platform.isIOS || !InAppPurchaseStoreKitPlatform.isStoreKit2Enabled) {
      return null;
    }
    final transactions = await SK2Transaction.transactions();
    return transactions.any((t) => lifetimeIds.contains(t.productId));
  }

  /// Confirms with the store and then the server that this person has no Lifetime.
  Future<void> refreshChristmasEligibility() async {
    if (!_isAvailable || _saleCheckRunning) return;
    if (ChristmasCampaign.preview.isNotEmpty || !ChristmasCampaign.saleActive) {
      return;
    }
    _saleCheckRunning = true;
    try {
      final owned = await _storeOwnsLifetime().timeout(
        _entitlementCheckTimeout,
      );
      if (owned == null) return;
      _storeSaysLifetimeOwned = owned;
      if (owned) await _rememberLifetime();
      // Repeat if the signed-in account changed while the server was asked.
      String? uid;
      bool? eligible;
      do {
        uid = FirebaseAuth.instance.currentUser?.uid;
        eligible = await ChristmasSaleRegistration.sync(
          ownsLifetime: owned || _isLifetime || _everOwnedLifetime,
        );
      } while (uid != FirebaseAuth.instance.currentUser?.uid);
      _saleCheckedUid = uid;
      _saleCheckedSeason = ChristmasCampaign.season;
      _serverSaysSaleEligible = eligible;
    } catch (e) {
      debugPrint('[SubscriptionService] sale check failed: $e — no sale');
    } finally {
      _saleCheckRunning = false;
      notifyListeners();
    }
  }

  Future<void> _rememberLifetime() async {
    _everOwnedLifetime = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyEverLifetime, true);
  }

  bool get isLoading => _isLoading;

  bool get isAvailable => _isAvailable;

  /// True once a legacy-priced yearly purchase (or a pre-migration premium
  /// state) has been detected for this user.
  bool get isLegacyYearlyUser => _activeProductId == kLegacyYearlyId;

  /// Which plan the user is actually on right now, for UI theming (avatar
  /// ring color, "Premium Active" badge color, etc.) — not for gating,
  /// `isPremium` still covers that. Legacy and current-price yearly both
  /// report [PremiumPlanKind.yearly] since they should look the same.
  PremiumPlanKind get activePlanKind {
    if (!isPremium) return PremiumPlanKind.none;
    if (_isLifetime) return PremiumPlanKind.lifetime;
    if (_activeProductId == kMonthlyId) return PremiumPlanKind.monthly;
    return PremiumPlanKind.yearly;
  }

  /// The yearly product id to actually show on the paywall for this user:
  /// their grandfathered legacy price if they're already on it, otherwise
  /// the current-price product. Never mix the two for the same user.
  String get yearlyProductIdToOffer =>
      isLegacyYearlyUser ? kLegacyYearlyId : kYearlyId;

  ProductDetails? productDetailsFor(String productId) =>
      _productDetailsById[productId];

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();

    // 광고 구매 이벤트 보완 경로(restored)의 기준 시각: 이 시각 이전 결제는 보내지 않는다.
    if (prefs.getInt(_prefKeyAdLedgerSince) == null) {
      await prefs.setInt(
        _prefKeyAdLedgerSince,
        DateTime.now().millisecondsSinceEpoch,
      );
    }

    _isPremium = _debugForceNonPremium
        ? false
        : (prefs.getBool(_prefKeyIsPremium) ?? false);

    _hasEverBeenPremium = _debugForceNonPremium
        ? false
        : (prefs.getBool(_prefKeyHasEverBeenPremium) ?? false);

    _isLifetime = _debugForceNonPremium
        ? false
        : (prefs.getBool(_prefKeyIsLifetime) ?? false);

    _everOwnedLifetime =
        (prefs.getBool(_prefKeyEverLifetime) ?? false) ||
        (prefs.getBool(_prefKeyIsLifetime) ?? false);

    if (ChristmasCampaign.preview == 'lifetime') {
      _isPremium = _isLifetime = _everOwnedLifetime = true;
    }

    _activeProductId = prefs.getString(_prefKeyActiveProductId);

    // One-time migration: users who were already premium before this field
    // existed (is_premium=true, but no active_product_id recorded and not
    // lifetime) can only have gotten there via the original yearly SKU —
    // that was the only product that existed. Tag them accordingly so the
    // paywall keeps offering them their original price.
    if (_isPremium && _activeProductId == null && !_isLifetime) {
      _activeProductId = kLegacyYearlyId;
      await prefs.setString(_prefKeyActiveProductId, kLegacyYearlyId);
      debugPrint(
        '[SubscriptionService] migrated existing premium user to legacy yearly',
      );
    }

    notifyListeners();

    _purchaseSubscription = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onError: (Object e) {
        debugPrint('[SubscriptionService] purchaseStream error: $e');
      },
    );

    await _loadStoreData();
  }

  /// 시작 때와 구독 화면을 열 때 겹쳐 불리면 한 번만 돌고, 나중 호출은 그 결과를 기다린다.
  Future<void> _loadStoreData() =>
      _storeLoad ??= _loadStoreDataOnce().whenComplete(() {
        _storeLoad = null;
      });

  Future<void>? _storeLoad;

  /// 시작할 때 스토어에 연결되지 않았으면(오프라인 등) 상품을 다시 불러온다.
  /// 이미 불러왔으면 아무 것도 하지 않는다.
  Future<void> ensureStoreLoaded() async {
    final seasonId = ChristmasCampaign.season?.productId;
    if (_isAvailable &&
        _productDetailsById.containsKey(kLifetimeId) &&
        (seasonId == null || _productDetailsById.containsKey(seasonId))) {
      return;
    }
    try {
      await _loadStoreData();
    } catch (e) {
      debugPrint('[SubscriptionService] store reload failed: $e');
    }
  }

  Future<void> _loadStoreDataOnce() async {
    _isAvailable = await _iap.isAvailable();

    if (!_isAvailable) return;

    // Only query the one yearly variant this user should see, plus monthly
    // and lifetime, which everyone sees. This keeps legacy-priced users
    // from ever having the new-price product resolve on their device.
    final idsToQuery = <String>{
      yearlyProductIdToOffer,
      kMonthlyId,
      kLifetimeId,
      if (ChristmasCampaign.season case final season?) season.productId,
    };

    final response = await _iap.queryProductDetails(idsToQuery);

    for (final details in response.productDetails) {
      _productDetailsById[details.id] = details;
    }

    if (response.notFoundIDs.isNotEmpty) {
      debugPrint(
        '[SubscriptionService] products not found: ${response.notFoundIDs}',
      );
    }

    notifyListeners();

    if (!_debugForceNonPremium) {
      await _iap.restorePurchases();
      unawaited(refreshChristmasEligibility());
      // Another account may own Lifetime: hide the sale until it is re-checked.
      _saleAuthSubscription ??= FirebaseAuth.instance.authStateChanges().listen((
        user,
      ) {
        if (user?.uid == _saleCheckedUid) return;
        _serverSaysSaleEligible = null;
        notifyListeners();
        unawaited(refreshChristmasEligibility());
      });
      // 만료 확인은 앱 시작을 늦추지 않도록 기다리지 않고 백그라운드로 돌린다.
      unawaited(_verifyEntitlementOnStartup());
    }
  }

  // ─── 구독 만료 확인 ─────────────────────────────────────────────────────
  // 예전엔 _setPremium(false)를 부르는 곳이 없어서, 해지한 월간/연간 구독자도
  // 프리미엄이 영원히 유지됐다. 스토어가 "확실히" 구독 없음이라고 답했을 때만
  // 내린다. 오류·타임아웃·오프라인·애매한 응답은 전부 "판단 불가"로 보고 유지.

  static const Set<String> _subscriptionIds = {
    kMonthlyId,
    kLegacyYearlyId,
    kYearlyId,
  };

  static const Duration _entitlementCheckTimeout = Duration(seconds: 20);

  /// iOS: 만료일이 지나도 결제 재시도/유예 중일 수 있어 이만큼은 더 봐준다.
  static const Duration _expiryGrace = Duration(days: 3);

  /// _setPremium(true)가 불릴 때마다 증가. 확인 도중 구매/복원으로 프리미엄이
  /// 켜졌으면 확인 결과(조회 시작 시점 기준)를 버리기 위해 쓴다.
  int _premiumActivationSeq = 0;

  bool _entitlementCheckRunning = false;

  Future<void> _verifyEntitlementOnStartup() async {
    if (_debugForceNonPremium) return;
    if (!_isPremium || _isLifetime) return; // 내릴 게 없거나 평생 이용권
    if (!_isAvailable) return;
    if (_entitlementCheckRunning) return;
    _entitlementCheckRunning = true;

    final int seqAtStart = _premiumActivationSeq;
    try {
      final _EntitlementCheck result;
      if (Platform.isAndroid) {
        result = await _checkAndroidEntitlement().timeout(
          _entitlementCheckTimeout,
        );
      } else if (Platform.isIOS) {
        result = await _checkIosEntitlement().timeout(
          _entitlementCheckTimeout,
        );
      } else {
        return;
      }

      debugPrint(
        '[SubscriptionService] entitlement check: ${result.state.name} '
        '(${result.productId ?? '-'})',
      );

      if (result.state != _EntitlementState.notEntitled) return;

      // 확인 중에 구매/복원이 들어왔거나, 결제가 진행 중이거나, 그 사이 평생
      // 이용권이 잡혔으면 내리지 않는다.
      if (_premiumActivationSeq != seqAtStart ||
          _isLoading ||
          _isLifetime ||
          !_isPremium) {
        return;
      }

      await _downgradeExpired(result.productId ?? _activeProductId);
    } on TimeoutException {
      debugPrint('[SubscriptionService] entitlement check timed out — keep premium');
    } catch (e) {
      debugPrint('[SubscriptionService] entitlement check error: $e — keep premium');
    } finally {
      _entitlementCheckRunning = false;
    }
  }

  /// Android: Play Billing queryPurchases는 "현재 보유 중인" 구매만 돌려준다
  /// (만료·해지 완료·계정 보류 구독은 빠짐). 그래서 오류 없이 끝났는데 우리
  /// 상품이 하나도 없으면 = 권한 없음. restorePurchases()는 결과가 0건이면
  /// 스트림에 아무것도 안 보내서 완료 신호로 쓸 수 없으므로 이걸 직접 쓴다.
  Future<_EntitlementCheck> _checkAndroidEntitlement() async {
    final addition = _iap
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final response = await addition.queryPastPurchases();

    if (response.error != null) {
      debugPrint(
        '[SubscriptionService] queryPastPurchases error: '
        '${response.error!.code} ${response.error!.message}',
      );
      return const _EntitlementCheck(_EntitlementState.unknown);
    }

    for (final p in response.pastPurchases) {
      // 아직 돈을 내지 않은 보류(pending) 주문은 권한이 아니다.
      if (_isAndroidPending(p)) continue;
      if (lifetimeIds.contains(p.productID) || _subscriptionIds.contains(p.productID)) {
        return _EntitlementCheck(_EntitlementState.entitled, p.productID);
      }
    }
    return const _EntitlementCheck(_EntitlementState.notEntitled);
  }

  /// iOS: StoreKit2(이 패키지 버전의 기본값)의 Transaction.all을
  /// SK2Transaction.transactions()로 받아 구독 만료일(expirationDate)을 직접 본다.
  /// (restorePurchases()는 SK2에서 currentEntitlements를 쓰지만 0건이면 역시
  /// 아무것도 안 보내고, Dart 쪽에 currentEntitlements를 직접 주는 API는 없다.)
  ///
  /// 권한 없음으로 판단하는 조건 (전부 만족해야 함):
  ///  - 평생 이용권 트랜잭션이 하나도 없음
  ///  - 우리 구독 상품 트랜잭션이 최소 1건 있음 (0건이면 기기 이전 직후 등
  ///    아직 동기화가 안 된 상태일 수 있어 판단 불가로 본다)
  ///  - 모든 구독 트랜잭션에 만료일이 있고, 가장 늦은 만료일 + 3일이 이미 지남
  Future<_EntitlementCheck> _checkIosEntitlement() async {
    if (!InAppPurchaseStoreKitPlatform.isStoreKit2Enabled) {
      // StoreKit1 복원은 만료된 트랜잭션도 돌려줘서 믿을 수 없다 → 판단 안 함.
      return const _EntitlementCheck(_EntitlementState.unknown);
    }

    final transactions = await SK2Transaction.transactions();

    DateTime? latestExpiry;
    String? latestProductId;
    var sawSubscription = false;

    for (final t in transactions) {
      if (lifetimeIds.contains(t.productId)) {
        return _EntitlementCheck(_EntitlementState.entitled, t.productId);
      }
      if (!_subscriptionIds.contains(t.productId)) continue;
      sawSubscription = true;

      final millis = int.tryParse(t.expirationDate ?? '');
      if (millis == null) {
        // 구독인데 만료일을 모르면 판단 불가.
        return const _EntitlementCheck(_EntitlementState.unknown);
      }
      final expiry = DateTime.fromMillisecondsSinceEpoch(millis);
      if (latestExpiry == null || expiry.isAfter(latestExpiry)) {
        latestExpiry = expiry;
        latestProductId = t.productId;
      }
    }

    if (!sawSubscription || latestExpiry == null) {
      return const _EntitlementCheck(_EntitlementState.unknown);
    }

    if (latestExpiry.add(_expiryGrace).isAfter(DateTime.now())) {
      return _EntitlementCheck(_EntitlementState.entitled, latestProductId);
    }
    return _EntitlementCheck(_EntitlementState.notEntitled, latestProductId);
  }

  Future<void> _downgradeExpired(String? productId) async {
    debugPrint(
      '[SubscriptionService] subscription expired — premium off ($productId)',
    );
    // 재구독 시 기존 가격(레거시 연간)을 계속 보여주도록 _activeProductId는 남겨둔다.
    await _setPremium(false);
    unawaited(_logFunnelEvent('premium_expired', productId ?? 'unknown', 'startup_check'));
  }

  /// 캐시에 있으면 그대로, 없으면 스토어에서 해당 상품만 조회해 캐시에 넣는다.
  /// 조회 실패 시 null을 돌려주며, 구매 처리 자체는 막지 않는다.
  Future<ProductDetails?> _resolveProductDetails(String productId) async {
    final cached = _productDetailsById[productId];
    if (cached != null) return cached;
    try {
      if (!await _iap.isAvailable()) return null;
      final response = await _iap.queryProductDetails({productId});
      for (final details in response.productDetails) {
        _productDetailsById[details.id] = details;
      }
    } catch (e) {
      debugPrint('[SubscriptionService] product lookup failed for $productId: $e');
    }
    return _productDetailsById[productId];
  }

  /// Android: ordered with a slow payment method (cash, convenience store) and
  /// not paid yet. The plugin's restorePurchases() relabels every purchase as
  /// "restored", so the status alone can't tell.
  static bool _isAndroidPending(PurchaseDetails purchase) =>
      purchase is GooglePlayPurchaseDetails &&
      purchase.billingClientPurchase.purchaseState ==
          PurchaseStateWrapper.pending;

  void _onPurchaseUpdate(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      if (_isAndroidPending(purchase)) {
        // No premium and no acknowledge until it is paid; it only hides the sale.
        if (lifetimeIds.contains(purchase.productID)) {
          _storeSaysLifetimeOwned = true;
          notifyListeners();
        }
        if (purchase.status == PurchaseStatus.pending) _setLoading(false);
        continue;
      }
      if (lifetimeIds.contains(purchase.productID)) _noteLifetime(purchase);
      switch (purchase.status) {
        case PurchaseStatus.pending:
          // Waiting for approval can take days, so the buttons must not stay
          // locked. (StoreKit 1 reports this when the payment sheet opens.)
          _setLoading(
            Platform.isIOS && !InAppPurchaseStoreKitPlatform.isStoreKit2Enabled,
          );
          break;

        case PurchaseStatus.purchased:
          _handleSuccessfulPurchase(purchase, isRestore: false);
          break;

        case PurchaseStatus.restored:
          // 복원은 신규 구매가 아니므로 Meta/TikTok Purchase 이벤트는 전송하지 않음.
          // 단, 자동 갱신(재결제)도 앱을 다시 켤 때 restored로 들어오므로
          // Firestore 주문 저장은 _handleSuccessfulPurchase에서 항상 수행한다.
          _handleSuccessfulPurchase(purchase, isRestore: true);
          break;

        case PurchaseStatus.error:
          _setLoading(false);

          debugPrint(
            '[SubscriptionService] purchase error: ${purchase.error?.message}',
          );

          break;

        case PurchaseStatus.canceled:
          _setLoading(false);
          break;
      }

      if (purchase.pendingCompletePurchase) {
        _completePurchaseSafely(purchase);
      }
    }
  }

  /// Makes this a Lifetime owner at once. Recording the order and the ad events
  /// comes later and can take seconds, or never finish offline; the sale must
  /// not be on screen in the meantime.
  void _noteLifetime(PurchaseDetails purchase) {
    if (_debugForceNonPremium) return;
    if (purchase.status != PurchaseStatus.purchased &&
        purchase.status != PurchaseStatus.restored) {
      return;
    }
    final bool firstTime = !_everOwnedLifetime;
    _isPremium = _isLifetime = _everOwnedLifetime = true;
    _storeSaysLifetimeOwned = true;
    notifyListeners();
    unawaited(_saveLifetime(firstTime));
  }

  Future<void> _saveLifetime(bool firstTime) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKeyEverLifetime, true);
      await prefs.setBool(_prefKeyIsLifetime, true);
      await prefs.setBool(_prefKeyIsPremium, true);
    } catch (e) {
      debugPrint('[SubscriptionService] lifetime not saved: $e');
    }
    // Take this device off the sale push list right away.
    if (firstTime && ChristmasCampaign.saleActive) {
      await ChristmasSaleRegistration.sync(ownsLifetime: true);
    }
  }

  /// Puts the service in the state where the sale is allowed.
  @visibleForTesting
  void debugAllowSale({
    required ProductDetails sale,
    required ProductDetails regular,
  }) {
    _isPremium = _isLifetime = _everOwnedLifetime = false;
    _productDetailsById[sale.id] = sale;
    _productDetailsById[regular.id] = regular;
    _storeSaysLifetimeOwned = false;
    _serverSaysSaleEligible = true;
  }

  @visibleForTesting
  void debugPurchaseUpdate(List<PurchaseDetails> purchases) =>
      _onPurchaseUpdate(purchases);

  // completePurchase(=acknowledge) 실패가 조용히 묻히지 않도록 catch + 로그.
  Future<void> _completePurchaseSafely(PurchaseDetails purchase) async {
    try {
      await _iap.completePurchase(purchase);
    } catch (e) {
      debugPrint(
        '[SubscriptionService] completePurchase failed for ${purchase.purchaseID}: $e',
      );
    }
  }

  Future<String?> _extractOriginalTransactionId(
    PurchaseDetails purchase,
  ) async {
    if (purchase is AppStorePurchaseDetails) {
      final original = purchase.skPaymentTransaction.originalTransaction;
      if (original?.transactionIdentifier != null) {
        return original!.transactionIdentifier;
      }
      return purchase.purchaseID;
    }

    if (purchase.purchaseID != null) {
      try {
        final transactions = await SK2Transaction.transactions();
        for (final t in transactions) {
          if (t.id == purchase.purchaseID) {
            return t.originalId;
          }
        }
        debugPrint(
          '[SubscriptionService] SK2 transaction id=${purchase.purchaseID} not found in transactions() list',
        );
      } catch (e) {
        debugPrint('[SubscriptionService] SK2 originalId lookup error: $e');
      }
    }
    return purchase.purchaseID; // 못 찾으면 자기 자신을 원본으로 취급 (안전한 폴백)
  }

  Future<void> _handleSuccessfulPurchase(
    PurchaseDetails purchase, {
    required bool isRestore,
  }) async {
    final String productId = purchase.productID;
    final bool isLifetimePurchase = lifetimeIds.contains(productId);

    // --------------------------------------------------
    // 실제 프리미엄 활성화 — 스토어가 결제를 확인했으므로 가장 먼저 켠다.
    // 아래의 가격 조회·광고 이벤트·Firestore 저장은 서버에 못 닿으면 끝나지
    // 않을 수 있어서, 이것들을 기다리면 결제하고도 구독이 켜지지 않는다.
    // --------------------------------------------------
    await _setPremium(
      true,
      productId: productId,
      isLifetime: isLifetimePurchase,
    );

    _setLoading(false);

    debugPrint(
      '[SubscriptionService] premium activated ($productId, restore=$isRestore)',
    );

    // 실제 스토어 가격 및 통화
    // 스토어 상품 정보가 아직 안 불러와졌거나 이 상품이 목록에 없으면 가격이 0으로
    // 기록되어 광고 전환 금액과 주문 금액이 모두 0이 된다(2026-09-02 주문 실제 사례).
    // 그래서 비어 있으면 이 상품만 즉석에서 다시 조회한다.
    final ProductDetails? details = await _resolveProductDetails(productId);
    final double price = details?.rawPrice ?? 0.0;
    final String currencyCode = details?.currencyCode ?? 'USD';

    // 광고 구매 이벤트(Meta·Firebase·TikTok)는 주문 문서 존재 여부와 무관하게
    // 기기 안의 기록으로 한 번만 보낸다. 서버(스토어 알림)가 orders 문서를 앱보다
    // 먼저 만들면 예전 '문서를 처음 만들 때만 보냄' 보완 경로가 막혔기 때문.
    await _maybeLogPurchaseEvents(
      purchase,
      isRestore: isRestore,
      isLifetime: isLifetimePurchase,
      price: price,
      currencyCode: currencyCode,
    );

    // --------------------------------------------------
    // Android 주문 정보 Firestore 저장 — isRestore와 무관하게 항상 실행.
    // 자동 갱신(재결제)은 대부분 앱이 꺼져 있을 때 일어나서, 다음 앱 실행 시
    // restorePurchases()로 restored 상태로만 감지된다. 예전엔 이 저장이
    // if (!isRestore) 안에 있어서 재결제가 통째로 누락됐음.
    //
    // 이미 있는 문서면 건드리지 않는다: restore는 앱 켤 때마다 같은 orderId를
    // 다시 보내므로, 매번 쓰면 purchaseTime(serverTimestamp)이 계속 갱신됨.
    // --------------------------------------------------
    if (Platform.isAndroid && purchase is GooglePlayPurchaseDetails) {
      final orderId = purchase.billingClientPurchase.orderId;

      if (orderId.isNotEmpty) {
        final docRef = FirebaseFirestore.instance
            .collection('orders')
            .doc(orderId);

        // 로그인 상태면 이미 기록된 주문에 내 uid를 붙인다 (로그인 전에 산 주문은 uid가 비어 있어서
        // 서버가 누구 구독인지 모름 → 소셜 프로필 등급이 안 뜸). 규칙상 uid가 비었거나 내 것일 때만 된다.
        // 서버(RTDN)가 먼저 만든 주문에도 이 기기 ID를 붙인다. 그래야 설치 출처
        // (install_referrers/{deviceId})와 주문을 이어 광고별 구독을 셀 수 있다.
        // 게스트(uid 없음)도 붙인다. 기기 ID는 처음 붙은 값만 유지된다(규칙).
        // 문서가 없다는 답(not-found)을 받으면 false.
        Future<bool> linkRecordedOrder() async {
          final uid = FirebaseAuth.instance.currentUser?.uid;
          final deviceId = AdService.instance.deviceId;
          final link = <String, dynamic>{
            if (uid != null) 'uid': uid,
            if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
          };
          if (link.isEmpty) return true;
          try {
            await docRef.update(link);
            debugPrint('[SubscriptionService] order $orderId linked (uid=${uid != null}, device=${link.containsKey('deviceId')}, isRestore=$isRestore)');
          } on FirebaseException catch (e) {
            if (e.code == 'not-found') return false;
            debugPrint('[SubscriptionService] order $orderId not linked: ${e.code}');
            if (e.code == 'permission-denied' && uid != null && link.length > 1) {
              // 다른 기기 ID가 이미 붙은 주문(기기 변경 후 복원) → uid만 붙인다.
              // 다른 계정의 주문이면 이것도 거부되고, 건드리지 않는다.
              try {
                await docRef.update({'uid': uid});
              } on FirebaseException catch (_) {}
            }
          }
          return true;
        }

        try {
          // 주문이 이미 있는지는 서버에 직접 읽어서 확인한다. 없는 문서에 update를
          // 했을 때의 오류 코드로 짐작하면 새 주문을 '기록됨'으로 볼 수 있다.
          // 규칙상 없는 문서는 누구나 읽을 수 있으므로, 읽기 거부는 문서가 있다는 뜻
          // (남의 주문이거나 uid가 아직 빈 주문)이다.
          bool recorded;
          try {
            final existing = await docRef.get(
              const GetOptions(source: Source.server),
            );
            recorded = existing.exists;
          } on FirebaseException catch (e) {
            debugPrint('[SubscriptionService] order $orderId not read: ${e.code}');
            if (e.code == 'permission-denied') {
              recorded = true;
            } else if (isRestore) {
              // 오프라인 등으로 알 수 없음 → 다음 앱 실행의 복원 때 다시 확인한다.
              return;
            } else {
              // 방금 산 주문은 저장을 걸어 둔다(연결되면 전송). 그 사이 서버가 먼저
              // 만들었으면 규칙이 덮어쓰기를 거부한다.
              recorded = false;
            }
          }
          if (recorded) recorded = await linkRecordedOrder();

          if (recorded) {
            debugPrint(
              '[SubscriptionService] order $orderId already recorded, skip (isRestore=$isRestore)',
            );
          } else {
            // Play 구독 갱신 orderId 포맷: "<원본 orderId>..N" (N은 0부터).
            // 라이프타임은 갱신이 없으므로 항상 최초 구매.
            final bool isRenewal =
                !isLifetimePurchase && orderId.contains('..');
            final String originalOrderId = isRenewal
                ? orderId.split('..').first
                : orderId;

            debugPrint(
              '[SubscriptionService] Android orderId: $orderId '
              'isRenewal=$isRenewal isRestore=$isRestore',
            );

            final int priceAmountMicros = (price * 1000000).round();

            // 실제 결제 시각. 재설치·기기 변경 후 복원으로 옛 주문이 처음 기록될 때
            // '지금'으로 저장하면 몇 달 전 결제가 오늘 신규 결제처럼 집계된다.
            // 갱신 주문(..N)은 이 값이 최초 구매 시각일 수 있어 서버 시각을 쓰고,
            // 늦게 들어온 갱신은 서버(notifyNewSubscription)가 Play 결제일로 바로잡는다.
            final int billingMillis = purchase.billingClientPurchase.purchaseTime;
            final Object purchaseTimeValue = (!isRenewal && billingMillis > 0)
                ? Timestamp.fromMillisecondsSinceEpoch(billingMillis)
                : FieldValue.serverTimestamp();

            try {
              await docRef.set({
                'orderId': orderId,
                'originalOrderId': originalOrderId,
                'purchaseToken': purchase.billingClientPurchase.purchaseToken,
                'productId': productId,
                'isLifetime': isLifetimePurchase,
                'isRenewal': isRenewal,
                'purchaseTime': purchaseTimeValue,
                'platform': 'android',
                'status': 'purchased',
                'priceAmountMicros': priceAmountMicros,
                'priceCurrencyCode': currencyCode,
                'uid': FirebaseAuth.instance.currentUser?.uid,
                'adExperimentGroup': AdService.instance.experimentGroup,
                'deviceId': AdService.instance.deviceId,
                'userAssignedAt': AdService.instance.assignedAt != null
                    ? Timestamp.fromDate(AdService.instance.assignedAt!)
                    : null,
              });
            } on FirebaseException catch (e) {
              if (e.code != 'permission-denied') rethrow;
              // 확인과 저장 사이에 서버가 먼저 만든 주문 → 연결만 한다.
              await linkRecordedOrder();
            }
          }
        } catch (e) {
          debugPrint('[SubscriptionService] Firestore save error: $e');
        }
      } else {
        debugPrint(
          '[SubscriptionService] ⚠️ Android purchase has no orderId — cannot record order.',
        );
      }
    }

    if (Platform.isIOS) {
      final transactionId = purchase.purchaseID;
      if (transactionId != null && transactionId.isNotEmpty) {
        final int priceAmountMicros = (price * 1000000).round();
        // 구독 갱신 여부(1년차/2년차)를 나중에 판별하기 위해 원본 트랜잭션 ID도 함께 저장.
        final originalTransactionId =
            await _extractOriginalTransactionId(purchase) ?? transactionId;

        // purchase.transactionDate = 이 트랜잭션의 실제 결제/갱신 시각(epoch millis 문자열).
        // FieldValue.serverTimestamp()는 "지금 처리된 시각"이라, restore로 과거 트랜잭션이
        // 재전달될 때마다 원래 결제일이 "오늘"로 덮어써지는 버그의 직접 원인이었음.
        // docId가 transactionId라서 merge:true로 계속 같은 문서를 다시 쓰는 구조이므로,
        // 이 필드만 고치면 앞으로의 write는 물론 이미 오염된 기존 문서도 다음 restore 때
        // 자동으로 정확한 날짜로 재덮어써진다.
        Timestamp purchaseTimestamp;
        final rawDate = purchase.transactionDate;
        final millis = rawDate != null ? int.tryParse(rawDate) : null;
        if (millis != null) {
          purchaseTimestamp = Timestamp.fromDate(
            DateTime.fromMillisecondsSinceEpoch(millis),
          );
        } else {
          debugPrint(
            '[SubscriptionService] ⚠️ no transactionDate for $transactionId, falling back to now',
          );
          purchaseTimestamp = Timestamp.now();
        }

        try {
          final docRef = FirebaseFirestore.instance
              .collection('orders')
              .doc(transactionId);
          // 복원은 앱을 켤 때마다 들어온다. 이미 기록된 결제 금액을 지금의
          // 스토어 가격으로 덮어쓰지 않도록, 금액이 비어 있는 게 확인됐을 때만
          // 쓴다. 못 읽었으면(오프라인, 다른 계정의 주문) 금액은 빼고 저장하고
          // 다음 복원 때 채운다.
          var priceMissing = false;
          try {
            final existing = await docRef.get();
            priceMissing = existing.data()?['priceAmountMicros'] == null;
          } on FirebaseException catch (e) {
            debugPrint('[SubscriptionService] order $transactionId not read: ${e.code}');
          }
          await docRef.set({
                'orderId': transactionId,
                'originalTransactionId': originalTransactionId,
                'productId': productId,
                'isLifetime': isLifetimePurchase,
                'purchaseTime': purchaseTimestamp,
                'platform': 'ios',
                'status': 'purchased',
                if (priceMissing && details != null) ...{
                  'priceAmountMicros': priceAmountMicros,
                  'priceCurrencyCode': currencyCode,
                },
                'uid': FirebaseAuth.instance.currentUser?.uid,
              }, SetOptions(merge: true));
          // 설치 출처(Apple Ads 귀속 adservices_attribution.deviceId)와 잇기 위한 기기 ID.
          // 따로 써서, 다른 기기 ID가 이미 붙은 주문이면(규칙상 거부) 위 기록은 그대로 둔다.
          final deviceId = AdService.instance.deviceId;
          if (deviceId != null && deviceId.isNotEmpty) {
            try {
              await docRef.update({'deviceId': deviceId});
            } on FirebaseException catch (_) {}
          }
        } catch (e) {
          debugPrint('[SubscriptionService] Firestore save error: $e');
        }
      } else {
        debugPrint(
          '[SubscriptionService] ⚠️ iOS purchase has no purchaseID — cannot record order.',
        );
      }
    }
  }

  static const _prefKeyAdEventIds = 'ad_purchase_event_ids';
  static const _prefKeyAdLedgerSince = 'ad_purchase_ledger_since';
  static const _recentPurchaseWindow = Duration(days: 3);

  /// 앱이 직접 시작한 결제(productId → 시작 시각). iOS에서 재구독·업그레이드처럼
  /// 원본 거래 ID가 이전 것과 같은 신규 결제를 갱신과 구분하는 데 쓴다.
  final Map<String, DateTime> _checkoutStartedAt = {};

  /// 신규 결제면 광고 구매 이벤트를 한 번만 보낸다.
  /// - 갱신 결제는 보내지 않는다 (Android: orderId에 '..', iOS: 원본 거래 ID가 다름).
  /// - restored로 들어온 결제는 최근 3일 이내이고, 이 기록 장치가 생긴 뒤의 결제만 보낸다
  ///   (업데이트·재설치 직후 예전 구매가 다시 신규로 잡히는 것을 막음).
  /// - 같은 주문은 기기 안 기록으로 한 번만 보낸다.
  Future<void> _maybeLogPurchaseEvents(
    PurchaseDetails purchase, {
    required bool isRestore,
    required bool isLifetime,
    required double price,
    required String currencyCode,
  }) async {
    try {
      String? key;
      bool isRenewal = false;

      if (Platform.isAndroid && purchase is GooglePlayPurchaseDetails) {
        key = purchase.billingClientPurchase.orderId;
        isRenewal = !isLifetime && key.contains('..');
      } else if (Platform.isIOS) {
        key = purchase.purchaseID;
        if (key != null && !isLifetime) {
          final original = await _extractOriginalTransactionId(purchase);
          final startedAt = _checkoutStartedAt[purchase.productID];
          final startedHere = startedAt != null &&
              DateTime.now().difference(startedAt) < const Duration(hours: 2);
          isRenewal = original != null && original != key && !startedHere;
        }
      } else {
        key = purchase.purchaseID;
      }

      if (key == null || key.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      final sent = prefs.getStringList(_prefKeyAdEventIds) ?? <String>[];
      if (sent.contains(key)) return;

      if (isRenewal) {
        debugPrint('[SubscriptionService] $key is a renewal — no purchase event');
        return;
      }

      if (isRestore) {
        if (!_isRecentTransaction(purchase, _recentPurchaseWindow)) return;
        final since = prefs.getInt(_prefKeyAdLedgerSince);
        final millis = int.tryParse(purchase.transactionDate ?? '');
        if (since == null || millis == null || millis < since) return;
        debugPrint(
          '[SubscriptionService] new purchase $key arrived as restored — sending purchase events',
        );
      }

      await _logPurchaseEvents(
        productId: purchase.productID,
        price: price,
        currencyCode: currencyCode,
        transactionId: key,
      );

      sent.add(key);
      if (sent.length > 50) sent.removeRange(0, sent.length - 50);
      await prefs.setStringList(_prefKeyAdEventIds, sent);
    } catch (e) {
      debugPrint('[SubscriptionService] purchase event check error: $e');
    }
  }

  /// 신규 구매 1건에 대한 광고·분석 구매 이벤트(Meta, Firebase, TikTok)를 보낸다.
  /// 각 이벤트 실패가 실제 구독 처리를 막으면 안 되므로 개별로 감싼다.
  Future<void> _logPurchaseEvents({
    required String productId,
    required double price,
    required String currencyCode,
    required String? transactionId,
  }) async {
    // --------------------------------------------------
    // Meta Purchase
    // --------------------------------------------------
    try {
      await _facebookAppEvents.logPurchase(
        amount: price,
        currency: currencyCode,
      );

      debugPrint(
        '[SubscriptionService] Meta Purchase sent: '
        '$price $currencyCode',
      );
    } catch (e) {
      // 광고 이벤트 실패 때문에 실제 구독 처리가 실패하면 안 됨
      debugPrint('[SubscriptionService] Meta Purchase error: $e');
    }

    // --------------------------------------------------
    // Firebase Purchase (Google Ads 앱 전환용)
    // --------------------------------------------------
    try {
      await FirebaseAnalytics.instance.logPurchase(
        currency: currencyCode,
        value: price,
        transactionId: transactionId,
        items: [
          AnalyticsEventItem(
            itemId: productId,
            itemName: productId,
            price: price,
            quantity: 1,
          ),
        ],
      );
      debugPrint(
        '[SubscriptionService] Firebase Purchase sent: '
        '$price $currencyCode / $productId',
      );
    } catch (e) {
      debugPrint('[SubscriptionService] Firebase Purchase error: $e');
    }

    // --------------------------------------------------
    // TikTok Purchase
    // --------------------------------------------------
    if (Platform.isAndroid) {
      try {
        await _tiktokChannel.invokeMethod('trackPurchase', {
          'value': price,
          'currency': currencyCode,
          'productId': productId,
        });

        debugPrint(
          '[SubscriptionService] TikTok Purchase sent: '
          '$price $currencyCode / $productId',
        );
      } catch (e) {
        // TikTok 광고 이벤트 실패해도
        // 실제 프리미엄 활성화에는 영향 없음
        debugPrint('[SubscriptionService] TikTok Purchase error: $e');
      }
    }
  }

  /// purchase.transactionDate(epoch millis 문자열)가 [window] 안이면 true.
  /// 날짜가 없으면 오래된 구매일 수 있으므로 false.
  bool _isRecentTransaction(PurchaseDetails purchase, Duration window) {
    final millis = int.tryParse(purchase.transactionDate ?? '');
    if (millis == null) return false;
    final age = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(millis),
    );
    return age >= Duration.zero && age <= window;
  }

  /// Starts a purchase for [productId] — pass [yearlyProductIdToOffer],
  /// [kMonthlyId], or [kLifetimeId].
  ///
  /// [triggerContext] is a short label for what surfaced the paywall (e.g.
  /// 'ad_dismiss', 'badge_moment', 'settings'). It's logged alongside the
  /// checkout-start funnel event so trigger effectiveness can be compared
  /// later — pass null if the call site doesn't track this yet.
  Future<bool> buyProduct(String productId, {String? triggerContext}) async {
    final ProductDetails? details = _productDetailsById[productId];

    if (!_isAvailable || details == null) {
      return false;
    }
    // Sale ended (or Lifetime turned up) while the sheet was open.
    if (productId != kLifetimeId &&
        lifetimeIds.contains(productId) &&
        christmasOffer?.sale.id != productId) {
      notifyListeners();
      return false;
    }

    _logFunnelEvent('checkout_started', productId, triggerContext);
    _checkoutStartedAt[productId] = DateTime.now();

    _setLoading(true);

    final PurchaseParam param = PurchaseParam(productDetails: details);

    try {
      final result = await _iap.buyNonConsumable(purchaseParam: param);

      if (!result) {
        _setLoading(false);
        _logFunnelEvent('checkout_failed_to_start', productId, triggerContext);
      }

      return result;
    } catch (e) {
      _setLoading(false);

      debugPrint('[SubscriptionService] buy error: $e');

      _logFunnelEvent('checkout_error', productId, triggerContext);

      return false;
    }
  }

  /// Logs that the paywall sheet was shown, so view → checkout conversion
  /// can be computed per trigger.
  void logPaywallShown(String? triggerContext) =>
      _logFunnelEvent('paywall_shown', '', triggerContext);

  /// Fire-and-forget funnel logging for the paywall → checkout → purchase
  /// pipeline (mirrors the existing ad_revenue_events pattern). Never
  /// affects the actual purchase flow if it fails.
  Future<void> _logFunnelEvent(
    String event,
    String productId,
    String? triggerContext,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('subscription_funnel_events')
          .add({
            'event': event,
            'productId': productId,
            'triggerContext': triggerContext ?? 'unknown',
            'adExperimentGroup': AdService.instance.experimentGroup,
            'deviceId': AdService.instance.deviceId,
            'userAssignedAt': AdService.instance.assignedAt != null
                ? Timestamp.fromDate(AdService.instance.assignedAt!)
                : null,
            'timestamp': FieldValue.serverTimestamp(),
          });
    } catch (e) {
      debugPrint('[SubscriptionService] funnel log error: $e');
    }
  }

  /// False when the store could not be asked. True only means the store
  /// answered; whatever it found arrives through the purchase stream.
  Future<bool> restorePurchases() async {
    if (_isLoading) return true;
    _setLoading(true);

    try {
      await ensureStoreLoaded();
      if (!_isAvailable) return false;
      await _iap.restorePurchases();
      return true;
    } catch (e) {
      debugPrint('[SubscriptionService] restore error: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> _setPremium(
    bool value, {
    String? productId,
    bool isLifetime = false,
  }) async {
    // [디버깅용] 활성 결제/복원 이벤트(예: 이미 구독 중인 계정에서 스토어가 스트림
    // 초기화 시 재전달하는 구매 정보)가 들어와도 강제로 비구독 취급되도록 덮어씀.
    // 이게 없으면 _debugForceNonPremium=true로 꺼둬도 실제 구독 중인 테스트
    // 계정에서는 purchaseStream이 곧바로 _isPremium을 true로 되돌려버림.
    if (_debugForceNonPremium) {
      value = false;
    }

    _isPremium = value;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_prefKeyIsPremium, value);

    if (value) {
      _premiumActivationSeq++;
      _hasEverBeenPremium = true;

      await prefs.setBool(_prefKeyHasEverBeenPremium, true);

      // Lifetime wins over any subscription the store also returns. Restores
      // arrive one by one in no fixed order, so a leftover monthly/yearly must
      // not turn a Lifetime owner back into a subscriber.
      final bool subscriptionOnTopOfLifetime = _isLifetime && !isLifetime;
      if (productId != null && !subscriptionOnTopOfLifetime) {
        _activeProductId = productId;
        await prefs.setString(_prefKeyActiveProductId, productId);
      }

      if (isLifetime) {
        _isLifetime = true;
        await prefs.setBool(_prefKeyIsLifetime, true);
        await _rememberLifetime();
      }
    }

    notifyListeners();

    if (value) {
      AdServiceSubscriptionBridge.instance.onPremiumActivated();
    } else {
      AdServiceSubscriptionBridge.instance.onPremiumDeactivated();
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;

    notifyListeners();
  }

  @override
  void dispose() {
    _purchaseSubscription?.cancel();
    _saleAuthSubscription?.cancel();

    super.dispose();
  }
}

class AdServiceSubscriptionBridge {
  AdServiceSubscriptionBridge._();

  static final AdServiceSubscriptionBridge instance =
      AdServiceSubscriptionBridge._();

  VoidCallback? _onActivated;
  VoidCallback? _onDeactivated;

  void register({
    required VoidCallback onActivated,
    required VoidCallback onDeactivated,
  }) {
    _onActivated = onActivated;
    _onDeactivated = onDeactivated;
  }

  void onPremiumActivated() => _onActivated?.call();

  void onPremiumDeactivated() => _onDeactivated?.call();
}

enum _EntitlementState { entitled, notEntitled, unknown }

class _EntitlementCheck {
  const _EntitlementCheck(this.state, [this.productId]);

  final _EntitlementState state;
  final String? productId;
}
