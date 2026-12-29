import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:jidoapp/games/timezone_impostor.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:jidoapp/services/game_insane_trial_service.dart';
import 'package:jidoapp/services/game_scores_sync_service.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

GooglePlayPurchaseDetails _playPurchase(PurchaseStateWrapper state) =>
    GooglePlayPurchaseDetails(
      productID: SubscriptionService.kLifetimeId,
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: '',
        source: 'google_play',
      ),
      transactionDate: null,
      billingClientPurchase: PurchaseWrapper(
        orderId: '',
        packageName: '',
        purchaseTime: 0,
        purchaseToken: 'token',
        signature: '',
        products: const [SubscriptionService.kLifetimeId],
        isAutoRenewing: false,
        originalJson: '',
        isAcknowledged: true,
        purchaseState: state,
      ),
      // restorePurchases() reports every purchase as restored, unpaid ones too.
      status: PurchaseStatus.restored,
    );

String _board(List<(int, String)> runs) => jsonEncode([
  for (final (score, at) in runs) {'score': score, 'playedAt': at},
]);

List<int> _scores(Object? raw) => [
  for (final run in jsonDecode(raw! as String) as List) run['score'] as int,
];

dynamic _asset(String path) => jsonDecode(File(path).readAsStringSync());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Android purchases', () {
    final sub = SubscriptionService.instance;

    test('an unpaid (pending) purchase never unlocks Premium', () async {
      sub.debugPurchaseUpdate([_playPurchase(PurchaseStateWrapper.pending)]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(sub.isPremium, isFalse);
      expect(sub.isLifetime, isFalse);
    });

    test('a paid one does', () async {
      sub.debugPurchaseUpdate([_playPurchase(PurchaseStateWrapper.purchased)]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(sub.isPremium, isTrue);
      expect(sub.isLifetime, isTrue);
    });

    test('Premium may start any Insane run', () async {
      final trial = GameInsaneTrialService.instance;
      expect(await trial.claimRun('flag_guess'), isTrue);
      expect(await trial.hasUsedTrial('flag_guess'), isFalse);
    });
  });

  test('prices follow the store format of their currency', () {
    String f(double v, String sample, double raw) =>
        formatLikeStorePrice(v, samplePrice: sample, sampleRaw: raw);
    expect(f(58800, '₩4,900', 4900), '₩58,800');
    expect(f(59.88, r'$4.99', 4.99), r'$59.88');
    expect(f(59.88, '4,99 €', 4.99), '59,88 €');
  });

  group('game scores', () {
    const key = 'flag_guess_scores_easy';

    test('leaderboards join both sides without repeating a run', () {
      final merged = GameScoresSyncService.merge(
        {key: _board([(9, 'b'), (5, 'a')])},
        {key: _board([(7, 'c'), (5, 'a')])},
        preferServer: true,
      );
      expect(_scores(merged[key]), [9, 7, 5]);
    });

    test('a used trial stays used; the home country follows the side asked', () {
      final local = {
        'insane_trial_used_x': true,
        'respawn_home_country_code': 'KR',
      };
      final server = {
        'insane_trial_used_x': false,
        'respawn_home_country_code': 'FR',
      };
      Map<String, Object> merge(bool server_) => GameScoresSyncService.merge(
        local,
        server,
        preferServer: server_,
      );
      expect(merge(true)['respawn_home_country_code'], 'FR');
      expect(merge(false)['respawn_home_country_code'], 'KR');
      expect(merge(true)['insane_trial_used_x'], isNot(false));
    });

    test('an unreadable leaderboard never replaces a good one', () {
      final merged = GameScoresSyncService.merge(
        {key: 'broken'},
        {key: _board([(7, 'c')])},
        preferServer: false,
      );
      expect(_scores(merged[key]), [7]);
    });

    test('another account never inherits the scores, and gets its own back', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, _board([(5, 'a')]));
      await GameScoresSyncService.claimLocalData(prefs, 'first');
      expect(_scores(prefs.getString(key)), [5]);
      await GameScoresSyncService.claimLocalData(prefs, 'second');
      expect(prefs.getString(key), isNull);
      await prefs.setString(key, _board([(8, 'b')]));
      await GameScoresSyncService.claimLocalData(prefs, 'first');
      expect(_scores(prefs.getString(key)), [5]);
      await GameScoresSyncService.claimLocalData(prefs, 'second');
      expect(_scores(prefs.getString(key)), [8]);
    });
  });

  test('the AI answer keeps each flight, hyphenated towns and name brackets', () async {
    const answer = '''
Flights: Korean Air: KE901(2026-05-01, ICN-CDG, 10:00-18:00, Duration:14 hours, Sequence: 1); Korean Air: KE901(2026-06-01, ICN-CDG, 10:00-18:00, Duration:14 hours, Sequence: 2); Korean Air: KE901(2026-06-01, ICN-CDG, 10:00-18:00, Duration:14 hours, Sequence: 2)
Trains: SNCF: TGV1(2026-05-03, Aix-en-Provence - Paris, 10:00-13:00, Duration:3 hours, Sequence: 1); SNCF: TGV2(2026-05-04, Paris-Lyon, 10:00-12:00, Duration:2 hours, Sequence: 2)
Landmarks: Hagia Sophia (Ayasofya); Grand Bazaar(2026-05-04)''';
    final s = await AiService().parseSummary(answer, const {}, null);
    expect(s.flights.single.flights.map((f) => f.flightDate), ['2026-05-01', '2026-06-01']);
    expect(
      s.trains.map((t) => (t.origin, t.destination)),
      [('Aix-en-Provence', 'Paris'), ('Paris', 'Lyon')],
    );
    expect(s.landmarks.first.name, 'Hagia Sophia (Ayasofya)');
  });

  group('Timezone Impostor', () {
    final data = _asset('assets/data/timezone_impostor_cities.json') as Map;

    test('every city gets the offset current tz data gives', () {
      final now = DateTime.parse('${data['reference_datetime']}Z');
      for (final c in data['cities'] as List) {
        final offset = timezoneOffsetMinutes(c['timezone'], now, fallback: 9999);
        if (offset == 9999) continue; // zone unknown: the stored one is used
        expect(offset, c['utc_offset_minutes'], reason: c['name']);
        expect(timezoneOffsetLabel(offset), c['utc_offset_label']);
      }
    });

    test('zones the package lacks have no daylight saving', () {
      final unknown = {
        for (final c in data['cities'] as List)
          if (timezoneOffsetMinutes(c['timezone'], DateTime.utc(2026, 7), fallback: 9999) == 9999)
            c['timezone'],
      };
      expect(
        unknown.difference({
          'Asia/Barnaul', 'Asia/Tomsk', 'Asia/Yangon', 'Europe/Astrakhan',
          'Europe/Kirov', 'Europe/Saratov', 'Europe/Ulyanovsk',
        }),
        isEmpty,
      );
    });

    test('summer time counts', () {
      int paris(int month) => timezoneOffsetMinutes(
        'Europe/Paris', DateTime.utc(2027, month, 10), fallback: 0);
      expect((paris(1), paris(7)), (60, 120));
    });
  });

  test('Which Is Farther answers match their distances', () {
    for (final q in _asset('assets/data/which_is_farther_questions.json') as List) {
      final a = q['a']['km'] as int, b = q['b']['km'] as int;
      expect(q['answer'], a > b ? 'a' : 'b', reason: q['id']);
      expect(max(a, b) / min(a, b), greaterThan(1.019), reason: q['id']);
    }
  });

  test('daily quizzes have four different options and a valid answer', () {
    for (final file in ['quizzes', 'quizzes_hard']) {
      for (final q in _asset('functions/$file.json') as List) {
        expect((q['options'] as List).toSet(), hasLength(4), reason: q['date']);
        expect(q['correctAnswerIndex'], inInclusiveRange(0, 3));
      }
    }
  });
}
