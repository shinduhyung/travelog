// lib/widgets/drawn_map.dart
//
// 그림 파일 없이 화면에서 바로 그리는 세계 지도(평면 12종, 지구본 12종).
// 나라 지도 테마와 도시 지도가 함께 쓴다.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/trips/trip_orb.dart' show OrbImages;
import 'package:jidoapp/widgets/city_looks.dart';
import 'package:jidoapp/widgets/share_card.dart';
// 국기 그림은 country_flags가 쓰는 것과 같은 파일, 같은 도구로 읽는다.
// ignore: depend_on_referenced_packages
import 'package:jovial_svg/jovial_svg.dart';
import 'package:latlong2/latlong.dart' hide Path;

enum DrawnLook {
  sky(sea: Color(0xFFCFE4F3), land: Color(0xFFFDFCF8), line: Color(0xFF7F96AA), been: Color(0xFFFFCB45)),
  sand(sea: Color(0xFFE3EFF6), land: Color(0xFFF2DFBA), line: Color(0xFFA37D45), been: Color(0xFFE9824A)),
  meadow(sea: Color(0xFFD9EBF6), land: Color(0xFFCBE2B6), line: Color(0xFF6B8F58), been: Color(0xFFFFA94D)),
  slate(sea: Color(0xFF0F1822), land: Color(0xFF33404F), line: Color(0xFF8FA1B5), been: Color(0xFFFFC21A), dark: true),
  mono(sea: Color(0xFFFBC02D), land: Color(0xFFFDDC87), line: Color(0xFF9A7413), been: Color(0xFFFFFFFF)),
  atlas(sea: Color(0xFFDCEBF5), land: Color(0xFFFBE8AE), line: Color(0xFF6F7B90), been: Color(0xFFF6C63F)),
  dusk(sea: Color(0xFF9DB3DF), land: Color(0xFFE8B7A6), line: Color(0xFFFFF7EE), been: Color(0xFFE2573B)),
  dots(sea: Color(0xFFFBFAF7), land: Color(0xFFB9C6DC), line: Color(0x00000000), been: Color(0xFFFF5A36)),
  paper(sea: Color(0xFFC4E4EE), land: Color(0xFFF4E9D0), line: Color(0xFFB79A62), been: Color(0xFFC8503C)),
  blueprint(sea: Color(0xFF123E7C), land: Color(0x14FFFFFF), line: Color(0xFFBFD9FF), been: Color(0xFFFFFFFF), dark: true),
  flags(sea: Color(0xFFEAF1F7), land: Color(0xFFFFFFFF), line: Color(0xFF8795A6), been: Color(0xFFD5DEE8)),
  neon(sea: Color(0xFF0B0718), land: Color(0xFF171029), line: Color(0xFF4A3B78), been: Color(0xFFFF4FA3), dark: true),

  // Trip Logs의 지구본들. 순서는 고르는 창에 나오는 순서.
  continents(sea: Color(0xFFF4F6FB), globe: true),
  glass(sea: Color(0xFFE6E4F5), globe: true),
  marble(sea: Color(0xFFEAF3FC), globe: true),
  lights(sea: Color(0xFF05070F), dark: true, globe: true),
  sunrise(sea: Color(0xFF22386F), dark: true, globe: true),
  earth(sea: Color(0xFF03060D), dark: true, globe: true),
  night(sea: Color(0xFF070A17), dark: true, globe: true),
  antique(sea: Color(0xFFEFE3C8), globe: true),
  raised(sea: Color(0xFFBFE0D2), globe: true),
  stickers(sea: Color(0xFF1D3557), dark: true, globe: true),
  ring(sea: Color(0xFFEFECE5), globe: true),
  foil(sea: Color(0xFF123B34), dark: true, globe: true);

  const DrawnLook({required this.sea, this.land = const Color(0x00000000), this.line = const Color(0x00000000), this.been = const Color(0x00000000), this.dark = false, this.globe = false});

  final Color sea, land, line, been;
  final bool dark, globe;
}

/// 나라 하나의 평면 모양. 좌표는 가로세로 1인 메르카토르 세계.
class _Flat {
  _Flat(this.country, this.fine, this.coarse, this.main, this.bounds, this.middle, this.wide);

