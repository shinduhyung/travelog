// lib/screens/trip_story_screen.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_share_card.dart';
import 'package:jidoapp/trips/trip_pace.dart';
import 'package:jidoapp/trips/trip_pin_style.dart';
import 'package:jidoapp/trips/trip_story_pages.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/widgets/native_back_scope.dart';
import 'package:provider/provider.dart';

/// The trip played as a story: the route draws itself, then every stop.
/// Tap the sides to move, hold to pause.
class TripStoryScreen extends StatefulWidget {
  const TripStoryScreen({super.key, required this.entryId});

  final String entryId;

  @override
  State<TripStoryScreen> createState() => _TripStoryScreenState();
}

class _TripStoryScreenState extends State<TripStoryScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, TripAdArea {
  late final AnimationController _time;
  late TripLogEntry? _entry = context.read<TripLogProvider>().entryById(widget.entryId);
  late TripFacts _facts;
  List<IconData?> _rides = const [];
  List<double?> _hours = const [];
  TripEnds _ends = TripEnds.none;

  /// Null for the opening map and the closing figures.
  List<TripPage?> _pages = const [];
  int _index = 0;
  bool _byDay = false;
  bool _userPaused = false;
  bool _routePaused = false;

  bool get _lifecycleActive => switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed => true,
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The pages keep their time when animations are off, and wait for whoever
    // has them read aloud.
    _time = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)
      ..addStatusListener((s) {
        final aloud = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.accessibleNavigation;
        if (s == AnimationStatus.completed && !aloud && _index < _pages.length - 1) _go(_index + 1);
      });
    TripPlayback.changes.addListener(_replay);
    final entry = _entry;
    if (entry == null) return;
    _build(entry);
    _start();
    TripStoryDays.load().then((byDay) {
      // The opening map still plays; it stays the same.
      final now = _entry;
      if (mounted && now != null && byDay != _byDay) {
        setState(() {
          _byDay = byDay;
          _keepPlace(now);
        });
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || _pages.isEmpty) return;
    if (state == AppLifecycleState.resumed) {
      if (!_userPaused && !_routePaused) _resume();
    } else {
      // Pauses while a native full-screen ad overlay or app switch is active.
      _time.stop();
    }
  }

  void _build(TripLogEntry entry) {
    _facts = context.tripFacts(entry);
    _rides = context.tripRideIcons(entry, _facts);
    _hours = context.tripRideHours(entry, _facts);
    _ends = context.tripEnds(entry, _facts);
    _pages = [null, ...context.tripPages(entry, _facts, byDay: _byDay), null];
  }

  /// Builds the pages anew and stays with the city, and the day, that shows.
  void _keepPlace(TripLogEntry entry) {
    final now = _pages[_index], end = _index > 0 && _index == _pages.length - 1;
    _build(entry);
    if (now == null) {
      _index = end ? _pages.length - 1 : 0;
      return;
    }
    final same = _pages.indexWhere((p) => p?.number == now.number && p?.date == now.date);
    _index = same >= 0 ? same : _pages.indexWhere((p) => p?.number == now.number).clamp(0, _pages.length - 1);
  }

  /// How the days play, and their photos.
  Future<void> _days() async {
    _userPaused = true;
    _time.stop();
    final logs = context.read<TripLogProvider>();
    final before = (_byDay, _entry);
    await showTripStoryDays(context, widget.entryId, byDay: _byDay, onChanged: (v) => _byDay = v);
    _userPaused = false;
    if (!mounted) return;
    final entry = logs.entryById(widget.entryId);
    if (entry == null) {
      Navigator.of(context).maybePop();
    } else if (before == (_byDay, entry)) {
      _resume();
    } else {
      setState(() {
        _entry = entry;
        _keepPlace(entry);
      });
      _start();
    }
  }

  void _start() {
    _setTime();
    if (_lifecycleActive && !_userPaused && !_routePaused) {
      _time.forward(from: 0);
    } else {
      _time.value = 0;
    }
  }

  /// Goes on at the new speed.
  void _replay() {
    if (_pages.isEmpty) return;
    _setTime();
    if (_time.isAnimating) _time.forward();
  }

  void _setTime() {
    final page = _pages[_index];
    // The first picture of a city stays as the traveller did; more of them, and
    // single days, all the same. Longer notes stay longer.
    final arrives = page != null && page.date == null && _pages[_index - 1]?.number != page.number;
    final base = TripPlayback.ms(page == null ? 4200 : arrives ? TripPace.pageMs(page.stop.nights) : 3800);
    _time.duration = Duration(
      milliseconds: _index == 0
          ? 1800 + TripPlayback.ms(math.max(TripPace(_ends.around(_facts.mapped), _ends.rides(_facts.mapped, _rides), hours: _ends.hours(_facts.mapped, _hours), back: _ends.to != null).total, 1400))
          : (base + (page?.note.length ?? 0) * 38).clamp(base, math.max(base, 11000)),
    );
  }

  void _go(int index) {
    if (index < 0 || index >= _pages.length) return;
    setState(() => _index = index);
    _start();
  }

  void _resume() {
    if (_lifecycleActive && !_userPaused && !_routePaused && _time.value < 1) {
      _time.forward();
    }
  }

  Future<void> _share() async {
    _userPaused = true;
    _time.stop();
    await shareTrip(context, _entry!, _facts);
    _userPaused = false;
    if (mounted) _resume();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    TripPlayback.changes.removeListener(_replay);
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final watched = context.watch<TripLogProvider>().entryById(widget.entryId);
    if (watched == null) {
      _entry = null;
      _pages = const [];
      _time.stop();
      return Scaffold(appBar: AppBar(), body: Center(child: Text(tr('Unable to find this entry.'))));
    }
    if (!identical(watched, _entry)) {
      final wasEmpty = _pages.isEmpty;
      _entry = watched;
      if (wasEmpty) {
        _build(watched);
        _start();
      } else {
        _keepPlace(watched);
      }
    }
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (!isCurrent && !_routePaused) {
      _routePaused = true;
      _time.stop();
    } else if (isCurrent && _routePaused) {
      _routePaused = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _resume();
      });
    }
    if (_pages.isEmpty) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(tr('Unable to find this entry.'))));
    }
    // Decode the next picture while this one shows.
    if (_index + 1 < _pages.length) {
      final next = TripArt.squared(_pages[_index + 1]?.pictures ?? const []).firstOrNull;
      if (next != null) precacheImage(next, context, onError: (_, _) {});
    }
    final page = _pages[_index];
    final last = _index == _pages.length - 1;
    return NativeBackScope(child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: tripNavy,
        body: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.35, child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 420),
                layoutBuilder: (child, old) => Stack(fit: StackFit.expand, children: [...old, ?child]),
                child: KeyedSubtree(
                  key: ValueKey(_index),
                  child: _index == 0
                      ? _opening()
                      : last
                      ? _closing()
                      : _stop(page!),
                ),
              ),
            ),
            Positioned.fill(
              child: Semantics(
                button: true,
                label: tr('Next'),
                onTap: () => _go(_index + 1),
                customSemanticsActions: {
                  if (_index > 0) CustomSemanticsAction(label: tr('Previous')): () => _go(_index - 1),
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapUp: (d) {
                    final start = Directionality.of(context) == TextDirection.ltr
                        ? d.globalPosition.dx
                        : MediaQuery.sizeOf(context).width - d.globalPosition.dx;
                    _go(start < MediaQuery.sizeOf(context).width * .3 ? _index - 1 : _index + 1);
                  },
                  onLongPressStart: (_) {
                    _userPaused = true;
                    _time.stop();
                  },
                  onLongPressEnd: (_) {
                    _userPaused = false;
                    _resume();
                  },
                  onVerticalDragEnd: (d) {
                    if ((d.primaryVelocity ?? 0) > 400) Navigator.of(context).maybePop();
                  },
                ),
              ),
            ),
            if (last) _buttons(),
            Positioned(
              top: MediaQuery.paddingOf(context).top,
              left: 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _time,
                      builder: (_, _) => Row(
                        children: [
                          // Many days share one line.
                          if (_pages.length > 45)
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  minHeight: 3,
                                  value: (_index + _time.value) / _pages.length,
                                  color: Colors.white,
                                  backgroundColor: const Color(0x59FFFFFF),
                                ),
                              ),
                            )
                          else for (var i = 0; i < _pages.length; i++)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsetsDirectional.only(end: _pages.length > 24 ? 2 : 4),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    minHeight: 3,
                                    value: i < _index ? 1 : i == _index ? _time.value : 0,
                                    color: Colors.white,
                                    backgroundColor: const Color(0x59FFFFFF),
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: 4),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _index == 0 || last ? '' : _entry!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TripText.meta.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              shadows: const [Shadow(blurRadius: 8, color: Color(0x99000000))],
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _days,
                          tooltip: tr('Days and photos'),
                          icon: const Icon(Icons.tune_rounded, color: Colors.white, shadows: [Shadow(blurRadius: 8)]),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          tooltip: tr('Close'),
                          icon: const Icon(Icons.close_rounded, color: Colors.white, shadows: [Shadow(blurRadius: 8)]),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        )),
      ),
    ));
  }

  Widget _opening() {
    final size = MediaQuery.sizeOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        TripMap(
          stops: _facts.mapped,
          images: TripArt.pins(_entry!, _facts),
          rides: _rides,
          hours: _hours,
          ends: _ends,
          animate: !MediaQuery.disableAnimationsOf(context),
          pin: 44,
          padding: EdgeInsets.fromLTRB(64, size.height * .16, 64, size.height * .36),
          credit: false,
        ),
        const _Shade(),
        const SafeArea(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 6), child: TripMapCredit(color: Color(0x80FFFFFF))),
          ),
        ),
        _words([
          if (_facts.flags.isNotEmpty) TripFlags(_facts.flags, size: 30, max: 6),
          const SizedBox(height: 14),
          Text(_entry!.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: _big),
          const SizedBox(height: 8),
          if (_facts.start != null) Text(tripDates(_facts.start, _facts.end), style: _small),
        ]),
      ],
    );
  }

  static final _big = TripText.display.copyWith(color: Colors.white, fontSize: 42, letterSpacing: -1.2, height: 1.05);
  static final _small = TripText.meta.copyWith(color: const Color(0xD9FFFFFF), fontSize: 16);

  Widget _words(List<Widget> children) => Align(
    alignment: Alignment.bottomCenter,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 34),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    ),
  );

  Widget _stop(TripPage page) {
    final stop = page.stop, note = page.note;
    final sights = page.sights.join('  ·  ');
    final still = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!TripArt.isPhoto(page.pictures))
          AnimatedBuilder(
            animation: _time,
            child: ArtImage(
              page.pictures,
              square: true,
              flag: stop.iso ?? _facts.flags.firstOrNull,
              fallback: const TripBlankCover(),
            ),
            builder: (context, child) => SquareArt(
              // Slowly closer, up to the edges so that these stay joined.
              ClipRect(
                child: Transform.scale(
                  scale: still ? 1 : 1 + _time.value * .06,
                  child: child,
                ),
              ),
              // Clear of the bars and the title.
              top: MediaQuery.paddingOf(context).top + 60,
              words: note.isNotEmpty ? 330 : sights.isNotEmpty ? 250 : 200,
            ),
          )
        else ...[
          // The picture keeps clear of the words, so both can be read.
          Align(
            alignment: Alignment.topCenter,
            child: FractionallySizedBox(
              heightFactor: .72,
              widthFactor: 1,
              child: ClipRect(
                child: AnimatedBuilder(
                  animation: _time,
                  builder: (context, child) => Transform.scale(
                    scale: still ? 1 : 1.02 + _time.value * .06,
                    child: ArtImage(
                      page.pictures,
                      alignment: still ? Alignment.center : Alignment(-.55 + 1.1 * Curves.easeInOut.transform(_time.value), 0),
                      flag: stop.iso ?? _facts.flags.firstOrNull,
                      fallback: const TripBlankCover(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const _Shade(from: .46, to: .72),
        ],
        _words([
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: const ShapeDecoration(color: tripAccent, shape: StadiumBorder()),
                child: Text(
                  page.label ?? tripNumber(page.number),
                  style: TripText.label.copyWith(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
              if (stop.iso != null) ...[const SizedBox(width: 10), TripFlag(stop.iso!, size: 26)],
            ],
          ),
          const SizedBox(height: 12),
          Text(placeName(stop.name), maxLines: 2, overflow: TextOverflow.ellipsis, style: _big),
          if (page.date ?? stop.arrival case final day?) ...[
            const SizedBox(height: 6),
            Text(page.date != null ? tripDay(day) : tripSpan(day, stop.departure), style: _small),
          ],
          if (sights.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(sights, maxLines: 2, overflow: TextOverflow.ellipsis, style: _small.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
          ],
          if (note.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(note,
                maxLines: MediaQuery.sizeOf(context).height < 640 ? 3 : 5,
                overflow: TextOverflow.ellipsis,
                style: TripText.body.copyWith(color: Colors.white, fontSize: 17)),
          ],
        ]),
      ],
    );
  }

  Widget _closing() {
    final far = _facts.km >= 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        Opacity(
          opacity: .5,
          child: TripMap(stops: _facts.mapped, dots: true, padding: const EdgeInsets.fromLTRB(50, 120, 50, 420), credit: false),
        ),
        const _Shade(from: .1, to: .75),
        const SafeArea(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 6), child: TripMapCredit(color: Color(0x80FFFFFF))),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 170),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_entry!.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.section.copyWith(color: Colors.white)),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      text: tripNumber(far ? _facts.km.round() : _facts.stops.length),
                      children: [
                        TextSpan(
                          text: far ? ' km' : ' ${tr('Places')}',
                          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w500, letterSpacing: 0),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    style: const TextStyle(color: Colors.white, fontSize: 84, height: 1.05, fontWeight: FontWeight.w700, letterSpacing: -3),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    if (_facts.days != null) Expanded(child: _figure(_facts.days!, _facts.days == 1 ? 'Day' : 'Days')),
                    Expanded(child: _figure(_facts.flags.length, _facts.flags.length == 1 ? 'Country' : 'Countries')),
                    Expanded(child: _figure(_facts.stops.length, 'Places')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _figure(int n, String label) => TripStat(tripNumber(n), tr(label), align: CrossAxisAlignment.start);

  Widget _buttons() => Align(
    alignment: Alignment.bottomCenter,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 30),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _share,
                style: tripSecondary(height: 54).copyWith(backgroundColor: const WidgetStatePropertyAll(Colors.white)),
                icon: const Icon(Icons.ios_share_rounded, size: 19),
                label: TripLabel(tr('Share')),
              ),
            ),
            const SizedBox(width: 12),
            IconButton(
              onPressed: () => _go(0),
              tooltip: tr('Play again'),
              style: IconButton.styleFrom(backgroundColor: const Color(0x33FFFFFF), fixedSize: const Size.square(54)),
              icon: const Icon(Icons.replay_rounded, color: Colors.white),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Night blue that rises from the bottom, dark enough for white text.
class _Shade extends StatelessWidget {
  const _Shade({this.from = .5, this.to = .82});

  final double from, to;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0x730B1A2C), Color(0x000B1A2C), Color(0x000B1A2C), tripNavy],
          stops: [0, .16, from.clamp(.16, 1), to],
        ),
      ),
    ),
  );
}
