// My Trips의 아이콘 도크와 검색창을 실제 폭(작은 폰~큰 폰의 카드 안쪽 폭)과
// 큰 글씨로 그려서 넘침이 없는지 확인한다.
//   flutter test test/my_trips_dock_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/widgets/my_trips_dock.dart';
import 'package:jidoapp/widgets/next_adventure_card.dart';

void main() {
  // 화면 폭 - 바깥 여백 48 - 프로필 카드 안쪽 여백 48
  const widths = [320.0 - 96, 360.0 - 96, 412.0 - 96];
  const scales = [1.0, 1.3, 1.6];

  for (final w in widths) {
    for (final scale in scales) {
      for (final quiz in DockQuizState.values) {
        for (final xmas in [true, false]) {
          testWidgets('dock ${w.toInt()}w x$scale ${quiz.name} xmas=$xmas', (tester) async {
            final errors = <String>[];
            final old = FlutterError.onError;
            FlutterError.onError = (d) => errors.add(d.exceptionAsString());
            tester.view.physicalSize = const Size(412, 900) * 3;
            tester.view.devicePixelRatio = 3;
            await tester.pumpWidget(
              MaterialApp(
                home: MediaQuery(
                  data: MediaQueryData(size: const Size(412, 900), textScaler: TextScaler.linear(scale)),
                  child: Scaffold(
                    body: Center(
                      child: SizedBox(
                        width: w,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const NextAdventureCard(),
                            MyTripsDock(
                              duelInvites: 1234,
                              quiz: quiz,
                              quizExpert: true,
                              christmas: xmas,
                              onFriends: () {},
                              onStats: () {},
                              onProfile: () {},
                              onQuiz: () {},
                              onGames: () {},
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 500));
            FlutterError.onError = old;
            expect(errors, isEmpty, reason: errors.join('\n---\n'));
            expect(find.text('Profile'), findsOneWidget);
            await tester.pumpWidget(const SizedBox());
            tester.view.reset();
          });
        }
      }
    }
  }
}
