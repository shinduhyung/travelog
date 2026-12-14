import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/christmas/christmas_sale_banner.dart';
import 'package:jidoapp/widgets/notices/app_open_notice_dialogs.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

ProductDetails _product(String id, double price) => ProductDetails(
  id: id,
  title: '',
  description: '',
  price: '\$$price',
  rawPrice: price,
  currencyCode: 'USD',
);

PurchaseDetails _purchase(String id, PurchaseStatus status) => PurchaseDetails(
  productID: id,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: '',
    source: 'test',
  ),
  transactionDate: null,
  status: status,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sub = SubscriptionService.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ChristmasCampaign.debugSaleActive = true;
    sub.debugAllowSale(
      sale: _product(SubscriptionService.kLifetimeChristmasId, 24.99),
      regular: _product(SubscriptionService.kLifetimeId, 49.99),
    );
  });
  tearDown(() => ChristmasCampaign.debugSaleActive = false);

  for (final id in SubscriptionService.lifetimeIds) {
    for (final status in [PurchaseStatus.purchased, PurchaseStatus.restored]) {
      test('$id ${status.name}: the sale is gone in the same instant', () async {
        expect(sub.christmasOffer, isNotNull);
        // No await: order records and ad events have not been written yet.
        sub.debugPurchaseUpdate([_purchase(id, status)]);
        expect(sub.christmasOffer, isNull);
        expect(sub.isLifetime, isTrue);
        expect(sub.christmasRuledOut, isTrue);
        expect(
          await sub.buyProduct(SubscriptionService.kLifetimeChristmasId),
          isFalse,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('ever_owned_lifetime'), isTrue);
        expect(prefs.getBool('is_lifetime'), isTrue);
      });
    }
  }

  test('a subscription, a cancel or an error leaves the sale on', () {
    sub.debugPurchaseUpdate([
      _purchase(SubscriptionService.kLifetimeChristmasId, PurchaseStatus.canceled),
      _purchase(SubscriptionService.kLifetimeChristmasId, PurchaseStatus.error),
    ]);
    expect(sub.christmasOffer, isNotNull);
    sub.debugPurchaseUpdate([
      _purchase(SubscriptionService.kMonthlyId, PurchaseStatus.purchased),
    ]);
    expect(sub.christmasOffer, isNotNull);
  });

  testWidgets('home banner and an open sale popup go away on purchase', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: sub,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Column(
              children: [
                const ChristmasSaleBanner(),
                TextButton(
                  onPressed: () => showDialog<bool>(
                    context: context,
                    builder: (_) => ChristmasSaleDialog(offer: sub.christmasOffer!),
                  ),
                  child: const Text('open'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(GestureDetector), findsWidgets);
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('\$24.99'), findsWidgets);

    sub.debugPurchaseUpdate([
      _purchase(SubscriptionService.kLifetimeId, PurchaseStatus.restored),
    ]);
    await tester.pump();
    expect(find.textContaining('24.99'), findsNothing);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ChristmasSaleDialog), findsNothing);
    expect(
      tester.getSize(find.byType(ChristmasSaleBanner)).height,
      0,
    );
    // Let the push-list sign-off give up waiting for a device ID.
    await tester.pump(const Duration(seconds: 25));
    await tester.pump(const Duration(seconds: 25));
  });
}
