import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_sheets.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/providers/calendar_provider.dart';
import 'package:jidoapp/trips/trip_facts.dart' show daysBetween;
import 'package:jidoapp/trips/trip_photo_picker.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:provider/provider.dart';

/// Writes a note or an event.
class CalendarEditor extends StatefulWidget {
  const CalendarEditor({super.key, this.memo, required this.day, this.tag});

  final CalendarMemoModel? memo;
  final DateTime day;
  final String? tag;

  @override
  State<CalendarEditor> createState() => _CalendarEditorState();
}

class _CalendarEditorState extends State<CalendarEditor> {
  late final _title = TextEditingController(text: widget.memo?.title);
  late final _place = TextEditingController(text: widget.memo?.place);
  late final _content = TextEditingController(text: widget.memo?.content);
  late DateTime _start = dayOnly(DateTime.tryParse(widget.memo?.date ?? '') ?? widget.day);
  late DateTime? _end = DateTime.tryParse(widget.memo?.endDate ?? '');
  late String? _time = widget.memo?.time;
  late String? _tag = widget.memo?.tag ?? widget.tag;
  late String? _emoji = widget.memo?.emoji;
  late int? _color = widget.memo?.color;
  late bool _yearly = widget.memo?.yearly ?? false;
  late bool _countdown = widget.memo?.countdown ?? false;
  late List<String> _photos = [...?widget.memo?.allPhotos];
  final Set<String> _addedPhotos = {};
  bool _pickingPhotos = false;
  late final String _before = _state();
  bool _done = false;

  String _state() => [
    _title.text, _place.text, _content.text, _start, _end, _time, _tag, _emoji, _color, _yearly, _countdown, ..._photos,
  ].join('\u0000');

  @override
  void initState() {
    super.initState();
    _before; // What it was, to know later whether anything changed.
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _addPhotos() async {
    if (_pickingPhotos) return;
    _pickingPhotos = true;
    try {
      final picked = await ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 88);
      final kept = [for (final f in picked) ?(await keepPhoto(f))?.path];
      _addedPhotos.addAll(kept);
      if (mounted && kept.isNotEmpty) setState(() => _photos = [..._photos, ...kept]);
    } on PlatformException catch (_) {
      // Permission denied or picker already active.
    } finally {
      _pickingPhotos = false;
    }
  }

