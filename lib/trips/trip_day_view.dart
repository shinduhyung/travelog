import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_home_sheet.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_legs.dart';
import 'package:jidoapp/trips/trip_lodging_sheet.dart';
import 'package:jidoapp/trips/trip_ride_sheet.dart';
import 'package:jidoapp/trips/trip_sight_sheet.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_timeline.dart';
import 'package:jidoapp/trips/trip_transit.dart';
import 'package:jidoapp/widgets/city_detail_modal.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/utils/trip_places.dart';

const _line = Color(0xFFDFE4EA), _chevron = Color(0xFF8A95A5);

/// The trip in one flow: home, the ride, a city with its days, the next ride,
/// and home again.
class TripDayView extends StatefulWidget {
  const TripDayView({
    super.key,
    required this.entry,
    required this.facts,
    required this.onStopNote,
    required this.onPlan,
    this.selected,
    this.selectedStopIndex,
    this.onOpen,
    this.onOpenStop,
  });

  final TripLogEntry entry;
  final TripFacts facts;

  /// The stop that is chosen on the map.
  final TripStop? selected;
  final int? selectedStopIndex;
  final ValueChanged<TripStop> onStopNote;

  /// Opens the cities and nights of the trip.
  final VoidCallback onPlan;

  /// A city was opened.
  final ValueChanged<TripStop>? onOpen;
  final ValueChanged<int>? onOpenStop;

  @override
  State<TripDayView> createState() => TripDayViewState();
}

class TripDayViewState extends State<TripDayView> {
  final _opened = <String, bool>{};
  final _keys = <int, GlobalKey>{};
  String? _first;

  String get _id => widget.entry.id;

  /// By name and not by date, so a city stays open when its dates change.
  static List<String> _names(List<TripStop> stops) {
    final seen = <String, int>{};
    return [for (final s in stops) '${s.name} ${seen.update(s.name, (n) => n + 1, ifAbsent: () => 1)}'];
  }

  /// Opens the [index]th stop and brings it into view.
  void show(int index) {
    if (index >= widget.facts.stops.length) return;
    setState(() => _opened[_names(widget.facts.stops)[index]] = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final there = _keys[index]?.currentContext;
      if (there != null && there.mounted) {
        Scrollable.ensureVisible(there, alignment: .04, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      }
    });
  }

  void _ride({TripLeg? leg, String? from, String? to, DateTime? date}) => leg == null
      ? showTripRideSheet(context, _id, from: from, to: to, date: date)
      : showTripRideSheet(context, _id, kind: leg.itemKind, index: leg.index);

  void _home() => showTripHomeSheet(context, _id);

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry, stops = widget.facts.stops;
    final line = context.tripTimeline(entry);
    final stays = line.stays;
    final home = line.home, start = home?.from, end = home?.to;
    final ideas = context.tripTransitIdeas(entry, widget.facts);
    final trip = _Trip(entry, widget.facts, _ride);

