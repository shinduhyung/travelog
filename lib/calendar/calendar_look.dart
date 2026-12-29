import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_style.dart';

/// The colours of the calendar.
class CalSkin {
  const CalSkin(this.id, this.name, {
    required this.paper,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.bands,
    this.dark = false,
  });

  final String id, name;
  final Color paper, card, ink, muted, line, accent;

  /// Trips take these in turn.
  final List<Color> bands;
  final bool dark;

  CalSkin withAccent(Color c) => CalSkin(id, name,
      paper: paper, card: card, ink: ink, muted: muted, line: line, accent: c, bands: bands, dark: dark);

  /// Text on [accent].
  Color get onAccent => on(accent);
  static Color on(Color c) => c.computeLuminance() > .45 ? tripInk : Colors.white;

  static const all = [
    CalSkin('clean', 'Clean',
        paper: Colors.white, card: tripPaper, ink: tripInk, muted: tripMuted, line: tripLine, accent: tripAccent,
        bands: [Color(0xFF2F6FED), Color(0xFFE8623A), Color(0xFF1F9D74), Color(0xFF8A57D8), Color(0xFFD14B83), Color(0xFF1C8FAF)]),
    CalSkin('sand', 'Sand',
        paper: Color(0xFFFBF6EC), card: Color(0xFFF2EADB), ink: Color(0xFF33291E), muted: Color(0xFF76685A), line: Color(0xFFE7DCC9), accent: Color(0xFFB9562F),
        bands: [Color(0xFFB9562F), Color(0xFF5F7A4B), Color(0xFF3E6E80), Color(0xFFA77718), Color(0xFF8C5367), Color(0xFF6A5C9C)]),
    CalSkin('blossom', 'Blossom',
        paper: Color(0xFFFFF6F8), card: Color(0xFFFCE9EE), ink: Color(0xFF3A1F2B), muted: Color(0xFF82616D), line: Color(0xFFF4DAE1), accent: Color(0xFFD94A78),
        bands: [Color(0xFFD94A78), Color(0xFF8C62C9), Color(0xFFDE7845), Color(0xFF4C86C6), Color(0xFF4F9A7B), Color(0xFFAD5A9B)]),
    CalSkin('forest', 'Forest',
        paper: Color(0xFFF4F8F3), card: Color(0xFFE6EFE4), ink: Color(0xFF17291F), muted: Color(0xFF586B5F), line: Color(0xFFD8E4D6), accent: Color(0xFF26784F),
        bands: [Color(0xFF26784F), Color(0xFFA9741A), Color(0xFF2F7690), Color(0xFFB45A3C), Color(0xFF66743A), Color(0xFF6D5C9A)]),
    CalSkin('ocean', 'Ocean',
        paper: Color(0xFFF2F8FC), card: Color(0xFFE1EEF7), ink: Color(0xFF0E2538), muted: Color(0xFF546B7E), line: Color(0xFFD3E3EF), accent: Color(0xFF1473B8),
        bands: [Color(0xFF1473B8), Color(0xFF12897F), Color(0xFFE06B45), Color(0xFF5B62C8), Color(0xFFB2812A), Color(0xFFC05282)]),
    CalSkin('lavender', 'Lavender',
        paper: Color(0xFFF8F6FD), card: Color(0xFFECE7F9), ink: Color(0xFF241C3D), muted: Color(0xFF685F82), line: Color(0xFFE0D9F2), accent: Color(0xFF6F4FD0),
        bands: [Color(0xFF6F4FD0), Color(0xFFC3548F), Color(0xFF3B79C9), Color(0xFF2C8F82), Color(0xFFD0713C), Color(0xFF8D7422)]),
    CalSkin('midnight', 'Midnight', dark: true,
        paper: Color(0xFF0E1626), card: Color(0xFF1A2438), ink: Color(0xFFF3F6FB), muted: Color(0xFF9FABC0), line: Color(0xFF28344B), accent: Color(0xFFFFB454),
        bands: [Color(0xFF5B8DEF), Color(0xFFF0845C), Color(0xFF3FB58E), Color(0xFFA67BEA), Color(0xFFE56E9F), Color(0xFFD3A03C)]),
    CalSkin('ink', 'Ink', dark: true,
        paper: Colors.black, card: Color(0xFF1A1A1C), ink: Colors.white, muted: Color(0xFFA3A3AA), line: Color(0xFF2B2B2F), accent: Color(0xFFFF6A4A),
        bands: [Color(0xFF6E8BFF), Color(0xFFFF7B5A), Color(0xFF44C295), Color(0xFFB98AF2), Color(0xFFEE7AA7), Color(0xFFDDAE4B)]),
  ];
}

