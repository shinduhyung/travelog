import 'package:flutter/material.dart';

/// [showDatePicker], but the keyboard entry field also accepts dates typed with
/// other separators or none at all. Some phone keypads have no "." key, which
/// made formats such as 20.03.2026 impossible to type.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
  TransitionBuilder? builder,
}) => showDatePicker(
  context: context,
  initialDate: initialDate,
  firstDate: firstDate,
  lastDate: lastDate,
  helpText: helpText,
  builder: builder,
  calendarDelegate: const LenientCalendarDelegate(),
);

/// [showDateRangePicker] with the same forgiving keyboard entry.
Future<DateTimeRange?> showAppDateRangePicker({
  required BuildContext context,
  DateTimeRange? initialDateRange,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
  TransitionBuilder? builder,
}) => showDateRangePicker(
  context: context,
  initialDateRange: initialDateRange,
  firstDate: firstDate,
  lastDate: lastDate,
  helpText: helpText,
  builder: builder,
  calendarDelegate: const LenientCalendarDelegate(),
);

class LenientCalendarDelegate extends GregorianCalendarDelegate {
  const LenientCalendarDelegate();

  @override
  DateTime? parseCompactDate(
    String? inputString,
    MaterialLocalizations localizations,
  ) {
    final strict = localizations.parseCompactDate(inputString);
    // The strict parser reads "26" as the year 26; let the lenient one expand it.
    if (strict != null && strict.year >= 100) return strict;
    if (inputString == null) return null;
    return parseLenientDate(
      inputString,
      _fieldOrder(localizations.formatCompactDate(DateTime(2033, 11, 22))),
    );
  }

  /// "dmy", "mdy" or "ymd", read off how the locale writes 22 November 2033.
  static String _fieldOrder(String sample) => [
    for (final match in RegExp(r'\d+').allMatches(_asciiDigits(sample)))
      switch (match[0]) {
        '22' => 'd',
        '11' => 'm',
        _ => 'y',
      },
  ].join();
}

/// Parses a numeric date in the locale's [order], falling back to another order
/// only when a single reading is possible. Returns null rather than guess.
DateTime? parseLenientDate(String input, String order) {
  final text = _asciiDigits(input).trim();
  if (!RegExp(r'^[\d\s./\-,]+$').hasMatch(text)) return null;
  final groups = [for (final m in RegExp(r'\d+').allMatches(text)) m[0]!];

  DateTime? read(String fields) {
    final parts = <String, String>{};
    if (groups.length == 3) {
      for (var i = 0; i < 3; i++) {
        parts[fields[i]] = groups[i];
      }
    } else if (groups.length == 1 && const [6, 8].contains(text.length)) {
      var start = 0;
      for (final field in fields.split('')) {
        final width = field == 'y' ? text.length - 4 : 2;
        parts[field] = text.substring(start, start += width);
      }
    } else {
      return null;
    }
    return _validDate(parts['y']!, parts['m']!, parts['d']!);
  }

  // Dotted dates that end in the year are day-first everywhere, so someone
  // using the app in English can still type 05.03.2026 for 5 March.
  final dotted = RegExp(r'^\d{1,2}\s*\.\s*\d{1,2}\s*\.\s*\d{4}\.?$');
  if (dotted.hasMatch(text)) return read('dmy');

  final expected = order.length == 3 ? read(order) : null;
  if (expected != null) return expected;
  final readings = {
    for (final fields in const ['dmy', 'mdy', 'ymd']) ?read(fields),
  };
  return readings.length == 1 ? readings.single : null;
}

DateTime? _validDate(String y, String m, String d) {
  if (m.length > 2 || d.length > 2 || (y.length != 2 && y.length != 4)) {
    return null;
  }
  var year = int.parse(y);
  if (y.length == 2) {
    final century = DateTime.now().year ~/ 100 * 100;
    year += century;
    if (year > DateTime.now().year + 10) year -= 100;
  }
  final month = int.parse(m);
  final day = int.parse(d);
  if (year < 1800) return null;
  final date = DateTime(year, month, day);
  // DateTime rolls 31 February over into March; reject it instead.
  return date.month == month && date.day == day ? date : null;
}

/// Arabic and Persian digits to 0-9.
String _asciiDigits(String text) => text.replaceAllMapped(
  RegExp('[\u0660-\u0669\u06F0-\u06F9]'),
  (m) => '${m[0]!.codeUnitAt(0) & 0xF}',
);
