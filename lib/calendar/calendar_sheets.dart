import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_day.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/calendar/calendar_month.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/providers/calendar_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/screens/trip_builder_screen.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_search.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:provider/provider.dart';

Future<T?> showCalSheet<T>(BuildContext context, Widget child, {Color? barrier}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: barrier,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (_) => child,
);

class CalChip extends StatelessWidget {
  const CalChip({super.key, required this.label, required this.color, required this.selected, required this.onTap, this.icon});

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? color : tripPaper,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 42),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 18, color: selected ? CalSkin.on(color) : tripInk), const SizedBox(width: 6)],
                Flexible(
                  child: Text(label, style: TripText.button.copyWith(fontSize: 14.5, color: selected ? CalSkin.on(color) : tripInk)),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Colours in rows; the first takes the choice back.
class CalColors extends StatelessWidget {
  const CalColors({super.key, required this.chosen, required this.onPick, this.clearable = true});

  final int? chosen;
  final ValueChanged<int?> onPick;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    Widget dot(Color? c) {
      final on = c?.toARGB32() == chosen;
      return Semantics(
        button: true,
        selected: on,
        label: c == null ? tr('Automatic') : tr('Color'),
        child: InkResponse(
          onTap: () => onPick(c?.toARGB32()),
          radius: 24,
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c ?? tripPaper,
              border: Border.all(color: on ? tripInk : Colors.transparent, width: 2.5, strokeAlign: 1),
            ),
            child: c == null
                ? const Icon(Icons.auto_mode_rounded, size: 20, color: tripMuted)
                : on
                ? Icon(Icons.check_rounded, size: 21, color: CalSkin.on(c))
                : null,
          ),
        ),
      );
    }

    return Wrap(spacing: 12, runSpacing: 12, children: [if (clearable) dot(null), for (final c in calColors) dot(c)]);
  }
}

class CalSwitch extends StatelessWidget {
  const CalSwitch({super.key, required this.icon, required this.name, required this.value, required this.onChanged, this.note});

  final IconData icon;
  final String name;
  final String? note;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onChanged(!value),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 10, 6),
        child: Row(
          children: [
            Icon(icon, color: tripMuted, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: TripText.button.copyWith(color: tripInk)),
                  if (note != null) Text(note!, style: TripText.label),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(value: value, onChanged: onChanged, activeThumbColor: Colors.white, activeTrackColor: tripInk),
          ],
        ),
      ),
    ),
  );
}

/// An emoji of the list or of the keyboard; "" takes it off, null is closing.
Future<String?> pickEmoji(BuildContext context, {String? chosen}) => showCalSheet<String>(context, _EmojiSheet(chosen));

class _EmojiSheet extends StatelessWidget {
  const _EmojiSheet(this.chosen);
  final String? chosen;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TripHandle(),
          _EmojiField((e) => Navigator.of(context).pop(e)),
          const SizedBox(height: 12),
          EmojiGrid(chosen: chosen, onPick: (e) => Navigator.of(context).pop(e)),
        ],
      ),
    ),
  );
}

class _EmojiField extends StatelessWidget {
  const _EmojiField(this.onPick);
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => TextField(
    onChanged: (t) {
      if (t.trim().isNotEmpty) onPick(t.trim().characters.first);
    },
    style: TripText.body,
    decoration: InputDecoration(
      hintText: tr('Or type any emoji'),
      hintMaxLines: 3,
      hintStyle: TripText.meta.copyWith(fontSize: 15.5),
      prefixIcon: const Icon(Icons.keyboard_rounded, color: tripMuted),
      filled: true,
      fillColor: tripPaper,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    ),
  );
}

class EmojiGrid extends StatelessWidget {
  const EmojiGrid({super.key, this.chosen, required this.onPick});
  final String? chosen;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => GridView.extent(
    maxCrossAxisExtent: 54,
    shrinkWrap: true,
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    children: [
      for (final e in ['', ...calStickers])
        InkWell(
          onTap: () => onPick(e == chosen ? '' : e),
          borderRadius: BorderRadius.circular(15),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(color: e.isNotEmpty && e == chosen ? tripLine : null, borderRadius: BorderRadius.circular(15)),
            child: e.isEmpty
                ? Icon(Icons.block_rounded, color: tripMuted, size: 25, semanticLabel: tr('None'))
                : Text(e, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 27, height: 1.15)),
          ),
        ),
    ],
  );
}