/// Colours to choose from for trips, days, labels and the accent.
const calColors = [
  Color(0xFFFF5A36), Color(0xFFE8912D), Color(0xFFD9B21C), Color(0xFF5FA83A), Color(0xFF1F9D74), Color(0xFF1C96B5),
  Color(0xFF2F6FED), Color(0xFF5B5BD6), Color(0xFF8A57D8), Color(0xFFC0489E), Color(0xFFD94A6A), Color(0xFF6B7687),
];

const calStickers = [
  '✈️', '🧳', '🗺️', '🏝️', '🏔️', '🏕️', '🌊', '🌅', '🌸', '🍁', '❄️', '☀️', '🌧️', '🌈',
  '❤️', '⭐', '🎉', '🎂', '🎁', '🎄', '💍', '👶', '🐶', '🐱', '🍕', '🍜', '🍣', '🍷', '☕', '🍦',
  '🎫', '🎢', '🎭', '🎶', '📸', '🏛️', '🛍️', '🚄', '🚗', '🚲', '⛷️', '🏊', '🏃', '💼', '📚', '💊', '😴', '🥳',
];

enum CalView { month, year, timeline }

/// What the inside of a day shows.
enum CalCells { photos, flags, simple }

enum CalShape { rounded, square, circle }

/// A label of the user's own for notes and plans.
class CalTag {
  const CalTag(this.id, this.name, this.emoji, this.color);
  final String id, name, emoji;
  final Color color;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'emoji': emoji, 'color': color.toARGB32()};

  static CalTag? read(Object? j) => j is! Map || j['id'] is! String
      ? null
      : CalTag(j['id'] as String, '${j['name'] ?? ''}', '${j['emoji'] ?? ''}', Color(j['color'] is int ? j['color'] as int : 0xFF6B7687));

  static const starters = [
    CalTag('plan', 'Plan', '📌', Color(0xFF2F6FED)),
    CalTag('booking', 'Booking', '🎫', Color(0xFF8A57D8)),
    CalTag('food', 'Food', '🍽️', Color(0xFFE8912D)),
    CalTag('birthday', 'Birthday', '🎂', Color(0xFFD94A6A)),
    CalTag('diary', 'Diary', '📔', Color(0xFF1F9D74)),
  ];
}

/// Everything about the calendar the user can set.
class CalendarLook {
  const CalendarLook({
    this.skin = 'clean',
    this.accent,
    this.view = CalView.month,
    this.cells = CalCells.photos,
    this.shape = CalShape.rounded,
    this.weekStart = 0,
    this.cover = true,
    this.ribbons = true,
    this.flags = true,
    this.stickers = true,
    this.weekNumbers = false,
    this.memories = true,
    this.hidden = const {},
    this.tags = CalTag.starters,
  });

  final String skin;

  /// In place of the skin's own.
  final int? accent;
  final CalView view;
  final CalCells cells;
  final CalShape shape;

  /// [DateTime.monday]..[DateTime.sunday]; 0 is what the language uses.
  final int weekStart;
  final bool cover, ribbons, flags, stickers, weekNumbers, memories;
  final Set<CalKind> hidden;
  final List<CalTag> tags;

  CalSkin get colors {
    final s = CalSkin.all.firstWhere((s) => s.id == skin, orElse: () => CalSkin.all.first);
    return accent == null ? s : s.withAccent(Color(accent!));
  }

  CalTag? tag(String? id) => tags.where((t) => t.id == id).firstOrNull;

  int get firstWeekday {
    if (weekStart != 0) return weekStart;
    // intl counts from Monday = 0.
    try {
      return DateFormat.yMd(AppLocale.instance.locale.languageCode).dateSymbols.FIRSTDAYOFWEEK + 1;
    } catch (_) {
      return DateTime.sunday;
    }
  }

