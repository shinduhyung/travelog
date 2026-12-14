import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/services/app_open_notices.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('new users never get either popup', () async {
    SharedPreferences.setMockInitialValues({});
    await AppOpenNotices.skipForNewUser();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppOpenNotices.landmarksKey), isTrue);
    expect(prefs.getBool(AppOpenNotices.christmasKey), isTrue);
    expect(await AppOpenNotices.maybeShow(), isFalse);
  });

  test('during onboarding nothing is shown or used up', () async {
    SharedPreferences.setMockInitialValues({});
    // isOnboardingActive is true until the app decides otherwise.
    expect(await AppOpenNotices.maybeShow(), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppOpenNotices.landmarksKey), isNull);
  });

  test('every listed landmark exists and has a known country', () {
    List<dynamic> read(String f) => jsonDecode(File(f).readAsStringSync());
    final all = {
      for (final l in read('assets/all_landmarks.json')) l['name'] as String: l,
    };
    final geo = jsonDecode(File('assets/custom.geo.json').readAsStringSync());
    final app = {
      for (final f in geo['features'])
        f['properties']['iso_a3_eh'] ?? f['properties']['iso_a3'],
    };
    final names = read(NewLandmarks.asset).cast<String>();
    expect(names.toSet().length, names.length);
    for (final name in names) {
      final codes = all[name]?['countriesIsoA3'] as List?;
      expect(codes, isNotEmpty, reason: name);
      expect(app.containsAll(codes!), isTrue, reason: '$name $codes');
    }
  });

  test('Antarctica, outside the country list, still gets a name and a flag', () {
    final places = NewLandmarks.byIso(const []);
    expect(places['ATA']!.isoA2, 'AQ');
  });

  test('NEW tags stay until the list is opened, and skip new users', () async {
    SharedPreferences.setMockInitialValues({});
    await NewLandmarks.loadShowNew();
    expect(NewLandmarks.showNew.value, isTrue);
    await NewLandmarks.markOpened();
    expect(NewLandmarks.showNew.value, isFalse);
    await NewLandmarks.loadShowNew();
    expect(NewLandmarks.showNew.value, isFalse);

    SharedPreferences.setMockInitialValues({});
    await AppOpenNotices.skipForNewUser();
    await NewLandmarks.loadShowNew();
    expect(NewLandmarks.showNew.value, isFalse);
  });
}
