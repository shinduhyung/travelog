import 'package:flutter/material.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_editor.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/calendar/calendar_month.dart';
import 'package:jidoapp/calendar/calendar_sheets.dart';
import 'package:jidoapp/flight_plus/airport_page.dart';
import 'package:jidoapp/flight_plus/flight_detail.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/models/itinerary_entry_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/calendar_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/ai_itinerary_view.dart';
import 'package:jidoapp/screens/country_detail_screen.dart';
import 'package:jidoapp/screens/trip_log_detail_screen.dart';
import 'package:jidoapp/services/screen_tracking.dart';
import 'package:jidoapp/trips/trip_add_gate.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_offers_view.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_suggestions.dart';
import 'package:jidoapp/widgets/city_detail_modal.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/unesco_dossier_sheet.dart';
import 'package:provider/provider.dart';

/// "Today", "Tomorrow", "in 12 days", "3 years ago".
String calWhen(DateTime day, DateTime today) {
  final n = daysBetween(today, day);
  if (n == 0) return tr('Today');
  if (n == 1) return tr('Tomorrow');
  if (n == -1) return tr('Yesterday');
  if (n > 0) return tr('in {0} days').replaceAll('{0}', tripNumber(n));
  final years = today.year - day.year - (DateTime(today.year, day.month, day.day).isAfter(today) ? 1 : 0);
  if (years > 0) return tripCount(years, '1 year ago', '{0} years ago');
  return tr('{0} days ago').replaceAll('{0}', tripNumber(-n));
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

void editMemo(BuildContext context, {CalendarMemoModel? memo, DateTime? day, String? tag}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => AnalyticsScreen(
        name: 'calendar_memo_edit',
        child: CalendarEditor(memo: memo, day: day ?? DateTime.now(), tag: tag),
      ),
    ));

/// Opens the record behind [item].
void openItem(BuildContext context, CalItem item) {
  switch (item.source) {
    case final FlightLog f:
      _push(context, FlightDetailScreen(log: f));
    case final AirportVisitEntry _:
      _push(context, LogTopicScreen(topic: LogTopic.airport, name: item.title));
    case final Landmark l:
      showLandmarkDetailSheet(context, l, tripAccent);
    case final UnescoSite s:
      showUnescoDossier(context, s);
    case final CalendarMemoModel m:
      editMemo(context, memo: m);
    case final ItineraryEntry e:
      _push(context, AiItineraryView(title: e.title, entryId: '${e.id}', sourceType: ItinerarySourceType.itinerary, initialDate: e.date));
    case final TripLogEntry e:
      _push(
        context,
        item.kind == CalKind.plan
            ? AiItineraryView(title: e.title, entryId: e.id, sourceType: ItinerarySourceType.tripLog)
            : TripLogDetailScreen(entryId: e.id),
      );
    case final VisitSpan v:
      openPlace(context, v.city, v.iso);
  }
}

void openPlace(BuildContext context, String? city, String? iso) {
  final found = city == null ? null : context.read<CityProvider>().getCityDetail(city);
  if (found != null) return showExternalCityDetailsModal(context, found);
  final country = context.tripPlaces.country(iso);
  if (country != null) _push(context, CountryDetailScreen(country: country));
}

/// Trip logs being made; a second tap must not make a second one.
final _making = <String>{};

/// Turns a trip found in the visits into a trip log and opens it.
Future<void> makeTripLog(BuildContext context, CalTrip trip) async {
  if (trip.found == null || !_making.add(trip.id)) return;
  final navigator = Navigator.of(context);
  final logs = context.read<TripLogProvider>();
  final entry = tripFromVisits(
    trip.found!,
    title: calTripName(context, trip),
    places: context.tripPlaces,
    flights: context.read<AirlineProvider>().allFlightLogs,
  );
  try {
    if (!await mayAddTrips(context)) return;
    await logs.addEntries([entry]);
  } finally {
    _making.remove(trip.id);
  }
  if (navigator.mounted) navigator.push(MaterialPageRoute<void>(builder: (_) => TripLogDetailScreen(entryId: entry.id)));
}

