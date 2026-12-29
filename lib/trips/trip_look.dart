import 'package:flutter/material.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_orb.dart';
import 'package:jidoapp/trips/trip_passport.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jidoapp/utils/trip_places.dart';

/// The ways the top of My Trip Logs can look. The names are saved: keep them.
enum TripLook {
  lights('City lights'),
  sunrise('Sunrise'),
  antique('Antique'),
  continents('Continents'),
  raised('Raised'),
  glass('Glass'),
  stickers('Stickers'),
  orbit('Photo ring'),
  foil('Gold foil'),
  cover('Cover'),
  suitcase('Suitcase'),
  calendar('Calendar'),
  map('Map'),
  strips('Strips'),
  numbers('Numbers'),
  shapes('Countries'),
  collage('Collage');

  const TripLook(this.label);

  final String label;

  bool get isGlobe => index <= foil.index;

  static const _key = 'trip_look_kept', _lastKey = 'trip_looks_seen';

  /// The look on the screen.
  static final ValueNotifier<TripLook> chosen = ValueNotifier(continents);

  /// Whether it is another globe every time My Trip Logs opens, as long as the
  /// traveller keeps none.
  static final ValueNotifier<bool> random = ValueNotifier(true);

  static TripLook _another(List<String> seen) =>
      ([for (final l in values) if (l.isGlobe && !seen.contains(l.name)) l]..shuffle()).first;

  /// The globes shown lately, the latest first: none of them comes again soon.
  static Future<void> _show(SharedPreferences prefs) async {
    final seen = prefs.getStringList(_lastKey) ?? const <String>[];
    chosen.value = _another(seen);
    await prefs.setStringList(_lastKey, [chosen.value.name, ...seen].take(5).toList());
  }

  /// For each time the screen opens.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final kept = values.where((l) => l.name == prefs.getString(_key)).firstOrNull;
    random.value = kept == null;
    if (kept != null) {
      chosen.value = kept;
      return;
    }
    // Whoever comes for the first time sees the continents.
    if (prefs.getStringList(_lastKey) == null) {
      chosen.value = continents;
      await prefs.setStringList(_lastKey, [continents.name]);
      return;
    }
    await _show(prefs);
  }

  static Future<void> choose(TripLook look) async {
    chosen.value = look;
    random.value = false;
    await (await SharedPreferences.getInstance()).setString(_key, look.name);
  }

  static Future<void> chooseRandom() async {
    random.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    final seen = prefs.getStringList(_lastKey) ?? const <String>[];
    if (chosen.value.isGlobe) await prefs.setStringList(_lastKey, {chosen.value.name, ...seen}.take(5).toList());
    await _show(prefs);
  }
}

/// What every look is made of.
class TripLookData {
  TripLookData({
    required List<TripWithFacts> trips,
    required this.countries,
    required this.places,
    required this.onOpen,
    DateTime? today,
  }) : _today = today ?? DateTime.now(),
       trips = [...trips]..sort((a, b) => _when(b).compareTo(_when(a))),
       totals = TripTotals(trips, today: today);

  static DateTime _when(TripWithFacts t) => t.$2.start ?? t.$1.date;

  final DateTime _today;

  /// The latest first.
  final List<TripWithFacts> trips;
  final TripTotals totals;
  final List<Country> countries;
  final PlaceIndex places;
  final void Function(String id) onOpen;

  bool _isPast(TripWithFacts t) {
    final start = t.$2.start;
    if (start == null) return true;
    final cutoff = DateTime(_today.year, _today.month, _today.day);
    return !start.isAfter(cutoff);
  }

  late final TripWorld world = TripWorld.of(countries, totals.flags);

  /// The countries in the order of the trips.
  late final List<TripLand> lands = () {
    final by = {for (final l in world.visited) l.country.isoA2.toUpperCase(): l};
    return [
      for (final f in {for (final t in trips) if (_isPast(t)) for (final f in t.$2.flags) f.toUpperCase()}) ?by[f],
    ];
  }();

  /// Every city once, the latest first.
  late final List<TripStop> cities = () {
    final seen = <String>{};
    return [
      for (final t in trips)
        if (_isPast(t))
          for (final s in t.$2.stops)
            // A trip that only knows its countries has those as stops.
            // Nor is a place such as Petra a city.
            if (places.city(s.name, s.iso) case final c? when c is! TripPlace && seen.add('${s.iso} ${s.name}')) s,
    ];
  }();

  late final List<(String, int)> continents = () {
    final n = <String, int>{};
    for (final l in lands) {
      if (l.country.continent case final c? when tripContinentColors.containsKey(c)) n[c] = (n[c] ?? 0) + 1;
    }
    return [for (final e in n.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
  }();

  int get year => _when(trips.first).year;

  Color theme(String iso) => places.country(iso)?.themeColor ?? continentColor(places.country(iso)?.continent);
}

/// Narrow heavy capitals. Letters they lack come from the app's own narrow
/// face, all of them, so that a word is never a mix.
TextStyle tripPoster(String text, double size, {Color? color, double height = .95, bool heavy = true, double spacing = 0}) => TextStyle(
  fontFamily: text.runes.every((r) => r < 0x100 || r == 0x2013) ? (heavy ? 'TripBold' : 'TripSemi') : 'TravelogCondensed',
  fontSize: size,
  height: height,
  letterSpacing: spacing,
  color: color,
);

/// One line of [tripPoster] that shrinks when a language needs more room.
class PosterText extends StatelessWidget {
  const PosterText(this.text, this.size, {super.key, this.color, this.heavy = true, this.caps = true, this.align = AlignmentDirectional.centerStart, this.spacing = 0, this.shadows});

  final String text;
  final double size, spacing;
  final Color? color;
  final bool heavy, caps;
  final AlignmentGeometry align;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final t = caps ? text.toUpperCase() : text;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: align,
      child: Text(t, maxLines: 1, style: tripPoster(t, size, color: color, heavy: heavy, spacing: spacing).copyWith(shadows: shadows)),
    );
  }
}

/// The buttons over every look.
class TripLookBar extends StatelessWidget {
  const TripLookBar({super.key, required this.color, required this.onSearch, required this.onLook, this.title = false});

  final Color color;
  final bool title;
  final VoidCallback onSearch, onLook;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 6, 8, 0),
    child: SizedBox(
      height: 48,
      child: NavigationToolbar(
        centerMiddle: true,
        middleSpacing: 4,
        leading: IconButton(
          tooltip: tr('Back'),
          icon: Icon(Icons.arrow_back_rounded, color: color),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        middle: title
            ? FittedBox(
                fit: BoxFit.scaleDown,
                // Two lines before the letters get small.
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 190),
                  child: Text(tr('My Trip Logs'), textAlign: TextAlign.center, style: TripText.title.copyWith(color: color, fontSize: 17)),
                ),
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(tooltip: tr('Choose a style'), icon: Icon(Icons.dashboard_outlined, color: color), onPressed: onLook),
            IconButton(tooltip: tr('Search'), icon: Icon(Icons.search_rounded, color: color), onPressed: onSearch),
          ],
        ),
      ),
    ),
  );
}

String tripCountries(int n) => tripCount(n, '1 country', '{0} countries');
String tripCities(int n) => tripCount(n, '1 city', '{0} cities');
String tripTrips(int n) => tripCount(n, '1 trip', '{0} trips');
String tripDaysCount(int n) => tripCount(n, '1 day', '{0} days');
