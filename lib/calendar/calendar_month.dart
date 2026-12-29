import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart' show landmarkImageUrlCandidates;

/// Pictures of a place that was visited: the same ones as in the trip logs,
/// a small copy first where [thumb] will do.
List<ImageProvider> placeArt(Object place, {bool thumb = false}) => switch (place) {
  final Landmark l => [
    if (thumb)
      for (final u in landmarkImageUrlCandidates(l))
        TripArt.network(u.replaceFirst('/o/new_countrydex', '/o/thumb_new_countrydex')),
    for (final u in landmarkImageUrlCandidates(l)) TripArt.network(u),
  ],
  final UnescoSite s when s.imageKey != null => [
    TripArt.network('https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/'
        'unesco_art_thumb%2F${s.imageKey}.webp?alt=media'),
  ],
  _ => const [],
};

/// The picture that belongs to this day alone: the one chosen for it, a photo
/// taken then, or a place visited.
List<ImageProvider> ownArt(CalDay? day, CalMark? mark, {bool thumb = false}) => [
  if (mark?.cover case final c?) ?TripArt.photo(c),
  if (day != null) ...[
    for (final p in day.photos.take(3)) ?TripArt.photo(p),
    for (final i in day.items.where((i) => i.kind == CalKind.landmark || i.kind == CalKind.unesco).take(1))
      ...placeArt(i.source, thumb: thumb),
  ],
];

/// A trip's name; trips found in the visits are named after their places.
String calTripName(BuildContext context, CalTrip t) {
  if (t.title.trim().isNotEmpty) return t.title.trim();
  if (t.memo case final m?) return m.content.trim().isEmpty ? '' : m.content.trim().split('\n').first;
  final places = context.tripPlaces;
  return tripTitle(
    [for (final c in t.flags) places.country(c)?.name ?? c],
    {for (final s in t.stops) placeName(s.name)}.toList(),
  );
}

Color calTripColor(CalTrip t, CalendarLook look, Map<String, CalMark> marks) {
  final own = marks[t.id]?.color ?? t.memo?.color;
  if (own != null) return Color(own);
  if (look.tag(t.memo?.tag) case final tag?) return tag.color;
  final bands = look.colors.bands;
  return bands[t.color % bands.length];
}

Color memoColor(CalendarMemoModel m, CalendarLook look) =>
    m.color != null ? Color(m.color!) : look.tag(m.tag)?.color ?? look.colors.accent;

/// The sizes of a month's grid, needed before it is drawn.
class MonthSize {
  MonthSize(double width, this.month, this.book, this.look)
      : grid = monthGrid(month, look.firstWeekday),
        gutter = look.weekNumbers ? 22 : 0 {
    cell = (width - gutter) / 7;
    cellHeight = cell * switch (look.cells) { CalCells.photos => 1, CalCells.flags => 1.06, CalCells.simple => .92 };
    if (look.ribbons) {
      trips = [
        for (final t in book.trips)
          if (!t.end.isBefore(grid.first) && !t.start.isAfter(grid.last)) t,
      ];
      lanes = tripLanes(trips);
      lines = [
        for (var w = 0; w < weeks; w++)
          math.min(3, [
            for (final t in trips)
              // Only days of this month carry ribbons.
              if (grid.skip(w * 7).take(7).any((d) => d.month == month.month && t.covers(d))) lanes[t]! + 1,
          ].fold(0, math.max)),
      ];
    } else {
      lines = [for (var w = 0; w < weeks; w++) 0];
    }
  }

  final DateTime month;
  final CalendarBook book;
  final CalendarLook look;
  final List<DateTime> grid;
  final double gutter;
  late final double cell, cellHeight;
  List<CalTrip> trips = const [];
  Map<CalTrip, int> lanes = const {};

  /// How many ribbons lie under each week.
  late final List<int> lines;

  static const line = 18.0;
  int get weeks => grid.length ~/ 7;
  double week(int i) => cellHeight + lines[i] * line + 5;
  double get height => [for (var i = 0; i < weeks; i++) week(i)].fold(0, (a, b) => a + b);
}

