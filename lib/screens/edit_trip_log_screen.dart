import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:image_picker/image_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/trip_log_detail_screen.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/trips/trip_add_gate.dart';
import 'package:jidoapp/trips/trip_photo_picker.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An old draft over the trip as it is now: only what was changed in the draft
/// counts, so dates and photos changed elsewhere since then stay. A draft of a
/// new trip, or one from before 'base' was kept, is taken as a whole.
@visibleForTesting
Map<String, dynamic> mergeTripDraft(Map<String, dynamic> draft, Map<String, dynamic> now) {
  final base = draft['base'];
  if (base is! Map) return draft;
  final had = List<String>.from(base['photos'] as List? ?? const []);
  final kept = List<String>.from(draft['photos'] as List? ?? const []);
  final photos = List<String>.from(now['photos'] as List? ?? const []);
  // The two ends of the dates belong together.
  final dated = draft['start'] != base['start'] || draft['end'] != base['end'] ? draft : now;
  return {
    'title': (draft['title'] != base['title'] ? draft : now)['title'],
    'content': (draft['edited'] == false ? now : draft)['content'],
    'start': dated['start'],
    'end': dated['end'],
    'photos': [
      for (final p in photos) if (!had.contains(p) || kept.contains(p)) p,
      for (final p in kept) if (!had.contains(p) && !photos.contains(p)) p,
    ],
  };
}

class EditTripLogScreen extends StatefulWidget {
  final TripLogEntry? entry;

  const EditTripLogScreen({super.key, this.entry});

  @override
  State<EditTripLogScreen> createState() => _EditTripLogScreenState();
}

class _EditTripLogScreenState extends State<EditTripLogScreen> with TripAdArea {
  final _title = TextEditingController();
  final _notesFocus = FocusNode();
  final _notesScroll = ScrollController();
  late quill.QuillController _notes;
  StreamSubscription<Object?>? _edits;
  Timer? _draftTimer;

  DateTime? _start, _end;
  List<String> _photos = [];
  bool _saving = false, _saved = false, _dirty = false;

  /// Null until the traveller flips the switch: then the text decides.
  bool? _findPlaces;
  late String _originalText, _originalContent;

  TripLogEntry? get _entry => widget.entry;
  String get _draftKey => 'trip_log_draft_${_entry?.id ?? 'new'}';
  String get _content => jsonEncode(_notes.document.toDelta().toJson());

  /// The trip as this screen opened it.
  Map<String, dynamic> get _opened => {
    'title': _entry?.title ?? '',
    'start': _entry?.startDate?.toIso8601String(),
    'end': _entry?.endDate?.toIso8601String(),
    'photos': _entry?.photos ?? const <String>[],
  };
  String get _text => _notes.document.toPlainText().trim();

  /// Reading again is only useful for new text, and must not silently replace
  /// places that came from the visits, or were corrected by hand in a version
  /// that did not keep what the AI had read.
  bool get _wouldReplace => _entry != null && _entry!.found == null && (_entry!.summaryEdited || _entry!.fromVisits);
  bool get _willFindPlaces =>
      _text.isNotEmpty &&
      (_findPlaces ??
          (_entry == null ||
              _text != _originalText && !_wouldReplace));