  final Country country;
  final Path fine, coarse;

  /// 가장 큰 조각만.
  final Path main;
  final Rect bounds;

  /// 가장 큰 조각의 무게중심과 폭(이름을 쓸 자리).
  final Offset middle;
  final double wide;

  /// 이웃과 겹치지 않는 색 번호.
  int hue = 0;
}

class DrawnShapes {
  DrawnShapes._(List<Country> countries) {
    final corners = <int, Set<int>>{};
    for (final c in countries) {
      final fine = Path()..fillType = PathFillType.evenOdd, coarse = Path()..fillType = PathFillType.evenOdd;
      var best = 0.0, wide = 0.0;
      var middle = Offset.zero;
      var main = Path();
      for (final polygon in c.polygonsData) {
        for (final (i, ring) in polygon.indexed) {
          if (ring.length < 3) continue;
          final all = [for (final p in ring) world(p)];
          final few = <Offset>[all.first];
          for (final p in all) {
            if ((p - few.last).distanceSquared > 1.6e-7) few.add(p);
          }
          fine.addPolygon(all, true);
          if (few.length > 2) coarse.addPolygon(few, true);
          for (final p in ring) {
            final key = ((p.longitude + 180) * 20).round() * 4000 + ((p.latitude + 90) * 20).round();
            (corners[key] ??= {}).add(list.length);
          }
          if (i > 0) continue;
          var a = 0.0, x = 0.0, y = 0.0, lo = 1.0, hi = 0.0;
          for (var j = 0; j < all.length; j++) {
            final p = all[j], q = all[(j + 1) % all.length], k = p.dx * q.dy - q.dx * p.dy;
            a += k;
            x += (p.dx + q.dx) * k;
            y += (p.dy + q.dy) * k;
            lo = math.min(lo, p.dx);
            hi = math.max(hi, p.dx);
          }
          if (a.abs() > best) {
            best = a.abs();
            middle = Offset(x / 3 / a, y / 3 / a);
            wide = hi - lo;
            main = Path()..addPolygon(few, true);
          }
        }
      }
      list.add(_Flat(c, fine, coarse, main, fine.getBounds(), middle, wide));
    }
    final near = [for (final _ in list) <int>{}];
    for (final s in corners.values) {
      if (s.length < 2) continue;
      for (final a in s) {
        near[a].addAll(s);
      }
    }
    final used = List.filled(6, 0), done = <int>{};
    final order = [for (var i = 0; i < list.length; i++) i]..sort((a, b) => near[b].length - near[a].length);
    for (final i in order) {
      final taken = {for (final n in near[i]) if (done.contains(n)) list[n].hue};
      final free = [for (var h = 0; h < 6; h++) if (!taken.contains(h)) h]..sort((a, b) => used[a] - used[b]);
      list[i].hue = free.firstOrNull ?? 0;
      used[list[i].hue]++;
      done.add(i);
    }
  }

  final list = <_Flat>[];

  static Offset world(LatLng p) => Offset(
    (p.longitude + 180) / 360,
    .5 - math.log(math.tan(math.pi / 4 + p.latitude.clamp(-85.0, 85.0) * math.pi / 360)) / (2 * math.pi),
  );

  static List<Country>? _source;
  static DrawnShapes? _last;

  /// 점이 십만 개라 한 번만 계산한다.
  static DrawnShapes of(List<Country> countries) {
    if (_last case final last? when identical(_source, countries) && last.list.length == countries.length) return last;
    _source = countries;
    return _last = DrawnShapes._(countries);
  }

  String? at(LatLng point) {
    var lon = (point.longitude + 180) % 360;
    if (lon < 0) lon += 360;
    final p = world(LatLng(point.latitude, lon - 180));
    for (final s in list) {
      if (s.bounds.contains(p) && s.fine.contains(p)) return s.country.isoA3;
    }
    return null;
  }

