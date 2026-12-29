import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/widgets/direct_add_coach.dart';

void main() {
  for (final byBack in [true, false]) {
    testWidgets('spotlight closes ${byBack ? 'with Back' : 'with Later'} and keeps the screen', (tester) async {
      final key = GlobalKey();
      final nav = GlobalKey<NavigatorState>();
      late BuildContext page;
      await tester.pumpWidget(MaterialApp(navigatorKey: nav, home: const Text('home')));
      nav.currentState!.push(MaterialPageRoute<void>(
        builder: (c) {
          page = c;
          return Scaffold(body: Center(child: SizedBox(key: key, width: 40, height: 40)));
        },
      ));
      await tester.pumpAndSettle();
      bool? result;
      DirectAddCoach.spotlight(page,
              targetKey: key, step: 1, totalSteps: 1, emoji: '', title: 'coach', body: 'body')
          .then((v) => result = v);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('coach'), findsOneWidget);
      if (byBack) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byType(TextButton));
      }
      await tester.pump();
      expect(result, isFalse);
      expect(find.text('coach'), findsNothing);
      expect(find.byKey(key), findsOneWidget);
      // Nothing is left behind: the next Back closes the screen.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  }
}
