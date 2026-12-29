// One flight as a story-sized picture, in the look the traveller picks.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/deck_share.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum FlightShareLook { city, globe, pass, map, board, poster }

const _lookKey = 'flight_share_look';

/// Shows the looks side by side to swipe through, then shares the one in view.
Future<void> showFlightShare(
  BuildContext context, {
  required LoggedFlight flight,
  required FlightView view,
  required Path? world,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final last = FlightShareLook.values.asNameMap()[prefs.getString(_lookKey)];
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Deck.ink,
    showDragHandle: true,
    builder: (_) => _FlightShareSheet(
      flight: flight,
      view: view,
      world: world,
      first: last ?? FlightShareLook.city,
    ),
  );
}

class _FlightShareSheet extends StatefulWidget {
  const _FlightShareSheet({required this.flight, required this.view, required this.world, required this.first});
  final LoggedFlight flight;
  final FlightView view;
  final Path? world;
  final FlightShareLook first;

  @override
  State<_FlightShareSheet> createState() => _FlightShareSheetState();
}

class _FlightShareSheetState extends State<_FlightShareSheet> {
  late var _look = widget.first;
  late final _pages = PageController(initialPage: _look.index, viewportFraction: .76);
  final _keys = {for (final look in FlightShareLook.values) look: GlobalKey()};

  ImageProvider? _toArt;

  /// Set once the paintings have arrived or are known not to.
  bool _ready = false;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    _load();
  }

  Future<void> _load() async {
    final found = await _painting(widget.flight.to);
    if (!mounted) return;
    setState(() {
      _toArt = found;
      _ready = true;
    });
  }

  /// The app's painting of the airport's city, square cut first; null when
  /// there is none or it cannot be fetched.
  Future<ImageProvider?> _painting(Airport? airport) async {
    final city = airport?.city;
    if (city == null || city.isEmpty) return null;
    final wide = TripArt.painting(city, iso: Airport.countryOf(airport!.iataCode));
    if (wide == null) return null;
    for (final picture in TripArt.squared([wide])) {
      if (!mounted) return null;
      var failed = false;
      await precacheImage(picture, context, onError: (_, _) => failed = true)
          .timeout(const Duration(seconds: 8), onTimeout: () => failed = true);
      if (!failed) return picture;
    }
    return null;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _picked(int i) {
    setState(() => _look = FlightShareLook.values[i]);
    SharedPreferences.getInstance().then((p) => p.setString(_lookKey, _look.name));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 560),
            child: PageView(
              controller: _pages,
              onPageChanged: _picked,
              children: [
                for (final look in FlightShareLook.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Center(
                      child: FittedBox(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(26),
                          child: RepaintBoundary(
                            key: _keys[look],
                            child: FlightShareCard(
                              flight: widget.flight,
                              view: widget.view,
                              world: widget.world,
                              look: look,
                              toArt: _toArt,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final look in FlightShareLook.values)
              GestureDetector(
                key: ValueKey('share-look-${look.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _pages.animateToPage(look.index, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: look == _look ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: look == _look ? Deck.text : Deck.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              key: const ValueKey('share-flight'),
              style: FilledButton.styleFrom(backgroundColor: Deck.text, foregroundColor: Deck.ink),
              onPressed: _ready ? () => shareSnapshot(context, _keys[_look]!, name: 'travelog_flight') : null,
              icon: _ready
                  ? const Icon(Icons.ios_share_rounded)
                  : const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: Deck.text)),
              label: Text(tr('Share')),
            ),
          ),
        ),
      ],
    ),
  );
}

/// One flight as a 360 x 640 picture.
class FlightShareCard extends StatelessWidget {
  const FlightShareCard({
    super.key,
    required this.flight,
    required this.view,
    required this.world,
    this.look = FlightShareLook.city,
    this.toArt,
  });
  final LoggedFlight flight;
  final FlightView view;
  final Path? world;
  final FlightShareLook look;

  /// The painting of the city flown to, when the app has one.
  final ImageProvider? toArt;

  String get _from => flight.log.departureIata ?? '---';
  String get _to => flight.log.arrivalIata ?? '---';
  String get _fromCity => flight.from?.city ?? '';
  String get _toCity => flight.to?.city ?? '';
  String get _leaves => flight.log.scheduledDepartureTime?.trim() ?? '';
  String get _lands => flight.log.scheduledArrivalTime?.trim() ?? '';
  String get _duration => flight.minutes > 0 ? spanText(Duration(minutes: flight.minutes)) : '';
  String get _distance => flight.km > 0 ? distanceText(flight.km) : '';