  static const pale = [Color(0xFFF9D3C4), Color(0xFFFBE8AE), Color(0xFFCDE8C0), Color(0xFFD6D1F0), Color(0xFFF8CDDC), Color(0xFFC4E4E4)];
  static const deep = [Color(0xFFF0906C), Color(0xFFF6C63F), Color(0xFF86C46A), Color(0xFF9D92DD), Color(0xFFEA82A8), Color(0xFF62BCBC)];

  static const glow = [Color(0xFFFF4FA3), Color(0xFF3DE8FF), Color(0xFFB6FF4A), Color(0xFFFF9A3D), Color(0xFFA98BFF), Color(0xFFFFE94A)];

  /// atlas 지도에서 이 나라의 색(목록에도 같은 색을 쓴다).
  Color atlasColor(String isoA2, {required bool been}) {
    for (final s in list) {
      if (s.country.isoA2 == isoA2) return (been ? deep : pale)[s.hue];
    }
    return pale[1];
  }
}

/// 노을 지형 그림. 한 번 읽어 앱이 떠 있는 동안 쓴다.
class _Relief extends ChangeNotifier {
  static final instance = _Relief();
  ui.Image? image;
  bool _asked = false;

  void ask() {
    if (_asked) return;
    _asked = true;
    () async {
      try {
        final data = await rootBundle.load('assets/map_themes/relief_dusk.webp');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        image = (await codec.getNextFrame()).image;
        codec.dispose();
        notifyListeners();
      } catch (e) {
        _asked = false;
        debugPrint('Relief: $e');
      }
    }();
  }
}

/// 국기 그림. 부탁한 것부터 읽고, 읽히면 다시 그리게 알린다.
class FlagPictures extends ChangeNotifier {
  FlagPictures._();
  static final instance = FlagPictures._();

  final _images = <String, ui.Image>{};
  final _asked = <String>{};

  ui.Image? operator [](String isoA2) {
    final code = isoA2.toLowerCase();
    if (_asked.add(code)) _load(code);
    return _images[code];
  }

