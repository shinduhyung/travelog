import 'package:flutter/material.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_day.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/calendar/calendar_month.dart';
import 'package:jidoapp/calendar/calendar_sheets.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_style.dart';

/// Twelve small months with every trip in its colour, and where the year went.
class YearView extends StatelessWidget {
  const YearView({
    super.key,
    required this.book,
    required this.year,
    required this.look,
    required this.marks,
    required this.today,
    required this.onMonth,
  });

  final CalendarBook book;
  final int year;
  final CalendarLook look;
  final Map<String, CalMark> marks;
  final DateTime today;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final skin = look.colors;
    final figures = book.figures(year, today: today);
    final countries = figures.countries.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final wide = MediaQuery.sizeOf(context).width > 560;
    final columns = wide ? 4 : 3;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          for (var row = 0; row < 12 / columns; row++) ...[
            if (row > 0) const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < columns; i++) ...[
                  if (i > 0) const SizedBox(width: 16),
                  Expanded(child: _mini(DateTime(year, row * columns + i + 1), skin)),
                ],
              ],
            ),
          ],
          if (countries.isNotEmpty) ...[
            const SizedBox(height: 30),
            Text(tr('Where the year went'), style: TripText.section.copyWith(color: skin.ink)),
            const SizedBox(height: 4),
            for (final (i, c) in countries.take(12).indexed) _country(context, c, countries.first.value, i, skin),
          ],
        ],
      ),
    );
  }

  Widget _mini(DateTime month, CalSkin skin) {
    final grid = monthGrid(month, look.firstWeekday);
    final now = today.year == month.year && today.month == month.month;
    return Semantics(
      button: true,
      label: calMonthName(month),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onMonth(month),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(calMonthName(month),
                  maxLines: 1,
                  style: TripText.button.copyWith(color: now ? skin.accent : skin.ink, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (_, box) => CustomPaint(
                size: Size(box.maxWidth, box.maxWidth / 7 * 6),
                painter: _MiniMonth(
                  grid: [for (final d in grid) d.month == month.month ? d : null],
                  colors: [
                    for (final d in grid)
                      if (d.month != month.month) null else _color(d),
                  ],
                  dots: [for (final d in grid) d.month == month.month && (book.day(d)?.items.isNotEmpty ?? false)],
                  today: today,
                  skin: skin,
                  round: look.shape == CalShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color? _color(DateTime d) {
    final own = marks[dayText(d)]?.color;
    if (own != null) return Color(own);
    final trip = book.day(d)?.trips.firstOrNull;
    return trip == null ? null : calTripColor(trip, look, marks);
  }

  Widget _country(BuildContext context, MapEntry<String, int> c, int most, int i, CalSkin skin) {
    final country = context.tripPlaces.country(c.key);
    return InkWell(
      onTap: () => openPlace(context, null, c.key),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            TripFlag(c.key, size: 34),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(tr(country?.name ?? c.key), style: TripText.button.copyWith(color: skin.ink))),
                      const SizedBox(width: 8),
                      Text(tripCount(c.value, '1 day', '{0} days'), style: TripText.meta.copyWith(color: skin.muted)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: c.value / most,
                      minHeight: 7,
                      backgroundColor: skin.card,
                      color: skin.bands[i % skin.bands.length],
                    ),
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

class _MiniMonth extends CustomPainter {
  const _MiniMonth({required this.grid, required this.colors, required this.dots, required this.today, required this.skin, required this.round});

  final List<DateTime?> grid;
  final List<Color?> colors;
  final List<bool> dots;
  final DateTime today;
  final CalSkin skin;
  final bool round;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / 7;
    for (final (i, d) in grid.indexed) {
      if (d == null) continue;
      final box = Rect.fromLTWH(i % 7 * w, i ~/ 7 * w, w, w).deflate(.9);
      final shape = RRect.fromRectAndRadius(box, Radius.circular(round ? w / 2 : w * .26));
      final color = colors[i];
      final now = dayId(d) == dayId(today);
      canvas.drawRRect(shape, Paint()..color = color ?? skin.card);
      if (now) {
        canvas.drawRRect(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = skin.accent,
        );
      } else if (color == null && dots[i]) {
        canvas.drawCircle(box.center, w * .14, Paint()..color = skin.accent);
      }
    }
  }

  @override
  bool shouldRepaint(_MiniMonth old) => true;
}

/// Trips, notes and flights as a story: what comes next, then back in time.
class CalTimeline extends StatelessWidget {
  const CalTimeline({super.key, required this.book, required this.look, required this.marks, required this.today, required this.onDay});

  final CalendarBook book;
  final CalendarLook look;
  final Map<String, CalMark> marks;
  final DateTime today;
  final ValueChanged<DateTime> onDay;

  /// Trips, and single records that belong to none of them.
  static List<Object> entries(CalendarBook book) => [
    for (final t in book.trips) if (t.memo == null) t,
    for (final d in book.days.values)
      for (final i in d.items)
        if (i.kind != CalKind.plan &&
            (i.kind == CalKind.memo ? !_echo(i, d) : d.trips.every((t) => t.memo != null)))
          (d.date, i),
  ];

  /// A yearly note is listed once, on its next or first day.
  static bool _echo(CalItem i, CalDay d) =>
      (i.source as CalendarMemoModel).yearly && DateTime.tryParse((i.source as CalendarMemoModel).date)?.year != d.date.year;

  static DateTime dateOf(Object e) => e is CalTrip ? e.start : (e as (DateTime, CalItem)).$1;

  @override
  Widget build(BuildContext context) {
    final skin = look.colors;
    final day = dayOnly(today);
    bool ahead(Object e) => (e is CalTrip ? e.end : dateOf(e)).compareTo(day) >= 0;
    final all = entries(book);
    final next = all.where(ahead).toList()..sort((a, b) => dateOf(a).compareTo(dateOf(b)));
    final past = [for (final e in all) if (!ahead(e)) e]..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
    final rows = <Object>[
      if (next.isNotEmpty) tr('Coming up'),
      ...next,
      for (final (i, e) in past.indexed) ...[
        if (i == 0 || dateOf(past[i - 1]).year != dateOf(e).year) '${dateOf(e).year}',
        e,
      ],
    ];
    if (rows.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 60, 32, 60),
          child: Column(
            children: [
              Icon(Icons.luggage_rounded, size: 46, color: skin.muted),
              const SizedBox(height: 14),
              Text(tr('Your trips will line up here'), textAlign: TextAlign.center, style: TripText.title.copyWith(color: skin.ink)),
              const SizedBox(height: 6),
              Text(tr('Add dates to the places you visited, or start with a note.'),
                  textAlign: TextAlign.center, style: TripText.meta.copyWith(color: skin.muted)),
            ],
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      sliver: SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, i) => switch (rows[i]) {
          final String s => Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 12),
            child: Text(s, style: TripText.display.copyWith(color: skin.ink, fontSize: 27)),
          ),
          final CalTrip t => Padding(padding: const EdgeInsets.only(bottom: 14), child: _trip(context, t, skin)),
          final (DateTime, CalItem) e => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: () => onDay(e.$1),
                    behavior: HitTestBehavior.opaque,
                    child: SizedBox(
                      width: 56,
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          Text(tripNumber(e.$1.day), style: TripText.section.copyWith(color: skin.ink)),
                          FittedBox(child: Text(tripMonth(e.$1), style: TripText.label.copyWith(color: skin.muted))),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(child: CalItemCard(e.$2, look)),
              ],
            ),
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }

  Widget _trip(BuildContext context, CalTrip t, CalSkin skin) {
    final color = calTripColor(t, look, marks);
    final longest = [...t.stops]..sort((a, b) => (b.nights ?? 0).compareTo(a.nights ?? 0));
    final art = <ImageProvider>[
      for (final p in [...?t.entry?.photos, ...?t.found?.photos].take(3)) ?TripArt.photo(p),
      if (longest.isNotEmpty) ...TripArt.stop(longest.first, note: t.entry?.stops[longest.first.name]),
    ];
    final when = t.start.isAfter(today)
        ? calWhen(t.start, today)
        : t.covers(dayOnly(today))
        ? trAs('Now', 'under way')
        : null;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => onDay(t.start),
        onLongPress: () => colorTrip(context, t),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            height: 196,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ArtImage(
                  art,
                  decode: 900,
                  fallback: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [color, Color.lerp(color, Colors.black, .45)!],
                      ),
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [.2, 1],
                      colors: [Color(0x14000000), Color(0xCC000000)],
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ColoredBox(color: color, child: const SizedBox(width: 6, height: double.infinity)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 15),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: when == null ? null : Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                                child: Text(when, maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.label.copyWith(color: tripInk, fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ),
                          TripFlags(t.flags, size: 24, max: 4),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        calTripName(context, t),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TripText.section.copyWith(color: Colors.white, fontSize: 23),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [tripDates(t.start, t.end), if (t.days > 1) tripCount(t.days, '1 day', '{0} days')].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TripText.meta.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