  String _date(BuildContext context) {
    final day = flight.timing.day;
    return day == null ? '' : dateFormat('dd MMM yyyy', DateFormat.yMMMd, dateLocale(context)).format(day);
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: DefaultTextStyle.merge(
      style: const TextStyle(decoration: TextDecoration.none),
      child: SizedBox(
        width: 360,
        height: 640,
        child: switch (look) {
          FlightShareLook.city => _city(context),
          FlightShareLook.globe => _globe(context),
          FlightShareLook.pass => _pass(context),
          FlightShareLook.map => _map(context),
          FlightShareLook.board => _board(context),
          FlightShareLook.poster => _poster(context),
        },
      ),
    ),
  );

  Widget _track(MapSkin skin, {EdgeInsets inset = const EdgeInsets.all(26)}) => CustomPaint(
    size: Size.infinite,
    painter: DeckMapPainter(
      world: world,
      routes: const [],
      skin: skin,
      focus: flight.from == null || flight.to == null ? null : (flight.from!, flight.to!),
      progress: .5,
      inset: inset,
    ),
  );

  /// The painting of a city, or the route on a night map where there is none.
  Widget _art(ImageProvider? picture) => picture == null
      ? _track(const MapSkin(sea: Color(0xFF16213D), land: Color(0xFF263457), border: Color(0xFF34436B)))
      : Image(image: picture, fit: BoxFit.cover, width: double.infinity, height: double.infinity, gaplessPlayback: true);

  static TextStyle _tall(double size, Color color, {double spacing = 0}) => TextStyle(
    fontFamily: 'TravelogCondensed',
    fontSize: size,
    height: 1,
    color: color,
    letterSpacing: spacing,
    fontWeight: FontWeight.w700,
  );

