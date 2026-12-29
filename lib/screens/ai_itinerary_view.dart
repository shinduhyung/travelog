// lib/screens/ai_itinerary_view.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/itinerary_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_days.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:provider/provider.dart';

/// Where the itinerary is kept.
enum ItinerarySourceType { tripLog, itinerary }

/// The trip day by day: a strip of days on top, each with its own page.
class AiItineraryView extends StatefulWidget {
  const AiItineraryView({
    super.key,
    required this.title,
    required this.entryId,
    required this.sourceType,
    this.initialDate,
  });

  final String title;

  /// Itineraries have a number, given here as text.
  final String entryId;
  final ItinerarySourceType sourceType;

  /// The day to open at.
  final DateTime? initialDate;

  @override
  State<AiItineraryView> createState() => _AiItineraryViewState();
}

class _AiItineraryViewState extends State<AiItineraryView> {
  static const _chip = 66.0;

  List<TripDay>? _days;
  bool _failed = false;
  int _page = 0;
  PageController? _pages;
  ScrollController? _strip;

  bool get _isTrip => widget.sourceType == ItinerarySourceType.tripLog;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pages?.dispose();
    _strip?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final text = _isTrip
          ? await context.read<TripLogProvider>().getOrGenerateItinerary(widget.entryId)
          : context.read<ItineraryProvider>().entries.firstWhere((e) => e.id == int.parse(widget.entryId)).generatedItinerary;
      if (!mounted) return;
      if (AiService.isFailure(text)) throw const AiUnavailable();
      final days = readDays(text);
      if (days.isEmpty) throw const AiUnavailable();
      final wanted = widget.initialDate;
      final at = wanted == null ? -1 : days.indexWhere((d) => d.date != null && DateUtils.isSameDay(d.date, wanted));
      setState(() {
        _days = days;
        // Lines before the first day are not where the trip begins.
        _page = at >= 0 ? at : days.indexWhere((d) => d.date != null).clamp(0, days.length);
        _pages = PageController(initialPage: _page);
        _strip = ScrollController(initialScrollOffset: (_page - 1).clamp(0, 999) * _chip);
      });
    } catch (e) {
      debugPrint('Itinerary not loaded: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _go(int page) {
    final calm = MediaQuery.disableAnimationsOf(context);
    calm ? _pages!.jumpToPage(page) : _pages!.animateToPage(page, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  void _turned(int page) {
    setState(() => _page = page);
    if (_strip?.hasClients ?? false) {
      _strip!.animateTo(
        ((page - 1) * _chip).clamp(0, _strip!.position.maxScrollExtent),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _save(List<TripDay> days) async {
    final messenger = ScaffoldMessenger.of(context);
    final before = _days;
    setState(() => _days = days);
    try {
      final text = writeDays(days);
      _isTrip
          ? await context.read<TripLogProvider>().saveUserEditedItinerary(widget.entryId, text)
          : await context.read<ItineraryProvider>().saveUserEditedItinerary(int.parse(widget.entryId), text);
      messenger.showSnackBar(SnackBar(content: Text(tr('Changes saved successfully!'))));
    } catch (e) {
      debugPrint('Itinerary not saved: $e');
      if (mounted) setState(() => _days = before);
      messenger.showSnackBar(SnackBar(content: Text(tr('Your changes could not be saved. Please try again.'))));
    }
  }

  /// Changes line [index] of [day]; null adds one.
  Future<void> _edit(int day, [int? index]) async {
    final days = _days!;
    final changed = await showModalBottomSheet<TripActivity>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ActivityEditor(index == null ? null : days[day].activities[index]),
    );
    if (changed == null || !mounted) return;
    final lines = [...days[day].activities];
    if (index == null) {
      if (changed.text.isEmpty) return;
      lines.add(changed);
    } else if (changed.text.isEmpty) {
      lines.removeAt(index);
    } else {
      lines[index] = changed;
    }
    await _save([...days]..[day] = days[day].withActivities(lines));
  }

  @override
  Widget build(BuildContext context) {
    final days = _days;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: tripInk,
        centerTitle: false,
        titleSpacing: 0,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.title),
      ),
      body: days != null
          ? _loaded(days)
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _failed
                      ? [
                          const Icon(Icons.event_busy_outlined, size: 44, color: tripMuted),
                          const SizedBox(height: 16),
                          Text(
                            tr('The itinerary could not be made. Please try again later.'),
                            textAlign: TextAlign.center,
                            style: TripText.body,
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: () {
                              setState(() => _failed = false);
                              _load();
                            },
                            style: tripPrimary(),
                            child: TripLabel(tr('Try again')),
                          ),
                        ]
                      : [
                          const CircularProgressIndicator(color: tripInk, strokeWidth: 3),
                          const SizedBox(height: 20),
                          Text(tr('Putting your days in order'), textAlign: TextAlign.center, style: TripText.meta.copyWith(fontSize: 15)),
                        ],
                ),
              ),
            ),
    );
  }

  Widget _loaded(List<TripDay> days) {
    final entry = _isTrip ? context.watch<TripLogProvider>().entryById(widget.entryId) : null;
    final facts = entry == null ? null : context.tripFacts(entry);
    return Column(
      children: [
        if (days.length > 1)
          SingleChildScrollView(
            controller: _strip,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Row(children: [for (final (i, d) in days.indexed) _dayChip(d, i)]),
          ),
        const Divider(height: 1, color: tripLine),
        Expanded(
          child: PageView.builder(
            controller: _pages,
            itemCount: days.length,
            onPageChanged: _turned,
            itemBuilder: (context, i) => _dayPage(days, i, entry, facts),
          ),
        ),
      ],
    );
  }

  Widget _dayChip(TripDay day, int i) {
    final on = i == _page;
    final color = on ? Colors.white : tripInk;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Semantics(
        selected: on,
        button: true,
        child: Material(
          color: on ? tripInk : tripPaper,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _go(i),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: SizedBox(
                width: _chip - 8,
                height: 74,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (day.date case final d?) ...[
                      Text(tripWeekday(d), maxLines: 1, style: TripText.label.copyWith(color: color.withValues(alpha: .7))),
                      Text('${d.day}', style: TripText.section.copyWith(color: color, fontSize: 22)),
                      Text(tripMonth(d), maxLines: 1, style: TripText.label.copyWith(fontSize: 11.5, color: color.withValues(alpha: .7))),
                    ] else
                      Icon(Icons.notes_rounded, color: color),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dayPage(List<TripDay> days, int i, TripLogEntry? entry, TripFacts? facts) {
    final day = days[i];
    final stop = day.date == null ? null : stopOn(facts?.stops ?? const [], day.date!);
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        if (stop != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 1.9,
                child: ArtImage(
                  [...TripArt.stop(stop, note: entry?.stops[stop.name]), ...TripArt.sights(stop)],
                  flag: stop.iso,
                  decode: 1000,
                  fallback: const ColoredBox(color: tripPaper),
                ),
              ),
            ),
          ),
        Text(
          [
            if (day.date != null || days.length == 1)
              tr('Day {0}').replaceAll('{0}', tripNumber(days.first.date == null && days.length > 1 ? i : i + 1)),
            if (stop != null) placeName(stop.name),
          ].join(' · '),
          style: TripText.meta.copyWith(color: tripAccent, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(day.date == null ? tr('Itinerary') : tripLongDay(day.date!), style: TripText.display.copyWith(fontSize: 27)),
        const SizedBox(height: 18),
        for (final (n, a) in day.activities.indexed)
          _Activity(a, first: n == 0, last: n == day.activities.length - 1, onTap: () => _edit(i, n)),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            onPressed: () => _edit(i),
            style: tripSecondary(height: 46),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: TripLabel(tr('Add activity'), size: 14.5),
          ),
        ),
        if (days.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 28),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _turn(Icons.arrow_back_rounded, 'Previous day', i > 0 ? () => _go(i - 1) : null),
                Text('${tripNumber(i + 1)} / ${tripNumber(days.length)}', style: TripText.meta),
                _turn(Icons.arrow_forward_rounded, 'Next day', i < days.length - 1 ? () => _go(i + 1) : null),
              ],
            ),
          ),
      ],
    );
  }

  Widget _turn(IconData icon, String label, VoidCallback? onTap) => IconButton(
    onPressed: onTap,
    tooltip: tr(label),
    style: IconButton.styleFrom(
      backgroundColor: tripPaper,
      foregroundColor: tripInk,
      disabledBackgroundColor: tripPaper,
      fixedSize: const Size.square(48),
    ),
    icon: Icon(icon, size: 22),
  );
}

