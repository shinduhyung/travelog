import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/trips/trip_pin_style.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _nasa = 'https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/';
const _nasaCredit = 'Imagery: NASA EOSDIS GIBS';

/// The look of the maps in the trip logs. The first one is the default.
enum TripMapStyle {
  countries('Countries', sea: Color(0xFFDFF1F4), land: Colors.white, line: Color(0xFFD3E2E8), shore: Color(0xFFCBE4EA)),
  sunset(
    'Sunset',
    sea: Color(0xFF9DB3DF),
    url: '${_nasa}ASTER_GDEM_Greyscale_Shaded_Relief/default/GoogleMapsCompatible_Level12/{z}/{y}/{x}.jpeg',
    zoom: 12,
    credit: _nasaCredit,
    land: Color(0xFFE8B7A6),
    line: Color(0xFFFFF7EE),
  ),
  earth(
    'Satellite',
    sea: Color(0xFF14305E),
    url: '${_nasa}BlueMarble_ShadedRelief_Bathymetry/default/GoogleMapsCompatible_Level8/{z}/{y}/{x}.jpeg',
    zoom: 8,
    credit: _nasaCredit,
    dark: true,
  ),
  lights(
    'City lights',
    sea: Color(0xFF05060F),
    url: '${_nasa}VIIRS_Black_Marble/default/2016-01-01/GoogleMapsCompatible_Level8/{z}/{y}/{x}.png',
    zoom: 8,
    credit: _nasaCredit,
    dark: true,
  ),
  night('Night', sea: Color(0xFF0B1830), land: Color(0xFF27406D), line: Color(0xFF41609A), shore: Color(0xFF152C53), dark: true),
  paper('Paper', sea: Color(0xFFC4E4EE), land: Color(0xFFF4E9D0), line: Color(0xFFD9C49A), shore: Color(0xFFDDF0F4)),
  dots('Dots', sea: Color(0xFFFBFAF7), land: Color(0xFFB9C6DC)),

  // Globes, in the looks of the flight maps.
  globeNight('Night Globe', sea: Color(0xFF070A17), land: Color(0xFF2E3A66), line: Color(0xFF4A5A96), dark: true, globe: true),
  globeDay('Blue Marble', sea: Color(0xFFEAF3FC), land: Color(0xFF9CCC65), line: Colors.white, globe: true),
  globeEarth('Satellite Globe', sea: Color(0xFF03060D), dark: true, globe: true);

  const TripMapStyle(this.label, {required this.sea, this.url, this.zoom = 0, this.credit = '', this.land, this.line, this.shore, this.dark = false, this.globe = false});

  final String label;
  final Color sea;

  /// Tiles of a map service; without them the app draws its own countries.
  final String? url;

  /// The closest view the service has.
  final int zoom;
  final String credit;
  final Color? land, line, shore;
  final bool dark;

  /// Drawn by TripGlobeMap instead of on a flat map.
  final bool globe;

  /// The look where only a flat map can be used, as while editing.
  TripMapStyle get flat => switch (this) {
    globeNight => night,
    globeDay => countries,
    globeEarth => earth,
    _ => this,
  };

  String get preview => 'assets/map_themes/trip_$name.webp';

  static const _key = 'trip_map_style';
  static ValueNotifier<TripMapStyle>? _chosen;

  /// What the traveller picked on this phone.
  static ValueNotifier<TripMapStyle> get chosen {
    if (_chosen case final c?) return c;
    final c = _chosen = ValueNotifier(countries);
    SharedPreferences.getInstance().then((prefs) {
      c.value = values.asNameMap()[prefs.getString(_key)] ?? c.value;
    }).ignore();
    return c;
  }

  static Future<void> choose(TripMapStyle style) async {
    chosen.value = style;
    await (await SharedPreferences.getInstance()).setString(_key, style.name);
  }
}

/// The ground of a trip map, in the look the traveller picked.
class TripTiles extends StatelessWidget {
  const TripTiles({super.key, this.visited = const {}});

  /// Two-letter codes of the countries of the trip.
  final Set<String> visited;

  /// Tests have no network.
  @visibleForTesting
  static TileProvider Function()? debugProvider;

