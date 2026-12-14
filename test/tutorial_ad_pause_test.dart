import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/onboarding_tutorial_screen.dart';
import 'package:jidoapp/screens/welcome_screen.dart';
import 'package:jidoapp/services/ad_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Countries extends ChangeNotifier implements CountryProvider {
  @override
  bool get isLoading => false;
  @override
  List<Country> get allCountries => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Widget home) => ChangeNotifierProvider<CountryProvider>(
      create: (_) => _Countries(),
      child: MaterialApp(home: home),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('ads stay paused until every onboarding screen lets go', () {
    final ads = AdService.instance;
    ads.setTutorialActive('welcome');
    ads.setTutorialActive('tutorial');
    ads.clearTutorialActive('welcome');
    expect(ads.isTutorialActive, isTrue);
    ads.clearTutorialActive('welcome');
    expect(ads.isTutorialActive, isTrue);
    ads.clearTutorialActive('tutorial');
    expect(ads.isTutorialActive, isFalse);
  });

  test('the tutorial end ad returns at once when no ad is loaded', () async {
    await AdService.instance
        .showTutorialEndAd()
        .timeout(const Duration(milliseconds: 500));
  });

  // The tutorial mounts before the welcome screen is disposed, so the welcome
  // screen's cleanup used to switch ads back on during the tutorial.
  testWidgets('ads stay paused when the tutorial replaces the welcome screen',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(WelcomeScreen(onStartTutorial: () {})),
    );
    expect(AdService.instance.isTutorialActive, isTrue);

    await tester.pumpWidget(
      _app(OnboardingTutorialScreen(onComplete: () {})),
    );
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(AdService.instance.isTutorialActive, isTrue);

    await tester.pumpWidget(_app(const SizedBox()));
    expect(AdService.instance.isTutorialActive, isFalse);
  });
}
