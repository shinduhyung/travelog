import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/screens/state_art_screen.dart' show StateArt;
import 'package:jidoapp/services/new_year_theme.dart';
import 'package:jidoapp/trips/trip_facts.dart' show TripStop;
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_style.dart' show tripNumber;
import 'package:jidoapp/widgets/notices/new_year_details.dart';
import 'package:latlong2/latlong.dart' show LatLng;

const _ink = Color(0xFF16213E);
const _body = Color(0xFF5B6478);
const _orange = Color(0xFFF08A24);
const _coral = Color(0xFFE9446C);
const _teal = Color(0xFF14808A);

/// What was tapped. Closing ends the tour; next goes on to the following popup.
enum NoticeChoice { next, close }

Widget _city(String name) => Image.asset('assets/notices/city_$name.webp', fit: BoxFit.cover);

/// Runs once from 0 to 1, or shows the end when animations are off.
class _Enter extends StatelessWidget {
  const _Enter({required this.builder, this.delay = 0, this.milliseconds = 600});

  final Widget Function(double t) builder;
  final int delay, milliseconds;

  @override
  Widget build(BuildContext context) {
    final total = delay + milliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (_, t, _) =>
          builder(Curves.easeOutCubic.transform(((t * total - delay) / milliseconds).clamp(0, 1))),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.child, required this.footer, this.color = Colors.white});

  final Widget child, footer;
  final Color color;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: color,
    surfaceTintColor: Colors.transparent,
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: SingleChildScrollView(child: child)),
          footer,
        ],
      ),
    ),
  );
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.color, required this.action, this.onColor = Colors.white, this.skip, this.details});

  final Color color, onColor;

  /// The main button: on to the next popup.
  final String action;

  /// The quiet button: leaves the tour, or opens everything about this update.
  final String? skip;
  final WidgetBuilder? details;

  // One line that shrinks: a long word must not break in the middle.
  Widget _label(String text) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      style: const TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w800),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 15);
    final details = this.details;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: details == null ? 2 : 1,
              child: TextButton(
                // The popup stays under the page, so Back returns to it.
                onPressed: () => details == null
                    ? Navigator.pop(context, NoticeChoice.close)
                    : Navigator.push(context, MaterialPageRoute<void>(builder: details)),
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFEDF0F4),
                  foregroundColor: _ink,
                  padding: padding,
                  shape: shape,
                ),
                child: _label(skip ?? tr('See details')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: details == null ? 3 : 1,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, NoticeChoice.next),
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: onColor,
                  padding: padding,
                  shape: shape,
                ),
                child: _label(action),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One update of the tour: a large picture, a title and what is in it.
class _Showcase extends StatelessWidget {
  const _Showcase({
    required this.hero,
    required this.heroHeight,
    required this.title,
    required this.line,
    required this.children,
    required this.buttons,
    this.closable = true,
  });

  final Widget hero;
  final double heroHeight;
  final String title, line;
  final List<Widget> children;
  final _Buttons buttons;
  final bool closable;

