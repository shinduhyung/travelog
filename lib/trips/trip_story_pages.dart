import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_sight_sheet.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_timeline.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart' show landmarkImageUrlCandidates;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One page of a trip that plays: a city, or one day in it.
class TripPage {
  const TripPage({required this.stop, required this.pictures, required this.number, this.label, this.date, this.note = '', this.sights = const []});

  final TripStop stop;

  /// Best first.
  final List<ImageProvider> pictures;

  /// Which stop of the trip it is.
  final int number;

  /// "Day 2", or "Day 2–4" for the whole stay; null without dates.
  final String? label;

  /// The day it is about; null for the whole stay.
  final DateTime? date;
  final String note;
  final List<String> sights;
}

/// Whether every day gets a page of its own, on this phone.
abstract final class TripStoryDays {
  static const _key = 'trip_story_by_day';

  static Future<bool> load() async => (await SharedPreferences.getInstance()).getBool(_key) ?? false;
  static Future<void> save(bool byDay) async => (await SharedPreferences.getInstance()).setBool(_key, byDay);
}

/// "Day 2", or "Day 2–4".
String? tripDayLabel(DateTime? start, DateTime? from, [DateTime? to]) {
  if (start == null || from == null) return null;
  final a = daysBetween(start, from) + 1, b = to == null ? a : daysBetween(start, to) + 1;
  if (a < 1) return null;
  return tr('Day {0}').replaceAll('{0}', b > a ? '${tripNumber(a)}–${tripNumber(b)}' : tripNumber(a));
}

extension TripPages on BuildContext {
  List<TripPage> tripPages(TripLogEntry entry, TripFacts facts, {required bool byDay}) {
    final stays = tripTimeline(entry).stays;
    return [
      for (final (i, s) in facts.stops.indexed)
        ..._pagesOf(entry, facts, s, i + 1, i < stays.length ? stays[i].days : const [], byDay),
    ];
  }

  List<TripPage> _pagesOf(TripLogEntry entry, TripFacts facts, TripStop s, int number, List<TripStayDay> days, bool byDay) {
    final note = entry.stops[s.name] ?? const TripStopNote();
    final cover = TripArt.chosen(note);
    final photos = [for (final p in note.photos.take(byDay ? days.length + 4 : 4)) ?TripArt.photo(p)];
    final city = [...TripArt.stop(s), ...TripArt.sights(s)];
    // Without the days themselves, the dates of the stay.
    final whole = days.isEmpty
        ? tripDayLabel(facts.start, s.arrival, s.departure)
        : tripDayLabel(facts.start, days.first.date, days.last.date);
    TripPage more(ImageProvider p) => TripPage(stop: s, number: number, label: whole, pictures: [p]);

    if (!byDay || days.isEmpty) {
      return [
        TripPage(stop: s, number: number, label: whole, note: note.note, pictures: [?cover, ?photos.firstOrNull, ...city]),
        for (final p in photos.skip(cover == null ? 1 : 0)) more(p),
      ];
    }
    final pages = <TripPage>[];
    for (final (i, d) in days.indexed) {
      final seen = [...d.sights, for (final o in d.outings) ...o.sights];
      final own = [
        for (final p in [
          ...?d.note?.photos,
          for (final t in seen) ...t.log.photos,
          for (final o in d.outings) ...o.log.photos,
        ].take(5))
          ?TripArt.photo(p),
      ];
      // The city's own photos go to the days that have none.
      final first = own.firstOrNull ?? (i == 0 ? cover : null) ?? (photos.isEmpty ? null : photos.removeAt(0));
      final label = tripDayLabel(facts.start, d.date);
      pages.add(TripPage(
        stop: s,
        number: number,
        label: label,
        date: d.date,
        note: d.note?.note.isNotEmpty ?? false ? d.note!.note : i == 0 ? note.note : '',
        sights: [
          for (final t in seen) tr(tripSight(t.log, facts.flags)?.name ?? plainSight(t.log.name)),
        ],
        pictures: [
          ?first,
          for (final o in d.outings) ?TripArt.painting(o.log.city, iso: o.log.iso?.toUpperCase()),
          for (final t in seen.take(3))
            if (tripSight(t.log, facts.flags) case final l?)
              for (final u in landmarkImageUrlCandidates(l)) TripArt.network(u),
          ...city,
        ],
      ));
      for (final p in own.skip(1)) {
        pages.add(TripPage(stop: s, number: number, label: label, date: d.date, pictures: [p]));
      }
    }
    return [...pages, for (final p in photos) more(p)];
  }
}

/// How the days play, and the picture of each.
Future<void> showTripStoryDays(BuildContext context, String entryId, {required bool byDay, required ValueChanged<bool> onChanged}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _StoryDays(entryId, byDay, onChanged),
    );

class _StoryDays extends StatefulWidget {
  const _StoryDays(this.entryId, this.byDay, this.onChanged);

  final String entryId;
  final bool byDay;
  final ValueChanged<bool> onChanged;

  @override
  State<_StoryDays> createState() => _StoryDaysState();
}

class _StoryDaysState extends State<_StoryDays> {
  late bool _byDay = widget.byDay;

  void _choose(bool byDay) {
    setState(() => _byDay = byDay);
    TripStoryDays.save(byDay);
    widget.onChanged(byDay);
  }

  @override
  Widget build(BuildContext context) {
    final entry = context.watch<TripLogProvider>().entryById(widget.entryId);
    if (entry == null) return const SizedBox.shrink();
    final facts = context.tripFacts(entry);
    final seen = <DateTime>{};
    final days = [for (final p in context.tripPages(entry, facts, byDay: true)) if (p.date case final d? when seen.add(d)) p];
    // An example out of this trip, from a stay of a few days.
    final whole = [for (final p in context.tripPages(entry, facts, byDay: false)) ?p.label];
    final range = whole.where((l) => l.contains('–')).firstOrNull;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .82),
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          const TripHandle(),
          Text(tr('Days and photos'), style: TripText.display.copyWith(fontSize: 26)),
          const SizedBox(height: 16),
          _option(false, 'One page for each city', range),
          const SizedBox(height: 10),
          _option(true, 'One page for each day', days.isEmpty ? tr('Dates not set') : days.take(3).map((p) => p.label).nonNulls.join(', ')),
          if (_byDay && days.isNotEmpty) ...[
            const SizedBox(height: 26),
            Text(tr('Photo of each day'), style: TripText.section),
            const SizedBox(height: 6),
            for (final p in days) _day(p),
          ],
        ],
      ),
    );
  }

  Widget _option(bool byDay, String title, String? example) {
    final on = _byDay == byDay;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? Colors.white : tripPaper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: on ? tripInk : tripPaper, width: 1.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _choose(byDay),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(title), style: TripText.title.copyWith(fontSize: 17)),
                      if (example != null) ...[const SizedBox(height: 2), Text(example, style: TripText.meta)],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, color: on ? tripInk : const Color(0xFFA9B3C0)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _day(TripPage p) => InkWell(
    onTap: () => showTripDayNoteSheet(context, widget.entryId, p.date!),
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ArtImage(p.pictures, square: true, width: 60, height: 60, decode: 200, flag: p.stop.iso),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.label ?? tripDay(p.date!), style: TripText.title.copyWith(fontSize: 16)),
                const SizedBox(height: 2),
                Text('${placeName(p.stop.name)}  ·  ${tripDay(p.date!)}', style: TripText.meta),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.add_a_photo_outlined, color: tripInk, size: 21),
          const SizedBox(width: 6),
        ],
      ),
    ),
  );
}
