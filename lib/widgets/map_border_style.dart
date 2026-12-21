import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color, Colors;
import 'package:shared_preferences/shared_preferences.dart';

/// Border look of the maps, driven by the thickness slider in Settings:
/// 0 draws no borders, [standard] keeps each map's own look and [max] is far
/// thicker and more opaque.
class MapBorderStyle {
  static const prefKey = 'mapBorderThickness';
  static const double standard = 1;
  static const double max = 2;

  /// How many times thicker than its own default a border gets at [max].
  static const double fullMapScale = 6;

  /// Small world previews would turn into solid lines at [fullMapScale].
  static const double previewMapScale = 3;

  /// Light borders match the sea or the page background, so past this they
  /// look like eroded land and swallow islands instead of marking borders.
  static const double lightBorderScale = 3;

  static double scaleFor(Color border) =>
      border.computeLuminance() > 0.5 ? lightBorderScale : fullMapScale;

  final double thickness;

  const MapBorderStyle([this.thickness = standard]);

  factory MapBorderStyle.read(SharedPreferences prefs) => MapBorderStyle(
    (prefs.getDouble(prefKey) ?? standard).clamp(0.0, max),
  );

  static final ValueNotifier<MapBorderStyle> _current = ValueNotifier(
    const MapBorderStyle(),
  );
  static bool _loaded = false;

  /// The saved style. Maps already on screen follow the slider through this.
  static ValueListenable<MapBorderStyle> get current {
    if (!_loaded) {
      _loaded = true;
      SharedPreferences.getInstance().then((prefs) {
        _current.value = MapBorderStyle.read(prefs);
      });
    }
    return _current;
  }

  static Future<void> save(double thickness) async {
    _loaded = true;
    _current.value = MapBorderStyle(thickness);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(prefKey, thickness);
  }

  /// 0 up to the default, 1 at [max].
  double get _extra => (thickness - standard).clamp(0.0, 1.0);

  double width(double normal, {double maxScale = fullMapScale}) =>
      thickness <= standard
      ? normal * thickness
      : normal * lerpDouble(1, maxScale, _extra)!;

  /// Above the default a border also gets more opaque; width alone would
  /// still look faint.
  Color strengthen(Color normal, {double opacity = 1}) => _extra == 0
      ? normal
      : Color.lerp(normal, normal.withValues(alpha: opacity), _extra)!;

  Color color({required bool white}) => white
      ? strengthen(Colors.white70)
      : strengthen(Colors.black26, opacity: 0.87);

  double countryWidth({required bool white}) =>
      width(0.5, maxScale: white ? lightBorderScale : fullMapScale);
  double regionWidth({required bool white}) =>
      width(0.2, maxScale: white ? lightBorderScale : fullMapScale);

  @override
  bool operator ==(Object other) =>
      other is MapBorderStyle && other.thickness == thickness;

  @override
  int get hashCode => thickness.hashCode;
}
