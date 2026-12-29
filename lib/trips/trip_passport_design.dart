import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the passport of a year looks like.
enum PassportStyle {
  night('Night'),
  paper('Paper'),
  gold('Gold'),
  suitcase('Suitcase'),
  airmail('Airmail'),
  pop('Pop');

  const PassportStyle(this.label);

  /// English, put through `tr`.
  final String label;
}

/// How its stickers lie.
enum PassportLayout {
  grid('Grid'),
  scatter('Scatter'),
  big('Big one'),
  // Not "Free": translated as free of charge.
  free('Custom');

  const PassportLayout(this.label);

  final String label;
}

/// The place of a sticker: its middle, its size and its turn. Lengths are in
/// widths of the space for the stickers, so that they fit every screen.
@immutable
class StickerSpot {
  const StickerSpot(this.x, this.y, this.size, this.angle);

  final double x, y, size, angle;

  static StickerSpot? read(Object? v) => v is List && v.length == 4 && v.every((n) => n is num && n.isFinite)
      ? StickerSpot((v[0] as num).toDouble(), (v[1] as num).toDouble(), (v[2] as num).toDouble(), (v[3] as num).toDouble())
      : null;

  List<double> toJson() => [x, y, size, angle];
}

/// The spots of [n] stickers and the height they need.
(List<StickerSpot>, double) arrangeStickers(PassportLayout layout, int n) {
  if (n == 0) return (const [], .3);
  final columns = n <= 4 ? 2 : n <= 9 ? 3 : n <= 16 ? 4 : 5;
  switch (layout) {
    case PassportLayout.scatter:
      final c = math.max(columns, 3);
      final out = <StickerSpot>[];
      var row = 0;
      while (out.length < n) {
        // Rows of c and c - 1 in turn, each row in the middle.
        final m = math.min(row.isEven ? c : c - 1, n - out.length);
        for (var k = 0; k < m; k++) {
          final i = out.length;
          out.add(StickerSpot(.5 + (k - (m - 1) / 2) / c, (row * .93 + .54 + math.sin(i * 1.9) * .05) / c, 1.04 / c, math.sin(i * 3.1 + .6) * .27));
        }
        row++;
      }
      return (out, ((row - 1) * .93 + 1.1) / c);
    case PassportLayout.big:
      if (n == 1) return (const [StickerSpot(.5, .42, .8, -.05)], .84);
      final c = math.max(columns, 3);
      final out = [StickerSpot(1 / c, 1 / c, 1.9 / c, -.05)];
      var cell = 0, rows = 2;
      while (out.length < n) {
        final x = cell % c, y = cell ~/ c;
        cell++;
        if (x < 2 && y < 2) continue;
        final i = out.length;
        out.add(StickerSpot((x + .5) / c, (y + .5) / c, .92 / c, math.sin(i * 2.4 + 1) * .12));
        rows = math.max(rows, y + 1);
      }
      return (out, rows / c);
    case PassportLayout.grid || PassportLayout.free:
      return (
        [
          for (var i = 0; i < n; i++)
            StickerSpot((i % columns + .5) / columns, (i ~/ columns + .5) / columns, .92 / columns, math.sin(i * 2.4 + 1) * .11),
        ],
        (n / columns).ceil() / columns,
      );
  }
}

/// Every city of a year, and those a page shows [first]: where nights were
/// spent. Cities with a sticker of their own come before the others in both.
typedef YearCities = ({List<String> all, List<String> first});

/// What the user made of the passport of a year. Untouched it is the first
/// nine cities in a grid.
@immutable
class PassportDesign {
  const PassportDesign({this.style = PassportStyle.night, this.layout = PassportLayout.grid, this.cities, this.free = const {}, this.tall = 1});

  static const usual = 9;

  final PassportStyle style;
  final PassportLayout layout;

  /// The chosen cities in their order, or null for the first nine.
  final List<String>? cities;

  /// Where stickers were put by hand, the topmost last.
  final Map<String, StickerSpot> free;

  /// The height of the space they were put in.
  final double tall;

  PassportDesign copyWith({PassportStyle? style, PassportLayout? layout, List<String>? cities, Map<String, StickerSpot>? free, double? tall}) => PassportDesign(
    style: style ?? this.style, layout: layout ?? this.layout, cities: cities ?? this.cities, free: free ?? this.free, tall: tall ?? this.tall,
  );

