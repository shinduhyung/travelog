import 'dart:async';
import 'dart:math' as math;
// lib/screens/trip_log_detail_screen.dart

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/ai_itinerary_view.dart';
import 'package:jidoapp/screens/ai_summary_screen.dart';
import 'package:jidoapp/screens/edit_trip_log_screen.dart';
import 'package:jidoapp/screens/trip_builder_screen.dart';
import 'package:jidoapp/screens/trip_log_list_screen.dart';
import 'package:jidoapp/screens/trip_notes_screen.dart';
import 'package:jidoapp/screens/trip_story_screen.dart';
import 'package:jidoapp/screens/trip_visits_screen.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_day_view.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_flag_line.dart';
import 'package:jidoapp/trips/trip_flags_dialog.dart';
import 'package:jidoapp/trips/trip_home_sheet.dart';
import 'package:jidoapp/trips/trip_map_style.dart' show TripMapStyleButton;
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_offers_view.dart';
import 'package:jidoapp/trips/trip_pace.dart';
import 'package:jidoapp/trips/trip_photo_picker.dart';
import 'package:jidoapp/trips/trip_share_card.dart';
import 'package:jidoapp/trips/trip_companions.dart';
import 'package:jidoapp/trips/trip_split.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:provider/provider.dart';

/// A trip: its map above, its story underneath.
class TripLogDetailScreen extends StatefulWidget {
  final String entryId;

  const TripLogDetailScreen({super.key, required this.entryId});

  @override
  State<TripLogDetailScreen> createState() => _TripLogDetailScreenState();
}

enum _More { edit, places, home, flags, delete }

class _TripLogDetailScreenState extends State<TripLogDetailScreen> with TripAdArea {
  final _days = GlobalKey<TripDayViewState>();
  int? _selected;

  @override
  void initState() {
    super.initState();
    TripArt.loadStickers();
  }

  /// A city tapped on the map opens in the list below.
  void _selectStop(int? index, TripFacts facts) {
    setState(() => _selected = _selected == index ? null : index);
    if (_selected case final i? when i < facts.mapped.length) _days.currentState?.show(facts.stops.indexOf(facts.mapped[i]));
  }

