import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_look.dart' show PosterText, tripPoster;
import 'package:jidoapp/trips/trip_passport_design.dart';
import 'package:jidoapp/trips/trip_passport_styles.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';

typedef TripWithFacts = (TripLogEntry, TripFacts);

/// The figures of a set of trips.
class TripTotals {
  factory TripTotals(List<TripWithFacts> trips, {int? year, DateTime? today}) {
    final ref = today ?? DateTime.now();
    final cutoff = DateTime(ref.year, ref.month, ref.day);
    final past = [
      for (final t in trips)
        if (t.$2.start == null || !t.$2.start!.isAfter(cutoff)) t,
    ];
    final isos = <String, String>{};
    for (final t in past) {
      for (final s in t.$2.stops) {
        if (s.iso != null && !isos.containsKey(s.name)) isos[s.name] = s.iso!;
      }
      for (final d in t.$1.summary?.dayTrips ?? const <DayTripLog>[]) {
        if (d.iso != null && !isos.containsKey(d.city)) isos[d.city] = d.iso!;
      }
    }
    return TripTotals._(
      trips: past.length,
      flags: {for (final t in past) ...t.$2.flags}.toList(),
      cities: _pictured({
        for (final t in past)
          for (final s in t.$2.stops) s.name,
      }),
      all: _pictured({
        for (final t in past)
          for (final s in t.$2.stops) s.name,
        for (final t in past)
          for (final d in t.$1.summary?.dayTrips ?? const <DayTripLog>[]) d.city,
      }),
      days: _countDays(past, year: year, cutoff: cutoff),
      km: past.fold(0.0, (n, t) => n + t.$2.km).round(),
      isos: isos,
    );
  }

  TripTotals._({
    required this.trips,
    required this.flags,
    required this.cities,
    required this.all,
    required this.days,
    required this.km,
    required this.isos,
  });

  static int _countDays(List<TripWithFacts> trips, {int? year, required DateTime cutoff}) {
    final uniqueDays = <DateTime>{};
    final yearStart = year == null ? null : DateTime(year, 1, 1);
    final yearEnd = year == null ? null : DateTime(year, 12, 31);
    for (final (_, f) in trips) {
      final rawStart = f.start;
      if (rawStart == null) continue;
      var from = DateTime(rawStart.year, rawStart.month, rawStart.day);
      final rawEnd = f.end ?? rawStart;
      var to = DateTime(rawEnd.year, rawEnd.month, rawEnd.day);
      if (to.isAfter(cutoff)) to = cutoff;
      if (yearStart != null && from.isBefore(yearStart)) from = yearStart;
      if (yearEnd != null && to.isAfter(yearEnd)) to = yearEnd;
      if (to.isBefore(from)) continue;
      final span = daysBetween(from, to);
      for (var i = 0; i <= span && i < 3660; i++) {
        uniqueDays.add(DateTime.utc(from.year, from.month, from.day + i));
      }
    }
    return uniqueDays.length;
  }

  /// A name on a plain stamp stands in where there is no sticker: those last.
  static List<String> _pictured(Set<String> cities) => [
    for (final c in cities) if (TripArt.hasSticker(c)) c,
    for (final c in cities) if (!TripArt.hasSticker(c)) c,
  ];

  final int trips, days, km;
  final List<String> flags, cities;

  /// The cities and the places of day trips.
  final List<String> all;

  /// Known country code of each city, for fallback painted stickers.
  final Map<String, String> isos;

  YearCities get year => (all: all, first: cities);
}

/// Dark blue with the glow of an early morning.
class PassportAurora extends StatelessWidget {
  const PassportAurora({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0E1B3D), Color(0xFF1C2A63), Color(0xFF3B2B70)],
      ),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(1.05, -.9),
          radius: 1.1,
          colors: [Color(0xCCFF6A4D), Color(0x66D9488B), Color(0x00D9488B)],
          stops: [0, .42, 1],
        ),
      ),
      child: CustomPaint(painter: const _Rings(), child: child),
    ),
  );
}

/// Fine rings, like the paper of a passport.
class _Rings extends CustomPainter {
  const _Rings();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = const Color(0x14FFFFFF);
    final o = Offset(size.width * .92, size.height * .06);
    for (var r = 26.0; r < size.longestSide * 1.3; r += 13) {
      canvas.drawCircle(o, r, pen);
    }
  }

  @override
  bool shouldRepaint(_Rings old) => false;
}

/// The strip in the list that opens the passport of a year. It wears the style
/// the passport has.
class TripPassportBanner extends StatefulWidget {
  const TripPassportBanner({super.key, required this.year, required this.trips});

  final int year;
  final List<TripWithFacts> trips;

  @override
  State<TripPassportBanner> createState() => _TripPassportBannerState();
}

class _TripPassportBannerState extends State<TripPassportBanner> {
  late PassportDesign _design = PassportDesign.peek(widget.year) ?? const PassportDesign();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(TripPassportBanner old) {
    super.didUpdateWidget(old);
    if (old.year != widget.year) _load();
  }