  /// Greys of the relief, from flat sea to sunlit slope, as dusk colours.
  static const _dusk = ColorFilter.matrix([
    .62, 0, 0, 0, 148, //
    .88, 0, 0, 0, 62, //
    .88, 0, 0, 0, 45, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: TripMapStyle.chosen,
    builder: (context, chosen, _) {
      final style = chosen.flat;
      final tiles = style.url == null
          ? null
          : TileLayer(
              key: ValueKey(style),
              urlTemplate: style.url,
              userAgentPackageName: 'com.ahnlee.jidoapp',
              tileProvider: debugProvider?.call(),
              retinaMode: false,
              maxNativeZoom: style.zoom,
              // Offline the sea colour stays, with the route on it.
              errorTileCallback: (_, _, _) {},
            );
      final own = style.land != null;
      final shapes = own ? _Shapes.of(Provider.of<CountryProvider?>(context)?.allCountries ?? const []) : null;
      final camera = MapCamera.of(context);
      return ColoredBox(
        color: style.sea,
        child: switch ((tiles, shapes)) {
          (final t?, null) => t,
          (final t, final s) => Stack(
            fit: StackFit.expand,
            children: [
              if (t != null) ColoredBox(color: style.land!, child: ColorFiltered(colorFilter: _dusk, child: t)),
              IgnorePointer(
                child: MobileLayerTransformer(child: CustomPaint(painter: _LandPainter(style, s!, camera, visited, filled: t == null))),
              ),
            ],
          ),
        },
      );
    },
  );
}

/// The countries as outlines on a world one unit wide.
class _Shapes {
  _Shapes(List<Country> countries) {
    for (final c in countries) {
      final path = Path()..fillType = PathFillType.evenOdd;
      for (final polygon in c.polygonsData) {
        for (final (i, ring) in polygon.indexed) {
          if (ring.length < 3) continue;
          final points = [
            for (final p in ring)
              Offset(
                (p.longitude + 180) / 360,
                .5 - math.log(math.tan(math.pi / 4 + p.latitude.clamp(-85.0, 85.0) * math.pi / 360)) / (2 * math.pi),
              ),
          ];
          path.addPolygon(points, true);
          if (i == 0) land.addPolygon(points, true);
        }
      }
      list.add((c.isoA2.toUpperCase(), path, path.getBounds()));
    }
  }

  final list = <(String, Path, Rect)>[];
  final land = Path();

  static List<Country>? _source;
  static _Shapes? _last;

  /// Worked out once: there are a hundred thousand points.
  static _Shapes of(List<Country> countries) {
    if (_last case final last? when identical(_source, countries) || _source?.length == countries.length) return last;
    _source = countries;
    return _last = _Shapes(countries);
  }
}

double _world(MapCamera camera) => camera.crs.scale(camera.zoom);

/// Which turns of the world are in view.
Iterable<int> _turns(MapCamera camera, Size size) {
  final world = _world(camera), left = camera.pixelOrigin.x;
  final first = (left / world).floor(), last = ((left + size.width) / world).floor();
  return [for (var i = first; i <= last; i++) i];
}

class _LandPainter extends CustomPainter {
  const _LandPainter(this.style, this.shapes, this.camera, this.visited, {required this.filled});

  final TripMapStyle style;
  final _Shapes shapes;
  final MapCamera camera;
  final Set<String> visited;

  /// False where relief tiles lie below: the sea is painted around the land.
  final bool filled;

  static const _colours = [Color(0xFFFFB84D), Color(0xFFFF8F6B), Color(0xFF63C5B2), Color(0xFF8FA2F2), Color(0xFFF2A0C4)];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final world = _world(camera), origin = camera.pixelOrigin;
    if (!filled) {
      canvas
        ..saveLayer(Offset.zero & size, Paint())
        ..drawColor(style.sea, BlendMode.src);
      for (final turn in _turns(camera, size)) {
        canvas
          ..save()
          ..translate(turn * world - origin.x, -origin.y.toDouble())
          ..scale(world)
          ..drawPath(shapes.land, Paint()..blendMode = BlendMode.clear)
          ..restore();
      }
      canvas.restore();
    }
    for (final turn in _turns(camera, size)) {
      canvas
        ..save()
        ..translate(turn * world - origin.x, -origin.y.toDouble())
        ..scale(world);
      final view = Rect.fromLTWH((origin.x - turn * world) / world, origin.y / world, size.width / world, size.height / world).inflate(12 / world);
      final shown = [for (final s in shapes.list) if (s.$3.overlaps(view)) s];
      Paint stroke(Color c, double width) => Paint()
        ..color = c
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = width / world;

      if (style == TripMapStyle.dots) {
        final land = Path();
        for (final s in shown) {
          land.addPath(s.$2, Offset.zero);
        }
        canvas
          ..clipPath(land)
          ..scale(1 / world)
          ..translate(origin.x - turn * world, origin.y.toDouble());
        const step = 6.6, row = step * .87;
        final x0 = -(origin.x % step), first = (origin.y / row).floor();
        canvas.drawPoints(
          PointMode.points,
          [
            for (var r = first; r * row - origin.y < size.height + row; r++)
              for (var x = x0 + (r.isOdd ? step / 2 : 0); x < size.width + step; x += step) Offset(x, r * row - origin.y),
          ],
          Paint()
            ..color = style.land!
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 4.2,
        );
      } else {
        if (style.shore case final shore?) {
          for (final s in shown) {
            canvas.drawPath(s.$2, stroke(shore, 12));
          }
        }
        if (filled) {
          for (final s in shown) {
            canvas.drawPath(s.$2, Paint()..color = style.land!);
          }
        }
        for (final s in shown) {
          canvas.drawPath(s.$2, stroke(style.line!, 1));
        }
        if (style == TripMapStyle.countries) {
          final codes = visited.toList();
          for (final s in shown) {
            final i = codes.indexOf(s.$1);
            if (i < 0) continue;
            canvas
              ..drawPath(s.$2, Paint()..color = _colours[i % _colours.length])
              ..drawPath(s.$2, stroke(Colors.white, 1.6));
          }
        }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LandPainter old) =>
      old.style != style || old.camera != camera || old.shapes != shapes || old.visited.length != visited.length || !old.visited.containsAll(visited);
}

/// The credit the map services ask for, in small letters.
class TripMapCredit extends StatelessWidget {
  const TripMapCredit({super.key, this.size = 8, this.color, this.align});