  void _push(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<TripLogProvider>();
    final entry = provider.entryById(widget.entryId);
    if (entry == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(tr('Unable to find this entry.'))),
      );
    }
    final facts = context.tripFacts(entry);
    final mapped = facts.mapped, rides = context.tripRideIcons(entry, facts);
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: tripNavy,
      body: TripSplit(
        map: (context, covered) => TripMap(
          stops: mapped,
          images: TripArt.pins(entry, facts),
          rides: rides,
          hours: context.tripRideHours(entry, facts),
          ends: context.tripEnds(entry, facts),
          interactive: true,
          animate: !MediaQuery.disableAnimationsOf(context),
          selected: _selected != null && _selected! < mapped.length ? _selected : null,
          onStop: (i) => _selectStop(i, facts),
          pin: 42,
          buttons: top + 8,
          // However high the sheet is, some room is left to fit the route in.
          padding: EdgeInsets.fromLTRB(64, top + 78, 64, math.max(0, math.min(covered + 52, size.height - top - 78 - 110))),
        ),
        bar: (context, alone) => Row(
          children: [
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              style: tripMapButton,
              tooltip: tr('Back'),
              icon: const Icon(Icons.arrow_back_rounded, size: 22),
            ),
            const Spacer(),
            if (!alone) ...[const TripMapStyleButton(), const SizedBox(width: 8)],
            IconButton(
              onPressed: () => showTripCompanions(context, entry),
              style: tripMapButton,
              tooltip: tr('Invite friends'),
              icon: const Icon(Icons.group_add_outlined, size: 21),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: () => _push(TripNotesScreen(entryId: entry.id)),
              style: tripMapButton,
              tooltip: tr('Notes'),
              icon: const Icon(Icons.sticky_note_2_outlined, size: 21),
            ),
            const SizedBox(width: 8),
            _menu(entry, facts),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _content(entry, facts, provider)),
      ),
    );
  }

  Widget _menu(TripLogEntry entry, TripFacts facts) => PopupMenuButton<_More>(
    style: tripMapButton,
    icon: const Icon(Icons.more_horiz_rounded, size: 22),
    color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    onSelected: (a) async {
      switch (a) {
        case _More.edit:
          _push(EditTripLogScreen(entry: entry));
        case _More.places:
          _push(TripBuilderScreen(entry: entry));
        case _More.home:
          showTripHomeSheet(context, entry.id);
        case _More.flags:
          showTripFlagsDialog(context, entry, facts.flags);
        case _More.delete:
          final navigator = Navigator.of(context);
          if (await confirmDeleteTrip(context, entry.id)) navigator.maybePop();
      }
    },
    itemBuilder: (_) => [
      for (final (a, icon, label) in [
        (_More.edit, Icons.edit_outlined, 'Edit text and photos'),
        (_More.places, Icons.route_outlined, 'Edit cities and nights'),
        (_More.home, Icons.home_outlined, 'Start and end'),
        (_More.flags, Icons.outlined_flag_rounded, 'Change Flags'),
        (_More.delete, Icons.delete_outline_rounded, 'Delete'),
      ])
        PopupMenuItem(
          value: a,
          child: Row(children: [
            Icon(icon, size: 21, color: a == _More.delete ? Colors.red : tripInk),
            const SizedBox(width: 12),
            Flexible(child: Text(tr(label), style: TextStyle(color: a == _More.delete ? Colors.red : tripInk))),
          ]),
        ),
    ],
  );

  static const _side = EdgeInsets.symmetric(horizontal: 20);

  List<Widget> _content(TripLogEntry entry, TripFacts facts, TripLogProvider provider) {
    final summary = entry.summary;
    final hasPlaces = summary != null && (!summary.isEmpty || summary.dayNotes.any((n) => !n.isEmpty));
    final hasCities = summary != null && summary.cities.any((g) => g.cities.isNotEmpty);
    // Trips made from visits have nothing to add until they are changed.
    final canAdd = hasPlaces && (!entry.fromVisits || entry.summaryEdited);
    return [
      const SizedBox(height: 10),
      Padding(
        padding: _side,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(entry.title, style: TripText.display),
            const SizedBox(height: 10),
            TripFlagLine(flags: facts.flags, dates: tripDates(facts.start, facts.end)),
            if (entry.analysis case TripAnalysis.pending || TripAnalysis.failed || TripAnalysis.empty) ...[
              const SizedBox(height: 14),
              TripAnalysisChip(entry: entry, onRetry: () => provider.analyzeEntry(entry.id)),
            ],
            if (facts.stops.isNotEmpty) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                if (facts.days != null) _figure(tripNumber(facts.days!), tr(facts.days == 1 ? 'Day' : 'Days')),
                if (facts.flags.isNotEmpty)
                  _figure(tripNumber(facts.flags.length), tr(facts.flags.length == 1 ? 'Country' : 'Countries')),
                if (facts.stops.isNotEmpty) _figure(tripNumber(facts.stops.length), tr('Places')),
                if (facts.km >= 1) _figure(tripNumber(facts.km.round()), 'km'),
              ],
            ),
            ],
            if (facts.stops.isNotEmpty || canAdd) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  if (facts.stops.isNotEmpty) ...[
                    _action(Icons.play_arrow_rounded, trPlay(), (_) => _push(TripStoryScreen(entryId: entry.id)), main: true),
                    const SizedBox(width: 8),
                  ],
                  if (canAdd) _action(Icons.playlist_add_check_rounded, tr('Add'), (_) => _push(TripVisitsScreen(entry: entry)), tip: 'Add to my visits'),
                  if (facts.stops.isNotEmpty) ...[
                    if (canAdd) const SizedBox(width: 8),
                    _action(Icons.ios_share_rounded, tr('Share'), (context) => shareTrip(context, entry, facts)),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
      if (entry.photos.isNotEmpty)
        Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 0), child: TripMosaic(photos: entry.photos)),
      TripOffersSection(key: ValueKey('offers ${entry.id}'), facts: facts),
      if (hasPlaces) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 36, 20, 14),
          child: Row(
            children: [
              Expanded(child: Text(tr('Day by day'), style: TripText.section)),
              if (hasCities && entry.home == null) ...[const SizedBox(width: 10), Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: TripStartEndChip(entry.id)))],
            ],
          ),
        ),
        TripDayView(
          key: _days,
          entry: entry,
          facts: facts,
          selected: _selected != null && _selected! < facts.mapped.length ? facts.mapped[_selected!] : null,
          selectedStopIndex: _selected != null && _selected! < facts.mapped.length
              ? facts.stops.indexOf(facts.mapped[_selected!])
              : null,
          onStopNote: (stop) => _editStop(entry, stop),
          onPlan: () => _push(TripBuilderScreen(entry: entry)),
          onOpenStop: (stopIndex) {
            if (stopIndex < 0 || stopIndex >= facts.stops.length) return;
            final i = facts.mapped.indexOf(facts.stops[stopIndex]);
            if (i >= 0) setState(() => _selected = i);
          },
        ),
      ],
      if (!hasCities && entry.analysis != TripAnalysis.pending)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
          child: FilledButton.icon(
            onPressed: () => _push(TripBuilderScreen(entry: entry)),
            style: tripPrimary(),
            icon: const Icon(Icons.add_rounded, size: 21),
            label: TripLabel(tr('Add your cities')),
          ),
        ),
      const SizedBox(height: 34),
      if (hasPlaces || entry.plainText.isNotEmpty) const Divider(height: 1, color: tripLine, indent: 20, endIndent: 20),
      if (hasCities) _tool(Icons.route_outlined, 'Edit cities and nights', () => _push(TripBuilderScreen(entry: entry))),
      if (hasPlaces) _tool(Icons.playlist_add_rounded, 'Add or edit details', () => _push(AiSummaryScreen(entry: entry))),
      if (hasPlaces || entry.plainText.isNotEmpty)
        _tool(Icons.event_note_outlined, 'Itinerary', () => _push(AiItineraryView(
          title: entry.title,
          entryId: entry.id,
          sourceType: ItinerarySourceType.tripLog,
        ))),
    ];
  }

  Widget _action(IconData icon, String label, void Function(BuildContext) onTap, {bool main = false, String? tip}) => Expanded(
    // The place on the screen the share sheet opens from.
    child: Builder(
      builder: (context) => FilledButton(
        onPressed: () => onTap(context),
        style: (main ? tripPrimary() : tripSecondary()).copyWith(
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
        ),
        child: Semantics(
          label: tip == null ? null : tr(tip),
          excludeSemantics: tip != null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [Icon(icon, size: 21), const SizedBox(width: 7), TripLabel(label)],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _figure(String value, String label) => Expanded(
    child: TripStat(value, label, color: tripInk, align: CrossAxisAlignment.start),
  );

  Widget _tool(IconData icon, String label, VoidCallback onTap) => ListTile(
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    minTileHeight: 58,
    leading: Icon(icon, color: tripInk, size: 23),
    title: Text(tr(label), style: TripText.body.copyWith(color: tripInk, fontWeight: FontWeight.w500, height: 1.3)),
    trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFA9B3C0)),
  );

  Future<void> Function(TripStopNote) _noteSaver(String id, String stop) {
    final logs = context.read<TripLogProvider>();
    return (note) => logs.setStopNote(id, stop, note);
  }

  Future<void> _editStop(TripLogEntry entry, TripStop stop) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _StopEditor(
      stop: stop,
      note: entry.stops[stop.name] ?? const TripStopNote(),
      onSave: _noteSaver(entry.id, stop.name),
    ),
  );
}