  /// Departure, the way between, arrival: codes, times and cities.
  Widget _leg(Color ink, Color soft, Color accent, {double size = 46, bool cities = true}) {
    Widget end(String code, String time, String city, CrossAxisAlignment side) => SizedBox(
      width: 96,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: side,
        children: [
          Text(code, style: _tall(size, ink, spacing: 1)),
          if (time.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(time, style: deckText(14, weight: FontWeight.w700, color: ink, height: 1.1)),
          ],
          if (cities) ...[
            const SizedBox(height: 2),
            Fit(city, deckText(11.5, color: soft, height: 1.2), align: side == CrossAxisAlignment.start ? Alignment.centerLeft : Alignment.centerRight),
          ],
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        end(_from, _leaves, _fromCity, CrossAxisAlignment.start),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: size * .22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: Container(height: 1, color: soft.withValues(alpha: .45))),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      child: Transform.rotate(angle: math.pi / 2, child: Icon(Icons.flight_rounded, size: 18, color: accent)),
                    ),
                    Expanded(child: Container(height: 1, color: soft.withValues(alpha: .45))),
                  ],
                ),
                const SizedBox(height: 4),
                Fit(_duration, deckText(11, weight: FontWeight.w600, color: soft), align: Alignment.center),
              ],
            ),
          ),
        ),
        end(_to, _lands, _toCity, CrossAxisAlignment.end),
      ],
    );
  }

  /// "KE 901 · 8,937 km · Business".
  Widget _line(Color color) => Fit(
    [flight.log.flightNumber, _distance, if (flight.log.seatClass != null) view.cabinName].where((t) => t.isNotEmpty).join('   ·   '),
    deckText(12, weight: FontWeight.w600, color: color),
    align: Alignment.center,
  );

  Widget _chip(Color ink) => AirlineLogo(view, height: 18, chip: true, fallbackColor: ink);

  static Widget _shade(Alignment from, Alignment to, List<Color> colors, [List<double>? stops]) => DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(begin: from, end: to, colors: colors, stops: stops)),
  );

  // ----------------------------------------------- the city you are going to

  Widget _city(BuildContext context) {
    const night = Color(0xFF0B1020);
    return ColoredBox(
      color: night,
      child: Stack(
        children: [
          Positioned(left: 0, right: 0, top: 0, height: 452, child: _art(toArt)),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 453,
            child: _shade(Alignment.topCenter, Alignment.bottomCenter, const [Color(0x80000000), Color(0x00000000), Color(0x000B1020), night], const [0, .2, .58, 1]),
          ),
          Positioned(
            left: 22,
            right: 22,
            top: 22,
            child: Row(
              children: [
                _chip(night),
                const Spacer(),
                Text(_date(context), style: deckText(12.5, weight: FontWeight.w700, color: Colors.white)),
              ],
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 18,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 76,
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Text(_toCity.toUpperCase(), style: _tall(78, Colors.white, spacing: 1)),
                  ),
                ),
                const SizedBox(height: 18),
                _leg(Colors.white, const Color(0xFFA9B2CC), const Color(0xFFFFB45C), size: 34, cities: false),
                const SizedBox(height: 16),
                const ColoredBox(color: Color(0x26FFFFFF), child: SizedBox(height: 1, width: double.infinity)),
                const SizedBox(height: 12),
                _line(const Color(0xFFC9D0E4)),
                const SizedBox(height: 18),
                const _Signature(mark: Colors.white, text: Colors.white, stores: Color(0x80FFFFFF)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- globe

  Widget _globe(BuildContext context) {
    const soft = Color(0xFF8FA3C8), gold = Color(0xFFFFC978);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF050A17), Color(0xFF0D1830)]),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 62,
            height: 372,
            child: CustomPaint(painter: _Globe(countries: loadedCountries(context), from: flight.from, to: flight.to)),
          ),
          Positioned(
            left: 22,
            right: 22,
            top: 22,
            child: Row(
              children: [
                _chip(const Color(0xFF0D1830)),
                const Spacer(),
                Text(_date(context), style: deckText(12.5, weight: FontWeight.w700, color: Colors.white)),
              ],
            ),
          ),
          Positioned(
            left: 26,
            right: 26,
            bottom: 18,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _leg(Colors.white, soft, gold),
                const SizedBox(height: 20),
                const ColoredBox(color: Color(0x1FFFFFFF), child: SizedBox(height: 1, width: double.infinity)),
                const SizedBox(height: 12),
                _line(const Color(0xFFB9C6E0)),
                const SizedBox(height: 18),
                const _Signature(mark: gold, text: Colors.white, stores: Color(0x80FFFFFF), spaced: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- boarding pass

  Widget _pass(BuildContext context) {
    const ink = Color(0xFF17213A), muted = Color(0xFF8A91A5), desk = Color(0xFF121A30), accent = Color(0xFFE8603A);
    final log = flight.log;
    final gate = view.gate, seat = log.seatClass == null ? '—' : view.cabinName;
    Widget cell(String label, String value) => Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Fit(tr(label), deckText(10.5, color: muted)),
            const SizedBox(height: 2),
            SizedBox(height: 20, child: Fit(value.isEmpty ? '—' : value, deckText(15, weight: FontWeight.w700, color: ink))),
          ],
        ),
      ),
    );
    return ColoredBox(
      color: desk,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: ColoredBox(
            color: const Color(0xFFFFFCF6),
            child: Column(
              children: [
                SizedBox(
                  height: 290,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _track(dayMap, inset: const EdgeInsets.fromLTRB(22, 56, 22, 18)),
                      Positioned(left: 16, top: 16, child: _chip(ink)),
                      Positioned(right: 18, top: 18, child: Text(log.flightNumber, style: _tall(22, ink, spacing: 1))),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: _leg(ink, muted, accent, size: 44),
                ),
                const Spacer(),
                Row(
                  children: [
                    const _Notch(desk, left: true),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (var i = 0; i < box.maxWidth ~/ 11; i++)
                              const SizedBox(width: 5, height: 1.5, child: ColoredBox(color: Color(0xFFD8D2C4))),
                          ],
                        ),
                      ),
                    ),
                    const _Notch(desk, left: false),
                  ],
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [cell('Date', _date(context)), cell('Seat', seat), cell('Gate', gate == '--' ? '' : gate), cell('Distance', _distance)],
                  ),
                ),
                const SizedBox(height: 16),
                const SizedBox(width: 284, height: 30, child: CustomPaint(painter: _Barcode(ink))),
                const SizedBox(height: 14),
                const _Signature(mark: accent, text: ink, stores: muted),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- map

  Widget _map(BuildContext context) {
    const ink = Color(0xFF1D2B3A), muted = Color(0xFF758292), accent = Color(0xFFD9533B), paper = Color(0xFFFDFBF6);
    return Stack(
      children: [
        Positioned.fill(
          child: _track(
            const MapSkin(
              sea: Color(0xFFCFE3E6),
              land: Color(0xFFF6EFDF),
              border: Color(0xFFD3C6A6),
              route: accent,
              dot: accent,
              plane: accent,
              glow: false,
            ),
            inset: const EdgeInsets.fromLTRB(30, 130, 30, 230),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          top: 24,
          child: Column(
            children: [
              Fit('$_fromCity  —  $_toCity'.toUpperCase(), _tall(34, ink, spacing: 1.5), align: Alignment.center),
              const SizedBox(height: 7),
              Text(_date(context), style: deckText(12, weight: FontWeight.w600, color: muted)),
            ],
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 14,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [BoxShadow(color: Color(0x29000000), blurRadius: 20, offset: Offset(0, 7))],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Column(
                children: [
                  _chip(ink),
                  const SizedBox(height: 12),
                  _leg(ink, muted, accent, size: 40, cities: false),
                  const SizedBox(height: 12),
                  _line(muted),
                  const SizedBox(height: 12),
                  const ColoredBox(color: Color(0xFFE9E2D0), child: SizedBox(height: 1, width: double.infinity)),
                  const SizedBox(height: 10),
                  const _Signature(mark: accent, text: ink, stores: muted),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------- departures board

  Widget _board(BuildContext context) {
    const black = Color(0xFF0E0F13), dim = Color(0x10FFFFFF);
    // The board only spells in Latin letters.
    final day = flight.timing.day;
    final rows = [
      ('FLIGHT', flight.log.flightNumber),
      if (day != null) ('DATE', DateFormat('dd MMM yyyy').format(day)),
      if (_leaves.isNotEmpty) ('DEPART', _leaves),
      if (_lands.isNotEmpty) ('ARRIVE', _lands),
      if (_duration.isNotEmpty) ('TIME', _duration),
      if (_distance.isNotEmpty) ('DIST', _distance.replaceAll(',', '')),
    ];
    return ColoredBox(
      color: black,
      child: Column(
        children: [
          SizedBox(
            height: 232,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _track(const MapSkin(sea: black, land: Color(0xFF23262F), border: Color(0xFF343844), route: Deck.amber, dot: Deck.amber, plane: Deck.amber)),
                _shade(Alignment.center, Alignment.bottomCenter, const [Color(0x000E0F13), black]),
                Positioned(left: 22, top: 20, child: _chip(black)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: FittedBox(
              child: Row(
                children: [
                  FlapText(_from, width: 40, height: 56, animate: false),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Transform.rotate(angle: math.pi / 2, child: const Icon(Icons.flight_rounded, color: Deck.amber, size: 30)),
                  ),
                  FlapText(_to, width: 40, height: 56, animate: false),
                ],
              ),
            ),
          ),
          const SizedBox(height: 9),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Row(
              children: [
                Expanded(child: Fit(_fromCity.toUpperCase(), deckText(11, weight: FontWeight.w700, color: Deck.muted, spacing: 2))),
                Expanded(child: Fit(_toCity.toUpperCase(), deckText(11, weight: FontWeight.w700, color: Deck.muted, spacing: 2), align: Alignment.centerRight)),
              ],
            ),
          ),
          const Spacer(),
          for (final (label, value) in rows)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 22),
              height: 34,
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFF262932)))),
              child: Row(
                children: [
                  SizedBox(width: 108, child: DotMatrix([(label, const Color(0xFF8E94A6))], dot: 2)),
                  Expanded(
                    child: Align(alignment: Alignment.centerRight, child: DotMatrix([(value, Deck.amber)], dot: 2.2, dim: dim)),
                  ),
                ],
              ),
            ),
          const Spacer(),
          const _OneLine([
            _Mark(15, Deck.amber),
            SizedBox(width: 6),
            FlapText('TRAVELOG', width: 12, height: 17, gap: 1.5, color: Deck.amber, animate: false),
            SizedBox(width: 10),
            _Stores(Color(0x73FFFFFF)),
          ]),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- poster

  Widget _poster(BuildContext context) {
    const paper = Color(0xFFF1EADB), ink = Color(0xFF1A1A1A), muted = Color(0xFF77705F);
    final accent = view.rawColor;
    Widget end(String code, String city, String time) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          height: 150,
          child: FittedBox(fit: BoxFit.contain, alignment: Alignment.centerLeft, child: Text(code, style: _tall(170, ink, spacing: 2))),
        ),
        Row(
          children: [
            Expanded(child: Fit(city.toUpperCase(), deckText(14, weight: FontWeight.w700, color: ink, spacing: 4))),
            const SizedBox(width: 10),
            Text(time, style: _tall(30, accent, spacing: 1)),
          ],
        ),
      ],
    );
    return ColoredBox(
      color: paper,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
        child: Column(
          children: [
            Row(
              children: [
                _chip(ink),
                const Spacer(),
                Text(_date(context), style: deckText(12, weight: FontWeight.w700, color: ink)),
              ],
            ),
            const SizedBox(height: 14),
            Container(height: 4, color: ink),
            const SizedBox(height: 14),
            end(_from, _fromCity, _leaves),
            const Spacer(),
            Row(
              children: [
                Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: accent)),
                Expanded(child: Container(height: 2, color: accent)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(_duration, style: deckText(12, weight: FontWeight.w700, color: ink)),
                ),
                Expanded(child: Container(height: 2, color: accent)),
                Transform.rotate(angle: math.pi / 2, child: Icon(Icons.flight_rounded, size: 24, color: accent)),
              ],
            ),
            const Spacer(),
            end(_to, _toCity, _lands),
            const SizedBox(height: 14),
            Container(height: 4, color: ink),
            const SizedBox(height: 10),
            _line(muted),
            const SizedBox(height: 14),
            const _Signature(mark: ink, text: ink, stores: muted, spaced: true),
          ],
        ),
      ),
    );
  }
}

