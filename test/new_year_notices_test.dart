// 새해 업데이트 알림창 네 개: 여러 화면 크기에서 넘치지 않는지, 어떤 단추가 무엇을 돌려주는지 본다.
// NOTICE_SHOTS=<폴더> 를 주면 화면을 PNG로 남긴다.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/screens/update_details_screen.dart';
import 'package:jidoapp/widgets/notices/new_year_details.dart';
import 'package:jidoapp/widgets/notices/new_year_notices.dart';

void main() {
  final shots = Platform.environment['NOTICE_SHOTS'];

  setUpAll(() async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    // 앱 자료를 폴더에서 바로 읽는다(--no-test-assets로도 돌게).
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final name = Uri.decodeFull(utf8.decode(message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes)));
      if (name == 'AssetManifest.bin') return const StandardMessageCodec().encodeMessage(<Object?, Object?>{});
      final file = File(name);
      return file.existsSync() ? ByteData.sublistView(file.readAsBytesSync()) : null;
    });
    ByteData read(String path) => ByteData.sublistView(File(path).readAsBytesSync());
    if (shots == null) return;
    final text = FontLoader('Roboto');
    final fonts = '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts';
    for (final w in ['regular', 'medium', 'bold', 'black']) {
      text.addFont(Future.value(read('$fonts/Roboto-$w.ttf')));
    }
    await text.load();
    await (FontLoader('MaterialIcons')..addFont(Future.value(read('$fonts/MaterialIcons-Regular.otf')))).load();
  });

  final dialogs = <String, Widget Function()>{
    '1_new_year': () => const NewYearIntroDialog(states: true, cities: true),
    '2_trip_logs': () => const TripLogsNoticeDialog(),
    '3_statedex': () => const StateDexNoticeDialog(),
    '4_cities': () => const CityListNoticeDialog(cities: 36809, places: 243, more: true),
  };

  Future<NoticeChoice? Function()> open(WidgetTester tester, Widget dialog, Size size, {double text = 1, GlobalKey? key}) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    NoticeChoice? result;
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          navigatorKey: nav,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: const Scaffold(backgroundColor: Color(0xFFB9C2CC)),
        ),
      ),
    );
    showDialog<NoticeChoice>(context: nav.currentContext!, builder: (_) => dialog).then((r) => result = r);
    for (var i = 0; i < 22; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      if (i % 4 == 0) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    }
    return () => result;
  }

  for (final MapEntry(key: name, value: make) in dialogs.entries) {
    testWidgets('$name: 화면 크기와 글자 크기', (tester) async {
      final key = GlobalKey();
      await open(tester, make(), const Size(390, 844), key: key);
      expect(tester.takeException(), isNull);
      if (shots != null) {
        await tester.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e, onError: (_, _) {});
          }
        });
        await tester.pump();
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('$shots/$name.png').writeAsBytes(png!.buffer.asUint8List());
        });
      }
      for (final (size, text) in const [(Size(320, 568), 1.6), (Size(844, 390), 1.0), (Size(820, 1180), 1.0)]) {
        await open(tester, make(), size, text: text);
        expect(tester.takeException(), isNull, reason: '$size x$text');
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (name, page) in [('a_trip_logs', tripLogsDetails()), ('b_statedex', stateDexDetails()), ('c_cities', cityListPage(null))]) {
    testWidgets('$name: 자세히 보기', (tester) async {
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      for (final (size, text) in [(const Size(320, 568), 1.6), (const Size(844, 390), 1.0), (const Size(820, 1180), 1.0), (Size(390, shots == null ? 844 : 6000), 1.0)]) {
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(splashFactory: InkRipple.splashFactory),
            builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
            home: page,
          ),
        ));
        for (final part in (page as UpdateDetailsScreen).parts) {
          await tester.scrollUntilVisible(find.text(part.title), 200, scrollable: find.byType(Scrollable).first);
          for (final picture in part.pictures) {
            expect(File('assets/notices/$picture.webp').existsSync(), isTrue, reason: picture);
          }
        }
        expect(tester.takeException(), isNull, reason: '$size x$text');
      }
      if (shots != null) {
        await tester.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          await File('$shots/$name.png').writeAsBytes((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('다음·건너뛰기·닫기·자세히 보기', (tester) async {
    const size = Size(390, 844);
    for (final (dialog, tap, want) in <(Widget, Finder, NoticeChoice)>[
      (const NewYearIntroDialog(states: false, cities: false), find.text("See what's new"), NoticeChoice.next),
      (const NewYearIntroDialog(states: true, cities: true), find.text('Skip'), NoticeChoice.close),
      (const TripLogsNoticeDialog(), find.byTooltip('Close'), NoticeChoice.close),
      (const StateDexNoticeDialog(), find.text('Next'), NoticeChoice.next),
      (const CityListNoticeDialog(cities: 1, places: 1, more: false), find.text('Done'), NoticeChoice.next),
    ]) {
      final result = await open(tester, dialog, size);
      if (dialog is NewYearIntroDialog) {
        expect(find.text('Cities'), dialog.cities ? findsOneWidget : findsNothing);
        expect(find.text('StateDex'), dialog.states ? findsOneWidget : findsNothing);
      }
      await tester.tap(tap);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(result(), want);
    }
    // 자세히 보기는 창 위에 열리고, 돌아오면 같은 창에서 다음으로 간다.
    for (final dialog in const [TripLogsNoticeDialog(), StateDexNoticeDialog(), CityListNoticeDialog(cities: 1, places: 1, more: true)]) {
      final result = await open(tester, dialog, size);
      await tester.tap(find.text('See details'));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateDetailsScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(result(), isNull);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(result(), NoticeChoice.next);
    }
    // 다음 장이 있으면 도시 첫 장은 그냥 닫을 수 없다.
    await open(tester, const CityListNoticeDialog(cities: 1, places: 1, more: true), size);
    expect(find.byTooltip('Close'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