    final names = _names([for (final s in stays) s.stop]);
    if (stays.isNotEmpty) {
      bool full(TripStay s) => s.sights.isNotEmpty || s.outings.isNotEmpty || s.days.any((d) => !d.isEmpty);
      if (!names.contains(_first)) _first = names[stays.indexWhere(full).clamp(0, stays.length)];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (start != null)
          _HomeRow(start, 'Start', onTap: _home)
        else if (stays.isNotEmpty && stays.first.arrivedBy.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _Chip('Ride', onTap: () => _ride(to: stays.first.stop.name, date: stays.first.stop.arrival)),
            ),
          ),
        for (final (i, s) in stays.indexed) ...[
          ..._way(s.way),
          if (s.arrivedBy.isEmpty && (i > 0 || start != null))
            _Gap(
              km: i == 0 ? null : kmBetween(s.via.lastOrNull ?? stays[i - 1].stop, s.stop),
              onAdd: () => _ride(from: s.via.lastOrNull?.name ?? (i == 0 ? start!.city : stays[i - 1].stop.name), to: s.stop.name, date: s.stop.arrival),
            ),
          _StayCard(
            key: _keys.putIfAbsent(i, GlobalKey.new),
            trip: trip,
            stay: s,
            open: _opened[names[i]] ?? names[i] == _first,
            selected: widget.selectedStopIndex != null
                ? widget.selectedStopIndex == i
                : _same(widget.selected, s.stop),
            onOpen: (open) {
              setState(() => _opened[names[i]] = open);
              if (open) {
                widget.onOpenStop?.call(i);
                widget.onOpen?.call(s.stop);
              }
            },
            onNote: () => widget.onStopNote(s.stop),
            onPlan: widget.onPlan,
            onTransit: ideas.any((t) => _same(t, s.stop)) ? (t) => context.saveTransit(_id, s.stop, t) : null,
          ),
        ],
        // Countries alone have no days.
        if (stays.isEmpty)
          for (final (i, s) in stops.indexed)
            _StayCard(
              key: _keys.putIfAbsent(i, GlobalKey.new),
              trip: trip,
              stay: TripStay(s, const []),
              country: true,
              open: false,
              selected: widget.selectedStopIndex != null
                  ? widget.selectedStopIndex == i
                  : _same(widget.selected, s),
              onOpen: (_) {},
              onNote: () => widget.onStopNote(s),
              onPlan: widget.onPlan,
            ),
        ..._way(line.leavingWay),
        if (stays.isNotEmpty && line.leaving.isEmpty)
          if (end != null)
            _Gap(onAdd: () => _ride(from: line.leavingVia.lastOrNull?.name ?? stays.last.stop.name, to: end.city, date: stays.last.stop.departure))
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: _Chip('Ride', onTap: () => _ride(from: stays.last.stop.name, date: stays.last.stop.departure)),
              ),
            ),
        if (end != null) _HomeRow(end, 'End', onTap: _home),
        ..._rest(line, trip),
      ],
    );
  }

  List<Widget> _way(List<Object> way) => [
    for (final step in way)
      if (step is TripLeg)
        _LegRow(step, onTap: () => _ride(leg: step))
      else if (step is TripStop)
        _ViaRow(step, onTap: () => showTransitSheet(context, _id, step)),
  ];

  static bool _same(TripStop? a, TripStop b) => a != null && a.name == b.name && a.arrival == b.arrival;

  /// What has no place in the flow yet. Nothing that was written may vanish.
  List<Widget> _rest(TripTimeline line, _Trip trip) {
    final summary = widget.entry.summary ?? AiSummary();
    final days = {for (final s in line.stays) for (final d in s.days) tripDayKey(d.date)};
    final notes = [for (final n in summary.dayNotes) if (!n.isEmpty && !days.contains(n.date)) n];
    final whole = {for (final l in tripLegs(summary)) (l.itemKind, l.index)};
    final halves = [
      for (final kind in const [TripItemKind.flight, TripItemKind.train, TripItemKind.bus, TripItemKind.ferry, TripItemKind.car])
        for (final (i, item) in tripItems(summary, kind).indexed)
          if (!whole.contains((kind, i))) (i, item),
    ];
    if (line.looseSights.isEmpty && line.looseOutings.isEmpty && line.looseLegs.isEmpty && notes.isEmpty && halves.isEmpty) {
      return const [];
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 30, 20, 10),
        child: Text(tr('Not on a day yet'), style: TripText.section),
      ),
      for (final leg in line.looseLegs) _LegRow(leg, onTap: () => _ride(leg: leg)),
      for (final (i, item) in halves)
        _RideRow(
          icon: item.kind.icon,
          title: item['origin'] == null && item['destination'] == null
              ? tr(item.kind.single)
              : '${placeName(item['origin'] ?? '?')} → ${placeName(item['destination'] ?? '?')}',
          details: [?item['airlineName'], ?item['flightNumber'], ?item['trainCompany'], ?item['trainNumber'], ?item['busCompany'], ?item['ferryName'], ?item['carType']],
          date: item.date,
          onTap: () => showTripRideSheet(context, _id, kind: item.kind, index: i),
        ),
      for (final o in line.looseOutings)
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: _OutingCard(trip: trip, outing: o)),
      for (final s in line.looseSights)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _SightRow(trip: trip, sight: s, spot: (date: DateTime.tryParse(s.log.visitDate ?? ''), city: s.log.city), loose: true),
        ),
      for (final n in notes)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (DateTime.tryParse(n.date) case final day?) ...[
                Padding(padding: const EdgeInsets.only(top: 10), child: Text(tripDay(day), style: TripText.title.copyWith(fontSize: 16))),
                _DayNote(trip: trip, day: day, note: n),
              ] else
                Text(n.note, style: TripText.body),
            ],
          ),
        ),
    ];
  }
}