  CalendarLook copyWith({
    String? skin,
    int? Function()? accent,
    CalView? view,
    CalCells? cells,
    CalShape? shape,
    int? weekStart,
    bool? cover,
    bool? ribbons,
    bool? flags,
    bool? stickers,
    bool? weekNumbers,
    bool? memories,
    Set<CalKind>? hidden,
    List<CalTag>? tags,
  }) => CalendarLook(
    skin: skin ?? this.skin,
    accent: accent == null ? this.accent : accent(),
    view: view ?? this.view,
    cells: cells ?? this.cells,
    shape: shape ?? this.shape,
    weekStart: weekStart ?? this.weekStart,
    cover: cover ?? this.cover,
    ribbons: ribbons ?? this.ribbons,
    flags: flags ?? this.flags,
    stickers: stickers ?? this.stickers,
    weekNumbers: weekNumbers ?? this.weekNumbers,
    memories: memories ?? this.memories,
    hidden: hidden ?? this.hidden,
    tags: tags ?? this.tags,
  );

  Map<String, dynamic> toJson() => {
    'skin': skin,
    'accent': accent,
    'view': view.name,
    'cells': cells.name,
    'shape': shape.name,
    'weekStart': weekStart,
    'cover': cover,
    'ribbons': ribbons,
    'flags': flags,
    'stickers': stickers,
    'weekNumbers': weekNumbers,
    'memories': memories,
    'hidden': [for (final k in hidden) k.name],
    'tags': [for (final t in tags) t.toJson()],
  };

  /// Anything unknown, from a newer version for example, falls back.
  factory CalendarLook.fromJson(Map<String, dynamic> j) {
    const d = CalendarLook();
    T pick<T extends Enum>(List<T> all, Object? name, T other) => all.where((e) => e.name == name).firstOrNull ?? other;
    bool flag(String key, bool other) => j[key] is bool ? j[key] as bool : other;
    final start = j['weekStart'];
    return CalendarLook(
      skin: j['skin'] is String ? j['skin'] as String : d.skin,
      accent: j['accent'] is int ? j['accent'] as int : null,
      view: pick(CalView.values, j['view'], d.view),
      cells: pick(CalCells.values, j['cells'], d.cells),
      shape: pick(CalShape.values, j['shape'], d.shape),
      weekStart: start is int && start >= 0 && start <= 7 ? start : 0,
      cover: flag('cover', d.cover),
      ribbons: flag('ribbons', d.ribbons),
      flags: flag('flags', d.flags),
      stickers: flag('stickers', d.stickers),
      weekNumbers: flag('weekNumbers', d.weekNumbers),
      memories: flag('memories', d.memories),
      hidden: {
        if (j['hidden'] is List)
          for (final n in j['hidden'] as List) ...CalKind.values.where((k) => k.name == n),
      },
      tags: j['tags'] is List ? [for (final t in j['tags'] as List) ?CalTag.read(t)] : d.tags,
    );
  }
}

/// What the user put on one day ("2026-05-03"), month ("2026-05") or trip
/// ("trip|id").
class CalMark {
  const CalMark({this.sticker, this.color, this.cover, this.trusted = false});
  final String? sticker;
  final int? color;

  /// Path of a photo on this phone.
  final String? cover;

  /// The places of the day were visited then, however many there are.
  final bool trusted;

  bool get isEmpty => sticker == null && color == null && cover == null && !trusted;

  Map<String, dynamic> toJson() => {
    if (sticker != null) 'sticker': sticker,
    if (color != null) 'color': color,
    if (cover != null) 'cover': cover,
    if (trusted) 'trusted': true,
  };

  factory CalMark.fromJson(Map<String, dynamic> j) => CalMark(
    sticker: j['sticker'] as String?,
    color: j['color'] is int ? j['color'] as int : null,
    cover: j['cover'] as String?,
    trusted: j['trusted'] == true,
  );
}

IconData calIcon(CalKind k) => switch (k) {
  CalKind.trip => Icons.luggage_rounded,
  CalKind.flight => Icons.flight_rounded,
  CalKind.landmark => Icons.photo_camera_rounded,
  CalKind.unesco => Icons.account_balance_rounded,
  CalKind.airport => Icons.local_airport_rounded,
  CalKind.plan => Icons.route_rounded,
  CalKind.memo => Icons.edit_note_rounded,
};

String calName(CalKind k) => switch (k) {
  CalKind.trip => tr('Trips & visits'),
  CalKind.flight => tr('Flights'),
  CalKind.landmark => tr('Landmarks'),
  CalKind.unesco => tr('World Heritage'),
  CalKind.airport => tr('Airports'),
  CalKind.plan => tr('Itineraries'),
  CalKind.memo => tr('My notes'),
};

/// "December"
String calMonthName(DateTime month) {
  final name = DateFormat('LLLL', AppLocale.instance.locale.languageCode).format(month);
  return name.isEmpty ? name : name[0].toUpperCase() + name.substring(1);
}