  Future<void> _load() async {
    final year = widget.year;
    await TripArt.loadStickers();
    final d = await PassportDesign.load(year);
    if (mounted && year == widget.year) setState(() => _design = d);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => TripPassportScreen(year: widget.year, trips: widget.trips)),
        );
        _load();
      },
      child: PassportStrip(year: widget.year, totals: TripTotals(widget.trips, year: widget.year), design: _design),
    ),
  );
}

/// The city's sticker, or its name on a stamp when it has no picture at all.
class TripSticker extends StatelessWidget {
  const TripSticker(this.city, {super.key, required this.size, this.iso});

  final String city;
  final double size;
  final String? iso;

  @override
  Widget build(BuildContext context) {
    final source = TripArt.stickerImage(city, iso: iso);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          // A shadow in the shape of the sticker.
          Transform.translate(
            offset: Offset(0, size * .03),
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: size * .025, sigmaY: size * .025, tileMode: TileMode.decal),
              child: Image(
                image: source,
                fit: BoxFit.contain,
                color: const Color(0x66000000),
                colorBlendMode: BlendMode.srcIn,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Image(
            image: source,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _NameStamp(city, size: size),
          ),
        ],
      ),
    );
  }
}

/// A rubber stamp for a city without a sticker.
class _NameStamp extends StatelessWidget {
  const _NameStamp(this.city, {required this.size});

  final String city;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Center(
      child: Container(
        width: size * .94,
        padding: EdgeInsets.symmetric(horizontal: size * .08, vertical: size * .11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * .14),
        ),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: size * .07, horizontal: size * .05),
          decoration: BoxDecoration(
            border: Border.all(color: tripAccent, width: size * .022),
            borderRadius: BorderRadius.circular(size * .08),
          ),
          child: FittedBox(
            child: Text(
              cityLabel(city).toUpperCase(),
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(color: tripAccent, fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: .8),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The plane of the app without its white square, and the name beside it.
class TripBrand extends StatelessWidget {
  const TripBrand({super.key, this.size = 21, this.color = Colors.white});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Image.asset('assets/trips/plane.webp', width: size * .9, height: size * .9, color: color),
      SizedBox(width: size * .28),
      Text('Travelog', textScaler: TextScaler.noScaling, style: tripPoster('Travelog', size, color: color, height: 1.1, spacing: .2)),
    ],
  );
}

/// A year of travel on one page.
class TripPassportCard extends StatelessWidget {
  const TripPassportCard({super.key, required this.year, required this.trips, this.design = const PassportDesign(), this.onDesign});

  final int year;
  final List<TripWithFacts> trips;
  final PassportDesign design;

  /// Lets the stickers be moved.
  final ValueChanged<PassportDesign>? onDesign;

  @override
  Widget build(BuildContext context) {
    final totals = TripTotals(trips, year: year);
    final stickers = PassportStickers(cities: totals.year, isos: totals.isos, design: design, onDesign: onDesign);
    if (design.style != PassportStyle.night) return StyledPassport(year: year, totals: totals, style: design.style, stickers: stickers);
    Widget stat(String value, String label) => Expanded(
      child: TripStat(value, label, align: CrossAxisAlignment.start),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: PassportAurora(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: PosterText(tr('Travel passport'), 19, color: const Color(0xD9FFFFFF), heavy: false, caps: false)),
                  const SizedBox(width: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: const FittedBox(fit: BoxFit.scaleDown, child: TripBrand()),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('$year', textScaler: TextScaler.noScaling, style: tripPoster('$year', 92, color: Colors.white, height: .9)),
              const SizedBox(height: 8),
              if (totals.flags.isNotEmpty) TripFlags(totals.flags, size: 28, max: 8, ring: const Color(0xFFFFFFFF), restColor: Colors.white),
              const SizedBox(height: 18),
              stickers,
              const SizedBox(height: 18),
              Row(children: [
                stat(tripNumber(totals.trips), tr('Trips')),
                stat(tripNumber(totals.flags.length), tr('Countries')),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                stat(tripNumber(totals.days), tr('Days')),
                stat('${tripNumber(totals.km)} km', tr('Distance')),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// The stickers of a passport where its design puts them.
class PassportStickers extends StatefulWidget {
  const PassportStickers({super.key, required this.cities, required this.design, this.isos = const {}, this.onDesign});

  final YearCities cities;
  final Map<String, String> isos;
  final PassportDesign design;
  final ValueChanged<PassportDesign>? onDesign;

  @override
  State<PassportStickers> createState() => _PassportStickersState();
}

class _PassportStickersState extends State<PassportStickers> {
  /// The sticker under the finger, how it lay and where the finger was.
  String? _held;
  bool _down = false;
  late PassportDesign _design;
  late StickerSpot _from;
  late Offset _at;

  void _start(ScaleStartDetails d, double width) {
    final (spots, _) = widget.design.placed(widget.cities);
    final p = d.localFocalPoint / width;
    final hit = spots.where((s) => (Offset(s.$2.x, s.$2.y) - p).distance < s.$2.size * .52).lastOrNull;
    // A second finger may land beside the sticker the first one holds.
    if (d.pointerCount == 1 || _held == null) _held = hit?.$1;
    if (_held == null) return;
    _design = widget.design.layout == PassportLayout.free && widget.design.free.isNotEmpty ? widget.design.copyWith(free: {for (final (c, s) in spots) c: s}) : widget.design.loosened(widget.cities);
    _from = _design.free[_held] ?? const StickerSpot(.5, .5, .3, 0);
    _at = d.localFocalPoint;
    setState(() => _down = true);
  }

  void _update(ScaleUpdateDetails d, double width) {
    if (_held == null) return;
    final by = (d.localFocalPoint - _at) / width;
    widget.onDesign!(_design.moved(_held!, StickerSpot(_from.x + by.dx, _from.y + by.dy, _from.size * d.scale, _from.angle + d.rotation)));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth;
      final (spots, tall) = widget.design.placed(widget.cities);
      final page = SizedBox(
        width: w,
        height: w * tall,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (city, s) in spots)
              Positioned(
                key: ValueKey(city),
                left: (s.x - s.size / 2) * w,
                top: (s.y - s.size / 2) * w,
                child: Transform.rotate(
                  angle: s.angle,
                  child: AnimatedScale(
                    scale: _down && _held == city ? 1.08 : 1,
                    duration: const Duration(milliseconds: 120),
                    child: TripSticker(city, size: s.size * w, iso: widget.isos[city]),
                  ),
                ),
              ),
          ],
        ),
      );
      if (widget.onDesign == null) return page;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (d) => _start(d, w),
        onScaleUpdate: (d) => _update(d, w),
        onScaleEnd: (_) => setState(() {
          _down = false;
          _held = null;
        }),
        child: page,
      );
    },
  );
}

class TripPassportScreen extends StatefulWidget {
  const TripPassportScreen({super.key, required this.year, required this.trips});