/// What every part of the flow needs.
class _Trip {
  const _Trip(this.entry, this.facts, this.ride);

  final TripLogEntry entry;
  final TripFacts facts;
  final void Function({TripLeg? leg, String? from, String? to, DateTime? date}) ride;

  Future<void> addSight(BuildContext context, TripStop at, DateTime? day) async {
    final logs = context.read<TripLogProvider>();
    final name = await pickTripSight(context, stop: at, has: {for (final l in entry.summary?.landmarks ?? const <AiLandmarkLog>[]) l.name});
    if (name == null) return;
    await editTrip(logs, entry.id, (s) => s.withSights([
      ...s.landmarks,
      AiLandmarkLog(name: name, city: at.name, visitDate: day == null ? null : tripDayKey(day)),
    ]));
  }

  Future<void> addOuting(BuildContext context, TripStop base, DateTime? day) async {
    final logs = context.read<TripLogProvider>();
    final city = await pickTripOuting(context, base);
    if (city == null) return;
    final iso = city.countryIsoA2.toUpperCase();
    await editTrip(logs, entry.id, newLand: iso, (s) => s.withDayTrips([
      ...s.dayTrips,
      DayTripLog(city: city.name, iso: iso, date: day == null ? null : tripDayKey(day), base: base.name),
    ]));
  }
}

/// A city of the trip. Its name opens the page of the city, the bar below it
/// opens the days.
class _StayCard extends StatelessWidget {
  const _StayCard({
    super.key,
    required this.trip,
    required this.stay,
    required this.open,
    required this.selected,
    required this.onOpen,
    required this.onNote,
    required this.onPlan,
    this.country = false,
    this.onTransit,
  });

  final _Trip trip;
  final TripStay stay;

  /// Asks whether the city was only on the way; null when that is clear.
  final ValueChanged<bool>? onTransit;
  final bool open, selected, country;
  final ValueChanged<bool> onOpen;
  final VoidCallback onNote, onPlan;

