import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/services/return_visit_signal.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final t0 = DateTime(2026, 11, 26, 9);

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('new install: records first open, not done yet', () async {
    await ReturnVisitSignal.onAppStart(isFirstLaunch: true, now: t0);
    final p = await prefs();
    expect(p.getInt('return_visit_first_open_ms'), t0.millisecondsSinceEpoch);
    expect(p.getBool('return_visit_signal_done'), isNull);
  });

  test('reopen under 2h does not fire', () async {
    await ReturnVisitSignal.onAppStart(isFirstLaunch: true, now: t0);
    await ReturnVisitSignal.onAppStart(
        isFirstLaunch: false, now: t0.add(const Duration(minutes: 90)));
    expect((await prefs()).getBool('return_visit_signal_done'), isNull);
  });

  test('reopen within 2-48h fires once', () async {
    await ReturnVisitSignal.onAppStart(isFirstLaunch: true, now: t0);
    await ReturnVisitSignal.onAppStart(
        isFirstLaunch: false, now: t0.add(const Duration(hours: 20)));
    expect((await prefs()).getBool('return_visit_signal_done'), isTrue);
  });

  test('reopen after 48h closes without firing', () async {
    await ReturnVisitSignal.onAppStart(isFirstLaunch: true, now: t0);
    await ReturnVisitSignal.onAppStart(
        isFirstLaunch: false, now: t0.add(const Duration(hours: 60)));
    expect((await prefs()).getBool('return_visit_signal_done'), isTrue);
  });

  test('existing user updating the app never fires', () async {
    await ReturnVisitSignal.onAppStart(isFirstLaunch: false, now: t0);
    final p = await prefs();
    expect(p.getBool('return_visit_signal_done'), isTrue);
    expect(p.getInt('return_visit_first_open_ms'), isNull);
  });
}