void openTrip(BuildContext context, CalTrip t) {
  if (t.entry != null) {
    _push(context, TripLogDetailScreen(entryId: t.entry!.id));
  } else if (t.plan case final e?) {
    _push(context, AiItineraryView(title: e.title, entryId: '${e.id}', sourceType: ItinerarySourceType.itinerary, initialDate: e.date));
  } else if (t.memo case final m?) {
    editMemo(context, memo: m);
  } else if (t.stops.isNotEmpty) {
    openPlace(context, t.stops.first.name, t.stops.first.iso);
  } else {
    openPlace(context, null, t.flags.firstOrNull);
  }
}

/// Everything about the chosen day.
class DayPanel extends StatelessWidget {
  const DayPanel({
    super.key,
    required this.book,
    required this.date,
    required this.look,
    required this.marks,
    required this.today,
    required this.onAdd,
    required this.onDecorate,
    required this.onDay,
  });

  final CalendarBook book;
  final DateTime date, today;
  final CalendarLook look;
  final Map<String, CalMark> marks;
  final VoidCallback onAdd, onDecorate;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final skin = look.colors;
    final day = book.day(date);
    final mark = marks[dayText(date)];
    final trips = day?.trips ?? const <CalTrip>[];
    final items = [
      for (final i in day?.items ?? const <CalItem>[])
        // The trip's own pages are behind its card; its photos and words stay.
        if (i.kind != CalKind.trip || i.note.isNotEmpty || i.photos.isNotEmpty) i,
    ];
    final cover = mark?.cover == null ? null : TripArt.photo(mark!.cover!);
    final memories = look.memories ? book.onThisDay(date) : const <CalDay>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (mark?.sticker case final s?)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 10),
                  child: Text(s, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 34, height: 1.15)),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(calWhen(date, today), style: TripText.meta.copyWith(color: skin.accent, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 1),
                    Text(tripLongDay(date), style: TripText.section.copyWith(color: skin.ink)),
                  ],
                ),
              ),
              _round(Icons.auto_awesome_rounded, tr('Decorate this day'), onDecorate, skin),
            ],
          ),
          const SizedBox(height: 14),
          if (cover != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(aspectRatio: 1.7, child: ArtImage([cover], decode: 1080)),
              ),
            ),
          for (final t in trips.where((t) => t.memo == null)) ...[
            Padding(padding: const EdgeInsets.only(bottom: 10), child: _TripCard(t, day!, look, marks)),
            CalendarOffers(trip: t, day: day, skin: skin, today: today),
          ],
          for (final i in items)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: CalItemCard(i, look)),
          if (trips.isEmpty && items.isEmpty) _empty(context, skin),
          if (book.ticked[dayId(date)] case final n?)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => trustDay(context.read<CalendarProvider>(), date),
                style: TextButton.styleFrom(foregroundColor: skin.muted),
                icon: const Icon(Icons.visibility_outlined, size: 19),
                label: Text(tripCount(n, 'Show 1 place ticked off this day', 'Show {0} places ticked off this day')),
              ),
            ),
          if (memories.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(tr('On this day'), style: TripText.title.copyWith(color: skin.ink)),
            const SizedBox(height: 10),
            SizedBox(
              height: 150,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: memories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => _Memory(memories[i], marks, look, today, () => onDay(memories[i].date)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _round(IconData icon, String tip, VoidCallback onTap, CalSkin skin) => IconButton(
    onPressed: onTap,
    tooltip: tip,
    style: IconButton.styleFrom(backgroundColor: skin.card, foregroundColor: skin.ink, fixedSize: const Size.square(44)),
    icon: Icon(icon, size: 21),
  );

  Widget _empty(BuildContext context, CalSkin skin) => Material(
    color: skin.card,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onAdd,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(Icons.add_circle_outline_rounded, color: skin.muted, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Nothing on this day yet'), style: TripText.button.copyWith(color: skin.ink)),
                  const SizedBox(height: 2),
                  Text(tr('Add a note, a place you visited or a flight'), style: TripText.meta.copyWith(color: skin.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The trip of the day with the place the traveller was in.
class _TripCard extends StatelessWidget {
  const _TripCard(this.trip, this.day, this.look, this.marks);
  final CalTrip trip;
  final CalDay day;
  final CalendarLook look;
  final Map<String, CalMark> marks;

  @override
  Widget build(BuildContext context) {
    final skin = look.colors;
    final color = calTripColor(trip, look, marks);
    final stay = identical(day.stay?.trip, trip) ? day.stay : null;
    final n = daysBetween(trip.start, day.date) + 1;
    final name = calTripName(context, trip);
    final count = tr('Day {0} of {1}').replaceAll('{0}', tripNumber(n)).replaceAll('{1}', tripNumber(trip.days));
    final country = context.tripPlaces.country(stay?.stop.iso ?? trip.flags.firstOrNull);
    return Material(
      color: skin.card,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openTrip(context, trip),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stay != null)
              SizedBox(
                height: 148,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ArtImage(
                      TripArt.stop(stay.stop, note: trip.entry?.stops[stay.stop.name]),
                      decode: 900,
                      fallback: ColoredBox(color: color.withValues(alpha: .5)),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [.25, 1],
                          colors: [Color(0x00000000), Color(0xB3000000)],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: 16,
                      end: 16,
                      bottom: 12,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              placeName(stay.stop.name),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TripText.section.copyWith(color: Colors.white, fontSize: 25),
                            ),
                          ),
                          if (country != null) ...[
                            const SizedBox(width: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 130),
                              child: Text(tr(country.name),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TripText.meta.copyWith(color: Colors.white)),
                            ),
                            const SizedBox(width: 6),
                            TripFlag(country.isoA2, size: 20),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Container(width: 5, height: 36, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.button.copyWith(color: skin.ink)),
                        const SizedBox(height: 2),
                        Text(
                          [if (trip.days > 1) count, tripDates(trip.start, trip.end)].join(' · '),
                          style: TripText.meta.copyWith(color: skin.muted),
                        ),
                      ],
                    ),
                  ),
                  if (trip.found == null) Icon(Icons.chevron_right_rounded, color: skin.muted),
                ],
              ),
            ),
            if (trip.found != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: FilledButton.icon(
                  onPressed: () => makeTripLog(context, trip),
                  style: tripPrimary(height: 46).copyWith(
                    backgroundColor: WidgetStatePropertyAll(skin.accent),
                    foregroundColor: WidgetStatePropertyAll(skin.onAccent),
                  ),
                  icon: const Icon(Icons.auto_stories_rounded, size: 19),
                  label: TripLabel(tr('Make a trip log from your visits')),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One record: a boarding pass for a flight, a picture for a place, a page
/// for a note.
class CalItemCard extends StatelessWidget {
  const CalItemCard(this.item, this.look, {super.key});
  final CalItem item;
  final CalendarLook look;

  CalSkin get skin => look.colors;

  @override
  Widget build(BuildContext context) => Material(
    color: skin.card,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => openItem(context, item),
      child: switch (item.source) {
        final FlightLog f => _flight(f),
        final CalendarMemoModel m => _memo(m),
        _ => _record(context),
      },
    ),
  );

  Widget _photos() => item.photos.isEmpty
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(top: 10), child: TripMosaic(photos: item.photos, radius: 14));

  Widget _flight(FlightLog f) {
    final off = clock(f.scheduledDepartureTime), on = clock(f.scheduledArrivalTime);
    Widget end(String? code, String? time, CrossAxisAlignment side) => Column(
      crossAxisAlignment: side,
      children: [
        Text(code ?? '–', style: TripText.display.copyWith(color: skin.ink, fontSize: 27)),
        if (time != null) Text(time, style: TripText.meta.copyWith(color: skin.muted)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.flight_takeoff_rounded, size: 17, color: Color(0xFF2F9BE8)),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  [if (f.flightNumber != 'Unknown') f.flightNumber, if (item.subtitle.isNotEmpty) item.subtitle].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TripText.meta.copyWith(color: skin.muted),
                ),
              ),
              if (f.isCanceled) Text(tr('Canceled'), style: TripText.meta.copyWith(color: skin.accent)),
            ],
          ),
          const SizedBox(height: 8),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: Row(
            children: [
              end(f.departureIata, off, CrossAxisAlignment.start),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: skin.line, thickness: 2)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: RotatedBox(quarterTurns: 1, child: Icon(Icons.flight_rounded, size: 21, color: skin.accent)),
                      ),
                      Expanded(child: Divider(color: skin.line, thickness: 2)),
                    ],
                  ),
                ),
              ),
              end(f.arrivalIata, on, CrossAxisAlignment.end),
            ],
          ),
          ),
          if (item.note.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(item.note, style: TripText.body.copyWith(color: skin.ink))),
          _photos(),
        ],
      ),
    );
  }

  Widget _memo(CalendarMemoModel m) {
    final color = memoColor(m, look);
    final tag = look.tag(m.tag);
    final emoji = m.emoji ?? tag?.emoji;
    final title = (m.title ?? '').trim();
    final meta = [
      if (m.time != null) m.time!,
      if (tag != null) tr(tag.name),
      if ((m.place ?? '').isNotEmpty) m.place!,
      if (m.yearly) tr('Every year'),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: color, width: 5))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((emoji ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 11),
                    child: Text(emoji!, style: const TextStyle(fontSize: 24, height: 1.1)),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title.isEmpty ? tr('Note') : title, style: TripText.title.copyWith(color: skin.ink, fontSize: 17)),
                      if (meta.isNotEmpty) Text(meta.join(' · '), style: TripText.meta.copyWith(color: skin.muted)),
                    ],
                  ),
                ),
              ],
            ),
            if (item.note.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Text(item.note.trim(), style: TripText.body.copyWith(color: skin.ink)),
              ),
            _photos(),
          ],
        ),
      ),
    );
  }

  Widget _record(BuildContext context) {
    final art = item.source is AirportVisitEntry ? const <ImageProvider>[] : placeArt(item.source, thumb: true);
    final visit = item.source is AirportVisitEntry ? item.source as AirportVisitEntry : null;
    final name = switch (item.kind) {
      CalKind.landmark || CalKind.unesco => item.title,
      CalKind.trip => placeName(item.title),
      _ => item.title,
    };
    final sub = switch (item.kind) {
      CalKind.unesco => tr('World Heritage'),
      CalKind.landmark => item.subtitle.isEmpty ? tr('Landmark') : placeName(item.subtitle),
      CalKind.plan => tr('Plan for the day'),
      CalKind.airport => [
        tr('Airport'),
        if (visit!.isTransfer) tr('Transfer'),
        if (visit.isLoungeUsed) tr('Lounge'),
      ].join(' · '),
      _ => '',
    };
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ArtImage(
                  art,
                  width: art.isEmpty ? 44 : 64,
                  height: art.isEmpty ? 44 : 64,
                  decode: 220,
                  fallback: ColoredBox(
                    color: skin.accent.withValues(alpha: .14),
                    child: SizedBox.square(
                      dimension: art.isEmpty ? 44 : 64,
                      child: Icon(calIcon(item.kind), color: skin.accent, size: 22),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.button.copyWith(color: skin.ink)),
                    if (sub.isNotEmpty) Text(sub, style: TripText.meta.copyWith(color: skin.muted)),
                  ],
                ),
              ),
              if (item.iso != null && item.kind != CalKind.trip)
                Padding(padding: const EdgeInsetsDirectional.only(start: 8, end: 2), child: TripFlag(item.iso!, size: 20)),
            ],
          ),
          if (item.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
              child: Text(item.note, maxLines: 10, overflow: TextOverflow.ellipsis, style: TripText.body.copyWith(color: skin.ink)),
            ),
          _photos(),
        ],
      ),
    );
  }
}

class _Memory extends StatelessWidget {
  const _Memory(this.day, this.marks, this.look, this.today, this.onTap);
  final CalDay day;
  final Map<String, CalMark> marks;
  final CalendarLook look;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final first = day.items.firstOrNull;
    final name = day.stay != null
        ? placeName(day.stay!.stop.name)
        : first == null
        ? ''
        : first.kind == CalKind.flight
        ? [?(first.source as FlightLog).departureIata, ?(first.source as FlightLog).arrivalIata].join(' → ')
        : (first.title.isEmpty ? first.note.split('\n').first : first.title);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            width: 190,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ArtImage(
                  [...ownArt(day, marks[dayText(day.date)]), if (day.stay != null) ...TripArt.pin(day.stay!.stop, day.stay!.note)],
                  decode: 560,
                  fallback: ColoredBox(color: Color.lerp(look.colors.accent, Colors.black, .35)!),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [.3, 1],
                      colors: [Color(0x1A000000), Color(0xBF000000)],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.title.copyWith(color: Colors.white)),
                      Text(
                        tripCount(today.year - day.date.year, '1 year ago', '{0} years ago'),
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