/// The plane of the app's logo, cut from its white ground, in one ink.
class _Mark extends StatelessWidget {
  const _Mark(this.size, this.color);
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/icons/app_logo_plane.png',
    width: size,
    height: size,
    color: color,
    colorBlendMode: BlendMode.srcIn,
    filterQuality: FilterQuality.medium,
  );
}

/// The signature at the foot of a picture, always on a single line.
class _OneLine extends StatelessWidget {
  const _OneLine(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );
}

class _Signature extends StatelessWidget {
  const _Signature({required this.mark, required this.text, required this.stores, this.spaced = false});
  final Color mark, text, stores;

  /// Capitals set wide, for the posters.
  final bool spaced;

  @override
  Widget build(BuildContext context) => _OneLine([
    _Mark(spaced ? 13 : 15, mark),
    SizedBox(width: spaced ? 7 : 5),
    Text(
      spaced ? 'TRAVELOG' : 'Travelog',
      style: deckText(spaced ? 11 : 13, weight: FontWeight.w800, color: text, spacing: spaced ? 3 : 0),
    ),
    const SizedBox(width: 10),
    _Stores(stores),
  ]);
}

class _Stores extends StatelessWidget {
  const _Stores(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    'App Store · Google Play',
    style: deckText(9, weight: FontWeight.w600, color: color, spacing: .3),
  );
}

