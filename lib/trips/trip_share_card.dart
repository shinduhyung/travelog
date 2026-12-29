import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_map_style.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_pace.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_video.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:share_plus/share_plus.dart';

enum TripShareLook { video, picture }

/// Lets the traveller choose a film or a picture of the trip, then opens the
/// share sheet.
Future<void> shareTrip(BuildContext context, TripLogEntry entry, TripFacts facts) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (_) => _ShareSheet(entry: entry, facts: facts),
);

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.entry, required this.facts});

  final TripLogEntry entry;
  final TripFacts facts;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> with SingleTickerProviderStateMixin {
  final _pages = PageController(viewportFraction: .74);
  late final _play = TripPlay.of(context, widget.entry, widget.facts);

  /// The film as it plays in the sheet, over and over.
  late final _time = AnimationController(vsync: this, duration: _play.length);
  late final _route = CurvedAnimation(parent: _time, curve: _play.curve);

  /// Without a place on the map there is nothing to play.
  late final _looks = widget.facts.mapped.isEmpty ? const [TripShareLook.picture] : TripShareLook.values;
  late var _look = _looks.first;
  bool _busy = false;

  /// How much of the film is made, while it is being made.
  double? _made;

  bool get _video => _look == TripShareLook.video;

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
    _pages.dispose();
    _route.dispose();
    _time.dispose();
    super.dispose();
  }

  /// Makes the film, then shares it or keeps it in the gallery.
  Future<void> _film({bool save = false}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final box = context.findRenderObject() as RenderBox?;
    // An iPad does not open the share sheet without a place to open it from.
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
    final entry = widget.entry, facts = widget.facts;
    _time.stop();
    setState(() {
      _busy = true;
      _made = 0;
    });
    try {
      final file = await TripVideo.make(
        context,
        play: _play,
        pictures: [for (final p in TripArt.pins(entry, facts).values) ?p.firstOrNull],
        builder: (time) => TripShareCard(entry: entry, facts: facts, look: TripShareLook.video, play: _play, time: CurvedTime(time, _play.curve)),
        onProgress: (v) {
          if (mounted) setState(() => _made = v);
        },
        cancelled: () => !mounted,
      );
      if (file == null) return;
      if (save) {
        await Gal.putVideo(file.path);
        messenger?.showSnackBar(SnackBar(content: Text(tr('Saved to gallery'))));
      } else {
        await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path, mimeType: 'video/mp4')],
          text: '${entry.title} · Travelog',
          sharePositionOrigin: origin,
        ));
      }
    } catch (e) {
      debugPrint('Trip video error: $e');
      messenger?.showSnackBar(SnackBar(content: Text(tr('Failed to generate share image: $e'))));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _made = null;
        });
        if (!MediaQuery.disableAnimationsOf(context)) _time.repeat();
      }
    }
  }

  Future<void> _share() async {
    if (_video) return _film();
    setState(() => _busy = true);
    await TopPickShare.share(
      context,
      name: 'trip',
      title: widget.entry.title,
      background: Colors.white,
      width: 400,
      builder: (_) => TripShareCard(entry: widget.entry, facts: widget.facts, look: TripShareLook.picture),
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const TripHandle(),
        Text(tr('Share your trip'), style: TripText.section),
        const SizedBox(height: 18),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 520),
            child: PageView(
              controller: _pages,
              physics: _busy ? const NeverScrollableScrollPhysics() : null,
              onPageChanged: (i) => setState(() => _look = _looks[i]),
              children: [
                for (final look in _looks)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 20),
                    child: FittedBox(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(34),
                          boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 28, offset: Offset(0, 10))],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(34),
                          child: MediaQuery.withNoTextScaling(
                            child: TripShareCard(entry: widget.entry, facts: widget.facts, look: look, play: _play, time: _route),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final look in _looks)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: look == _look ? 20 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: look == _look ? tripInk : const Color(0xFFD3D9E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  style: tripPrimary(height: 54),
                  icon: _busy
                      ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: _made == null ? Colors.white : tripInk, value: _made))
                      : const Icon(Icons.ios_share_rounded, size: 19),
                  label: TripLabel(_made == null ? tr('Share') : '${(_made! * 100).round()}%'),
                ),
              ),
              // Not every share sheet can keep a film in the gallery.
              // An iPhone's share sheet has "Save Video" of its own.
              if (_video && defaultTargetPlatform != TargetPlatform.iOS) ...[
                const SizedBox(width: 10),
                IconButton(
                  onPressed: _busy ? null : () => _film(save: true),
                  tooltip: tr('Save'),
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFFEDF0F4), foregroundColor: tripInk, fixedSize: const Size.square(54)),
                  icon: const Icon(Icons.download_rounded),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// The trip as one tall card for a story: the map with its route playing, or
/// pictures of the places.
class TripShareCard extends StatelessWidget {
  const TripShareCard({super.key, required this.entry, required this.facts, this.look = TripShareLook.video, this.play, this.time});