  @override
  Widget build(BuildContext context) => _Shell(
    footer: buttons,
    child: Column(
      children: [
        SizedBox(
          height: heroHeight,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              hero,
              if (closable)
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: IconButton(
                    tooltip: tr('Close'),
                    onPressed: () => Navigator.pop(context, NoticeChoice.close),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0x8C0B1224),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 22),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 27,
                  height: 1.12,
                  letterSpacing: -.6,
                  fontWeight: FontWeight.w900,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                line,
                style: const TextStyle(fontSize: 15, height: 1.4, color: _body),
              ),
              ...children,
            ],
          ),
        ),
      ],
    ),
  );
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.title, this.text, {required this.color});

  final IconData icon;
  final String title, text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, size: 23, color: color),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15.5,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              Text(
                text,
                style: const TextStyle(fontSize: 13.5, height: 1.35, color: _body),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// The opening popup

/// Opens the New Year update: everything in it at a glance. [NoticeChoice.next]
/// starts the tour, anything else skips it.
class NewYearIntroDialog extends StatelessWidget {
  const NewYearIntroDialog({super.key, required this.states, required this.cities});

  /// Whether these parts are in this build.
  final bool states, cities;

  Widget _card({
    required int order,
    required List<Color> colors,
    required String title,
    required String text,
    required Widget art,
  }) => _Enter(
    delay: 180 + order * 130,
    builder: (t) => Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, 22 * (1 - t)),
        child: Container(
          height: 98,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 6),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: LayoutBuilder(
                      builder: (_, box) => FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: box.maxWidth,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                // A long name takes two lines before it gets small.
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 204),
                                  child: Text(
                                    title,
                                    maxLines: 2,
                                    textWidthBasis: TextWidthBasis.longestLine,
                                    style: const TextStyle(
                                      fontSize: 21,
                                      height: 1.1,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                text,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, height: 1.25, color: Color(0xE6FFFFFF)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 142, height: 98, child: art),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return PopScope(
      canPop: false,
      child: _Shell(
        color: const Color(0xFFF4F7F9),
        footer: _Buttons(color: NewYearTheme.coral, onColor: _ink, action: tr("See what's new"), skip: tr('Skip')),
        child: Column(
          children: [
            SizedBox(
              height: 216,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(NewYearTheme.header, fit: BoxFit.cover),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00062A3C), Color(0x00062A3C), Color(0xE6062A3C)],
                        stops: [0, .4, .8],
                      ),
                    ),
                  ),
                  _Enter(
                    milliseconds: 1000,
                    builder: (t) => Align(
                      alignment: const Alignment(0, -.62),
                      child: Transform.translate(
                        offset: Offset(-190 * (1 - t), 70 * (1 - t)),
                        child: Image.asset(NewYearTheme.plane, height: 104),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 14,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.15,
                      child: Column(
                        children: [
                          const Text(
                            '2027',
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.1,
                              letterSpacing: 5,
                              fontWeight: FontWeight.w900,
                              color: NewYearTheme.gold,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tr('New Year Update'),
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 34,
                                height: 1.15,
                                letterSpacing: -.8,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _card(
              order: 0,
              colors: const [Color(0xFFF0517C), Color(0xFFFF9A62)],
              title: tr('Trip Logs'),
              text: tr('Your trips, day by day and on the map'),
              art: const _SmallPhones('trip_story_2', 'trip_days', 'trip_map'),
            ),
            if (states)
              _card(
                order: 1,
                colors: const [Color(0xFF14708A), Color(0xFF39C2B5)],
                title: tr('StateDex'),
                text: tr('The regions of every country'),
                art: const _SmallPhones('art_kr', 'state_region_top', 'state_de'),
              ),
            if (cities)
              _card(
                order: 2,
                colors: const [Color(0xFFD9581E), Color(0xFFFFA23E)],
                title: tr('Cities'),
                text: tr('A new list, populations and pictures'),
                art: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (final (name, x, turn) in const [
                      ('kyoto', -36.0, -.16),
                      ('cape_town', 36.0, .16),
                      ('paris', 0.0, 0.0),
                    ])
                      Transform.translate(
                        offset: Offset(x, turn == 0 ? 0 : 7),
                        child: Transform.rotate(angle: turn, child: _Photo(_city(name), size: 62)),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.child, {required this.size});

  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(2.5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(size * .2),
      boxShadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 9, offset: Offset(0, 3))],
    ),
    child: ClipRRect(borderRadius: BorderRadius.circular(size * .2 - 2.5), child: child),
  );
}

// Trip Logs

/// Phones with the app on them, spread like a hand of cards.
class _Phones extends StatelessWidget {
  const _Phones(this.names, {required this.colors});

  /// Left, right, middle.
  final List<String> names;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth * .43).clamp(110.0, 170.0);
        return _Enter(
          milliseconds: 900,
          builder: (t) => Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.hardEdge,
            children: [
              for (final (name, x, y, turn) in [
                (names[0], -.66, 52.0, -.13),
                (names[1], .66, 52.0, .13),
                (names[2], 0.0, 24.0, 0.0),
              ])
                Positioned(
                  top: y + 60 * (1 - t),
                  child: Transform.translate(
                    offset: Offset(x * width * t, 0),
                    child: Transform.rotate(angle: turn * t, child: _Phone(name, width: width)),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _Phone extends StatelessWidget {
  const _Phone(this.name, {required this.width});

  final String name;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: width * 2.05,
    padding: EdgeInsets.all(width * .028),
    decoration: BoxDecoration(
      color: const Color(0xFF11151F),
      borderRadius: BorderRadius.circular(width * .14),
      boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 20, offset: Offset(0, 9))],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(width * .115),
      child: Image.asset('assets/notices/$name.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
    ),
  );
}

/// Three phones at the edge of a card.
class _SmallPhones extends StatelessWidget {
  const _SmallPhones(this.left, this.right, this.middle);

  final String left, right, middle;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topCenter,
    children: [
      for (final (name, x, y, turn) in [(left, -40.0, 24.0, -.14), (right, 40.0, 24.0, .14), (middle, 0.0, 12.0, 0.0)])
        Positioned(
          top: y,
          child: Transform.translate(
            offset: Offset(x, 0),
            child: Transform.rotate(angle: turn, child: _Phone(name, width: 56)),
          ),
        ),
    ],
  );
}

class TripLogsNoticeDialog extends StatelessWidget {
  const TripLogsNoticeDialog({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _Showcase(
      heroHeight: 292,
      hero: const _Phones(
        ['trip_story_4', 'trip_days', 'trip_detail'],
        colors: [Color(0xFFFF9A62), Color(0xFFF0517C)],
      ),
      title: tr('The new Trip Logs'),
      line: tr('Keep a whole trip in one place, then watch it play on the map.'),
      buttons: _Buttons(color: _coral, action: tr('Next'), details: (_) => tripLogsDetails()),
      children: [
        _Point(
          Icons.play_arrow_rounded,
          tr('Play your trip'),
          tr('City by city, with your route and photos'),
          color: _coral,
        ),
        _Point(
          Icons.view_day_rounded,
          tr('Day by day'),
          tr('Landmarks, flights, trains and notes, each on its own day'),
          color: const Color(0xFF3E6FE0),
        ),
        _Point(
          Icons.bolt_rounded,
          tr('Trips found in your visits'),
          tr('Made from the dates you saved. Add them with one tap'),
          color: const Color(0xFFE08A00),
        ),
      ],
    );
  }
}

// Trip videos

/// A made-up trip that plays on the real trip map, over and over.
class _TripFilm extends StatefulWidget {
  const _TripFilm();

  @override
  State<_TripFilm> createState() => _TripFilmState();
}

class _TripFilmState extends State<_TripFilm> with SingleTickerProviderStateMixin {
  late final _time = AnimationController(vsync: this, duration: const Duration(milliseconds: 9000));
  late final _route = CurvedAnimation(parent: _time, curve: const Interval(.05, .82));

  static final _stops = [
    for (final (name, iso, lat, lon) in const [
      ('London', 'GB', 51.507, -.128),
      ('Paris', 'FR', 48.857, 2.352),
      ('Rome', 'IT', 41.903, 12.496),
      ('Istanbul', 'TR', 41.008, 28.978),
    ])
      TripStop(name: name, iso: iso, point: LatLng(lat, lon), arrival: DateTime(2027), departure: DateTime(2027)),
  ];

  static final _pictures = <String, List<ImageProvider>>{
    for (final s in _stops) s.name: [AssetImage('assets/notices/city_${s.name.toLowerCase()}.webp')],
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _time
        ..stop()
        ..value = 1;
    } else if (!_time.isAnimating) {
      _time.repeat();
    }
  }

  @override
  void dispose() {
    _route.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      TripMap(
        stops: _stops,
        images: _pictures,
        rides: [TripLegKind.train.icon, TripLegKind.flight.icon, TripLegKind.flight.icon],
        animate: true,
        clock: _route,
        pin: 34,
        padding: const EdgeInsets.fromLTRB(44, 56, 44, 40),
      ),
      // Fills like the line of a video that plays.
      Positioned(
        left: 16,
        right: 62,
        top: 29,
        child: AnimatedBuilder(
          animation: _time,
          builder: (_, _) => ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(minHeight: 4, value: _time.value, color: _coral, backgroundColor: const Color(0x330B1224)),
          ),
        ),
      ),
    ],
  );
}

class TripVideoNoticeDialog extends StatelessWidget {
  const TripVideoNoticeDialog({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _Showcase(
      heroHeight: 292,
      hero: const _TripFilm(),
      title: tr('Your trip, as a video'),
      line: tr('Your route draws itself on the map, ready to share.'),
      buttons: _Buttons(color: _coral, action: tr('Next'), details: (_) => tripLogsDetails()),
      children: [
        _Point(
          Icons.movie_creation_rounded,
          tr('Made from your trip'),
          tr('Your route, dates and cities in one short video'),
          color: _coral,
        ),
        _Point(
          Icons.ios_share_rounded,
          tr('Share or save it'),
          tr('Open a trip, play it, then tap Share at the end'),
          color: const Color(0xFF3E6FE0),
        ),
      ],
    );
  }
}

// StateDex

class StateDexNoticeDialog extends StatelessWidget {
  const StateDexNoticeDialog({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _Showcase(
      heroHeight: 292,
      hero: const _Phones(['art_kr', 'state_region_top', 'state_de'], colors: [Color(0xFF39C2B5), Color(0xFF1C6E9E)]),
      title: tr('Meet StateDex'),
      line: tr('Collect the states, provinces and regions of every country.'),
      buttons: _Buttons(color: _teal, action: tr('Next'), details: (_) => stateDexDetails()),
      children: [
        _Point(
          Icons.public_rounded,
          tr('237 countries and territories'),
          tr('More than 3,400 regions to visit and tick off'),
          color: _teal,
        ),
        _Point(
          Icons.auto_awesome_rounded,
          tr('Art Maps for ${StateArt.count} countries'),
          tr('Regions get their colors when you have been there'),
          color: const Color(0xFFD0412F),
        ),
        _Point(
          Icons.location_city_rounded,
          tr('A page for every region'),
          tr('Cities, top landmarks, UNESCO sites and your visits'),
          color: const Color(0xFF5B5BD6),
        ),
      ],
    );
  }
}

// Cities

class CityListNoticeDialog extends StatelessWidget {
  const CityListNoticeDialog({super.key, required this.cities, required this.places, required this.more});

  /// How many cities the list has, and in how many countries and territories.
  final int cities, places;

  /// Whether the traveller's own changes come next.
  final bool more;

  static const _wall = [
    ['tokyo', 'barcelona', 'cairo', 'new_york_city'],
    ['london', 'rio_de_janeiro', 'kyoto', 'istanbul'],
    ['dubai', 'paris', 'cape_town', 'rome'],
    ['sydney', 'marrakesh', 'tokyo', 'barcelona'],
  ];

  Widget _figure(int n, String label) => Expanded(
    child: Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            tripNumber(n),
            style: const TextStyle(fontSize: 29, height: 1.1, letterSpacing: -.6, fontWeight: FontWeight.w900, color: _orange),
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w700, color: _body),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _Showcase(
      heroHeight: 236,
      closable: !more,
      hero: ClipRect(
        child: _Enter(
          milliseconds: 1400,
          builder: (t) => Transform.rotate(
            angle: -.14,
            child: Transform.scale(
              scale: 1.18,
              child: LayoutBuilder(
                builder: (context, box) {
                  final side = (box.maxWidth - 24) / 4;
                  return OverflowBox(
                    maxHeight: double.infinity,
                    child: Row(
                      children: [
                        for (final (i, column) in _wall.indexed)
                          Padding(
                            padding: EdgeInsets.only(right: i == 3 ? 0 : 8),
                            child: Transform.translate(
                              offset: Offset(0, (i.isEven ? 1 : -1) * (12 + 70 * (1 - t))),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final name in column)
                                    Container(
                                      width: side,
                                      height: side,
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                      clipBehavior: Clip.antiAlias,
                                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
                                      child: _city(name),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
      title: tr('Cities, up to date'),
      line: tr('The city list has been rebuilt from today’s official boundaries.'),
      buttons: _Buttons(color: _orange, action: more ? tr('Next') : tr('Done'), details: (_) => cityListDetails()),
      children: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(color: const Color(0xFFFFF4E6), borderRadius: BorderRadius.circular(18)),
          child: Row(
            children: [
              _figure(cities, tr('Cities')),
              const SizedBox(width: 8),
              _figure(places, tr('Countries and territories')),
            ],
          ),
        ),
        _Point(
          Icons.account_balance_rounded,
          tr('Official city limits'),
          tr('Districts and suburbs now count with their city'),
          color: _orange,
        ),
        _Point(
          Icons.groups_rounded,
          tr('Updated populations'),
          tr('Newer figures for cities all over the world'),
          color: const Color(0xFF0F8C8C),
        ),
        _Point(
          Icons.photo_library_rounded,
          tr('Pictures for thousands of cities'),
          tr('Including most of the cities people visit'),
          color: const Color(0xFFDB3D72),
        ),
      ],
    );
  }
}