  @override
  void initState() {
    super.initState();
    final entry = _entry;
    _title.text = entry?.title ?? '';
    _start = entry?.startDate;
    _end = entry?.endDate;
    _photos = [...?entry?.photos];
    _notes = _controller(entry?.content);
    _originalText = _text;
    _originalContent = _content;
    _title.addListener(_changed);
    _watch();
    _restoreDraft();
    if (entry == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) prepareTripVideo(context.read<TripLogProvider>());
      });
    }
  }

  static quill.QuillController _controller(String? content) {
    var document = quill.Document();
    if (content != null && content.isNotEmpty) {
      try {
        document = quill.Document.fromJson(jsonDecode(content) as List);
      } catch (_) {
        document = quill.Document()..insert(0, content);
      }
    }
    return quill.QuillController(
      document: document,
      selection: const TextSelection.collapsed(offset: 0),
    );
  }

  void _watch() {
    _edits?.cancel();
    _edits = _notes.document.changes.listen((_) => _changed());
  }

  void _changed() {
    if (_saved || !mounted) return;
    setState(() => _dirty = true);
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 600), _keepDraft);
  }

  Future<void> _keepDraft() async {
    if (_saved) return;
    final draft = jsonEncode({
      'title': _title.text,
      'content': _content,
      'start': _start?.toIso8601String(),
      'end': _end?.toIso8601String(),
      'photos': _photos,
      if (_entry != null) ...{'base': _opened, 'edited': _content != _originalContent},
    });
    (await SharedPreferences.getInstance()).setString(_draftKey, draft);
  }

  Future<void> _restoreDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_draftKey);
    if (saved == null || !mounted || _dirty) return;
    final Map<String, dynamic> draft;
    try {
      draft = mergeTripDraft(jsonDecode(saved) as Map<String, dynamic>, {..._opened, 'content': _entry?.content});
    } catch (_) {
      return;
    }
    final old = _notes;
    setState(() {
      _title.removeListener(_changed);
      _title.text = draft['title'] as String? ?? '';
      _title.addListener(_changed);
      _notes = _controller(draft['content'] as String?);
      _start = DateTime.tryParse(draft['start'] as String? ?? '');
      _end = DateTime.tryParse(draft['end'] as String? ?? '');
      _photos = List<String>.from(draft['photos'] as List? ?? const []);
      _dirty = true;
      _watch();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    _back = ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      persist: false,
      duration: const Duration(seconds: 6),
      content: Text(tr('Your unsaved text is back.')),
      action: SnackBarAction(label: tr('Discard'), onPressed: _discard),
    ));
  }

  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _back;
  ScaffoldMessengerState? _messenger;
  bool _pickingPhotos = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  Future<void> _discard() async {
    _saved = true;
    _draftTimer?.cancel();
    await (await SharedPreferences.getInstance()).remove(_draftKey);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _back?.close();
    _messenger?.hideCurrentSnackBar();
    _draftTimer?.cancel();
    if (_dirty && !_saved) _keepDraft();
    _edits?.cancel();
    _title.dispose();
    _notes.dispose();
    _notesFocus.dispose();
    _notesScroll.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final firstYear = math.min(1920, _start?.year ?? 1920);
    final lastYear = math.max(now.year + 10, ((_end ?? _start)?.year ?? now.year) + 5);
    final picked = await showAppDateRangePicker(
      context: context,
      initialDateRange: _start == null ? null : DateTimeRange(start: _start!, end: _end ?? _start!),
      firstDate: DateTime(firstYear),
      lastDate: DateTime(lastYear, 12, 31),
    );
    if (picked == null || !mounted) return;
    _start = picked.start;
    _end = picked.end;
    _changed();
  }

  Future<void> _pickPhotos() async {
    if (_pickingPhotos) return;
    _pickingPhotos = true;
    try {
      final picked = await ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 88);
      final kept = [
        for (final p in picked)
          if (await keepPhoto(p) case final k?) k.path,
      ];
      if (kept.isEmpty || !mounted) return;
      _photos = [..._photos, ...kept];
      _changed();
    } on PlatformException catch (e) {
      debugPrint('Trip photo picker failed: $e');
    } finally {
      _pickingPhotos = false;
    }
  }

  /// The first line stands in for a missing title.
  String _titleOrFallback() {
    final title = _title.text.trim();
    if (title.isNotEmpty) return title;
    final line = _text.split('\n').first.trim();
    if (line.isEmpty) return tr('My trip');
    final letters = line.characters;
    return letters.length <= 40 ? line : '${letters.take(40)}…';
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty && _text.isEmpty && _start == null && _photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Add a title, a date or a few words first.'))),
      );
      return;
    }
    setState(() => _saving = true);
    if (_entry == null) {
      final may = await mayAddTrips(context);
      if (!mounted) return;
      if (!may) return setState(() => _saving = false);
    }
    final provider = context.read<TripLogProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final content = _content;
    final analyze = _willFindPlaces;
    try {
      String? created;
      if (_entry == null) {
        created = (await provider.addEntry(
          title: _titleOrFallback(),
          content: content,
          startDate: _start,
          endDate: _end,
          photos: _photos,
          analyze: analyze,
        )).id;
      } else {
        await provider.updateEntry(
          id: _entry!.id,
          title: _titleOrFallback(),
          content: content,
          startDate: _start,
          endDate: _end,
          photos: _photos,
          analyze: analyze,
        );
      }
      _saved = true;
      _draftTimer?.cancel();
      await (await SharedPreferences.getInstance()).remove(_draftKey);
      if (!mounted) return;
      if (created != null) {
        navigator.pushReplacement(MaterialPageRoute(builder: (_) => TripLogDetailScreen(entryId: created!)));
      } else {
        navigator.pop();
      }
    } catch (e) {
      debugPrint('Trip log not saved: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(
        content: Text(tr('The trip could not be saved. Your text is kept; try again.')),
        backgroundColor: Colors.red.shade700,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: tripInk,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: tripPrimary(height: 42),
              child: TripLabel(tr('Save')),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _title,
                          textCapitalization: TextCapitalization.sentences,
                          maxLines: null,
                          style: TripText.display,
                          decoration: InputDecoration(
                            hintText: tr('Name your trip'),
                            hintStyle: TripText.display.copyWith(color: const Color(0xFFA9B3C0)),
                            border: InputBorder.none,
                            isCollapsed: true,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _pickDates,
                          style: tripSecondary(height: 42),
                          icon: const Icon(Icons.calendar_today_rounded, size: 16),
                          label: TripLabel(_start == null ? tr('Add dates') : tripDates(_start, _end), size: 14.5),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: TripPhotoPicker(
                    photos: _photos,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    onAdd: _pickPhotos,
                    onRemove: (path) {
                      _photos = [for (final p in _photos) if (p != path) p];
                      _changed();
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: quill.QuillEditor(
                    controller: _notes,
                    focusNode: _notesFocus,
                    scrollController: _notesScroll,
                    config: quill.QuillEditorConfig(
                      scrollable: false,
                      minHeight: 240,
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 30),
                      customStyles: quill.DefaultStyles(
                        paragraph: _style(TripText.body.copyWith(fontSize: 17)),
                        placeHolder: _style(TripText.body.copyWith(fontSize: 17, color: const Color(0xFF7C8899))),
                      ),
                      placeholder: // Quill puts the hint into JSON as it is, so line breaks go in escaped.
                          '${tr('Where did you go, and when?')}\\n\\n'
                          '${tr('May 3–7 Paris, saw the Louvre. Train to Milan, 2 nights. Then Rome until May 12.')}',
                    ),
                  ),
                ),
              ],
            ),
          ),
          _placesBar(),
        ],
      ),
    );
  }

  quill.DefaultTextBlockStyle _style(TextStyle style) => quill.DefaultTextBlockStyle(
    Theme.of(context).textTheme.bodyMedium!.merge(style),
    quill.HorizontalSpacing.zero,
    quill.VerticalSpacing.zero,
    quill.VerticalSpacing.zero,
    null,
  );

  Widget _placesBar() => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: tripLine)),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: SafeArea(
        top: false,
        child: SwitchListTile(
          value: _willFindPlaces || _entry == null && _findPlaces != false,
          onChanged: (v) => setState(() => _findPlaces = v),
          activeThumbColor: Colors.white,
          activeTrackColor: tripInk,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          title: Text(tr('Draw the route from my text'), style: TripText.title.copyWith(fontSize: 16)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              tr(_wouldReplace
                  ? 'Turning this on replaces the places saved in this trip.'
                  : _entry != null && _entry!.summaryEdited
                  ? 'Places you added or changed stay as they are.'
                  : 'AI sums up your trip from what you write.'),
              style: TripText.label.copyWith(height: 1.35, fontWeight: FontWeight.w400),
            ),
          ),
        ),
      ),
    ),
  );
}
