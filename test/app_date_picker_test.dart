import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/utils/app_date_picker.dart';

const _locales = [
  Locale('en'), Locale('de'), Locale('ko'), Locale('ar'), Locale('bg'),
  Locale('cs'), Locale('el'), Locale('es'), Locale('fr'), Locale('hu'),
  Locale('id'), Locale('it'), Locale('ja'), Locale('ms'), Locale('nl'),
  Locale('pl'), Locale('pt', 'BR'), Locale('pt', 'PT'), Locale('ro'),
  Locale('ru'), Locale('sr'), Locale('th'), Locale('vi'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
];

void main() {
  final march20 = DateTime(2026, 3, 20);

  test('day-first locale accepts any separator or none', () {
    for (final text in [
      '20 03 2026', '20.03.2026', '20/3/2026', '20-03-2026', '20032026',
      '200326', '20.3.26', '2026-03-20', '20260320',
    ]) {
      expect(parseLenientDate(text, 'dmy'), march20, reason: text);
    }
  });

  test('month-first locale keeps its order, dots stay day-first', () {
    expect(parseLenientDate('03 05 2026', 'mdy'), DateTime(2026, 3, 5));
    expect(parseLenientDate('03052026', 'mdy'), DateTime(2026, 3, 5));
    expect(parseLenientDate('05.03.2026', 'mdy'), DateTime(2026, 3, 5));
    expect(parseLenientDate('20 03 2026', 'mdy'), march20);
  });

  test('rejects impossible, ambiguous and non-numeric input', () {
    expect(parseLenientDate('31.02.2026', 'dmy'), isNull);
    expect(parseLenientDate('05 03 2026', 'ymd'), isNull);
    expect(parseLenientDate('20 March 2026', 'dmy'), isNull);
    expect(parseLenientDate('2003', 'dmy'), isNull);
    expect(parseLenientDate('', 'dmy'), isNull);
  });

  test('every app language round-trips its own format', () async {
    const delegate = LenientCalendarDelegate();
    for (final locale in _locales) {
      final l = await GlobalMaterialLocalizations.delegate.load(locale);
      final own = l.formatCompactDate(march20);
      expect(delegate.parseCompactDate(own, l), march20, reason: '$locale $own');
      expect(delegate.parseCompactDate('20 03 2026', l), march20,
          reason: '$locale');
    }
  });

  Future<void> open(WidgetTester tester, VoidCallback Function(BuildContext) f) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('de'),
      supportedLocales: const [Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (c) => TextButton(onPressed: f(c), child: const Text('open')),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
  }

  testWidgets('German picker accepts 20 03 2026', (tester) async {
    DateTime? picked;
    await open(tester, (c) => () async {
      picked = await showAppDatePicker(
        context: c,
        initialDate: DateTime(2026, 12, 19),
        firstDate: DateTime(1900),
        lastDate: DateTime(2100),
      );
    });
    await tester.enterText(find.byType(TextField), '20 03 2026');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, march20);
  });

  testWidgets('German range picker accepts digits only', (tester) async {
    DateTimeRange? picked;
    await open(tester, (c) => () async {
      picked = await showAppDateRangePicker(
        context: c,
        firstDate: DateTime(1900),
        lastDate: DateTime(2100),
      );
    });
    await tester.enterText(find.byType(TextField).first, '20032026');
    await tester.enterText(find.byType(TextField).last, '25032026');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(picked, DateTimeRange(start: march20, end: DateTime(2026, 3, 25)));
  });
}