  @override
  Widget build(BuildContext context) {
    final stop = stay.stop;
    final note = trip.entry.stops[stop.name] ?? const TripStopNote();
    final found = country ? null : context.tripPlaces.city(stop.name, stop.iso);
    // The page of a city; a place such as Petra has none.
    final city = found is TripPlace ? null : found;
    final nights = stop.nights;
    final when = [
      if (stop.arrival != null) tripSpan(stop.arrival!, stop.departure),
      if (nights != null && nights > 0) tripCount(nights, '1 night', '{0} nights'),
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
      child: Material(
        color: tripPaper,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: city != null ? () => showCityDetailModal(context, city) : country ? onNote : () => onOpen(!open),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 12),
                      child: Row(
                        children: [
                          TripThumb(stop: stop, note: note, size: 60, selected: selected),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(children: [
                                    TextSpan(text: placeName(stop.name)),
                                    if (city != null)
                                      const WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: Padding(
                                          padding: EdgeInsetsDirectional.only(start: 6),
                                          child: Icon(Icons.info_outline_rounded, size: 17, color: _chevron),
                                        ),
                                      ),
                                  ]),
                                  style: TripText.title.copyWith(fontSize: 19),
                                ),
                                if (when.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(when, style: TripText.meta),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 10),
                  child: IconButton(
                    onPressed: onNote,
                    tooltip: tr('Add photos or a note'),
                    style: IconButton.styleFrom(backgroundColor: Colors.white, fixedSize: const Size.square(44)),
                    icon: Icon(note.isEmpty ? Icons.add_a_photo_outlined : Icons.edit_outlined, color: tripInk, size: 19),
                  ),
                ),
              ],
            ),
            if (onTransit case final answer?)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 10, 10),
                child: Row(
                  children: [
                    const Icon(transitIcon, size: 20, color: tripAccent),
                    const SizedBox(width: 8),
                    Expanded(child: Text(tr('Just transit?'), style: TripText.title.copyWith(fontSize: 14.5))),
                    const SizedBox(width: 8),
                    _Answer('No', onTap: () => answer(false)),
                    const SizedBox(width: 6),
                    _Answer('Yes', strong: true, onTap: () => answer(true)),
                  ],
                ),
              ),
            _Written(note.note, note.photos, padding: const EdgeInsets.fromLTRB(14, 0, 14, 14)),
            // Without a night there is nowhere to have slept.
            if (!country && (nights != 0 || note.lodgings.isNotEmpty))
              TripLodgingRows(entryId: trip.entry.id, stop: stop, lodgings: note.lodgings),
            if (!country) ...[
              Semantics(
                button: true,
                expanded: open,
                child: InkWell(
                  onTap: () => onOpen(!open),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: _line))),
                    child: Row(
                      children: [
                        Expanded(child: Text(_inside(), style: TripText.meta.copyWith(color: tripInk, fontWeight: FontWeight.w600))),
                        const SizedBox(width: 8),
                        _Arrow(open),
                      ],
                    ),
                  ),
                ),
              ),
              if (open) ..._days(context),
            ],
          ],
        ),
      ),
    );
  }

  String _inside() {
    final outings = [...stay.outings, for (final d in stay.days) ...d.outings];
    final sights = stay.sights.length +
        stay.days.fold<int>(0, (n, d) => n + d.sights.length) +
        outings.fold<int>(0, (n, o) => n + o.sights.length);
    final all = [
      if (stay.days.isNotEmpty) tripCount(stay.days.length, '1 day', '{0} days'),
      if (sights > 0) tripCount(sights, '1 landmark', '{0} landmarks'),
      if (outings.isNotEmpty) tripCount(outings.length, '1 day trip', '{0} day trips'),
    ];
    return all.isEmpty ? tr('What did you do here?') : all.join('  ·  ');
  }

  List<Widget> _days(BuildContext context) {
    final stop = stay.stop;
    final none = stay.days.every((d) => d.isEmpty);
    return [
      for (final (i, d) in stay.days.indexed)
        _DaySection(key: ValueKey(d.date), trip: trip, stop: stop, day: d, startOpen: none && i == 0),
      if (stay.days.isEmpty || stay.sights.isNotEmpty || stay.outings.isNotEmpty)
        _Block(children: [
          if (stay.days.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Text(tr('No date'), style: TripText.title.copyWith(fontSize: 16)),
            ),
          for (final s in stay.sights)
            _SightRow(
              trip: trip,
              sight: s,
              spot: (date: DateTime.tryParse(s.log.visitDate ?? ''), city: stop.name),
              loose: true,
            ),
          for (final o in stay.outings) _OutingCard(trip: trip, outing: o, base: stop),
          if (stay.days.isEmpty)
            _Chips([
              _Chip('Landmark', onTap: () => trip.addSight(context, stop, null)),
              _Chip('Day trip', onTap: () => trip.addOuting(context, stop, null)),
              _Chip('Set dates', icon: Icons.calendar_today_outlined, onTap: onPlan),
            ]),
        ]),
    ];
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 14),
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: const BoxDecoration(border: Border(top: BorderSide(color: _line))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

/// One day: its rides, sights, day trips and note.
class _DaySection extends StatefulWidget {
  const _DaySection({super.key, required this.trip, required this.stop, required this.day, required this.startOpen});

  final _Trip trip;
  final TripStop stop;
  final TripStayDay day;
  final bool startOpen;

  @override
  State<_DaySection> createState() => _DaySectionState();
}

class _DaySectionState extends State<_DaySection> {
  bool? _chosen;

  @override
  Widget build(BuildContext context) {
    final day = widget.day, trip = widget.trip, stop = widget.stop;
    final open = _chosen ?? (!day.isEmpty || widget.startOpen);
    final about = [
      if (day.sights.isNotEmpty) tripCount(day.sights.length, '1 landmark', '{0} landmarks'),
      for (final o in day.outings) tr('Day trip to {0}').replaceAll('{0}', placeName(o.log.city)),
      if (day.isEmpty && !open) tr('Add'),
    ].join(', ');
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: _line))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              onTap: () => setState(() => _chosen = !open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text.rich(TextSpan(
                          text: tripDay(day.date),
                          style: TripText.title.copyWith(fontSize: 16),
                          children: [
                            if (about.isNotEmpty) TextSpan(text: '   $about', style: TripText.meta.copyWith(letterSpacing: 0)),
                          ],
                        )),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Arrow(open),
                  ],
                ),
              ),
            ),
          ),
          if (open) ...[
            for (final l in day.legs) _LegRow(l, inside: true, onTap: () => trip.ride(leg: l)),
            for (final s in day.sights) _SightRow(trip: trip, sight: s, spot: (date: day.date, city: stop.name)),
            for (final o in day.outings) _OutingCard(trip: trip, outing: o, base: stop, day: day.date),
            if (day.note case final n?) _DayNote(trip: trip, day: day.date, note: n),
            _Chips([
              _Chip('Landmark', onTap: () => trip.addSight(context, stop, day.date)),
              _Chip('Day trip', onTap: () => trip.addOuting(context, stop, day.date)),
              if (day.note == null) _Chip('Note', onTap: () => showTripDayNoteSheet(context, trip.entry.id, day.date)),
              _Chip('Ride', onTap: () => trip.ride(from: stop.name, date: day.date)),
            ]),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// A day out, with the ride there, what was seen, and the ride back.
class _OutingCard extends StatelessWidget {
  const _OutingCard({required this.trip, required this.outing, this.base, this.day});

  final _Trip trip;
  final TripOuting outing;
  final TripStop? base;
  final DateTime? day;

  @override
  Widget build(BuildContext context) {
    final log = outing.log, from = base?.name ?? log.base;
    final found = context.tripPlaces.city(log.city, log.iso?.toUpperCase());
    final city = found is TripPlace ? null : found;
    final date = day ?? DateTime.tryParse(log.date ?? '');
    final stop = TripStop(name: log.city, iso: log.iso?.toUpperCase(), point: outing.point);
    void edit() => showTripOutingSheet(context, trip.entry.id, outing, spot: (date: date, city: from));
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: city == null ? edit : () => showCityDetailModal(context, city),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 8),
                      child: Row(
                        children: [
                          TripThumb(stop: stop, size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(placeName(log.city), style: TripText.title.copyWith(fontSize: 17)),
                                Text(
                                  [
                                    from == null ? tr('Day trip') : tr('Day trip from {0}').replaceAll('{0}', placeName(from)),
                                    if (day == null && date != null) tripDay(date),
                                  ].join('  ·  '),
                                  style: TripText.label.copyWith(fontSize: 13.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: _Edit(onTap: edit)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Written(log.note, log.photos, padding: const EdgeInsets.only(bottom: 8)),
                  for (final l in outing.out) _LegRow(l, inside: true, onTap: () => trip.ride(leg: l)),
                  for (final s in outing.sights) _SightRow(trip: trip, sight: s, spot: (date: date, city: log.city)),
                  for (final l in outing.back) _LegRow(l, inside: true, onTap: () => trip.ride(leg: l)),
                  _Chips([
                    _Chip('Landmark', onTap: () => trip.addSight(context, stop, date)),
                    if (outing.out.isEmpty) _Chip('Ride there', onTap: () => trip.ride(from: from, to: log.city, date: date)),
                    if (outing.back.isEmpty) _Chip('Ride back', onTap: () => trip.ride(from: log.city, to: from, date: date)),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A sight. One the app knows opens its page, any other its notes.
class _SightRow extends StatelessWidget {
  const _SightRow({required this.trip, required this.sight, required this.spot, this.loose = false});

  final _Trip trip;
  final TripSight sight;
  final TripSpot spot;

  /// Its day is not known yet.
  final bool loose;

  @override
  Widget build(BuildContext context) {
    final log = sight.log;
    final known = context.tripSight(log, trip.facts.flags);
    void edit() => showTripSightSheet(context, trip.entry.id, sight, spot: spot);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: known == null ? edit : () => showLandmarkDetailSheet(context, known, tripAccent),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      TripPicture(
                        icon: TripItemKind.sight.icon,
                        urls: known == null ? const [] : landmarkImageUrlCandidates(known),
                        size: 54,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(known?.name ?? plainSight(log.name), style: TripText.title.copyWith(fontSize: 16)),
                            if (loose && spot.date != null) Text(tripDay(spot.date!), style: TripText.label.copyWith(fontSize: 13.5)),
                            if (log.note.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(log.note, maxLines: 3, overflow: TextOverflow.ellipsis, style: TripText.meta.copyWith(fontWeight: FontWeight.w400)),
                              ),
                            if (loose)
                              // Below the name, which large text would squeeze.
                              TextButton(
                                onPressed: () => moveTripSight(context, trip.entry.id, sight, now: spot),
                                style: TextButton.styleFrom(
                                  foregroundColor: tripAccent,
                                  padding: const EdgeInsetsDirectional.only(end: 16),
                                  minimumSize: const Size(0, 36),
                                ),
                                child: Text(tr('Set day'), style: TripText.button.copyWith(fontSize: 14)),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _Edit(onTap: edit),
          ],
        ),
        _Written('', log.photos, padding: const EdgeInsets.only(top: 4, bottom: 8)),
      ],
    );
  }
}

class _DayNote extends StatelessWidget {
  const _DayNote({required this.trip, required this.day, required this.note});

  final _Trip trip;
  final DateTime day;
  final TripDayNote note;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: _Written(note.note, note.photos, padding: const EdgeInsets.symmetric(vertical: 10))),
      _Edit(onTap: () => showTripDayNoteSheet(context, trip.entry.id, day)),
    ],
  );
}

/// Words and photos of the traveller, nothing when there are none.
class _Written extends StatelessWidget {
  const _Written(this.note, this.photos, {required this.padding});

  final String note;
  final List<String> photos;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => note.isEmpty && photos.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (note.isNotEmpty) Text(note, style: TripText.body),
              if (note.isNotEmpty && photos.isNotEmpty) const SizedBox(height: 10),
              if (photos.isNotEmpty) TripMosaic(photos: photos),
            ],
          ),
        );
}

class _LegRow extends StatelessWidget {
  const _LegRow(this.leg, {required this.onTap, this.inside = false});

  final TripLeg leg;
  final VoidCallback onTap;
  final bool inside;

  @override
  Widget build(BuildContext context) => _RideRow(
    icon: leg.kind.icon,
    title: '${placeName(leg.from)} → ${placeName(leg.to)}',
    details: leg.details,
    // On a day of the trip its date is above.
    date: inside ? null : leg.date,
    onTap: onTap,
    inside: inside,
  );
}

class _RideRow extends StatelessWidget {
  const _RideRow({required this.icon, required this.title, required this.details, required this.date, required this.onTap, this.inside = false});

  final IconData icon;
  final String title;
  final List<String> details;
  final DateTime? date;
  final VoidCallback onTap;
  final bool inside;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: inside ? BorderRadius.circular(14) : null,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: inside ? 0 : 24, vertical: inside ? 7 : 11),
      child: Row(
        children: [
          SizedBox(width: inside ? 54 : 60, child: Center(child: Icon(icon, size: 22, color: tripInk))),
          SizedBox(width: inside ? 12 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TripText.title.copyWith(fontSize: 15.5)),
                if (details.isNotEmpty) Text(details.join(', '), style: TripText.label.copyWith(fontSize: 13.5)),
              ],
            ),
          ),
          if (date != null) ...[
            const SizedBox(width: 10),
            Text(tripSpan(date!, null), style: TripText.label.copyWith(fontSize: 13.5)),
          ],
        ],
      ),
    ),
  );
}

