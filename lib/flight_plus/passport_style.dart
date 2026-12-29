// What the owner chose for the passport: cover, paper, and which stamps,
// airports and aircraft are shown. Kept on the phone.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pages with more on them than fits.
enum Shelf {
  stamps('Stamps', 6, 12),
  airports('Airports', 9, 9),
  aircraft('Aircraft', 5, 8);

  const Shelf(this.label, this.usual, this.most);
  final String label;

  /// How many are shown until the owner says otherwise, and at most.
  final int usual, most;
}

enum PickOrder { latest, most, mine }

@immutable
class PickRule {
  const PickRule({this.all = false, required this.count, this.order = PickOrder.latest, this.mine = const []});

  /// As many as the page holds, instead of [count].
  final bool all;
  final int count;
  final PickOrder order;

  /// Names picked by hand, for [PickOrder.mine].
  final List<String> mine;

  PickRule copy({bool? all, int? count, PickOrder? order, List<String>? mine}) =>
      PickRule(all: all ?? this.all, count: count ?? this.count, order: order ?? this.order, mine: mine ?? this.mine);
}

@immutable
class PassportStyle {
  const PassportStyle({
    this.cover = travelog,
    this.pattern = PaperPattern.routes,
    this.tint = PaperTint.iris,
    this.rules = const {},
  });

  /// Our own cover, and the one of the passport chosen in the app.
  static const travelog = 'TRAVELOG', mine = 'MINE';

  /// [travelog], [mine] or a three-letter country.
  final String cover;
  final PaperPattern pattern;
  final PaperTint tint;
  final Map<Shelf, PickRule> rules;

  PickRule rule(Shelf shelf) =>
      rules[shelf] ??
      PickRule(count: shelf.usual, order: shelf == Shelf.stamps ? PickOrder.latest : PickOrder.most);

  PassportStyle copy({String? cover, PaperPattern? pattern, PaperTint? tint, Map<Shelf, PickRule>? rules}) => PassportStyle(
    cover: cover ?? this.cover,
    pattern: pattern ?? this.pattern,
    tint: tint ?? this.tint,
    rules: rules ?? this.rules,
  );

  static const _key = 'flight_passport_style';
  static final current = ValueNotifier(const PassportStyle());

  static Future<void> load() async {
    final text = (await SharedPreferences.getInstance()).getString(_key);
    if (text == null) {
      current.value = const PassportStyle();
      return;
    }
    try {
      final m = jsonDecode(text) as Map<String, dynamic>;
      T named<T extends Enum>(List<T> all, Object? name, T other) =>
          all.firstWhere((v) => v.name == name, orElse: () => other);
      current.value = PassportStyle(
        cover: m['cover'] as String? ?? travelog,
        pattern: named(PaperPattern.values, m['pattern'], PaperPattern.routes),
        tint: named(PaperTint.values, m['tint'], PaperTint.iris),
        rules: {
          for (final shelf in Shelf.values)
            if (m[shelf.name] case final Map<String, dynamic> r)
              shelf: PickRule(
                all: r['all'] == true,
                count: ((r['count'] as num?)?.toInt() ?? shelf.usual).clamp(1, shelf.most),
                order: named(PickOrder.values, r['order'], PickOrder.latest),
                mine: [for (final v in r['mine'] as List? ?? const []) '$v'],
              ),
        },
      );
    } catch (error) {
      debugPrint('passport style: $error');
    }
  }

  static Future<void> save(PassportStyle style) async {
    current.value = style;
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode({
        'cover': style.cover,
        'pattern': style.pattern.name,
        'tint': style.tint.name,
        for (final MapEntry(key: shelf, value: r) in style.rules.entries)
          shelf.name: {'all': r.all, 'count': r.count, 'order': r.order.name, 'mine': r.mine},
      }),
    );
  }
}
