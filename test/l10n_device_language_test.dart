import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

void main() {
  final manifest = jsonDecode(File('assets/l10n/languages.json').readAsStringSync());
  final entries = (manifest['languages'] as List).cast<Map<String, dynamic>>();
  final shipped = [
    AppLocale.english,
    for (final e in entries)
      AppLanguage(e['code'] as String, e['name'] as String, ''),
  ];
  final regional = [
    ...shipped,
    for (final code in ['es-419', 'fr-CA', 'zh-HK'])
      if (!shipped.any((l) => l.code == code)) AppLanguage(code, code, code),
  ];
  Locale locale(String tag) {
    final p = tag.split('_');
    final script = p.length > 1 && p[1].length == 4 ? p[1] : null;
    final country = p.length > 1 && p.last.length < 4 ? p.last : null;
    return Locale.fromSubtags(
        languageCode: p.first, scriptCode: script, countryCode: country);
  }

  void check(List<AppLanguage> languages, Map<String, String> cases) {
    cases.forEach((device, expected) => expect(
        AppLocale.matchDevice([locale(device)], languages), expected,
        reason: device));
  }

  test('shipped languages', () {
    check(shipped, {
      'pt_PT': 'pt-PT', 'pt_AO': 'pt-PT', 'pt_BR': 'pt-BR', 'pt': 'pt-BR',
      'zh_Hant_TW': 'zh-Hant', 'zh_TW': 'zh-Hant', 'zh_Hans_CN': 'zh-Hans',
      'zh_CN': 'zh-Hans', 'de_AT': 'de', 'ko_KR': 'ko', 'en_US': 'en',
      'xx_YY': 'en',
    });
  });

  test('regional variants', () {
    check(regional, {
      'es_ES': 'es', 'es': 'es', 'es_MX': 'es-419', 'es_US': 'es-419',
      'fr_FR': 'fr', 'fr_BE': 'fr', 'fr_CA': 'fr-CA',
      'zh_Hant_HK': 'zh-HK', 'zh_HK': 'zh-HK', 'zh_Hant_MO': 'zh-HK',
      'zh_Hant_TW': 'zh-Hant', 'zh_Hans_HK': 'zh-Hans', 'pt_PT': 'pt-PT',
    });
  });

  test('first matching device locale wins', () {
    expect(
        AppLocale.matchDevice(
            const [Locale('xx'), Locale('pt', 'PT'), Locale('en')], shipped),
        'pt-PT');
  });
}
