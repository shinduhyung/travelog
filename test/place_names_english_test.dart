// City, landmark and World Heritage names stay English in every language, while
// country names and interface words are still translated.
// Needs the catalogs in build/l10n: python tool/l10n/build.py --check
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/l10n/catalog_store.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Singapore, Monaco, Orange or Palace are also countries and interface words,
  // so only leaving out tr() keeps such places in English.
  test('screens show city and landmark names without tr()', () {
    final name = RegExp(r'\btr\((?:(?:l|lm|landmark|site|sight|city|stop|spot|u)'
        r'\.(?:name|displayName|city)|cityLabel\(|placeName\(|cityName\))');
    final found = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final (i, line) in f.readAsLinesSync().indexed)
            // plainName(tr(...)) only compares what was typed in a search.
            if (name.hasMatch(line) && !line.contains('plainName(tr('))
              '${f.path}:${i + 1} ${line.trim()}',
    ];
    expect(found, isEmpty);
  });

  test('place names stay English, countries and interface words do not',
      () async {
    SharedPreferences.setMockInitialValues({});
    final cache = Directory.systemTemp.createTempSync('l10n_places');
    addTearDown(() => cache.deleteSync(recursive: true));
    AppLocale.store = CatalogStore(
      client: MockClient((request) async {
        final name = Uri.decodeComponent(request.url.pathSegments.last)
            .split('/')
            .last;
        final file = File('build/l10n/$name');
        if (!file.existsSync()) return http.Response('missing $name', 404);
        return http.Response.bytes(file.readAsBytesSync(), 200);
      }),
      directory: () async => cache,
    );
    final locale = AppLocale.instance;
    await locale.load();

    List<Map<String, dynamic>> read(String path) =>
        (jsonDecode(File(path).readAsStringSync()) as List).cast();
    final sites = read('assets/unesco_landmarks.json');
    final landmarks = read('assets/all_landmarks.json');
    final cities = read('assets/cities15000.json');
    // Interface words, months, colours and categories that places share.
    const sharedWords = {
      'amber', 'andes', 'asia', 'august', 'best', 'cable cars', 'canton', //
      'dark', 'date', 'federal', 'green', 'hot springs', 'huaiyang', 'imperial',
      'independence', 'jan', 'jiangxi', 'march', 'medina', 'mon', 'normal',
      'old city', 'orange', 'palace', 'republic', 'rugby', 'spring', 'taizhou',
      'temple', 'university',
    };
    locale.keepInEnglish(cities.map((c) => c['name'] as String));
    LandmarksProvider.keepNamesInEnglish(
        landmarks.map((l) => l['name'] as String));
    UnescoProvider.keepNamesInEnglish(sites.expand((s) =>
        [s['name'] as String, if (s['short_name'] != null) s['short_name'] as String]));

    for (final code in ['ko', 'ja', 'de']) {
      await locale.setLanguage(code);
      await locale.ready;
      expect(locale.isDownloading, isFalse);

      final translated = [
        for (final site in sites)
          if (tr(site['name'] as String) != site['name']) site['name'],
        for (final l in landmarks)
          if (tr(l['name'] as String) != l['name']) l['name'],
        for (final c in cities)
          if (tr(c['name'] as String) != c['name']) c['name'],
      ];
      // Names that are countries or interface words too are shown without tr()
      // where they are places.
      expect(
          translated.where((n) =>
              locale.countryName(n as String) == n &&
              !sharedWords.contains(n.toLowerCase())),
          isEmpty,
          reason: code);
      for (final name in ['Paris', 'London', 'Colosseum', 'Uluru']) {
        expect(tr(name), name, reason: code);
      }
      for (final word in ['Date', 'Best', 'March', 'Dark', 'Palace']) {
        expect(tr(word), isNot(word), reason: '$code $word');
      }
      expect(tr('Germany'), isNot('Germany'));
      expect(tr('Cable Cars'), isNot('Cable Cars'));
      expect(tr('Settings'), isNot('Settings'));
      expect(
        tr('Are you sure you want to remove all visit records for Orange?',
            entities: ['Orange']),
        allOf(contains('Orange'), isNot(startsWith('Are you sure'))),
      );
    }
  });
}
