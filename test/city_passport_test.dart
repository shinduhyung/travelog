// Iconic Cities 여권 화면을 여러 크기·큰 글씨로 그려 넘침이 없는지와 누르기를 확인한다.
//   flutter test test/city_passport_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/widgets/city_passport.dart';

const names = ['Big Ben', 'Tower of London', 'British Museum', 'Buckingham Palace', 'Westminster Abbey',
  "St Paul's Cathedral", 'Tower Bridge'];

void main() {
  const sizes = [Size(320, 568), Size(360, 640), Size(412, 915), Size(800, 1280)];
  for (final size in sizes) {
    for (final scale in [1.0, 1.6]) {
      for (final count in [0, 1, 7, 40]) {
        testWidgets('passport ${size.width.toInt()} x$scale stamps $count', (tester) async {
          final errors = <String>[];
          final old = FlutterError.onError;
          FlutterError.onError = (d) => errors.add(d.exceptionAsString());
          tester.view.physicalSize = size * 2;
          tester.view.devicePixelRatio = 2;
          final completed = [for (var i = 0; i < count; i++) const ['London', 'Paris', 'Tokyo', 'New York City'][i % 4]];
          await tester.pumpWidget(MaterialApp(
            builder: (context, c) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: c!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(children: [
                  CityPassportHeader(completed: completed, total: 40, onBack: () {}),
                  CityPassportPage(
                    city: 'Saint Petersburg',
                    iso: 'RU',
                    color: Colors.red,
                    landmarks: [for (final n in names) PassportLandmark(n, n, n != 'Big Ben')],
                    cityVisited: false,
                    onToggleCity: () {},
                    onToggleLandmark: (_) {},
                    onLandmarkDetails: (_) {},
                    onOpenCity: () {},
                    imageBuilder: (_) => const ColoredBox(color: Colors.white),
                  ),
                ]),
              ),
            ),
          ));
          await tester.pump();
          FlutterError.onError = old;
          expect(errors, isEmpty, reason: errors.join('\n---\n'));
          expect(find.byType(CityStamp), findsNWidgets(count));
          tester.view.reset();
        });
      }
    }
  }

  testWidgets('tap stamps, name opens details, full page shows the city stamp', (tester) async {
    final toggled = <String>[], details = <String>[];
    Widget page(bool all) => MaterialApp(
          home: Scaffold(
            body: CityPassportPage(
              city: 'London',
              iso: 'GB',
              color: Colors.red,
              landmarks: [for (final n in names) PassportLandmark(n, n, all || n != 'Big Ben')],
              cityVisited: true,
              onToggleCity: () => toggled.add('city'),
              onToggleLandmark: toggled.add,
              onLandmarkDetails: details.add,
              imageBuilder: (_) => const ColoredBox(color: Colors.white),
            ),
          ),
        );
    await tester.pumpWidget(page(false));
    expect(find.byType(CityStamp), findsNothing);
    await tester.tap(find.byKey(const ValueKey('landmark-Big Ben')));
    await tester.tap(find.byKey(const ValueKey('details-Big Ben')));
    await tester.longPress(find.byKey(const ValueKey('landmark-Tower Bridge')));
    await tester.tap(find.byKey(const ValueKey('city-visited-London')));
    expect(toggled, ['Big Ben', 'city']);
    expect(details, ['Big Ben', 'Tower Bridge']);
    await tester.pumpWidget(page(true));
    expect(find.byType(CityStamp), findsOneWidget);
  });
}