  final double size;
  final Color? color;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: TripMapStyle.chosen,
    builder: (_, style, _) => Text(
      style.credit,
      textAlign: align,
      style: TextStyle(fontSize: size, color: color ?? (style.dark ? const Color(0x99FFFFFF) : const Color(0xB30B1A2C))),
    ),
  );
}

/// Opens the choice of map looks.
class TripMapStyleButton extends StatelessWidget {
  const TripMapStyleButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () => showTripMapStyles(context),
    style: tripMapButton,
    tooltip: tr('Map style'),
    icon: const Icon(Icons.layers_outlined, size: 22),
  );
}

Future<void> showTripMapStyles(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  // The map stays in sight, to see what changes.
  barrierColor: const Color(0x14000000),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
  builder: (context) => const _StyleSheet(),
);

class _StyleSheet extends StatefulWidget {
  const _StyleSheet();

  @override
  State<_StyleSheet> createState() => _StyleSheetState();
}

class _StyleSheetState extends State<_StyleSheet> {
  int _tab = 0;
  bool _settings = false;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TripHandle(),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 20, end: 12),
            child: Row(
              children: [
                Expanded(child: Text(tr('Map style'), style: TripText.display.copyWith(fontSize: 26))),
                IconButton(
                  tooltip: tr('Settings'),
                  isSelected: _settings,
                  onPressed: () => setState(() => _settings = !_settings),
                  style: IconButton.styleFrom(
                    backgroundColor: _settings ? tripInk : const Color(0xFFEDF0F5),
                    foregroundColor: _settings ? Colors.white : tripInk,
                  ),
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _settings ? const _PlaySettings() : const SizedBox(width: double.infinity),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFFEDF0F5), borderRadius: BorderRadius.circular(15)),
            child: Row(
              children: [
                for (final (i, label) in const ['Map', 'Pins', 'Lines'].indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == _tab,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _tab = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          constraints: const BoxConstraints(minHeight: 42),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: i == _tab ? Colors.white : const Color(0x00FFFFFF),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: i == _tab ? const [BoxShadow(color: Color(0x240B1A2C), blurRadius: 6, offset: Offset(0, 2))] : null,
                          ),
                          child: Text(tr(label), maxLines: 1, style: TripText.title.copyWith(fontSize: 15, color: i == _tab ? tripInk : tripMuted)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          switch (_tab) {
            0 => _StyleRow(
              key: const ValueKey(0),
              chosen: TripMapStyle.chosen,
              all: TripMapStyle.values,
              look: (s) => (s.label, s.preview, s.sea),
              onPick: TripMapStyle.choose,
            ),
            1 => _StyleRow(
              key: const ValueKey(1),
              chosen: TripPinStyle.chosen,
              all: TripPinStyle.values,
              look: (s) => (s.label, s.preview, const Color(0xFFDFF1F4)),
              onPick: TripPinStyle.choose,
            ),
            _ => _StyleRow(
              key: const ValueKey(2),
              chosen: TripLineStyle.chosen,
              all: TripLineStyle.values,
              look: (s) => (s.label, s.preview, const Color(0xFFDFF1F4)),
              onPick: TripLineStyle.choose,
            ),
          },
        ],
      ),
    ),
  );
}