  /// The stickers to show out of the cities of the [year]. A city that has left
  /// the trips since is left out.
  List<String> shown(YearCities year) {
    final kept = cities?.where(year.all.contains).toList() ?? const <String>[];
    return kept.isEmpty ? (year.first.isEmpty ? year.all : year.first).take(usual).toList() : kept;
  }

  /// Every shown city with its spot, the topmost last, and the height.
  (List<(String, StickerSpot)>, double) placed(YearCities year) {
    final names = shown(year);
    if (layout != PassportLayout.free || free.isEmpty) {
      final (spots, height) = arrangeStickers(layout, names.length);
      return ([for (final (i, c) in names.indexed) (c, spots[i])], height);
    }
    final out = [for (final MapEntry(:key, :value) in free.entries) if (names.contains(key)) (key, value)];
    for (final c in names) {
      if (!free.containsKey(c)) out.add((c, _gap([for (final o in out) o.$2])));
    }
    return (out, tall);
  }

  /// The emptiest place left between [taken].
  StickerSpot _gap(List<StickerSpot> taken) {
    final size = taken.isEmpty ? .3 : taken.fold(0.0, (a, s) => a + s.size) / taken.length;
    var best = StickerSpot(.5, tall / 2, size, .05);
    var room = double.negativeInfinity;
    for (var y = size / 2; y <= math.max(size / 2, tall - size / 2); y += .04) {
      for (var x = size / 2; x <= 1 - size / 2; x += .04) {
        var free = double.infinity;
        for (final s in taken) {
          free = math.min(free, math.sqrt(math.pow(s.x - x, 2) + math.pow(s.y - y, 2)) - s.size / 2);
        }
        if (free > room) {
          room = free;
          best = StickerSpot(x, y, size, .05);
        }
      }
    }
    return best;
  }

  /// The same picture, with every sticker free to be moved.
  PassportDesign loosened(YearCities year) {
    final (spots, height) = placed(year);
    return copyWith(layout: PassportLayout.free, free: {for (final (c, s) in spots) c: s}, tall: height);
  }

  /// [city] at [spot], on top of the others.
  PassportDesign moved(String city, StickerSpot spot) => copyWith(
    free: {
      for (final e in free.entries) if (e.key != city) e.key: e.value,
      city: StickerSpot(spot.x.clamp(0.0, 1.0), spot.y.clamp(0.0, tall), spot.size.clamp(.12, .9), spot.angle),
    },
  );

  /// Puts [city] on the page or takes it off; the last one stays.
  PassportDesign toggled(String city, YearCities year) {
    final now = shown(year);
    if (now.contains(city)) return now.length == 1 ? this : copyWith(cities: [for (final c in now) if (c != city) c], free: {...free}..remove(city));
    return copyWith(cities: [...now, city]);
  }

  static String _key(int year) => 'trip_passport_$year';
  static final _known = <int, PassportDesign>{};

  /// What was read or saved before, without waiting.
  static PassportDesign? peek(int year) => _known[year];

  static Future<PassportDesign> load(int year) async {
    if (_known[year] case final d?) return d;
    final text = (await SharedPreferences.getInstance()).getString(_key(year));
    return _known[year] = text == null ? const PassportDesign() : read(text);
  }

  Future<void> save(int year) async {
    _known[year] = this;
    await (await SharedPreferences.getInstance()).setString(_key(year), jsonEncode(toJson()));
  }

  @visibleForTesting
  static void forget() => _known.clear();

  Map<String, Object?> toJson() => {
    'style': style.name, 'layout': layout.name, 'cities': ?cities, 'tall': tall,
    'free': {for (final MapEntry(:key, :value) in free.entries) key: value.toJson()},
  };

  static PassportDesign read(String text) {
    try {
      final m = jsonDecode(text) as Map<String, dynamic>;
      return PassportDesign(
        style: PassportStyle.values.asNameMap()[m['style']] ?? PassportStyle.night,
        layout: PassportLayout.values.asNameMap()[m['layout']] ?? PassportLayout.grid,
        cities: (m['cities'] as List?)?.whereType<String>().toList(),
        tall: ((m['tall'] as num?)?.toDouble() ?? 1).clamp(.2, 6),
        free: {for (final MapEntry(:key, :value) in (m['free'] as Map? ?? const {}).entries) key as String: ?StickerSpot.read(value)},
      );
    } catch (_) {
      return const PassportDesign();
    }
  }
}
