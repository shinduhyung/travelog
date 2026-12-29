// The year in the air, told as a tap-through story.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/deck_share.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_screen.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/flight_plus/stamps_card.dart';
import 'package:jidoapp/flight_plus/story_art.dart';
import 'package:jidoapp/flight_plus/story_sky.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:provider/provider.dart';

/// Stamps of countries first entered in [data]'s year, oldest first, and how
/// many countries there are up to its end. The home country is not a trip.
({List<EntryStamp> fresh, int ever}) newCountries(PassportStats all, CardData data) {
  final year = data.stats.year, home = data.home?.country;
  bool until(EntryStamp s) => s.airport.country != home && (s.day == null || year == null || s.day!.year <= year);
  final ever = stampsOf(all).where(until).toList();
  return (fresh: [for (final s in ever) if (s.day?.year == year) s], ever: ever.length);
}

class YearStoryScreen extends StatefulWidget {
  const YearStoryScreen({super.key, required this.year, this.now, this.holder = ''});
  final int year;
  final DateTime? now;
  final String holder;

  @override
  State<YearStoryScreen> createState() => _YearStoryScreenState();
}

class _YearStoryScreenState extends State<YearStoryScreen> with SingleTickerProviderStateMixin {
  static const _seconds = 6.5;
  late final _clock = AnimationController(vsync: this, duration: const Duration(milliseconds: 6500))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && !_last) _go(1);
    });
  final _shareKey = GlobalKey();
  late final CardData _data;
  late final Map<String, FlightView> _views;

  /// Null for the last page, the card to share.
  late final List<StoryPage?> _pages;
  int _index = 0;
  bool get _last => _index == _pages.length - 1;

  @override
  void initState() {
    super.initState();
    final now = widget.now ?? DateTime.now();
    _data = cardDataOf(context, year: widget.year, now: now, holder: widget.holder);
    final airlines = context.read<AirlineProvider>();
    final airports = {for (final a in context.read<AirportProvider>().allAirports) a.iataCode: a};
    final s = _data.stats;
    _views = {
      for (final f in s.items) (f.log.airlineName ?? '').trim(): FlightView.of(f.log, airlines.airlines, airports),
    };
    final (:fresh, :ever) = newCountries(PassportStats.of(airlines.allFlightLogs, airports, now: now), _data);
    _pages = [
      startPage(_data, [for (final c in s.countries) if (c != _data.home?.country) c]),
      flightsPage(_data),
      if (s.km > 0) mapPage(_data),
      if (s.km > 0) lapsPage(_data),
      if (s.minutes > 0) hoursPage(_data),
      if (s.airlines.isNotEmpty) airlinesPage(_data, _logo),
      if (s.aircraft.isNotEmpty) aircraftPage(_data),
      if (_data.stamps.isNotEmpty) stampsPage(_data, fresh, ever),
      null,
    ];
    _clock.forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Widget _logo(String airline, double height) {
    final view = _views[airline.trim()];
    return view == null ? const SizedBox() : AirlineLogo(view, height: height);
  }

  Future<void> _share() async {
    final choice = await askShare(context, pages: _pages.length, one: tr('Summary card'));
    if (choice == null || !mounted) return;
    final name = 'travelog_${widget.year}';
    if (choice == ShareAs.one) return shareSnapshot(context, _shareKey, name: name);
    await sharePages(
      context,
      [
        for (final page in _pages)
          if (page != null)
            StoryStill(page)
          else
            Container(
              width: storySize.width,
              height: storySize.height,
              color: Pp.desk,
              alignment: Alignment.center,
              child: _card(),
            ),
      ],
      name: name,
      pdf: choice == ShareAs.pdf,
    );
  }

  Widget _card() {
    final airline = _data.stats.airlines.firstOrNull;
    return YearPoster(data: _data, logo: airline == null ? null : _logo(airline.name, 27));
  }

  void _go(int step) {
    final next = _index + step;
    if (next >= _pages.length) return;
    HapticFeedback.selectionClick();
    setState(() => _index = math.max(0, next));
    _clock.forward(from: 0);
  }

  Widget _poster() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Transform.translate(
          offset: Offset(0, 160 * (1 - ease(_clock.value * _seconds, .1, .8))),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(16)),
              boxShadow: [BoxShadow(color: Color(0x401B1440), blurRadius: 24, offset: Offset(0, 10))],
            ),
            child: RepaintBoundary(key: _shareKey, child: _card()),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final page = _pages[_index];
    final ink = page?.light ?? false ? Colors.white : Pp.ink;
    return AnnotatedRegion(
      value: page?.light ?? false ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: page?.color ?? Pp.desk,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        key: const ValueKey('story-tap'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (e) => _go(e.localPosition.dx < MediaQuery.sizeOf(context).width * .3 ? -1 : 1),
                        onLongPressStart: (_) => _clock.stop(),
                        onLongPressEnd: (_) => _clock.forward(),
                        child: _fitted(page),
                      ),
                    ),
                    Positioned(left: 16, right: 16, top: 8, child: _progress(ink)),
                    PositionedDirectional(end: 4, top: 12, child: CloseButton(color: ink)),
                  ],
                ),
              ),
              if (_last) _buttons(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fitted(StoryPage? page) {
    final media = MediaQuery.of(context);
    final free = media.size.height - media.padding.vertical - (_last ? 74 : 0);
    final width = media.size.width;
    if (page == null) {
      return SizedBox(
        height: free,
        width: width,
        child: FittedBox(
          child: SizedBox(width: 390, height: 640, child: AnimatedBuilder(animation: _clock, builder: (_, _) => _poster())),
        ),
      );
    }
    // Drawn from 40 down; what is above holds only the bar.
    const top = 40.0, used = 804.0;
    final k = math.min(width / storySize.width, free / used);
    return SizedBox(
      width: width,
      height: free,
      child: ClipRect(
        child: OverflowBox(
          minWidth: 0,
          minHeight: 0,
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Transform.scale(
            scale: k,
            child: Transform.translate(
              offset: const Offset(0, -top / 2),
              child: SizedBox.fromSize(
                size: storySize,
                child: MediaQuery.withNoTextScaling(
                  child: Builder(
                    builder: (context) {
                      final base = DefaultTextStyle.of(context).style;
                      return Stack(
                        key: ValueKey(_index),
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(child: CustomPaint(painter: StoryPainter(page, null, base))),
                          ),
                          Positioned.fill(
                            child: AnimatedBuilder(
                              animation: _clock,
                              builder: (context, _) {
                                final s = _clock.value * _seconds;
                                return Stack(
                                  children: [
                                    Positioned.fill(child: CustomPaint(painter: StoryPainter(page, s, base))),
                                    ...?page.over?.call(s),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _progress(Color ink) => AnimatedBuilder(
    animation: _clock,
    builder: (context, _) => Row(
      children: [
        for (var i = 0; i < _pages.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.5),
              child: LinearProgressIndicator(
                value: i < _index ? 1 : (i == _index ? (_last ? 1 : _clock.value) : 0),
                minHeight: 3.5,
                borderRadius: BorderRadius.circular(2),
                color: ink,
                backgroundColor: ink.withValues(alpha: .28),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _buttons() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
    child: Row(
      children: [
        IconButton.filled(
          tooltip: tr('Watch again'),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Pp.ink,
            fixedSize: const Size(56, 54),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: () {
            setState(() => _index = 0);
            _clock.forward(from: 0);
          },
          icon: const Icon(Icons.replay_rounded),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Pp.violet,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _share,
              child: Fit(tr('Share my ${widget.year}'), ppText(16.5, bold: true, color: Colors.white)),
            ),
          ),
        ),
      ],
    ),
  );
}
