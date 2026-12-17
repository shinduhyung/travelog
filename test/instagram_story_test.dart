// Instagram 스토리를 작은 폰~큰 폰, 큰 글씨로 그려서 넘침이 없는지와 넘기기를 확인한다.
//   flutter test test/instagram_story_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/widgets/instagram_story.dart';

const places = [
  InstagramPlace('Eiffel Tower', 'a', 'FR', 800 / 533),
  InstagramPlace("St. Peter's Basilica", 'b', 'VA', 800 / 588),
  InstagramPlace('Empire State Building', 'c', 'US', 800 / 534),
];

void main() {
  const sizes = [Size(320, 568), Size(360, 640), Size(412, 915), Size(800, 1280), Size(740, 360)];
  const scales = [1.0, 1.6];

  for (final size in sizes) {
    for (final scale in scales) {
      testWidgets('story ${size.width.toInt()}x${size.height.toInt()} x$scale', (tester) async {
        final errors = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d.exceptionAsString());
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2;
        final steps = <int>[];
        var toggles = 0;
        await tester.pumpWidget(MaterialApp(
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: c!,
          ),
          home: InstagramStory(
            places: places,
            index: 1,
            visited: const {"St. Peter's Basilica"},
            onStep: steps.add,
            onToggleVisited: () => toggles++,
            onDetails: () {},
            onClose: () {},
            imageBuilder: (_) => const ColoredBox(color: Colors.blueGrey),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tapAt(Offset(size.width * 0.8, size.height / 2));
        await tester.tapAt(Offset(size.width * 0.1, size.height / 2));
        await tester.tap(find.byKey(const ValueKey('story-visited')));
        await tester.pump(const Duration(milliseconds: 300));
        FlutterError.onError = old;
        expect(errors, isEmpty, reason: errors.join('\n---\n'));
        expect(steps, [1, -1]);
        expect(toggles, 1);
        expect(find.text('#2'), findsOneWidget);
        expect(find.text('#StPetersBasilica'), findsOneWidget);
        tester.view.reset();
      });
    }
  }
}