/// Between two places without a ride yet.
class _Gap extends StatelessWidget {
  const _Gap({required this.onAdd, this.km});

  final double? km;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
    child: Row(
      children: [
        const SizedBox(width: 60, child: Center(child: SizedBox(width: 2, height: 34, child: ColoredBox(color: Color(0xFFD3D9E1))))),
        const SizedBox(width: 14),
        if (km != null && km! >= 1) ...[
          Text('${tripNumber(km!.round())} km', style: TripText.label.copyWith(fontSize: 13.5)),
          const SizedBox(width: 12),
        ],
        Flexible(child: _Chip('Ride', onTap: onAdd)),
      ],
    ),
  );
}

class _HomeRow extends StatelessWidget {
  const _HomeRow(this.home, this.label, {required this.onTap});

  final TripHome home;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
      child: Row(
        children: [
          const SizedBox(width: 60, child: Center(child: Icon(Icons.home_outlined, size: 23, color: tripInk))),
          const SizedBox(width: 14),
          Expanded(
            child: Text.rich(TextSpan(
              text: placeName(home.city),
              style: TripText.title.copyWith(fontSize: 16),
              children: [TextSpan(text: '   ${tr(label)}', style: TripText.meta.copyWith(letterSpacing: 0))],
            )),
          ),
        ],
      ),
    ),
  );
}