class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.size,
    required this.marks,
    required this.selected,
    required this.today,
    required this.onTap,
    required this.onHold,
  });

  final MonthSize size;
  final Map<String, CalMark> marks;
  final DateTime selected, today;
  final ValueChanged<DateTime> onTap, onHold;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.15,
    child: Column(
      children: [for (var w = 0; w < size.weeks; w++) _week(context, size.grid.sublist(w * 7, w * 7 + 7), w)],
    ),
  );

  bool _inMonth(DateTime d) => d.month == size.month.month;

  Widget _week(BuildContext context, List<DateTime> days, int w) {
    final height = size.week(w);
    final skin = size.look.colors;
    final art = <Widget?>[for (var i = 0; i < 7; i++) null];
    if (size.look.cells == CalCells.photos) {
      final own = [for (final d in days) _inMonth(d) ? ownArt(size.book.day(d), marks[dayText(d)], thumb: true) : const <ImageProvider>[]];
      for (var i = 0; i < 7; i++) {
        if (own[i].isNotEmpty) {
          // Not every place has a picture, and not every photo is on this phone.
          final here = size.book.day(days[i])?.stay;
          art[i] = ArtImage(
            [...own[i], if (here != null) ...TripArt.pin(here.stop, here.note)],
            square: true,
            width: size.cell,
            height: size.cellHeight,
            decode: 220,
            fallback: ColoredBox(color: here == null ? skin.accent.withValues(alpha: .22) : calTripColor(here.trip, size.look, marks).withValues(alpha: .22)),
          );
          continue;
        }
        final stay = _inMonth(days[i]) ? size.book.day(days[i])?.stay : null;
        if (stay == null || art[i] != null) continue;
        // Days in one city share one wide picture, three at the most.
        var end = i + 1;
        while (end < 7 && end - i < 3 && own[end].isEmpty && _inMonth(days[end]) &&
            identical(size.book.day(days[end])?.stay?.stop, stay.stop)) {
          end++;
        }
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final n = end - i, wide = size.cell * n;
        for (var k = i; k < end; k++) {
          final from = rtl ? end - 1 - k : k - i;
          art[k] = ClipRect(
            child: OverflowBox(
              alignment: Alignment(n == 1 ? 0 : from / (n - 1) * 2 - 1, 0),
              minWidth: wide,
              maxWidth: wide,
              child: ArtImage(
                TripArt.pin(stay.stop, stay.note),
                square: n == 1,
                width: wide,
                height: size.cellHeight,
                decode: 420,
                alignment: Alignment(0, (stay.index ~/ 3).isEven ? .1 : -.7),
                fallback: ColoredBox(color: calTripColor(stay.trip, size.look, marks).withValues(alpha: .22)),
              ),
            ),
          );
        }
        i = end - 1;
      }
    }
    return SizedBox(
      height: height,
      child: Row(
        children: [
          if (size.gutter > 0)
            SizedBox(
              width: size.gutter,
              height: height,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: ExcludeSemantics(
                  child: Text(tripNumber(weekNumber(days[size.look.firstWeekday == DateTime.sunday ? 1 : 0])),
                      textAlign: TextAlign.center,
                      style: TripText.label.copyWith(color: skin.muted.withValues(alpha: .7), fontSize: 10.5)),
                ),
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                for (final t in size.trips) ?_ribbon(context, t, days, size.lines[w]),
                Row(
                  children: [
                    for (final (i, d) in days.indexed)
                      Expanded(
                        child: _inMonth(d)
                            ? _Cell(
                                date: d,
                                day: size.book.day(d),
                                mark: marks[dayText(d)],
                                art: art[i],
                                size: size,
                                height: height,
                                flag: _arrival(d),
                                tint: _tint(d),
                                isSelected: dayId(d) == dayId(selected),
                                isToday: dayId(d) == dayId(today),
                                onTap: () => onTap(d),
                                onHold: () => onHold(d),
                              )
                            : SizedBox(
                                height: height,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: ExcludeSemantics(
                                    child: Text(tripNumber(d.day),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(fontSize: 13.5, color: skin.muted.withValues(alpha: .38))),
                                  ),
                                ),
                              ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The country reached on this day; in the flag view every day has its own.
  String? _arrival(DateTime d) {
    final now = size.book.awayOn(d);
    if (now == null || size.look.cells == CalCells.flags) return now;
    if (!size.look.flags) return null;
    return size.book.awayOn(addDays(d, -1)) == now ? null : now;
  }

  Color? _tint(DateTime d) {
    final own = marks[dayText(d)]?.color;
    if (own != null) return Color(own).withValues(alpha: size.look.colors.dark ? .42 : .24);
    final trip = size.book.day(d)?.trips.firstOrNull;
    return trip == null ? null : calTripColor(trip, size.look, marks).withValues(alpha: size.look.colors.dark ? .24 : .1);
  }

  Widget? _ribbon(BuildContext context, CalTrip t, List<DateTime> days, int lines) {
    final lane = size.lanes[t]!;
    if (lane >= lines || t.end.isBefore(days.first) || t.start.isAfter(days.last)) return null;
    // Only the days of this month: those around it belong to the next page.
    final cover = [for (final (i, d) in days.indexed) if (t.covers(d) && _inMonth(d)) i];
    if (cover.isEmpty) return null;
    final from = cover.first, to = cover.last;
    final starts = dayId(days[from]) == dayId(t.start), ends = dayId(days[to]) == dayId(t.end);
    final color = calTripColor(t, size.look, marks);
    final text = CalSkin.on(color);
    return PositionedDirectional(
      top: size.cellHeight + 2 + lane * MonthSize.line,
      start: from * size.cell + (starts ? 2 : 0),
      width: (to - from + 1) * size.cell - (starts ? 2 : 0) - (ends ? 2 : 0),
      height: MonthSize.line - 2.5,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: t.found != null || t.plan != null ? color.withValues(alpha: size.look.colors.dark ? .38 : .18) : color,
            borderRadius: BorderRadiusDirectional.horizontal(
              start: Radius.circular(starts ? 6 : 0),
              end: Radius.circular(ends ? 6 : 0),
            ),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, end: 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                [?t.memo?.emoji, calTripName(context, t)].join(' '),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  color: t.found != null || t.plan != null
                      ? Color.lerp(color, size.look.colors.ink, size.look.colors.dark ? .75 : .35)
                      : text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.date,
    required this.day,
    required this.mark,
    required this.art,
    required this.size,
    required this.height,
    required this.flag,
    required this.tint,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
    required this.onHold,
  });

  final DateTime date;
  final CalDay? day;
  final CalMark? mark;
  final Widget? art;
  final MonthSize size;
  final double height;
  final String? flag;
  final Color? tint;
  final bool isSelected, isToday;
  final VoidCallback onTap, onHold;

  @override
  Widget build(BuildContext context) {
    final look = size.look, skin = look.colors;
    final radius = switch (look.shape) {
      CalShape.rounded => 13.0,
      CalShape.square => 3.0,
      CalShape.circle => size.cell / 2,
    };
    final round = look.shape == CalShape.circle;
    final box = Size(size.cell - 3, round ? size.cell - 3 : size.cellHeight - 3);
    final sticker = look.stickers ? mark?.sticker ?? _memoEmoji : null;
    final flagView = look.cells == CalCells.flags && flag != null;
    final dots = _dots(skin);
    final onArt = art != null;
    final number = Text(
      tripNumber(date.day),
      style: TextStyle(
        fontSize: 13.5,
        height: 1,
        fontWeight: isToday || onArt ? FontWeight.w700 : FontWeight.w500,
        color: isToday ? skin.onAccent : onArt ? Colors.white : skin.ink,
        shadows: onArt && !isToday ? const [Shadow(color: Color(0xB3000000), blurRadius: 4)] : null,
      ),
    );
    return Semantics(
      button: true,
      selected: isSelected,
      label: [
        tripLongDay(date),
        if (day?.stay case final s?) placeName(s.stop.name),
        if (day != null && day!.items.isNotEmpty) tripNumber(day!.items.length),
      ].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onHold,
        child: SizedBox(
          height: height,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: size.cellHeight,
              child: Center(
                child: AnimatedScale(
                  scale: isSelected ? 1.03 : 1,
                  duration: const Duration(milliseconds: 160),
                  child: SizedBox(
                    width: box.width,
                    height: box.height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ColoredBox(color: tint ?? (skin.dark ? skin.card : skin.card.withValues(alpha: .62))),
                              if (art != null) ...[
                                art!,
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      stops: [0, .5, 1],
                                      colors: [Color(0x66000000), Color(0x0D000000), Color(0x33000000)],
                                    ),
                                  ),
                                ),
                              ],
                              // A colour the user gave the day shows on a picture, too.
                              if (art != null && mark?.color != null)
                                Align(
                                  alignment: Alignment.bottomCenter,
                                  child: ColoredBox(color: Color(mark!.color!), child: const SizedBox(height: 4, width: double.infinity)),
                                ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(radius),
                              border: Border.all(color: skin.accent, width: 2.4),
                            ),
                          ),
                        Align(
                          alignment: round ? const Alignment(0, -.82) : AlignmentDirectional.topStart,
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: isToday
                                ? Container(
                                    constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                                    alignment: Alignment.center,
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: skin.accent),
                                    child: number,
                                  )
                                : Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: number),
                          ),
                        ),
                        if (flagView)
                          Align(
                            alignment: const Alignment(0, .5),
                            child: TripFlag(flag!, size: math.min(26, box.height * .46)),
                          ),
                        if (sticker != null)
                          Align(
                            alignment: round ? Alignment(flagView ? .7 : 0, .72) : AlignmentDirectional.bottomEnd,
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: Text(sticker,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(fontSize: box.width * (onArt || flagView || round ? .36 : .46), height: 1.1)),
                            ),
                          ),
                        if (!flagView && flag != null)
                          Align(
                            alignment: round ? const Alignment(-.1, .8) : AlignmentDirectional.bottomStart,
                            child: Padding(padding: const EdgeInsets.all(4), child: TripFlag(flag!, size: 15)),
                          )
                        else if (dots.isNotEmpty && (sticker == null || !round && !flagView))
                          Align(
                            alignment: round ? const Alignment(0, .78) : AlignmentDirectional.bottomStart,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final c in dots)
                                    Container(
                                      width: 5.5,
                                      height: 5.5,
                                      margin: const EdgeInsetsDirectional.only(end: 2.5),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: c,
                                        border: onArt ? Border.all(color: Colors.white, width: .8) : null,
                                      ),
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
            ),
          ),
        ),
      ),
    );
  }

  String? get _memoEmoji {
    for (final i in day?.items ?? const <CalItem>[]) {
      if (i.source case final CalendarMemoModel m) {
        final e = m.emoji ?? size.look.tag(m.tag)?.emoji;
        if (e != null && e.isNotEmpty) return e;
      }
    }
    return null;
  }

  /// One dot for each sort of record, three at the most.
  List<Color> _dots(CalSkin skin) {
    final all = <Color>[];
    for (final i in day?.items ?? const <CalItem>[]) {
      final c = switch (i.kind) {
        CalKind.trip => null,
        CalKind.memo => memoColor(i.source as CalendarMemoModel, size.look),
        CalKind.flight || CalKind.airport => const Color(0xFF2F9BE8),
        CalKind.landmark || CalKind.unesco => const Color(0xFFF2A93B),
        CalKind.plan => const Color(0xFF35B388),
      };
      if (c != null && !all.contains(c)) all.add(c);
    }
    return all.take(3).toList();
  }
}

/// "S M T W T F S" over the grid.
class WeekdayRow extends StatelessWidget {
  const WeekdayRow(this.look, {super.key});
  final CalendarLook look;

  @override
  Widget build(BuildContext context) {
    final skin = look.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Row(
        children: [
          if (look.weekNumbers) const SizedBox(width: 22),
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Builder(builder: (_) {
                // January 1, 2024 was a Monday.
                final day = DateTime(2024, 1, (look.firstWeekday - 1 + i) % 7 + 1);
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tripWeekday(day),
                      maxLines: 1,
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                      style: TripText.label.copyWith(
                        fontWeight: FontWeight.w600,
                        color: day.weekday == DateTime.sunday ? skin.accent : skin.muted,
                      )),
                );
              }),
            ),
        ],
      ),
    );
  }
}