  final int year;
  final List<TripWithFacts> trips;

  @override
  State<TripPassportScreen> createState() => _TripPassportScreenState();
}

class _TripPassportScreenState extends State<TripPassportScreen> {
  late PassportDesign _design = PassportDesign.peek(widget.year) ?? const PassportDesign();
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    TripArt.loadStickers().then((_) => PassportDesign.load(widget.year)).then((d) {
      if (mounted) setState(() => _design = d);
    });
  }

  void _change(PassportDesign d) => setState(() => _design = d);

  void _edit(bool on) {
    if (!on) _design.save(widget.year);
    setState(() => _editing = on);
  }

  @override
  void dispose() {
    if (_editing) _design.save(widget.year);
    super.dispose();
  }

  Widget _card({bool edit = false}) => TripPassportCard(year: widget.year, trips: widget.trips, design: _design, onDesign: edit ? _change : null);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_editing,
    onPopInvokedWithResult: (done, _) {
      if (!done) _edit(false);
    },
    child: Scaffold(
      backgroundColor: const Color(0xFF0A1022),
      body: SafeArea(
        bottom: !_editing,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: Row(
                children: [
                  IconButton(
                    tooltip: tr('Back'),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: FilledButton.icon(
                    onPressed: () => _edit(!_editing),
                    style: FilledButton.styleFrom(
                      backgroundColor: _editing ? Colors.white : const Color(0x24FFFFFF),
                      foregroundColor: _editing ? tripInk : Colors.white,
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: const StadiumBorder(),
                      textStyle: TripText.button,
                    ),
                    icon: Icon(_editing ? Icons.check_rounded : Icons.palette_outlined, size: 19),
                    label: TripLabel(tr(_editing ? 'Done' : 'Design')),
                  ))),
                ],
              ),
            ),
            Expanded(
              child: _editing
                  // The whole page at once: a finger moves stickers here, not the page.
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                      child: Center(child: FittedBox(child: SizedBox(width: 380, child: _card(edit: true)))),
                    )
                  : Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
                        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: _card()),
                      ),
                    ),
            ),
            if (_editing)
              PassportPanel(year: widget.year, trips: widget.trips, design: _design, onDesign: _change)
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 14),
                child: Builder(
                  builder: (context) => FilledButton.icon(
                    onPressed: () => TopPickShare.share(
                      context,
                      name: 'passport_${widget.year}',
                      title: tr('{0} passport').replaceAll('{0}', '${widget.year}'),
                      background: const Color(0xFF0A1022),
                      width: 420,
                      builder: (_) => Padding(padding: const EdgeInsets.all(16), child: _card()),
                    ),
                    style: tripPrimary(height: 54).copyWith(
                      backgroundColor: const WidgetStatePropertyAll(Colors.white),
                      foregroundColor: const WidgetStatePropertyAll(tripInk),
                      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(54)),
                    ),
                    icon: const Icon(Icons.ios_share_rounded, size: 20),
                    label: TripLabel(tr('Share')),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