  final TripLogEntry entry;
  final TripFacts facts;
  final TripShareLook look;

  /// With [time], the route on the map card plays; without, it stands drawn.
  final TripPlay? play;
  final ValueListenable<double>? time;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 400,
    height: 711,
    child: look == TripShareLook.video ? _map() : _picture(),
  );

  Widget _map() => Stack(
    children: [
      Positioned.fill(
        child: TripMap(
          stops: facts.mapped,
          images: TripArt.pins(entry, facts),
          rides: play?.rides ?? tripRides(entry.summary, facts.mapped),
          hours: play?.hours ?? const [],
          ends: play?.ends ?? TripEnds.none,
          animate: time != null,
          clock: time,
          pin: 42,
          padding: const EdgeInsets.fromLTRB(66, 84, 66, 306),
          credit: false,
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x59000000), Color(0x00000000), Color(0x00000000), tripNavy],
              stops: [0, .14, .48, .7],
            ),
          ),
        ),
      ),
      Positioned(left: 28, right: 28, bottom: 26, child: _words(Colors.white)),
    ],
  );

  Widget _picture() {
    final images = TripArt.trip(entry, facts);
    // A painting alone is no taller than a square.
    final square = images.isNotEmpty && images.length < 3 && !TripArt.isPhoto(images.first.images);
    final small = images.length > 3 ? 3 : 2;
    return ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: square ? 400 : double.infinity),
              child: LayoutBuilder(builder: (context, box) => Stack(
              fit: StackFit.expand,
              children: [
                if (images.isEmpty)
                  const TripBlankCover()
                else ...[
                  Column(
                    children: [
                      Expanded(child: ArtImage(images.first.images, square: square, flag: images.first.flag, width: double.infinity, fallback: const TripBlankCover())),
                      if (images.length > 2) ...[
                        const SizedBox(height: 4),
                        SizedBox(
                          height: math.min(box.maxHeight * 3 / 8, (box.maxWidth - 4 * (small - 1)) / small),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, im) in images.skip(1).take(small).indexed) ...[
                                if (i > 0) const SizedBox(width: 4),
                                Expanded(child: ArtImage(im.images, square: small == 3, flag: im.flag, decode: 700, fallback: const TripBlankCover())),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            )),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(28, square ? 42 : 24, 28, 26),
            child: Column(
              children: [
                _words(tripInk, route: facts.mapped.length > 1),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The way on a small map. Drawn larger and scaled down, so that a long trip
  /// still fits into it.
  Widget _routeMap() => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      width: 180,
      height: 112,
      child: FittedBox(
        child: SizedBox(
          width: 324,
          height: 202,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TripMap(stops: facts.mapped, dots: true, padding: const EdgeInsets.all(30), credit: false),
              const Positioned(right: 8, bottom: 4, child: TripMapCredit(size: 7)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _words(Color color, {bool route = false}) {
    final soft = color == Colors.white ? const Color(0xC7FFFFFF) : tripMuted;
    final names = [for (final s in facts.stops) placeName(s.name)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (facts.flags.isNotEmpty) TripFlags(facts.flags, size: 30, max: route ? 4 : 6),
            const Spacer(),
            if (route) _routeMap(),
          ],
        ),
        const SizedBox(height: 10),
        Text(entry.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TripText.display.copyWith(color: color, fontSize: 32)),
        const SizedBox(height: 8),
        if (facts.start != null) Text(tripDates(facts.start, facts.end), style: TripText.meta.copyWith(color: soft, fontSize: 15)),
        if (names.length > 1) ...[
          const SizedBox(height: 3),
          Text(names.join(' → '),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.meta.copyWith(color: soft, fontSize: 15)),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            for (final (value, label) in [
              if (facts.days != null) (facts.days!, facts.days == 1 ? 'Day' : 'Days'),
              if (facts.flags.isNotEmpty) (facts.flags.length, facts.flags.length == 1 ? 'Country' : 'Countries'),
              (facts.stops.length, 'Places'),
              if (facts.km >= 1) (facts.km.round(), 'km'),
            ])
              Expanded(
                child: TripStat(tripNumber(value), label == 'km' ? label : tr(label), color: color, align: CrossAxisAlignment.start),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset('assets/icons/app_logo_large.webp', width: 26, height: 26),
            ),
            const SizedBox(width: 9),
            Text('Travelog', style: TripText.button.copyWith(color: color, fontSize: 16)),
            if (look != TripShareLook.video) const Spacer(),
            if (look == TripShareLook.video)
              const Flexible(
                child: Padding(
                  padding: EdgeInsets.only(left: 12),
                  child: TripMapCredit(size: 6, color: Color(0x99FFFFFF), align: TextAlign.end),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// [time] as it runs through [curve].
class CurvedTime implements ValueListenable<double> {
  const CurvedTime(this.time, this.curve);

  final ValueListenable<double> time;
  final Curve curve;

  @override
  double get value => curve.transform(time.value);

  @override
  void addListener(VoidCallback listener) => time.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => time.removeListener(listener);
}
