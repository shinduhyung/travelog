// The flight passport as the first tab of the Passport screen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/flight_plus/passport_screen.dart' as flight;
import 'package:jidoapp/screens/passport_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flight_plus_fakes.dart';

Future<void> run(WidgetTester tester, [int milliseconds = 2000]) async {
  for (var t = 0; t < milliseconds; t += 200) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final size in const [Size(320, 568), Size(360, 720), Size(390, 844)]) {
    testWidgets('first tab ${size.width.toInt()}', (tester) async {
      phone(tester, size);
      await tester.pumpWidget(deckApp(const PassportScreen()));
      await run(tester, 600);
      final tabs = [for (final t in ['Flight Passport', 'My Passport', 'Global Rankings']) tester.getCenter(find.widgetWithText(Tab, t)).dx];
      expect(tabs, [...tabs]..sort());
      expect(find.byType(flight.PassportScreen), findsOneWidget);
      expect(find.byType(CloseButton), findsNothing);
      await shot(tester, 'tab_${size.width.toInt()}_cover');
      await tester.tap(find.byKey(const ValueKey('passport-cover')));
      await run(tester, 2000);
      expect(find.byType(BackButton), findsNothing);
      await shot(tester, 'tab_${size.width.toInt()}_open');

      // Turning a page stays on this tab.
      await tester.drag(find.byType(PageView).last, const Offset(-200, 0));
      await run(tester, 800);
      final bar = DefaultTabController.of(tester.element(find.byType(TabBar)));
      expect(bar.index, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the book stays open while another tab is read', (tester) async {
    phone(tester, const Size(390, 844));
    await tester.pumpWidget(deckApp(DefaultTabController(
      length: 2,
      child: Builder(
        builder: (context) => const Scaffold(
          body: TabBarView(children: [flight.PassportScreen(embedded: true), Text('other')]),
        ),
      ),
    )));
    await run(tester, 400);
    await tester.tap(find.byKey(const ValueKey('passport-cover')));
    await run(tester, 2000);
    final bar = DefaultTabController.of(tester.element(find.byType(TabBarView)));
    bar.animateTo(1);
    await run(tester, 800);
    expect(find.text('other'), findsOneWidget);
    bar.animateTo(0);
    await run(tester, 800);
    expect(find.byKey(const ValueKey('passport-cover')), findsNothing);
    expect(find.byKey(const ValueKey('passport-add')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