/// The half circle bitten out of each side where a pass tears off.
class _Notch extends StatelessWidget {
  const _Notch(this.color, {required this.left});
  final Color color;
  final bool left;

  @override
  Widget build(BuildContext context) => Container(
    width: 13,
    height: 26,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.horizontal(
        right: left ? const Radius.circular(13) : Radius.zero,
        left: left ? Radius.zero : const Radius.circular(13),
      ),
    ),
  );
}

class _Barcode extends CustomPainter {
  const _Barcode(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(7);
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width - 4;) {
      final width = 1.0 + random.nextInt(4);
      canvas.drawRect(Rect.fromLTWH(x, 0, width, size.height), paint);
      x += width + 2 + random.nextInt(3);
    }
  }

  @override
  bool shouldRepaint(_Barcode old) => old.color != color;
}

/// The earth turned toward the middle of the flight, with its great circle.
class _Globe extends CustomPainter {
  const _Globe({required this.countries, required this.from, required this.to});
  final List<Country> countries;
  final Airport? from, to;

  /// A place as a point on the unit sphere.
  static (double, double, double) _at(double lat, double lon) {
    final a = lat * math.pi / 180, o = lon * math.pi / 180;
    return (math.cos(a) * math.cos(o), math.cos(a) * math.sin(o), math.sin(a));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final a = from, b = to;
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) * .47;
    final start = a == null ? null : _at(a.latitude, a.longitude);
    final end = b == null ? null : _at(b.latitude, b.longitude);
    var lat = 25.0, lon = 10.0;
    if (start != null && end != null) {
      final x = start.$1 + end.$1, y = start.$2 + end.$2, z = start.$3 + end.$3;
      lat = math.atan2(z, math.sqrt(x * x + y * y)) * 180 / math.pi;
      lon = math.atan2(y, x) * 180 / math.pi;
    }
    final tilt = lat.clamp(-50.0, 50.0) * math.pi / 180, turn = lon * math.pi / 180;

