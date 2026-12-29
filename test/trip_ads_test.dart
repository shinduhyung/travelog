import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/services/rewarded_unlock_service.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/trips/trip_add_gate.dart';

class _World {
  _World(this.time);
  final FakeAsync time;
  final start = DateTime(2026, 12, 28);
  final shown = <String>[];
  var premium = false, ready = true, typing = false, paused = 0;
  late final ads = TripAds(
    now: () => start.add(time.elapsed),
    isPremium: () => premium,
    pause: () {
      paused++;
      return Object();
    },
    resume: (_) => paused--,
    show: (trigger, _, __) {
      if (ready) shown.add(trigger);
      return ready;
    },
    isTyping: () => typing,
  );

  void wait(int seconds) => time.elapse(Duration(seconds: seconds));
  void touch(int times) {
    for (var i = 0; i < times; i++) {
      ads.recordTouch();
    }
  }

  void record({bool first = false}) {
    ads.recorded(first: first);
    time.elapse(const Duration(seconds: 1));
  }
}

void main() {
  void world(String name, void Function(_World w) body) =>
      test(name, () => fakeAsync((time) => body(_World(time))));

  world('the rest of the app stands still while any trip screen is open', (w) {
    w.ads.enter('list');
    w.ads.enter('trip');
    expect(w.paused, 1);
    w.ads.leave('trip');
    expect(w.paused, 1);
    w.ads.leave('list');
    expect(w.paused, 0);
  });

  world('no ad for the first trip, however long it took', (w) {
    w.ads.enter('list');
    w.wait(3600);
    w.touch(500);
    w.record(first: true);
    expect(w.shown, isEmpty);
    w.record();
    expect(w.shown, isEmpty, reason: 'counting starts with the first trip');
  });

  world('looking alone never brings an ad, recording does', (w) {
    w.ads.enter('list');
    w.record(first: true);
    w.wait(3600);
    w.touch(500);
    expect(w.shown, isEmpty);
    w.record();
    expect(w.shown, hasLength(1));
    w.record();
    expect(w.shown, hasLength(1), reason: 'counted anew after an ad');
  });

  world('either limit is enough', (w) {
    w.ads.enter('list');
    w.record(first: true);
    w.touch(TripAds.touchLimit - 1);
    w.record();
    expect(w.shown, isEmpty);
    w.touch(1);
    w.record();
    expect(w.shown, ['trip_touch']);
    w.wait(TripAds.timeLimit.inSeconds - 5);
    w.record();
    expect(w.shown, hasLength(1));
    w.wait(5);
    w.record();
    expect(w.shown, ['trip_touch', 'trip_timer']);
  });

  world('time and touches elsewhere do not count', (w) {
    w.ads.enter('list');
    w.record(first: true);
    w.ads.leave('list');
    w.wait(3600);
    w.touch(500);
    w.ads.enter('list');
    w.record();
    expect(w.shown, isEmpty);
  });

  world('two quiet minutes after a rewarded video', (w) {
    w.ads.enter('list');
    w.record(first: true);
    w.wait(600);
    w.ads.rewarded();
    w.record();
    w.wait(100);
    w.record();
    expect(w.shown, isEmpty);
    w.wait(20);
    w.record();
    expect(w.shown, hasLength(1));
  });

  world('no ad for Premium, while typing, or after leaving', (w) {
    w.ads.enter('list');
    w.record(first: true);
    w.wait(600);
    w.premium = true;
    w.record();
    w.premium = false;
    w.typing = true;
    w.record();
    w.typing = false;
    w.ads.recorded();
    w.ads.leave('list');
    w.wait(5);
    expect(w.shown, isEmpty);
  });

  world('a turn without a loaded ad is kept', (w) {
    w.ads.enter('list');
    w.record(first: true);
    w.wait(600);
    w.ready = false;
    w.record();
    w.ready = true;
    w.record();
    expect(w.shown, hasLength(1));
  });

  test('the first trip is free, later ones are not', () {
    bool needs(int saved, int adding, [bool premium = false]) =>
        tripNeedsUnlock(saved: saved, adding: adding, premium: premium);
    expect(needs(0, 1), isFalse);
    expect(needs(1, 1), isTrue);
    expect(needs(0, 5), isTrue);
    expect(needs(9, 1, true), isFalse);
  });

  group('the sheet before a second trip', () {
    late bool? answer;
    late bool closed;
    Future<void> open(WidgetTester tester, {RewardedUnlockResult? video, bool premium = false}) async {
      closed = false;
      answer = null;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              answer = await showModalBottomSheet<bool>(
                context: context,
                builder: (_) => TripAddGate(watch: () async => video!, subscribe: (_) async => premium),
              );
              closed = true;
            },
            child: const Text('save'),
          ),
        ),
      ));
      await tester.tap(find.text('save'));
      await tester.pumpAndSettle();
    }

    testWidgets('a watched video saves', (tester) async {
      await open(tester, video: RewardedUnlockResult.unlocked);
      await tester.tap(find.text('Watch a video'));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });

    for (final result in [RewardedUnlockResult.dismissed, RewardedUnlockResult.unavailable]) {
      testWidgets('${result.name}: stays open and says why', (tester) async {
        await open(tester, video: result);
        await tester.tap(find.text('Watch a video'));
        await tester.pumpAndSettle();
        expect(closed, isFalse);
        expect(find.textContaining(result == RewardedUnlockResult.dismissed ? 'to the end' : 'not ready'), findsOneWidget);
      });
    }

    testWidgets('Premium saves, leaving its sheet does not', (tester) async {
      await open(tester);
      await tester.tap(find.text('Go Premium'));
      await tester.pumpAndSettle();
      expect(closed, isFalse);
      await open(tester, premium: true);
      if (find.text('Go Premium').evaluate().isEmpty) await tester.tap(find.text('save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Go Premium'));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });

    testWidgets('closing it saves nothing', (tester) async {
      await open(tester);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(answer, isNot(true));
    });
  });
}