  /// 공유 그림처럼 한 번에 다 있어야 할 때.
  Future<void> ready(Iterable<String> codes) async {
    for (final c in codes) {
      this[c];
    }
    for (var i = 0; i < 40 && codes.any((c) => !_images.containsKey(c.toLowerCase()) && !_failed.contains(c.toLowerCase())); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  final _failed = <String>{};

  Future<void> _load(String code) async {
    try {
      final si = await ScalableImage.fromSIAsset(rootBundle, 'packages/country_flags/res/si/$code.si');
      const w = 360, h = 240;
      final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
      canvas.clipRect(const Rect.fromLTWH(0, 0, 360, 240));
      final k = math.max(w / si.viewport.width, h / si.viewport.height);
      canvas
        ..translate((w - si.viewport.width * k) / 2, (h - si.viewport.height * k) / 2)
        ..scale(k);
      si.paint(canvas);
      _images[code] = await recorder.endRecording().toImage(w, h);
      notifyListeners();
    } catch (e) {
      _failed.add(code);
      debugPrint('Flag $code: $e');
    }
  }
}

void _flagIn(Canvas canvas, ui.Image image, Path clip, Rect box) {
  if (box.isEmpty) return;
  final k = math.min(image.width / box.width, image.height / box.height);
  final from = Rect.fromCenter(center: Offset(image.width / 2, image.height / 2), width: box.width * k, height: box.height * k);
  canvas
    ..save()
    ..clipPath(clip)
    ..drawImageRect(image, from, box, Paint()..filterQuality = FilterQuality.medium)
    ..restore();
}

/// 평면 지도를 그린다. [origin]은 화면 왼쪽 위의 세계 픽셀 좌표, [width]는 세계의 픽셀 폭.
void paintDrawnFlat(
  Canvas canvas,
  Size size, {
  required DrawnLook look,
  required DrawnShapes shapes,
  required Offset origin,
  required double width,
  required Set<String> visited,
  Map<String, Color> tints = const {},
  bool borders = true,
  bool names = true,
  bool paintSea = true,
  String? selected,
  double detail = 1,
}) {
  canvas.save();
  canvas.clipRect(Offset.zero & size);
  if (paintSea) canvas.drawRect(Offset.zero & size, Paint()..color = look.sea);
  if (look == DrawnLook.blueprint) {
    // 경위선처럼 지도와 함께 움직이는 모눈
    final step = width / 36, thin = Paint()..color = const Color(0x22BFD9FF)..strokeWidth = detail * .7;
    for (var x = -(origin.dx % step); x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), thin);
    }
    for (var y = -(origin.dy % step); y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
    }
  }
  final relief = look == DrawnLook.dusk ? _Relief.instance.image : null;
  for (var turn = (origin.dx / width).floor(); turn <= ((origin.dx + size.width) / width).floor(); turn++) {
    final shift = Offset(turn * width - origin.dx, -origin.dy);
    canvas
      ..save()
      ..translate(shift.dx, shift.dy)
      ..scale(width);
    final view = Rect.fromLTWH(-shift.dx / width, -shift.dy / width, size.width / width, size.height / width).inflate(6 / width);
    final shown = [for (final s in shapes.list) if (s.bounds.overlaps(view)) s];
    Path of(_Flat s) => width < 3200 ? s.coarse : s.fine;
    Paint pen(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w * detail / width;

    if (relief != null) {
      final land = Path();
      for (final s in shown) {
        land.addPath(of(s), Offset.zero);
      }
      canvas
        ..save()
        ..clipPath(land)
        ..drawImageRect(
          relief,
          Offset.zero & Size(relief.width.toDouble(), relief.height.toDouble()),
          const Rect.fromLTWH(0, 0, 1, 1),
          Paint()..filterQuality = FilterQuality.medium,
        )
        ..restore();
    }
    if (look == DrawnLook.dots) {
      _dots(canvas, size, shown, of, shift, width, visited, tints, look, detail);
      canvas.restore();
      continue;
    }
    // 땅을 모두 칠한 뒤 선을 그어야 이웃 나라가 국경선을 덮지 않는다.
    for (final s in shown) {
      final been = visited.contains(s.country.isoA3);
      var color = been
          ? tints[s.country.isoA3] ?? (look == DrawnLook.atlas ? DrawnShapes.deep[s.hue] : look.been)
          : look == DrawnLook.atlas ? DrawnShapes.pale[s.hue] : look.land;
      if (look == DrawnLook.neon && been) color = Color.alphaBlend((tints[s.country.isoA3] ?? DrawnShapes.glow[s.hue]).withValues(alpha: .2), look.land);
      if (relief != null) {
        if (!been) continue;
        color = color.withValues(alpha: .62);
      }
      canvas.drawPath(of(s), Paint()..color = color);
      if (look == DrawnLook.flags && been && !tints.containsKey(s.country.isoA3)) {
        final flag = FlagPictures.instance[s.country.isoA2];
        if (flag != null) {
          _flagIn(canvas, flag, of(s), s.bounds);
          _flagIn(canvas, flag, s.main, s.main.getBounds());
        }
      }
    }
    if (borders) {
      final line = pen(look.line, math.min(1.15, .55 + width / 3500));
      for (final s in shown) {
        canvas.drawPath(of(s), line);
      }
    }
    if (look == DrawnLook.neon) {
      // 흐림 효과 대신 굵기가 다른 선을 겹쳐 빛이 번지게 한다(움직일 때 가볍다).
      for (final (w, alpha) in const [(7.0, .13), (4.2, .24), (1.7, 1.0)]) {
        for (final s in shown) {
          final iso = s.country.isoA3;
          if (visited.contains(iso)) canvas.drawPath(of(s), pen((tints[iso] ?? DrawnShapes.glow[s.hue]).withValues(alpha: alpha), w));
        }
      }
    }
    for (final s in shown) {
      if (s.country.isoA3 != selected) continue;
      canvas
        ..drawPath(s.fine, pen(look.dark ? Colors.white : const Color(0xFF16202E), 4))
        ..drawPath(s.fine, pen(const Color(0xFFFFC233), 2));
    }
    canvas.restore();
    if (look == DrawnLook.atlas && names) _names(canvas, size, shown, shift, width, detail);
  }
  canvas.restore();
}

void _dots(Canvas canvas, Size size, List<_Flat> shown, Path Function(_Flat) of, Offset shift, double width, Set<String> visited, Map<String, Color> tints, DrawnLook look, double detail) {
  final step = 5.6 * detail, row = step * .87, all = <Offset>[];
  // 점 자리는 지도에 붙어 있어 움직여도 흔들리지 않는다.
  for (var r = (-shift.dy / row).floor(); r * row + shift.dy < size.height + row; r++) {
    for (var x = ((-shift.dx) / step).floor() * step + (r.isOdd ? step / 2 : 0); x + shift.dx < size.width + step; x += step) {
      all.add(Offset(x, r * row));
    }
  }
  final colors = <Color, Path>{};
  for (final s in shown) {
    final been = visited.contains(s.country.isoA3);
    (colors[been ? tints[s.country.isoA3] ?? look.been : look.land] ??= Path()).addPath(of(s), Offset.zero);
  }
  colors.forEach((color, land) {
    canvas
      ..save()
      ..clipPath(land)
      ..scale(1 / width)
      ..drawPoints(ui.PointMode.points, all, Paint()
        ..color = color
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.9 * detail)
      ..restore();
  });
}

final _nameCache = <(String, int), TextPainter>{};
String? _nameLanguage;

void _names(Canvas canvas, Size size, List<_Flat> shown, Offset shift, double width, double detail) {
  // 앱 언어가 바뀌면 이름도 다시 만든다.
  final language = AppLocale.instance.countryName('Germany');
  if (_nameLanguage != language || _nameCache.length > 1500) {
    for (final p in _nameCache.values) {
      p.dispose();
    }
    _nameCache.clear();
    _nameLanguage = language;
  }
  final taken = <Rect>[];
  final order = [...shown]..sort((a, b) => b.wide.compareTo(a.wide));
  for (final s in order) {
    final room = s.wide * width / detail;
    if (room < 30) break;
    final at = s.middle * width + shift;
    if (!(Offset.zero & size).inflate(60).contains(at)) continue;
    final font = (room / 7).clamp(9.5, 15.0).round();
    final text = _nameCache.putIfAbsent((s.country.isoA3, font), () => TextPainter(
      text: TextSpan(
        text: AppLocale.instance.countryName(s.country.name),
        style: TextStyle(fontFamily: 'Roboto', fontSize: font.toDouble(), fontWeight: FontWeight.w600, color: const Color(0xE02B3448)),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout());
    if (text.width > room * .86) continue;
    final box = Rect.fromCenter(center: at, width: text.width * detail, height: text.height * detail);
    if (taken.any(box.overlaps)) continue;
    taken.add(box);
    canvas
      ..save()
      ..translate(box.left, box.top)
      ..scale(detail);
    text.paint(canvas, Offset.zero);
    canvas.restore();
  }
}

/// FlutterMap 안에 까는 바닥. 확대·이동은 FlutterMap이 맡는다.
class DrawnGround extends StatefulWidget {
  const DrawnGround({
    super.key,
    required this.look,
    required this.countries,
    required this.visited,
    this.tints = const {},
    this.borders = true,
    this.names = true,
    this.selected,
  });

  final DrawnLook look;
  final List<Country> countries;

  /// 칠할 나라(ISO A3).
  final Set<String> visited;
  final Map<String, Color> tints;
  final bool borders, names;
  final String? selected;

  @override
  State<DrawnGround> createState() => _DrawnGroundState();
}

class _DrawnGroundState extends State<DrawnGround> {
  @override
  Widget build(BuildContext context) {
    if (widget.look == DrawnLook.dusk) _Relief.instance.ask();
    final camera = MapCamera.of(context);
    return IgnorePointer(
      child: MobileLayerTransformer(child: CustomPaint(painter: _GroundPainter(widget, DrawnShapes.of(widget.countries), camera))),
    );
  }
}

class _GroundPainter extends CustomPainter {
  _GroundPainter(this.w, this.shapes, this.camera) : super(repaint: Listenable.merge([_Relief.instance, FlagPictures.instance]));

  final DrawnGround w;
  final DrawnShapes shapes;
  final MapCamera camera;

  @override
  void paint(Canvas canvas, Size size) => paintDrawnFlat(
    canvas,
    size,
    look: w.look,
    shapes: shapes,
    origin: Offset(camera.pixelOrigin.x.toDouble(), camera.pixelOrigin.y.toDouble()),
    width: camera.crs.scale(camera.zoom),
    visited: w.visited,
    tints: w.tints,
    borders: w.borders,
    names: w.names,
    selected: w.selected,
  );

  @override
  bool shouldRepaint(_GroundPainter old) => old.camera != camera || old.w != w || old.shapes != shapes;
}

/// 나라를 누를 수 있는 평면 세계 지도(나라 지도 테마).
class DrawnWorldMap extends StatefulWidget {
  const DrawnWorldMap({
    super.key,
    required this.look,
    required this.countries,
    required this.visited,
    this.tints = const {},
    this.borders = true,
    this.selectedIso,
    this.onTapCountry,
    this.pins = const [],
  });

  /// 도시 메뉴의 지도에 찍는 간 도시들.
  final List<CityPin> pins;
  final DrawnLook look;
  final List<Country> countries;
  final Set<String> visited;
  final Map<String, Color> tints;
  final bool borders;
  final String? selectedIso;
  final ValueChanged<String?>? onTapCountry;

  @override
  State<DrawnWorldMap> createState() => DrawnWorldMapState();
}

class DrawnWorldMapState extends State<DrawnWorldMap> {
  static final _noImages = OrbImages();
  static final _all = LatLngBounds(const LatLng(-58, -180), const LatLng(84, 180));

  @override
  Widget build(BuildContext context) => FlutterMap(
    options: MapOptions(
      initialCameraFit: CameraFit.bounds(bounds: _all, padding: const EdgeInsets.all(12)),
      backgroundColor: widget.look.sea,
      interactionOptions: const InteractionOptions(
        flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom | InteractiveFlag.flingAnimation | InteractiveFlag.pinchMove,
      ),
      onTap: (_, at) {
        final iso = DrawnShapes.of(widget.countries).at(at);
        widget.onTapCountry?.call(iso == widget.selectedIso ? null : iso);
      },
    ),
    children: [
      DrawnGround(
        look: widget.look,
        countries: widget.countries,
        visited: widget.visited,
        tints: widget.tints,
        borders: widget.borders,
        selected: widget.selectedIso,
      ),
      if (widget.pins.isNotEmpty) CityPinLayer(pins: widget.pins, look: CityLook.clean, dress: PinDress.dots),
    ],
  );

  /// 공유용 그림: 세계 전체와 아래 제목 띠.
  Future<Uint8List?> exportPng(ShareCard card) async {
    const w = 2048.0;
    if (widget.look == DrawnLook.flags) {
      await FlagPictures.instance.ready([for (final c in widget.countries) if (widget.visited.contains(c.isoA3)) c.isoA2]);
    }
    final top = DrawnShapes.world(const LatLng(83.7, 0)).dy * w, h = (DrawnShapes.world(const LatLng(-57, 0)).dy * w - top).roundToDouble();
    final band = card.layout(w);
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
    paintDrawnFlat(
      canvas,
      Size(w, h),
      look: widget.look,
      shapes: DrawnShapes.of(widget.countries),
      origin: Offset(0, top),
      width: w,
      visited: widget.visited,
      tints: widget.tints,
      borders: widget.borders,
      detail: 1.6,
    );
    if (widget.pins.isNotEmpty) {
      const k = w / 560;
      canvas
        ..save()
        ..clipRect(Rect.fromLTWH(0, 0, w, h))
        ..scale(k);
      paintPins(
        canvas,
        Rect.fromLTWH(0, 0, w / k, h / k),
        gatherPins([for (final p in widget.pins) (p, (DrawnShapes.world(p.at) * w - Offset(0, top)) / k)], (p) => pinRadius(p, PinDress.dots), gather: false),
        look: CityLook.clean,
        dress: PinDress.dots,
        names: false,
        images: _noImages,
      );
      canvas.restore();
    }
    await card.paint(canvas, Rect.fromLTWH(0, h, w, band));
    final picture = recorder.endRecording();
    final image = await picture.toImage(w.round(), (h + band).round());
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }
}