    // Screen right, screen up and depth toward the eye.
    (double, double, double) view((double, double, double) p) {
      final x = p.$1 * math.cos(turn) + p.$2 * math.sin(turn);
      final y = p.$2 * math.cos(turn) - p.$1 * math.sin(turn);
      return (y, p.$3 * math.cos(tilt) - x * math.sin(tilt), x * math.cos(tilt) + p.$3 * math.sin(tilt));
    }

    Offset screen((double, double, double) v, [double lift = 0]) => centre + Offset(v.$1, -v.$2) * (radius * (1 + lift));

    canvas.drawCircle(
      centre,
      radius * 1.16,
      Paint()
        ..shader = const RadialGradient(colors: [Color(0x665B8CFF), Color(0x005B8CFF)], stops: [.82, 1])
            .createShader(Rect.fromCircle(center: centre, radius: radius * 1.16)),
    );
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..shader = const RadialGradient(center: Alignment(-.35, -.4), radius: 1.1, colors: [Color(0xFF24457E), Color(0xFF0C1B3A)])
            .createShader(Rect.fromCircle(center: centre, radius: radius)),
    );
    final land = Paint()..color = const Color(0xFF5E7FB8);
    final shore = Paint()
      ..color = const Color(0xFF93B0E2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .5;
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: centre, radius: radius)));
    for (final country in countries) {
      for (final polygon in country.polygonsData) {
        final ring = polygon.first;
        if (ring.length < 3) continue;
        final points = <Offset>[];
        var seen = false;
        for (final point in ring) {
          final v = view(_at(point.latitude, point.longitude));
          if (v.$3 >= 0) {
            seen = true;
            points.add(screen(v));
          } else {
            // The far side is held on the rim.
            final length = math.sqrt(v.$1 * v.$1 + v.$2 * v.$2);
            if (length > 0) points.add(centre + Offset(v.$1, -v.$2) * (radius / length));
          }
        }
        if (!seen) continue;
        final path = Path()..addPolygon(points, true);
        canvas.drawPath(path, land);
        canvas.drawPath(path, shore);
      }
    }
    canvas.restore();

    if (start == null || end == null) return;
    final angle = math.acos((start.$1 * end.$1 + start.$2 * end.$2 + start.$3 * end.$3).clamp(-1.0, 1.0));
    if (angle < .001) return;
    const steps = 80;
    final line = <Offset>[
      for (var i = 0; i <= steps; i++)
        () {
          final t = i / steps;
          final p = math.sin((1 - t) * angle) / math.sin(angle), q = math.sin(t * angle) / math.sin(angle);
          final v = view((p * start.$1 + q * end.$1, p * start.$2 + q * end.$2, p * start.$3 + q * end.$3));
          // The route lifts off the ground on the way.
          return screen(v, math.sin(t * math.pi) * .09 * math.min(1, angle));
        }(),
    ];
    final path = Path()..addPolygon(line, false);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, stroke..color = const Color(0x40FFC978)..strokeWidth = 8);
    canvas.drawPath(path, stroke..color = const Color(0xFFFFC978)..strokeWidth = 2.4);
    for (final spot in [line.first, line.last]) {
      canvas.drawCircle(spot, 6, Paint()..color = const Color(0xFF0C1B3A));
      canvas.drawCircle(spot, 3.8, Paint()..color = Colors.white);
    }
    final head = line[steps ~/ 2], ahead = line[steps ~/ 2 + 1] - line[steps ~/ 2 - 1];
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(math.atan2(ahead.dy, ahead.dx) + math.pi / 2);
    canvas.drawPath(topPlane(30), Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Globe old) => old.countries != countries || old.from != from || old.to != to;
}
