import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/edit_trip_log_screen.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_sight_sheet.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_timeline.dart' show tripDayKey;
import 'package:provider/provider.dart';

/// A part of what was written about a trip. [day] counts from one; null is
/// what comes before the first day.
typedef TripPassage = ({int? day, String title, String text});

final _dayLine = RegExp(r'^\W*(?:day\s*(\d{1,3})\b|(\d{1,3})\s*일\s*차)', caseSensitive: false, unicode: true);
final _dateLine = RegExp(r'^\W*(\d{4})[-./](\d{1,2})[-./](\d{1,2})\b');

/// [text] cut where a line starts a day: "Day 2: Old town", "2일차" or a date.
List<TripPassage> tripPassages(String text, DateTime? start) {
  final parts = <TripPassage>[];
  int? day;
  var title = '';
  final body = <String>[];
  void close() {
    final written = body.join('\n').trim();
    if (title.isNotEmpty || written.isNotEmpty) parts.add((day: day, title: title, text: written));
    body.clear();
  }

  for (final line in text.split('\n')) {
    int? next;
    if (_dayLine.firstMatch(line) case final m?) {
      next = int.parse(m.group(1) ?? m.group(2)!);
    } else if (_dateLine.firstMatch(line) case final m? when start != null) {
      final on = DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
      next = daysBetween(start, on) + 1;
      // The date below "Day 2" is no new day.
      if (next == day) next = null;
    }
    // A long line only mentions the day.
    if (next == null || next < 1 || next > 400 || line.trim().length > 90) {
      body.add(line);
      continue;
    }
    close();
    day = next;
    title = line.trim();
  }
  close();
  return parts;
}

/// What the traveller wrote: the whole trip, or day by day.
class TripNotesScreen extends StatefulWidget {
  const TripNotesScreen({super.key, required this.entryId});

  final String entryId;

  @override
  State<TripNotesScreen> createState() => _TripNotesScreenState();
}

class _TripNotesScreenState extends State<TripNotesScreen> {
  bool _byDay = false;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final entry = context.watch<TripLogProvider>().entryById(widget.entryId);
    if (entry == null) return const Scaffold(backgroundColor: Colors.white);
    final facts = context.tripFacts(entry);
    final passages = tripPassages(entry.plainText, facts.start);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: tripInk,
        elevation: 0,
        title: Text(tr('Notes'), style: TripText.section),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: DecoratedBox(
              decoration: const ShapeDecoration(color: tripPaper, shape: StadiumBorder()),
              child: Row(children: [_tab('Whole trip', false), _tab('By day', true)]),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + MediaQuery.paddingOf(context).bottom),
              children: _byDay ? _days(entry, facts, passages) : _whole(entry, passages),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(String label, bool byDay) {
    final on = byDay == _byDay;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? tripInk : Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _byDay = byDay),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr(label), style: TripText.button.copyWith(fontSize: 15, color: on ? Colors.white : tripInk)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _whole(TripLogEntry entry, List<TripPassage> passages) => [
    for (final (i, p) in passages.indexed) ...[
      if (p.title.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 22, bottom: 8),
          child: Text(p.title, style: TripText.title.copyWith(fontSize: 17.5)),
        ),
      if (p.text.isNotEmpty) SelectableText(p.text, style: TripText.body),
    ],
    if (passages.isNotEmpty) const SizedBox(height: 24),
    FilledButton.icon(
      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditTripLogScreen(entry: entry))),
      style: tripSecondary(),
      icon: Icon(passages.isEmpty ? Icons.add_rounded : Icons.edit_outlined, size: 19),
      label: TripLabel(tr(passages.isEmpty ? 'Write a note' : 'Edit')),
    ),
  ];

  List<Widget> _days(TripLogEntry entry, TripFacts facts, List<TripPassage> passages) {
    final written = <int, List<TripPassage>>{};
    for (final p in passages) {
      if (p.day case final d?) (written[d] ??= []).add(p);
    }
    final notes = {
      for (final n in entry.summary?.dayNotes ?? const <TripDayNote>[]) if (!n.isEmpty) n.date: n,
    };
    final start = facts.start, count = (facts.days ?? 0).clamp(0, 400);
    DateTime on(int n) => DateTime(start!.year, start.month, start.day + n - 1);
    final numbers = {for (var n = 1; n <= count; n++) n, ...written.keys}.toList()..sort();
    final shown = {if (start != null) for (final n in numbers) tripDayKey(on(n))};
    return [
      for (final n in numbers)
        _day(
          entry,
          day: start == null ? null : on(n),
          title: tr('Day ${tripNumber(n)}', entities: [tripNumber(n)]),
          passages: written[n] ?? const [],
          note: start == null ? null : notes[tripDayKey(on(n))],
          city: start == null
              ? null
              : facts.stops.where((s) => s.arrival != null && daysBetween(s.arrival!, on(n)) >= 0 &&
                  daysBetween(on(n), s.departure ?? s.arrival!) >= 0).lastOrNull?.name,
        ),
      // Written for a day outside of the trip.
      for (final MapEntry(key: date, value: note) in notes.entries)
        if (!shown.contains(date)) _day(entry, day: DateTime.tryParse(date), title: '', passages: const [], note: note),
      if (numbers.isEmpty && notes.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Text(tr('No dates yet'), textAlign: TextAlign.center, style: TripText.meta),
        ),
    ];
  }

  /// The day itself is written above.
  static String _heading(String title) =>
      title.replaceFirst(_dayLine, '').replaceFirst(_dateLine, '').replaceAll(RegExp(r'^[\s:：.,*#|)\]–—-]+|[\s*#]+$'), '');

  Widget _day(
    TripLogEntry entry, {
    required DateTime? day,
    required String title,
    required List<TripPassage> passages,
    TripDayNote? note,
    String? city,
  }) {
    final under = [if (day != null && title.isNotEmpty) tripDay(day), if (city != null) placeName(city)].join('  ·  ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 14),
      decoration: BoxDecoration(color: tripPaper, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title.isEmpty && day != null ? tripDay(day) : title, style: TripText.title.copyWith(fontSize: 17)),
                    if (under.isNotEmpty) Text(under, style: TripText.meta),
                  ],
                ),
              ),
              if (day != null)
                IconButton(
                  onPressed: () => showTripDayNoteSheet(context, entry.id, day),
                  tooltip: tr(note == null ? 'Add photos or a note' : 'Edit'),
                  icon: Icon(note == null ? Icons.add_rounded : Icons.edit_outlined, size: 21, color: tripInk),
                ),
            ],
          ),
          for (final p in passages) ...[
            if (_heading(p.title) case final heading when heading.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 10, end: 8),
                child: Text(heading, style: TripText.title.copyWith(fontSize: 15.5)),
              ),
            if (p.text.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 6, end: 8),
                child: SelectableText(p.text, style: TripText.body),
              ),
          ],
          if (note != null && note.note.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 8, end: 8),
              child: SelectableText(note.note, style: TripText.body),
            ),
          if (note != null && note.photos.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 10, end: 8),
              child: TripMosaic(photos: note.photos),
            ),
        ],
      ),
    );
  }
}