  Future<void> _pickDay({required bool end}) async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: end ? _end ?? _start : _start,
      firstDate: end ? _start : DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (end) {
        _end = picked.isAfter(_start) ? picked : null;
      } else {
        // The length stays when the beginning moves.
        final length = _end == null ? 0 : daysBetween(_start, _end!);
        _start = dayOnly(picked);
        if (_end != null) _end = addDays(_start, length);
      }
    });
  }

  Future<void> _pickTime() async {
    final parts = _time?.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: parts == null ? TimeOfDay.now() : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (picked == null || !mounted) return;
    setState(() => _time = '${'${picked.hour}'.padLeft(2, '0')}:${'${picked.minute}'.padLeft(2, '0')}');
  }

  void _save() {
    final title = _title.text.trim(), content = _content.text.trim();
    final provider = context.read<CalendarProvider>();
    if (title.isEmpty && content.isEmpty && _photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Write a title, a note or add a photo.'))));
      return;
    }
    _done = true;
    provider.saveMemo(CalendarMemoModel(
      id: widget.memo?.id ?? provider.newId(),
      date: dayText(_start),
      endDate: _end == null ? null : dayText(_end!),
      title: title.isEmpty ? null : title,
      content: content,
      time: _time,
      emoji: _emoji,
      place: _place.text.trim().isEmpty ? null : _place.text.trim(),
      color: _color,
      tag: _tag,
      yearly: _yearly,
      countdown: _countdown,
    ).withPhotos(_photos));
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final provider = context.read<CalendarProvider>();
    final sure = await _ask(tr('Delete'), tr('This action cannot be undone.'), tr('Delete'));
    if (!sure || !mounted) return;
    _done = true;
    provider.deleteMemo(widget.memo!.id);
    Navigator.of(context).pop();
  }

  Future<bool> _ask(String title, String text, String yes) async => await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancel'))),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: Text(yes),
        ),
      ],
    ),
  ) ?? false;

  @override
  Widget build(BuildContext context) {
    final look = context.watch<CalendarProvider>().look;
    final tag = look.tag(_tag);
    final color = _color != null ? Color(_color!) : tag?.color ?? look.colors.accent;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) return;
        final navigator = Navigator.of(context);
        if (_done || _state() == _before || await _ask(tr('Discard changes?'), tr('What you wrote will be lost.'), tr('Discard'))) {
          if (!_done) {
            for (final p in _addedPhotos.toList()) {
              unawaited(deletePhoto(p).catchError((Object _) {}));
            }
            _addedPhotos.clear();
          }
          if (mounted) setState(() => _done = true);
          navigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          foregroundColor: tripInk,
          elevation: 0,
          leading: CloseButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          actions: [
            if (widget.memo != null)
              IconButton(onPressed: _delete, tooltip: tr('Delete'), icon: const Icon(Icons.delete_outline_rounded)),
            const SizedBox(width: 8),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
            child: FilledButton(onPressed: _save, style: tripPrimary(height: 54), child: TripLabel(tr('Save'))),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                Semantics(
                  button: true,
                  label: tr('Emoji'),
                  child: InkWell(
                    onTap: () async {
                      final picked = await pickEmoji(context, chosen: _emoji);
                      if (picked != null && mounted) setState(() => _emoji = picked.isEmpty ? null : picked);
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
                      child: (_emoji ?? tag?.emoji ?? '').isEmpty
                          ? Icon(Icons.add_reaction_outlined, color: color, size: 27)
                          : Text(_emoji ?? tag!.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 32, height: 1.15)),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: TextField(
                    controller: _title,
                    autofocus: widget.memo == null,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 2,
                    minLines: 1,
                    style: TripText.section,
                    decoration: InputDecoration(
                      hintText: tr('Title'),
                      hintStyle: TripText.section.copyWith(color: const Color(0xFFA9B2BF)),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in look.tags)
                  CalChip(
                    label: '${t.emoji} ${tr(t.name)}'.trim(),
                    color: t.color,
                    selected: _tag == t.id,
                    onTap: () => setState(() {
                      _tag = _tag == t.id ? null : t.id;
                      if (_tag == 'birthday' && widget.memo == null) _yearly = true;
                    }),
                  ),
                CalChip(
                  label: tr('Edit labels'),
                  icon: Icons.tune_rounded,
                  color: tripMuted,
                  selected: false,
                  onTap: () => showTags(context),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _group([
              _row(Icons.event_rounded, tr('Starts'), tripDates(_start, null), () => _pickDay(end: false)),
              _row(Icons.event_available_rounded, tr('Ends'), _end == null ? tr('Same day') : tripDates(_end, null),
                  () => _pickDay(end: true), onClear: _end == null ? null : () => setState(() => _end = null)),
              _row(Icons.schedule_rounded, tr('Time'), _time == null ? tr('All day') : _shownTime(context), _pickTime,
                  onClear: _time == null ? null : () => setState(() => _time = null)),
            ]),
            const SizedBox(height: 12),
            _group([
              _switch(Icons.repeat_rounded, tr('Every year'), _yearly, (v) => setState(() => _yearly = v)),
              _switch(Icons.hourglass_bottom_rounded, tr('Count down to it'), _countdown, (v) => setState(() => _countdown = v)),
            ]),
            const SizedBox(height: 12),
            _group([
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Icon(Icons.place_outlined, color: tripMuted, size: 22),
                    const SizedBox(width: 14),
                    Expanded(
                      child: TextField(
                        controller: _place,
                        style: TripText.body,
                        decoration: InputDecoration(hintText: tr('Place'), hintStyle: TripText.meta.copyWith(fontSize: 16), border: InputBorder.none),
                      ),
                    ),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 12),
            _group([
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: TextField(
                  controller: _content,
                  minLines: 4,
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  style: TripText.body,
                  decoration: InputDecoration(
                    hintText: tr('What happened, or what is planned?'),
                    hintStyle: TripText.meta.copyWith(fontSize: 16),
                    hintMaxLines: 2,
                    border: InputBorder.none,
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 18),
            TripPhotoPicker(
              photos: _photos,
              onAdd: _addPhotos,
              onRemove: (p) {
                if (_addedPhotos.remove(p)) {
                  unawaited(deletePhoto(p).catchError((Object _) {}));
                }
                setState(() => _photos = [for (final o in _photos) if (o != p) o]);
              },
            ),
            const SizedBox(height: 22),
            Text(tr('Color'), style: TripText.button),
            const SizedBox(height: 10),
            CalColors(chosen: _color, onPick: (c) => setState(() => _color = c)),
          ],
        ),
      ),
    );
  }

  String _shownTime(BuildContext context) {
    final p = _time!.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])).format(context);
  }

  Widget _group(List<Widget> rows) => Material(
    color: tripPaper,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: Column(children: rows),
  );

  Widget _row(IconData icon, String name, String value, VoidCallback onTap, {VoidCallback? onClear}) => InkWell(
    onTap: onTap,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: 16, end: onClear == null ? 16 : 4),
        child: Row(
          children: [
            Icon(icon, color: tripMuted, size: 22),
            const SizedBox(width: 14),
            Expanded(child: Text(name, style: TripText.meta.copyWith(fontSize: 15.5))),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: Text(value, textAlign: TextAlign.end, style: TripText.button)),
            if (onClear != null)
              IconButton(onPressed: onClear, tooltip: tr('Clear'), icon: const Icon(Icons.close_rounded, size: 19, color: tripMuted)),
          ],
        ),
      ),
      ),
    ),
  );

  Widget _switch(IconData icon, String name, bool value, ValueChanged<bool> onChanged) => CalSwitch(
    icon: icon, name: name, value: value, onChanged: onChanged,
  );
}
