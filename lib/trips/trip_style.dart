import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

const tripNavy = Color(0xFF0B1A2C);
const tripInk = Color(0xFF101A2B);
const tripMuted = Color(0xFF5F6C80);
const tripAccent = Color(0xFFFF5A36);
const tripPaper = Color(0xFFF5F6F8);
const tripLine = Color(0xFFE6EAEF);

/// The few text styles of the trip screens. Weight is kept for titles, so the
/// eye finds them.
abstract final class TripText {
  static const display = TextStyle(fontSize: 30, height: 1.12, fontWeight: FontWeight.w700, letterSpacing: -.8, color: tripInk);
  static const section = TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.4, color: tripInk);
  static const title = TextStyle(fontSize: 18, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -.3, color: tripInk);
  static const body = TextStyle(fontSize: 16, height: 1.55, color: Color(0xFF2B3748));
  static const meta = TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w500, color: tripMuted);
  static const label = TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w500, color: tripMuted);
  static const button = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, letterSpacing: -.1);
}

/// Main buttons are ink; the accent is left for the route and what is chosen.
ButtonStyle tripPrimary({double height = 50}) => FilledButton.styleFrom(
  backgroundColor: tripInk,
  foregroundColor: Colors.white,
  minimumSize: Size(0, height),
  padding: const EdgeInsets.symmetric(horizontal: 20),
  shape: const StadiumBorder(),
);

ButtonStyle tripSecondary({double height = 50}) => FilledButton.styleFrom(
  backgroundColor: tripPaper,
  foregroundColor: tripInk,
  minimumSize: Size(0, height),
  padding: const EdgeInsets.symmetric(horizontal: 18),
  shape: const StadiumBorder(),
);

/// The words on a button; long translations shrink instead of breaking.
class TripLabel extends StatelessWidget {
  const TripLabel(this.text, {super.key, this.size = 15.5});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, style: TripText.button.copyWith(fontSize: size)),
  );
}

/// A big heading over [lines] lines. A long translation gets smaller letters
/// until it fits whole, with no word broken in two.
class TripHeading extends StatelessWidget {
  const TripHeading(this.text, {super.key, required this.style, required this.width, this.lines = 3, this.align});

  final String text;
  final TextStyle style;
  final double width;
  final int lines;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style.merge(style);
    final full = style.fontSize!;
    var size = full;
    bool fits() {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.copyWith(fontSize: size)),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: lines,
      )..layout(maxWidth: width);
      final cut = painter.didExceedMaxLines;
      var widest = 0.0;
      for (final word in text.split(' ')) {
        painter
          ..text = TextSpan(text: word, style: base.copyWith(fontSize: size))
          ..layout();
        widest = widest > painter.width ? widest : painter.width;
      }
      painter.dispose();
      return !cut && widest <= width;
    }

    while (size > full * .3 && !fits()) {
      size -= 1;
    }
    return SizedBox(
      width: width,
      child: Text(text, maxLines: lines, overflow: TextOverflow.ellipsis, textAlign: align, style: style.copyWith(fontSize: size)),
    );
  }
}

/// A place as people write it. Cities that share a name carry a number in the
/// app's data, as in "Portland(1)".
String placeName(String name) => cityLabel(name).replaceFirst(RegExp(r'\s*\(\d+\)$'), '');

String flagEmoji(String iso) => iso.length != 2
    ? ''
    : String.fromCharCodes(iso.toUpperCase().codeUnits.map((c) => c + 0x1F1E6 - 65));

DateFormat _format(String pattern) => DateFormat(pattern, AppLocale.instance.locale.languageCode);

/// "May 3 – 12, 2026" without repeating the year; a single day stays single.
String tripDates(DateTime? start, DateTime? end) {
  if (start == null) return tr('Dates not set');
  final full = DateFormat.yMMMd(AppLocale.instance.locale.languageCode);
  if (_oneDay(start, end)) return full.format(start);
  if (start.year != end!.year) return '${full.format(start)} – ${full.format(end)}';
  final short = DateFormat.MMMd(AppLocale.instance.locale.languageCode);
  // Languages that write the year first keep it with the first date.
  final yearFirst = full.format(DateTime(2033, 11, 22)).startsWith('2033');
  return yearFirst
      ? '${full.format(start)} – ${short.format(end)}'
      : '${short.format(start)} – ${full.format(end)}';
}

/// "May 3 – May 7": inside a trip the year is known.
String tripSpan(DateTime start, DateTime? end) {
  final f = DateFormat.MMMd(AppLocale.instance.locale.languageCode);
  return _oneDay(start, end) ? f.format(start) : '${f.format(start)} – ${f.format(end!)}';
}

/// A stay may end at the last minute of its only day.
bool _oneDay(DateTime start, DateTime? end) =>
    end == null || !end.isAfter(start) || (end.year, end.month, end.day) == (start.year, start.month, start.day);

String tripDay(DateTime day) => _format('MMMEd').format(day);

String tripWeekday(DateTime day) => _format('E').format(day);

String tripMonth(DateTime day) => _format('MMM').format(day);

String tripLongDay(DateTime day) => _format('MMMMEEEEd').format(day);

String tripNumber(num n) => NumberFormat.decimalPattern(AppLocale.instance.locale.languageCode).format(n);

/// "1 night", "4 nights"; the number's place is up to the language.
String tripCount(int n, String one, String many) =>
    n == 1 ? tr(one) : tr(many).replaceAll('{0}', tripNumber(n));

/// A title made of the places: cities for a short trip in one country,
/// otherwise the countries.
String tripTitle(List<String> countries, List<String> cities) {
  final names = countries.length == 1 && cities.isNotEmpty && cities.length <= 2
      ? cities
      : [for (final c in countries) tr(c)];
  if (names.length <= 3) return names.join(' · ');
  return '${names.take(2).join(' · ')} +${names.length - 2}';
}

/// Buttons that lie on a map or a picture.
final ButtonStyle tripMapButton = IconButton.styleFrom(
  backgroundColor: Colors.white,
  foregroundColor: tripInk,
  fixedSize: const Size.square(44),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  shadowColor: Colors.black45,
  elevation: 3,
);

/// The grip at the top of a sheet.
class TripHandle extends StatelessWidget {
  const TripHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 10, bottom: 14),
      width: 38,
      height: 4.5,
      decoration: BoxDecoration(color: const Color(0xFFD3D9E1), borderRadius: BorderRadius.circular(3)),
    ),
  );
}

extension TripContext on BuildContext {
  PlaceIndex get tripPlaces => PlaceIndex.of(
    read<CityProvider>().allCities,
    read<CountryProvider>().allCountries,
  );

  TripFacts tripFacts(TripLogEntry entry) => TripFacts.of(entry, tripPlaces);
}

/// A number over its label, as in the row of trip figures.
class TripStat extends StatelessWidget {
  const TripStat(this.value, this.label, {super.key, this.color = Colors.white, this.align = CrossAxisAlignment.center});

  final String value, label;
  final Color color;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    // Four of them share a row: larger, each would shrink by a different amount.
    maxScaleFactor: 1.2,
    child: Padding(
    padding: EdgeInsetsDirectional.only(end: align == CrossAxisAlignment.start ? 8 : 0),
    child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: align,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value,
            maxLines: 1,
            style: TextStyle(color: color, fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -.6, height: 1.1)),
      ),
      const SizedBox(height: 3),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label,
            maxLines: 1,
            style: TextStyle(color: color.withValues(alpha: .66), fontSize: 12.5, fontWeight: FontWeight.w500)),
      ),
    ],
  )));
}