/// One thing done, hung on a line that runs through the day.
class _Activity extends StatelessWidget {
  const _Activity(this.activity, {required this.first, required this.last, required this.onTap});

  final TripActivity activity;
  final bool first, last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Stack(
      children: [
        PositionedDirectional(
          start: 21,
          top: first ? 28 : 0,
          bottom: last ? null : 0,
          height: last ? 28 : null,
          child: const SizedBox(width: 2, child: ColoredBox(color: tripLine)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: tripPaper, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                child: Text(activity.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9, bottom: 6),
                  child: Text(tr(activity.text), style: TripText.body),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 13, left: 8, right: 4),
                child: Icon(Icons.edit_outlined, size: 17, color: Color(0xFFB3BCC8)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ActivityEditor extends StatefulWidget {
  const _ActivityEditor(this.activity);

  final TripActivity? activity;

  @override
  State<_ActivityEditor> createState() => _ActivityEditorState();
}

class _ActivityEditorState extends State<_ActivityEditor> {
  late final _text = TextEditingController(text: widget.activity?.text);
  late String? _emoji = widget.activity?.emoji;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final text = _text.text.trim().replaceAll('\n', ' ');
    Navigator.of(context).pop(TripActivity(_emoji ?? emojiFor(text), text));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TripHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
              child: Row(
                children: [
                  Expanded(child: Text(tr(widget.activity == null ? 'Add activity' : 'Edit Activity'), style: TripText.section)),
                  if (widget.activity != null)
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(const TripActivity('', '')),
                      tooltip: tr('Delete'),
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                    ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final e in tripEmojis)
                    GestureDetector(
                      onTap: () => setState(() => _emoji = e),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 48,
                        height: 48,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tripPaper,
                          shape: BoxShape.circle,
                          border: Border.all(color: e == _emoji ? tripInk : tripPaper, width: 2),
                        ),
                        child: Text(e, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 22)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: TextField(
                controller: _text,
                autofocus: widget.activity == null,
                minLines: 2,
                maxLines: 5,
                onChanged: (_) => setState(() {}),
                textCapitalization: TextCapitalization.sentences,
                style: TripText.body,
                decoration: InputDecoration(
                  hintText: tr('What did you do?'),
                  hintStyle: TripText.body.copyWith(color: tripMuted),
                  filled: true,
                  fillColor: tripPaper,
                  contentPadding: const EdgeInsets.all(16),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: FilledButton(
                onPressed: _text.text.trim().isEmpty ? null : _done,
                style: tripPrimary(height: 54),
                child: TripLabel(tr(widget.activity == null ? 'Add' : 'Save'), size: 16.5),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
