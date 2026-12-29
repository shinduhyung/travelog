import 'package:country_flags/country_flags.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/top_picks_menu_screen.dart';
import 'package:jidoapp/screens/top_statues_screen.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
import 'package:provider/provider.dart';

class _SignedInUser extends Fake implements User {}

class _SignedInAuth extends ChangeNotifier implements AuthProvider {
  @override
  final User user = _SignedInUser();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Statues extends ChangeNotifier implements LandmarksProvider {
  @override
  void notifyListeners() => super.notifyListeners();

  @override
  final allLandmarks = [
    Landmark(
      name: 'Statue of Unity',
      city: 'Kevadia',
      latitude: 21.84,
      longitude: 73.72,
      countriesIsoA3: ['IND'],
      attributes: ['Statue'],
    ),
  ];

  @override
  final visitedLandmarks = <String>{};

  @override
  Future<void> addVisitDate(String landmarkName, {DateTime? date}) async {
    visitedLandmarks.add(landmarkName);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Top Picks opens the statue gallery and updates its progress', (
    tester,
  ) async {
    final auth = _SignedInAuth();
    final landmarks = _Statues();
    addTearDown(auth.dispose);
    addTearDown(landmarks.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<LandmarksProvider>.value(value: landmarks),
          ChangeNotifierProvider<SubscriptionService>.value(
            value: SubscriptionService.instance,
          ),
        ],
        child: const MaterialApp(home: TopPicksMenuScreen()),
      ),
    );
    final title = find.text('Tallest Statues');
    await tester.scrollUntilVisible(title, 250);
    await Scrollable.ensureVisible(tester.element(title), alignment: .5);
    await tester.pumpAndSettle();
    final statueCard = find.ancestor(
      of: title,
      matching: find.byType(ClipRRect),
    );
    final openCard = find.descendant(
      of: statueCard,
      matching: find.byType(InkWell),
    );
    // Subscribers only: without Premium the card opens the paywall instead.
    addTearDown(() => PremiumLock.debugSubscribed = null);
    PremiumLock.debugSubscribed = false;
    await tester.tap(openCard);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TopStatuesScreen), findsNothing);
    expect(find.byType(SubscriptionSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(SubscriptionSheet))).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    PremiumLock.debugSubscribed = true;
    landmarks.notifyListeners(); // redraw the cards unlocked
    await tester.pump();
    await tester.tap(openCard);
    await tester.pumpAndSettle();
    expect(find.byType(TopStatuesScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Add Visit · Statue of Unity'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 20'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: statueCard, matching: find.text('1 of 20')),
      findsOneWidget,
    );
  });

  testWidgets(
    'statue grid shows flags and preserves visit recording at phone width',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 790);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final provider = _Statues();
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<LandmarksProvider>.value(
          value: provider,
          child: const MaterialApp(home: TopStatuesScreen()),
        ),
      );
      expect(find.byType(CountryFlag), findsWidgets);
      expect(find.text('182 m'), findsOneWidget);
      expect(find.text('Concrete Museum'), findsNothing);
      expect(find.text('0 / 20'), findsOneWidget);

      await tester.tap(find.byTooltip('Add Visit · Statue of Unity'));
      await tester.pump();
      expect(provider.visitedLandmarks, {'Statue of Unity'});
      expect(find.text('1 / 20'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Adiyogi Shiva Statue'), 275);
      expect(find.text('Adiyogi Shiva Statue'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
