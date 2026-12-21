import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/widgets/map_border_style.dart';

/// A [PolygonLayer] whose borders follow the thickness slider in Settings.
/// The borders given in [polygons] are the look at the slider's default.
class BorderedPolygonLayer extends StatefulWidget {
  final List<Polygon> polygons;
  final double maxScale;

  const BorderedPolygonLayer({
    super.key,
    required this.polygons,
    this.maxScale = MapBorderStyle.fullMapScale,
  });

  @override
  State<BorderedPolygonLayer> createState() => _BorderedPolygonLayerState();
}

class _BorderedPolygonLayerState extends State<BorderedPolygonLayer> {
  List<Polygon>? _source;
  MapBorderStyle? _style;
  List<Polygon> _styled = const [];

  List<Polygon> _apply(MapBorderStyle style) {
    if (style.thickness == MapBorderStyle.standard) return widget.polygons;
    if (identical(_source, widget.polygons) && _style == style) return _styled;
    _source = widget.polygons;
    _style = style;
    return _styled = [
      for (final p in widget.polygons)
        Polygon(
          points: p.points,
          holePointsList: p.holePointsList,
          color: p.color,
          borderColor: style.strengthen(p.borderColor),
          borderStrokeWidth: style.width(
            p.borderStrokeWidth,
            maxScale: math.min(
              widget.maxScale,
              MapBorderStyle.scaleFor(p.borderColor),
            ),
          ),
          isFilled: p.isFilled,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: MapBorderStyle.current,
    builder: (context, style, _) => PolygonLayer(polygons: _apply(style)),
  );
}