Widget _heading(String text) => Padding(
  padding: const EdgeInsets.only(top: 24, bottom: 11),
  child: Text(text, style: TripText.title),
);

Widget _card(List<Widget> rows) => Material(
  color: tripPaper,
  borderRadius: BorderRadius.circular(18),
  clipBehavior: Clip.antiAlias,
  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
);

Future<String?> _photo() async =>
    (await keepPhoto(await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 88)))?.path;

/// Sticker, colour and picture of a day.
Future<void> decorateDay(BuildContext context, DateTime day) =>
    showCalSheet(context, _Decorate(dayText(day), tripLongDay(day)), barrier: const Color(0x33000000));

/// Colour of a trip.
Future<void> colorTrip(BuildContext context, CalTrip trip) => showCalSheet(
  context,
  _Decorate(trip.id, calTripName(context, trip), onlyColor: true),
  barrier: const Color(0x33000000),
);

class _Decorate extends StatelessWidget {
  const _Decorate(this.id, this.title, {this.onlyColor = false});
  final String id, title;
  final bool onlyColor;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CalendarProvider>();
    final mark = provider.marks[id] ?? const CalMark();
    void set({String? Function()? sticker, int? Function()? color, String? Function()? cover}) => provider.setMark(
      id,
      CalMark(
        sticker: sticker == null ? mark.sticker : sticker(),
        color: color == null ? mark.color : color(),
        cover: cover == null ? mark.cover : cover(),
        trusted: mark.trusted,
      ),
    );
    final cover = mark.cover == null ? null : TripArt.photo(mark.cover!);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .62),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const TripHandle(),
              Text(title, style: TripText.section),
              if (!onlyColor) ...[
                _heading(tr('Sticker')),
                EmojiGrid(chosen: mark.sticker, onPick: (e) => set(sticker: () => e.isEmpty ? null : e)),
                const SizedBox(height: 10),
                _EmojiField((e) => set(sticker: () => e)),
              ],
              _heading(tr('Color')),
              CalColors(chosen: mark.color, onPick: (c) => set(color: () => c)),
              if (!onlyColor) ...[
                _heading(tr('Picture of the day')),
                Row(
                  children: [
                    if (cover != null) ...[
                      ClipRRect(borderRadius: BorderRadius.circular(16), child: ArtImage([cover], width: 72, height: 72, decode: 240)),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          final path = await _photo();
                          if (path != null) set(cover: () => path);
                        },
                        style: tripSecondary(),
                        icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                        label: TripLabel(cover == null ? tr('Choose a photo') : tr('Change photo')),
                      ),
                    ),
                    if (cover != null)
                      IconButton(
                        onPressed: () => set(cover: () => null),
                        tooltip: tr('Remove Photo'),
                        icon: const Icon(Icons.delete_outline_rounded, color: tripMuted),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Customize ────────────────────────────────────────────────────────────

/// The calendar behind the sheet changes at once with every choice.
Future<void> customizeCalendar(BuildContext context, DateTime month) =>
    showCalSheet(context, _Customize(month), barrier: const Color(0x14000000));

class _Customize extends StatelessWidget {
  const _Customize(this.month);
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CalendarProvider>();
    final look = provider.look;
    final set = provider.setLook;
    final monthKey = dayText(month).substring(0, 7);
    final ownCover = provider.marks[monthKey]?.cover != null;
    Widget choices<T>(List<(T, IconData, String)> all, T chosen, ValueChanged<T> onPick) => Row(
      children: [
        for (final (i, (value, icon, name)) in all.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              selected: value == chosen,
              button: true,
              child: Material(
                color: value == chosen ? tripInk : tripPaper,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onPick(value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
                    child: Column(
                      children: [
                        Icon(icon, size: 24, color: value == chosen ? Colors.white : tripInk),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(name, maxLines: 1, style: TripText.label.copyWith(fontSize: 13.5, color: value == chosen ? Colors.white : tripInk)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .58,
      child: Column(
        children: [
          const TripHandle(),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 12, 0),
            child: Row(
              children: [
                Expanded(child: Text(tr('Make it yours'), style: TripText.section)),
                TextButton(
                  onPressed: () => set(CalendarLook(tags: look.tags)),
                  style: TextButton.styleFrom(foregroundColor: tripMuted),
                  child: Text(tr('Reset')),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                _heading(tr('Theme')),
                SizedBox(
                  height: 116,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: CalSkin.all.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => _SkinCard(
                      CalSkin.all[i],
                      selected: look.skin == CalSkin.all[i].id,
                      onTap: () => set(look.copyWith(skin: CalSkin.all[i].id, accent: () => null)),
                    ),
                  ),
                ),
                _heading(tr('Accent color')),
                CalColors(chosen: look.accent, onPick: (c) => set(look.copyWith(accent: () => c))),
                _heading(tr('Days show')),
                choices([
                  (CalCells.photos, Icons.photo_library_rounded, tr('Photos')),
                  (CalCells.flags, Icons.flag_circle_rounded, tr('Flags')),
                  (CalCells.simple, Icons.grain_rounded, tr('Simple')),
                ], look.cells, (v) => set(look.copyWith(cells: v))),
                const SizedBox(height: 10),
                choices([
                  (CalShape.rounded, Icons.rounded_corner_rounded, tr('Rounded')),
                  (CalShape.square, Icons.crop_square_rounded, trAs('Square', 'shape')),
                  (CalShape.circle, Icons.circle_outlined, tr('Round')),
                ], look.shape, (v) => set(look.copyWith(shape: v))),
                const SizedBox(height: 12),
                _card([
                  CalSwitch(icon: Icons.view_timeline_rounded, name: tr('Trip ribbons'), value: look.ribbons, onChanged: (v) => set(look.copyWith(ribbons: v))),
                  CalSwitch(icon: Icons.flag_rounded, name: tr('Flag on arrival'), value: look.flags, onChanged: (v) => set(look.copyWith(flags: v))),
                  CalSwitch(icon: Icons.emoji_emotions_rounded, name: tr('Stickers'), value: look.stickers, onChanged: (v) => set(look.copyWith(stickers: v))),
                  CalSwitch(icon: Icons.history_rounded, name: tr('On this day'), value: look.memories, onChanged: (v) => set(look.copyWith(memories: v))),
                  CalSwitch(icon: Icons.format_list_numbered_rounded, name: tr('Week numbers'), value: look.weekNumbers, onChanged: (v) => set(look.copyWith(weekNumbers: v))),
                ]),
                _heading(tr('Month cover')),
                _card([
                  CalSwitch(icon: Icons.panorama_rounded, name: tr('Show a cover'), value: look.cover, onChanged: (v) => set(look.copyWith(cover: v))),
                ]),
                if (look.cover) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            final path = await _photo();
                            if (path != null) await provider.setMark(monthKey, CalMark(cover: path));
                          },
                          style: tripSecondary(),
                          icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                          label: TripLabel(tr('Photo for {0}').replaceAll('{0}', calMonthName(month))),
                        ),
                      ),
                      if (ownCover)
                        IconButton(
                          onPressed: () => provider.setMark(monthKey, null),
                          tooltip: tr('Remove Photo'),
                          icon: const Icon(Icons.delete_outline_rounded, color: tripMuted),
                        ),
                    ],
                  ),
                ],
                _heading(tr('Week starts on')),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (value, name) in [
                      (0, tr('Automatic')),
                      (DateTime.sunday, tripWeekday(DateTime(2024, 1, 7))),
                      (DateTime.monday, tripWeekday(DateTime(2024, 1, 1))),
                      (DateTime.saturday, tripWeekday(DateTime(2024, 1, 6))),
                    ])
                      CalChip(label: name, color: tripInk, selected: look.weekStart == value, onTap: () => set(look.copyWith(weekStart: value))),
                  ],
                ),
                _heading(tr('Open with')),
                choices([
                  (CalView.month, Icons.calendar_view_month_rounded, tr('Month')),
                  (CalView.year, Icons.apps_rounded, tr('Year')),
                  (CalView.timeline, Icons.view_agenda_rounded, tr('Timeline')),
                ], look.view, (v) => set(look.copyWith(view: v))),
                _heading(tr('Show on the calendar')),
                _card([
                  for (final k in CalKind.values)
                    CalSwitch(
                      icon: calIcon(k),
                      name: calName(k),
                      value: !look.hidden.contains(k),
                      onChanged: (v) => set(look.copyWith(hidden: v ? ({...look.hidden}..remove(k)) : {...look.hidden, k})),
                    ),
                ]),
                _heading(tr('My labels')),
                const _TagList(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkinCard extends StatelessWidget {
  const _SkinCard(this.skin, {required this.selected, required this.onTap});
  final CalSkin skin;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: tr(skin.name),
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 74,
            height: 84,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: skin.paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? tripInk : tripLine, width: selected ? 2.6 : 1.4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 26, height: 7, decoration: BoxDecoration(color: skin.ink, borderRadius: BorderRadius.circular(4))),
                const SizedBox(height: 7),
                for (var r = 0; r < 3; r++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        for (var i = 0; i < 4; i++)
                          Expanded(
                            child: Container(
                              height: 11,
                              margin: const EdgeInsets.only(right: 3),
                              decoration: BoxDecoration(
                                color: r == 1 && i == 1 ? skin.accent : r == 2 && i < 3 ? skin.bands[i] : skin.card,
                                borderRadius: BorderRadius.circular(3.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          SizedBox(
            width: 74,
            height: 22,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(tr(skin.name),
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TripText.label.copyWith(color: selected ? tripInk : tripMuted, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
            ),
          ),
        ],
      ),
    ),
  );
}

// ─── Labels ───────────────────────────────────────────────────────────────

Future<void> showTags(BuildContext context) => showCalSheet(
  context,
  const SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [TripHandle(), _TagList()]),
    ),
  ),
);

class _TagList extends StatelessWidget {
  const _TagList();

  @override
  Widget build(BuildContext context) {
    final look = context.watch<CalendarProvider>().look;
    return _card([
      for (final t in look.tags)
        ListTile(
          onTap: () => showCalSheet<void>(context, _TagEditor(t)),
          leading: CircleAvatar(
            radius: 19,
            backgroundColor: t.color.withValues(alpha: .18),
            child: Text(t.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 18)),
          ),
          title: Text(tr(t.name), style: TripText.button),
          trailing: Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: t.color)),
        ),
      ListTile(
        onTap: () => showCalSheet<void>(context, const _TagEditor(null)),
        leading: const CircleAvatar(radius: 19, backgroundColor: Colors.white, child: Icon(Icons.add_rounded, color: tripInk)),
        title: Text(tr('New label'), style: TripText.button),
      ),
    ]);
  }
}

class _TagEditor extends StatefulWidget {
  const _TagEditor(this.tag);
  final CalTag? tag;

  @override
  State<_TagEditor> createState() => _TagEditorState();
}

class _TagEditorState extends State<_TagEditor> {
  late final _name = TextEditingController(text: widget.tag == null ? '' : tr(widget.tag!.name));
  late String _emoji = widget.tag?.emoji ?? '⭐';
  late int _color = (widget.tag?.color ?? calColors[6]).toARGB32();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _store(CalTag? tag) {
    final provider = context.read<CalendarProvider>();
    final all = [...provider.look.tags];
    final i = widget.tag == null ? -1 : all.indexWhere((t) => t.id == widget.tag!.id);
    if (tag == null) {
      if (i != -1) all.removeAt(i);
    } else if (i == -1) {
      all.add(tag);
    } else {
      all[i] = tag;
    }
    provider.setLook(provider.look.copyWith(tags: all));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TripHandle(),
          Row(
            children: [
              InkWell(
                onTap: () async {
                  final e = await pickEmoji(context, chosen: _emoji);
                  if (e != null && mounted) setState(() => _emoji = e);
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Color(_color).withValues(alpha: .16), borderRadius: BorderRadius.circular(18)),
                  child: _emoji.isEmpty
                      ? Icon(Icons.add_reaction_outlined, semanticLabel: tr('Emoji'), color: Color(_color))
                      : Text(_emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 28, height: 1.15)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _name,
                  autofocus: widget.tag == null,
                  style: TripText.title,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(hintText: tr('Label name'), hintStyle: TripText.title.copyWith(color: const Color(0xFFA9B2BF)), border: InputBorder.none),
                ),
              ),
              if (widget.tag != null)
                IconButton(onPressed: () => _store(null), tooltip: tr('Delete'), icon: const Icon(Icons.delete_outline_rounded, color: tripMuted)),
            ],
          ),
          const SizedBox(height: 18),
          CalColors(chosen: _color, clearable: false, onPick: (c) => setState(() => _color = c!)),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _name.text.trim().isEmpty
                ? null
                : () {
                    final typed = _name.text.trim(), old = widget.tag;
                    _store(CalTag(
                      old?.id ?? context.read<CalendarProvider>().newId(),
                      // An untouched name stays the one that can be translated.
                      old != null && typed == tr(old.name) ? old.name : typed,
                      _emoji,
                      Color(_color),
                    ));
                  },
            style: tripPrimary(),
            child: TripLabel(tr('Save')),
          ),
        ],
      ),
    ),
  );
}