/// How the trip plays on the map.
class _PlaySettings extends StatelessWidget {
  const _PlaySettings();

  static Widget _switch(IconData icon, String title, String? note, ValueNotifier<bool> on, ValueChanged<bool> set) => ValueListenableBuilder(
    valueListenable: on,
    builder: (context, value, _) => SwitchListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 14, end: 10),
      secondary: Icon(icon, color: tripInk),
      title: Text(title, style: TripText.title.copyWith(fontSize: 16)),
      subtitle: note == null ? null : Text(note, style: TripText.label.copyWith(color: tripMuted)),
      value: value,
      activeTrackColor: tripAccent,
      onChanged: set,
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
    decoration: BoxDecoration(color: const Color(0xFFF5F7FA), borderRadius: BorderRadius.circular(18)),
    clipBehavior: Clip.antiAlias,
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          _switch(Icons.flight_rounded, tr('Transport icons'), null, TripRideIcons.shown, TripRideIcons.show),
          _switch(Icons.bedtime_rounded, tr('Match length of stay'), tr('Longer stays play longer'), TripPlayback.byNights, TripPlayback.stayByNights),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 12),
            child: Row(
              children: [
                const Icon(Icons.speed_rounded, color: tripInk),
                const SizedBox(width: 16),
                Text(tr('Speed'), style: TripText.title.copyWith(fontSize: 16)),
                const SizedBox(width: 12),
                const Expanded(child: _SpeedBar()),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The usual speed is in the middle.
class _SpeedBar extends StatefulWidget {
  const _SpeedBar();

  @override
  State<_SpeedBar> createState() => _SpeedBarState();
}

class _SpeedBarState extends State<_SpeedBar> {
  /// While a finger is on it; the map follows once it lets go.
  double? _held;

  static double _place(double speed) => math.log(speed) / math.log(TripPlayback.fastest);
  static double _speed(double place) => place.abs() < .01 ? 1 : math.pow(TripPlayback.fastest, place).toDouble();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: TripPlayback.speed,
    builder: (context, speed, _) => Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 5,
            activeTrackColor: tripAccent,
            inactiveTrackColor: const Color(0xFFD9DFE8),
            thumbColor: tripAccent,
            overlayColor: tripAccent.withValues(alpha: .14),
            activeTickMarkColor: Colors.white,
            inactiveTickMarkColor: const Color(0xFF9AA6B6),
          ),
          child: Slider(
            min: -1,
            max: 1,
            divisions: 8,
            value: (_held ?? _place(speed)).clamp(-1, 1),
            semanticFormatterCallback: (v) => '${_speed(v).toStringAsFixed(1)}x',
            onChanged: (v) => setState(() => _held = v),
            onChangeEnd: (v) {
              _held = null;
              TripPlayback.run(_speed(v).clamp(TripPlayback.slowest, TripPlayback.fastest));
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final word in const ['Slower', 'Faster'])
              Flexible(child: Text(tr(word), maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.label.copyWith(color: tripMuted))),
          ],
        ),
      ],
    ),
  );
}

/// The looks to pick from, side by side.
class _StyleRow<T> extends StatefulWidget {
  const _StyleRow({super.key, required this.chosen, required this.all, required this.look, required this.onPick});

  final ValueNotifier<T> chosen;
  final List<T> all;
  final (String, String, Color) Function(T) look;
  final void Function(T) onPick;

  @override
  State<_StyleRow<T>> createState() => _StyleRowState<T>();
}

class _StyleRowState<T> extends State<_StyleRow<T>> {
  static const _width = 112.0, _gap = 10.0;

  /// Opens with the picked one in sight.
  late final _scroll = ScrollController(
    initialScrollOffset: math.max(0, (widget.all.indexOf(widget.chosen.value) - 1) * (_width + _gap)),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.chosen,
    builder: (context, chosen, _) => SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, s) in widget.all.indexed)
            Padding(
              padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : _gap),
              child: SizedBox(width: _width, child: _StyleTile(widget.look(s), s == chosen, () => widget.onPick(s))),
            ),
        ],
      ),
    ),
  );
}

class _StyleTile extends StatelessWidget {
  const _StyleTile(this.look, this.chosen, this.onTap);

  final (String, String, Color) look;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: chosen,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 96,
            width: double.infinity,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: chosen ? tripAccent : const Color(0xFFE1E6ED), width: chosen ? 3 : 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Image.asset(look.$2, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: look.$3)),
            ),
          ),
          const SizedBox(height: 6),
          Text(tr(look.$1), maxLines: 2, style: TripText.title.copyWith(fontSize: 14, color: chosen ? tripAccent : tripInk)),
        ],
      ),
    ),
  );
}