/// A city that was only passed through.
class _ViaRow extends StatelessWidget {
  const _ViaRow(this.stop, {required this.onTap});

  final TripStop stop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
      child: Row(
        children: [
          SizedBox(
            width: 60,
            child: Center(
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _chevron, width: 2.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text.rich(TextSpan(
              text: placeName(stop.name),
              style: TripText.title.copyWith(fontSize: 15.5),
              children: [TextSpan(text: '   ${tr('Transit')}', style: TripText.meta.copyWith(letterSpacing: 0))],
            )),
          ),
        ],
      ),
    ),
  );
}

class _Answer extends StatelessWidget {
  const _Answer(this.label, {required this.onTap, this.strong = false});

  final String label;
  final bool strong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: strong ? Colors.white : tripInk,
      backgroundColor: strong ? tripInk : Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      minimumSize: const Size(0, 36),
      shape: const StadiumBorder(),
    ),
    child: Text(tr(label), maxLines: 1, style: TripText.button.copyWith(fontSize: 13.5, color: strong ? Colors.white : tripInk)),
  );
}

class _Edit extends StatelessWidget {
  const _Edit({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: tr('Edit'),
    icon: const Icon(Icons.edit_outlined, size: 19, color: tripMuted),
  );
}

class _Arrow extends StatelessWidget {
  const _Arrow(this.open);

  final bool open;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: open ? .5 : 0,
    duration: const Duration(milliseconds: 200),
    child: const Icon(Icons.expand_more_rounded, color: _chevron),
  );
}

class _Chips extends StatelessWidget {
  const _Chips(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Wrap(spacing: 6, children: children),
  );
}

/// Sets where the trip starts and ends.
class TripStartEndChip extends StatelessWidget {
  const TripStartEndChip(this.entryId, {super.key});

  final String entryId;

  @override
  Widget build(BuildContext context) =>
      _Chip('Start and end', icon: Icons.home_outlined, onTap: () => showTripHomeSheet(context, entryId));
}

/// Adds something: the plus stands for the word.
class _Chip extends StatelessWidget {
  const _Chip(this.label, {required this.onTap, this.icon = Icons.add_rounded});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: tripInk,
      backgroundColor: Colors.white,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 11, 0),
      minimumSize: const Size(0, 36),
      shape: const StadiumBorder(side: BorderSide(color: _line)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 4),
        Flexible(
          child: TripLabel(tr(label), size: 13),
        ),
      ],
    ),
  );
}
