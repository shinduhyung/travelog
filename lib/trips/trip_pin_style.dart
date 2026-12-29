import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Something the traveller picked for the maps, kept on this phone.
class _Kept<T> extends ValueNotifier<T> {
  _Kept(this.key, super.value, T? Function(Object? saved) read) {
    SharedPreferences.getInstance().then((prefs) {
      if (!_picked) value = read(prefs.get(key)) ?? value;
    }).ignore();
  }

  final String key;
  bool _picked = false;

  Future<void> pick(T now, Object saved) async {
    _picked = true;
    value = now;
    final prefs = await SharedPreferences.getInstance();
    await switch (saved) {
      bool _ => prefs.setBool(key, saved),
      double _ => prefs.setDouble(key, saved),
      _ => prefs.setString(key, '$saved'),
    };
  }
}

/// How places are marked on the trip maps.
enum TripPinStyle {
  photo('Photo', hangs: true),
  sticker('Sticker', hangs: true),
  round('Round'),
  arch('Arch', hangs: true),
  stamp('Stamp', hangs: true),
  flag('Flag'),
  numbers('Numbers'),
  nights('Nights'),
  names('Names'),
  dots('Dots');

  const TripPinStyle(this.label, {this.hangs = false});

  final String label;

  /// A picture on a thread; the others stand on their place.
  final bool hangs;

  String get preview => 'assets/map_themes/pin_$name.webp';

  static final _chosen = _Kept<TripPinStyle>('trip_pin_style', photo, (s) => values.asNameMap()[s]);
  static ValueNotifier<TripPinStyle> get chosen => _chosen;
  static Future<void> choose(TripPinStyle style) => _chosen.pick(style, style.name);
}

/// How the ways between them are drawn.
enum TripLineStyle {
  ribbon('Ribbon'),
  solid('Solid'),
  colors('Colors'),
  dashes('Dashes'),
  dots('Dots'),
  arrows('Arrows'),
  arc('Arc'),
  rail('Rail'),
  metro('Metro'),
  fine('Fine');

  const TripLineStyle(this.label);

  final String label;

  String get preview => 'assets/map_themes/line_$name.webp';

  static final _chosen = _Kept<TripLineStyle>('trip_line_style', ribbon, (s) => values.asNameMap()[s]);
  static ValueNotifier<TripLineStyle> get chosen => _chosen;
  static Future<void> choose(TripLineStyle style) => _chosen.pick(style, style.name);
}

/// Whether the plane, train or car of a leg shows on its line.
/// How a trip plays on its map.
abstract final class TripPlayback {
  static final _byNights = _Kept<bool>('trip_play_by_nights', true, (s) => s is bool ? s : null);
  static final _speed = _Kept<double>('trip_play_speed', 1, (s) => s is double && s >= slowest && s <= fastest ? s : null);

  /// Whether longer stays rest longer, or every stop takes the same.
  static ValueNotifier<bool> get byNights => _byNights;

  /// 1 is as it always was; 2 takes half the time.
  static ValueNotifier<double> get speed => _speed;
  static const slowest = .4, fastest = 2.5;
  static final changes = Listenable.merge([_byNights, _speed]);

  static Future<void> stayByNights(bool on) => _byNights.pick(on, on);
  static Future<void> run(double speed) => _speed.pick(speed, speed);

  static int ms(num at1) => (at1 / _speed.value).round();
}

abstract final class TripRideIcons {
  static final _shown = _Kept<bool>('trip_ride_icons', true, (s) => s is bool ? s : null);
  static ValueNotifier<bool> get shown => _shown;
  static Future<void> show(bool on) => _shown.pick(on, on);
}