// ─── Add ──────────────────────────────────────────────────────────────────

/// All that can be put on [day]. A place or city picked here is also saved as
/// a visit, so the map and the statistics know about it.
Future<void> addToDay(BuildContext context, DateTime day) async {
  final choice = await showCalSheet<String>(
    context,
    SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TripHandle(),
            Text(tripLongDay(day), style: TripText.section),
            const SizedBox(height: 14),
            for (final (id, icon, color, name, note) in [
              ('note', Icons.edit_note_rounded, const Color(0xFF2F6FED), tr('Note or event'), tr('With time, photos and a label')),
              ('place', Icons.photo_camera_rounded, const Color(0xFFE8912D), tr('Place I visited'), tr('Landmarks and World Heritage')),
              ('city', Icons.location_city_rounded, const Color(0xFF1F9D74), tr('City I was in'), tr('Saved to your visited cities')),
              ('flight', Icons.flight_rounded, const Color(0xFF2F9BE8), tr('Flight'), tr('Add it to your flight log')),
              ('trip', Icons.route_rounded, const Color(0xFF8A57D8), tr('Trip'), tr('Tap your cities together')),
              ('style', Icons.auto_awesome_rounded, const Color(0xFFD94A6A), tr('Sticker or color'), tr('Decorate this day')),
            ])
              Builder(
                builder: (context) => InkWell(
                  onTap: () => Navigator.of(context).pop(id),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(15)),
                          child: Icon(icon, color: color, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [Text(name, style: TripText.button), Text(note, style: TripText.meta)],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  final navigator = Navigator.of(context);
  switch (choice) {
    case 'note':
      editMemo(context, day: day);
    case 'place':
      await _addPlace(context, day);
    case 'city':
      await _addCity(context, day);
    case 'flight':
      navigator.push(MaterialPageRoute<void>(builder: (_) => AddFlightLogScreen(initialDate: day)));
    case 'trip':
      navigator.push(MaterialPageRoute<void>(builder: (_) => TripBuilderScreen(start: day)));
    case 'style':
      await decorateDay(context, day);
  }
}

/// Names that start with the words come first, better known places before
/// others.
List<T> _search<T>(Iterable<T> all, String query, String Function(T) name, int Function(T) rank) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final hits = <(int, int, T)>[];
  for (final e in all) {
    final own = name(e).toLowerCase(), local = tr(name(e)).toLowerCase();
    if (!own.contains(q) && !local.contains(q)) continue;
    hits.add((own.startsWith(q) || local.startsWith(q) ? 0 : 1, rank(e), e));
  }
  hits.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2.compareTo(b.$2));
  return [for (final h in hits.take(40)) h.$3];
}

/// From now on every place saved on [day] shows there.
Future<void> trustDay(CalendarProvider calendar, DateTime day) async {
  final m = calendar.marks[dayText(day)] ?? const CalMark();
  if (!m.trusted) {
    await calendar.setMark(dayText(day), CalMark(sticker: m.sticker, color: m.color, cover: m.cover, trusted: true));
  }
}

Future<void> _addPlace(BuildContext context, DateTime day) async {
  final sights = context.read<LandmarksProvider>(), sites = context.read<UnescoProvider>();
  final calendar = context.read<CalendarProvider>();
  final messenger = ScaffoldMessenger.of(context);
  int rank(int r) => r <= 0 ? 1 << 30 : r;
  final place = await showTripSearch<Object>(
    context,
    hint: tr('Search landmarks'),
    find: (q) => [
      for (final l in _search(sights.allLandmarks, q, (l) => l.name, (l) => rank(l.global_rank)).take(30))
        TripChoice(l, l.name, subtitle: placeName(l.city), leading: _thumb(placeArt(l, thumb: true), Icons.photo_camera_rounded)),
      for (final s in _search(sites.allSites, q, (s) => s.displayName, (_) => 0).take(12))
        TripChoice(s, s.displayName, subtitle: tr('World Heritage'), leading: _thumb(placeArt(s), Icons.account_balance_rounded)),
    ],
  );
  if (place is Landmark) await sights.addVisitDate(place.name, date: day);
  if (place is UnescoSite) await sites.addVisitDate(place.name, date: day);
  if (place != null) {
    await trustDay(calendar, day);
    messenger.showSnackBar(SnackBar(content: Text(tr('Added to {0}').replaceAll('{0}', tripDay(day)))));
  }
}

Future<void> _addCity(BuildContext context, DateTime day) async {
  final cities = context.read<CityProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final name = await showTripSearch<String>(
    context,
    hint: tr('Search cities'),
    find: (q) => [
      for (final c in _search(cities.allCities, q, (c) => c.name, (c) => -c.population))
        TripChoice(c.name, placeName(c.name), subtitle: tr(c.country), leading: _thumb([?TripArt.painting(c.name, iso: c.countryIsoA2, thumb: true)], Icons.location_city_rounded)),
    ],
  );
  if (name == null) return;
  await cities.addVisitWithDetails(name, arrival: day, departure: day, userDefinedDuration: 1);
  messenger.showSnackBar(SnackBar(content: Text(tr('Added to {0}').replaceAll('{0}', tripDay(day)))));
}

Widget _thumb(List<ImageProvider> art, IconData icon) => ClipRRect(
  borderRadius: BorderRadius.circular(13),
  child: ArtImage(
    art,
    width: 48,
    height: 48,
    decode: 160,
    fallback: ColoredBox(color: tripPaper, child: SizedBox.square(dimension: 48, child: Icon(icon, size: 21, color: tripMuted))),
  ),
);

// ─── Places without a real date ───────────────────────────────────────────

/// Puts places that were only ticked off on the days of the trip they fit.
Future<void> matchPlaces(BuildContext context, List<PlaceMatch> matches) => showCalSheet(context, _Matches(matches));

class _Matches extends StatefulWidget {
  const _Matches(this.matches);
  final List<PlaceMatch> matches;

  @override
  State<_Matches> createState() => _MatchesState();
}

class _MatchesState extends State<_Matches> {
  late final _chosen = {...widget.matches};
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final sights = context.read<LandmarksProvider>(), sites = context.read<UnescoProvider>();
    final navigator = Navigator.of(context);
    for (final m in _chosen) {
      final d = m.day;
      switch (m.place) {
        case final Landmark l:
          await sights.updateLandmarkVisit(l.name, m.index, year: d.year, month: d.month, day: d.day);
        case final UnescoSite s:
          await sites.updateLandmarkVisit(s.name, m.index, year: d.year, month: d.month, day: d.day);
      }
    }
    if (navigator.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TripHandle(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Match places to your trips'), style: TripText.section),
                const SizedBox(height: 6),
                Text(
                  tr('You ticked these off without a real date. Each will move to the day you arrived in its city. You can change the day later.'),
                  style: TripText.meta,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final m in widget.matches)
                  CheckboxListTile(
                    value: _chosen.contains(m),
                    onChanged: (v) => setState(() => v! ? _chosen.add(m) : _chosen.remove(m)),
                    activeColor: tripInk,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    secondary: _thumb(placeArt(m.place, thumb: true), Icons.photo_camera_rounded),
                    title: Text(tr(m.name), style: TripText.button),
                    subtitle: Text('${placeName(m.stop.name)} · ${tripDates(m.day, null)}', style: TripText.meta),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: FilledButton(
              onPressed: _chosen.isEmpty || _saving ? null : _save,
              style: tripPrimary(height: 54),
              child: TripLabel(tripCount(_chosen.length, 'Set the date of 1 place', 'Set the dates of {0} places')),
            ),
          ),
        ],
      ),
    ),
  );
}