class _StopEditor extends StatefulWidget {
  const _StopEditor({required this.stop, required this.note, required this.onSave});

  final TripStop stop;
  final TripStopNote note;
  final Future<void> Function(TripStopNote) onSave;

  @override
  State<_StopEditor> createState() => _StopEditorState();
}

class _StopEditorState extends State<_StopEditor> {
  late final _text = TextEditingController(text: widget.note.note);
  late var _photos = [...widget.note.photos];
  late var _cover = widget.note.cover;
  bool _saved = false;
  bool _picking = false;

  /// Closing the sheet any other way keeps what was written, too.
  Future<void> _save() async {
    if (_saved) return;
    final note = TripStopNote(note: _text.text.trim(), photos: _photos, cover: _cover, lodgings: widget.note.lodgings);
    if (note.note == widget.note.note && note.cover == widget.note.cover && listEquals(note.photos, widget.note.photos)) return;
    _saved = true;
    await widget.onSave(note);
  }

  @override
  void dispose() {
    unawaited(_save());
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_picking) return;
    _picking = true;
    try {
      final picked = await ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 88);
      final kept = [
        for (final p in picked)
          if (await keepPhoto(p) case final k?) k.path,
      ];
      if (mounted && kept.isNotEmpty) setState(() => _photos = [..._photos, ...kept]);
    } on PlatformException catch (e) {
      debugPrint('Stop photo picker failed: $e');
    } finally {
      _picking = false;
    }
  }

  Future<void> _change() async {
    if (_picking) return;
    _picking = true;
    try {
      final raw = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 88);
      final picked = await keepPhoto(raw);
      if (mounted && picked != null) setState(() => _cover = picked.path);
    } on PlatformException catch (e) {
      debugPrint('Stop cover picker failed: $e');
    } finally {
      _picking = false;
    }
  }

  /// The picture of the city on the map, in the lists and in the calendar.
  Widget _picture() => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: SizedBox(
      height: 150,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ArtImage(
            [...TripArt.pin(widget.stop, TripStopNote(photos: _photos, cover: _cover)), ...TripArt.sights(widget.stop)],
            flag: widget.stop.iso,
            decode: 900,
          ),
          PositionedDirectional(
            start: 10,
            end: 10,
            bottom: 10,
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                if (_cover != null) _onPicture(Icons.undo_rounded, 'Use original', () => setState(() => _cover = null)),
                _onPicture(Icons.photo_library_outlined, 'Change picture', _change),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _onPicture(IconData icon, String text, VoidCallback onTap) => FilledButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 17),
    label: Text(tr(text), style: TripText.title.copyWith(fontSize: 13.5)),
    style: FilledButton.styleFrom(
      backgroundColor: Colors.white.withValues(alpha: .94),
      foregroundColor: tripInk,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      minimumSize: const Size(0, 42),
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TripHandle(),
            Text(placeName(widget.stop.name), style: TripText.display.copyWith(fontSize: 26)),
            if (widget.stop.arrival != null)
              Text(tripSpan(widget.stop.arrival!, widget.stop.departure), style: TripText.meta),
            const SizedBox(height: 16),
            _picture(),
            const SizedBox(height: 14),
            TripPhotoPicker(
              photos: _photos,
              onAdd: _add,
              onRemove: (p) => setState(() => _photos = [for (final o in _photos) if (o != p) o]),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _text,
              minLines: 4,
              maxLines: 9,
              style: TripText.body,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: tr('What do you want to remember?'),
                hintStyle: TripText.body.copyWith(color: const Color(0xFF8A95A5)),
                filled: true,
                fillColor: tripPaper,
                contentPadding: const EdgeInsets.all(16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                // Once: a second tap would close the page below.
                if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
              },
              style: tripPrimary(height: 54),
              child: TripLabel(tr('Save')),
            ),
          ],
        ),
      ),
    ),
  );
}
