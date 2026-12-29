// lib/widgets/themed_map_view.dart
//
// 지도 색칠 테마. 그림과 나라 모양 데이터는 tool/old_maps 에서 만든다.
// - 현대 테마: 안 간 세계(_0)와 다 간 세계(_1) 그림 두 장을 방문국 모양대로 합친다.
// - 고지도 테마: 원본 그림 위에 나라 모양대로 잉크색을 곱한다.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:jidoapp/widgets/drawn_map.dart';
import 'package:jidoapp/widgets/share_card.dart';

export 'package:jidoapp/widgets/share_card.dart' show ShareCard, ShareStyle;

class MapTheme {
  final String id;
  final String name;
  final String description;

  /// 고지도면 제작 연도(표시용). 현대 테마는 null.
  final String? year;

  /// 나라 모양 파일. 좌표계의 크기는 파일의 width/height.
  final String vector;
  final Color background;

  // 현대 테마의 방문국 가장자리 표현.
  final Color? glow;
  final double glowSigma;
  final Color? border;
  final double borderWidth;

  /// 가장자리를 흐리게 섞는다(안개).
  final double softEdge;

  /// 그림 파일 없이 화면에서 바로 그리는 지도(DrawnWorldMap, VisitedGlobe).
  final DrawnLook? look;

  const MapTheme(
    this.id,
    this.name,
    this.description, {
    this.year,
    this.vector = 'assets/map_themes/world_vector.json',
    this.background = Colors.black,
    this.glow,
    this.glowSigma = 0,
    this.border,
    this.borderWidth = 1,
    this.softEdge = 0,
    this.look,
  });

  const MapTheme.antique(
    this.id,
    this.name,
    this.description, {
    required String this.year,
    this.background = const Color(0xFF1B1712),
  }) : vector = 'assets/old_maps/${id}_vector.json',
       glow = null,
       glowSigma = 0,
       border = null,
       borderWidth = 1,
       softEdge = 0,
       look = null;

  bool get isOld => year != null;

  /// 3D 지구본. 그림 파일 없이 화면에서 바로 그린다(VisitedGlobe).
  bool get isGlobe => id == 'globe' || (look?.globe ?? false);

  /// 앱의 나라 모양으로 바로 그려 모든 나라가 있다.
  bool get isLive => id == 'globe' || look != null;

  static const _freeIds = {'globe', 'glass', 'pixel', 'ukiyoe', 'd_sky', 'g_continents'};

  /// Every historic map and the other modern ones are for subscribers. The
  /// classic map (no theme) is always free.
  bool get isLocked => !PremiumLock.subscribed && !_freeIds.contains(id);

  /// 지도 화면 안에서 고르는 디자인. 맨 앞의 null이 기본 지도이고 평면 12 + 지구본 12, 모두 24개.
  /// 메뉴의 목록([menuFlat], [menuGlobes], [historic])과는 따로다: 한쪽을 바꿔도 다른 쪽은 그대로.
  static final List<MapTheme?> insideFlat = List.unmodifiable([null, ...modern.where((t) => t.look != null)]);
  static final List<MapTheme> insideGlobes = List.unmodifiable(globes.where((t) => t.look != null));

  /// 메뉴에서 구경하고 공유하는 디자인.
  static final List<MapTheme> menuFlat = List.unmodifiable(modern);
  static final List<MapTheme> menuGlobes = List.unmodifiable(globes.where((t) => t.id != 'g_stickers'));

  /// 도시 메뉴에서 구경하고 공유하는 디자인. 도시 화면 안의 CityLook과는 따로다.
  static final List<MapTheme> cityFlat = List.unmodifiable(modern.where((t) => t.look != null));
  static final List<MapTheme> cityGlobes = List.unmodifiable(globes.where((t) => t.look != null));
  String get cityThumbnail => 'assets/map_themes/thumb_cities_$id.webp';

  /// 지도 화면에 적용할 저장된 디자인. 안쪽 목록에 없거나 잠겼으면 null(기본 지도).
  static MapTheme? usable(String? id) {
    final theme = byId(id);
    if (theme == null || theme.isLocked) return null;
    return insideFlat.contains(theme) || insideGlobes.contains(theme) ? theme : null;
  }

  /// 고지도 하단 카드의 짧은 설명(나라·시대·한 줄). 영어 원문, 화면에서 tr().
  String? get about => _oldMapAbout[id];
  String get thumbnail => 'assets/map_themes/thumb_$id.webp';

  /// 지구본. 기본 지구본 다음은 Trip Logs에서 만든 것들이다.
  static const globes = [
    MapTheme('globe', '3D Globe', 'Spin the Earth and see where you have been', background: Color(0xFF04070F)),
    MapTheme('g_continents', 'Continent Colors', 'A paper-white globe, one color per continent', look: DrawnLook.continents),
    MapTheme('g_glass', 'Glass Globe', 'See the far side through the glass', look: DrawnLook.glass),
    MapTheme('g_marble', 'Blue Marble', 'Green land on a bright blue sea', look: DrawnLook.marble),
    MapTheme('g_lights', 'City Lights Globe', 'Your countries and cities glow at night', look: DrawnLook.lights),
    MapTheme('g_sunrise', 'Sunrise', 'The edge of the Earth at first light', look: DrawnLook.sunrise),
    MapTheme('g_earth', 'Satellite Globe', 'The Earth seen from space', look: DrawnLook.earth),
    MapTheme('g_night', 'Night Globe', 'Violet countries on a dark globe', look: DrawnLook.night),
    MapTheme('g_antique', 'Antique Globe', 'Hand-tinted paper in a brass stand', look: DrawnLook.antique),
    MapTheme('g_raised', 'Raised Globe', 'Your countries rise above the sea', look: DrawnLook.raised),
    MapTheme('g_stickers', 'Sticker Globe', 'A sticker for every city you visited', look: DrawnLook.stickers),
    MapTheme('g_ring', 'Flag Ring', 'Your flags circle the globe', look: DrawnLook.ring),
    MapTheme('g_foil', 'Gold Foil Globe', 'Scratch the gold off each country', look: DrawnLook.foil),
  ];

  static const modern = [
    MapTheme('d_sky', 'Clear Sky', 'White land on a light blue sea', look: DrawnLook.sky),
    MapTheme('d_atlas', 'School Atlas', 'Every country in its own color, with names', look: DrawnLook.atlas),
    MapTheme('d_flags', 'Flag Map', 'Each visited country fills with its flag', look: DrawnLook.flags),
    MapTheme('d_slate', 'Dark Slate', 'Yellow countries on a dark map', look: DrawnLook.slate),
    MapTheme('d_mono', 'Yellow Poster', 'White countries on solid yellow', look: DrawnLook.mono),
    MapTheme('d_dots', 'Dot Map', 'The world in small dots', look: DrawnLook.dots),
    MapTheme('d_paper', 'Paper Map', 'Soft paper with red ink', look: DrawnLook.paper),
    MapTheme('d_sand', 'Sand', 'Warm land with brown borders', look: DrawnLook.sand),
    MapTheme('d_meadow', 'Green Land', 'Green land on a pale sea', look: DrawnLook.meadow),
    MapTheme('d_blueprint', 'Blueprint', 'White lines on a blue grid', look: DrawnLook.blueprint),
    MapTheme('d_neon', 'Neon Lines', 'Visited countries glow in neon colors', look: DrawnLook.neon),
    MapTheme('night', 'City Lights', 'The lights come on where you have been',
        background: Color(0xFF02040A), glow: Color(0x99FF9A3C), glowSigma: 7, border: Color(0x99FFC46B)),
    MapTheme('cyber', 'Cyberpunk', 'Neon borders for every visited country',
        background: Color(0xFF07030F), glow: Color(0xFFFF2AA3), glowSigma: 11, border: Color(0xFFFFD6F2), borderWidth: 2),
    MapTheme('fog', 'Fog of War', 'Clear the clouds one country at a time',
        background: Color(0xFF39434F), softEdge: 4, border: Color(0x77F3E6B3)),
    MapTheme('scratch', 'Scratch Map', 'Scratch off the gold foil',
        background: Color(0xFF16181D), border: Color(0xFF16181D)),
    MapTheme('fantasy', 'Fantasy Map', 'Mountains and forests drawn in ink',
        background: Color(0xFFB08F5C), border: Color(0xAA4A2F17)),
    MapTheme('glass', 'Stained Glass', 'Light shines through visited countries',
        background: Color(0xFF0C1C3C), glow: Color(0x66FFCF7A), glowSigma: 14, border: Color(0xFF0C0C10), borderWidth: 3),
    MapTheme('pixel', 'Pixel World', 'A 16-bit world that fills with color',
        vector: 'assets/map_themes/pixel_vector.json', background: Color(0xFF2F6FD0)),
    MapTheme('ukiyoe', 'Woodblock Print', 'Vermilion prints on a sea of waves',
        background: Color(0xFF5E8CA0), border: Color(0xCC23262E), borderWidth: 1.4),
    MapTheme('mars', 'Terraformed Mars', 'Turn the red planet green',
        background: Color(0xFF5A1E0E), glow: Color(0x992F8FB0), glowSigma: 9, border: Color(0x664A1A0D)),
  ];

  // 만들어진 순서(연대순).
  static const historic = [
    MapTheme.antique('rogeriana', 'Tabula Rogeriana', 'Made for the king of Sicily by al-Idrisi', year: '1154'),
    MapTheme.antique('catalan', 'Catalan Atlas', 'Kings, camels and the Silk Road', year: '1375'),
    MapTheme.antique('kangnido', 'Kangnido', 'The world seen from Joseon Korea', year: '1402', background: Color(0xFF123B30)),
    MapTheme.antique('genoese', 'Genoese Map', 'An almond-shaped world before Columbus', year: '1457'),
    MapTheme.antique('framauro', 'Fra Mauro Map', 'A Venetian world with south on top', year: '1459'),
    MapTheme.antique('ptolemy', 'Ptolemy', 'The known world of antiquity', year: '1467'),
    MapTheme.antique('cantino', 'Cantino Planisphere', 'Smuggled secrets of Portuguese explorers', year: '1502'),
    MapTheme.antique('wald', 'Waldseemüller Map', 'The first map to say America', year: '1507'),
    MapTheme.antique('piri', 'Piri Reis Map', 'An Ottoman admiral\'s Atlantic', year: '1513'),
    MapTheme.antique('ortelius', 'Ortelius', 'From the first modern atlas', year: '1570'),
    MapTheme.antique('clover', 'Cloverleaf Map', 'Three continents as a clover', year: '1581'),
    MapTheme.antique('fool', 'Fool\'s Cap Map', 'The world wearing a jester\'s hat', year: '1590'),
    MapTheme.antique('kunyu', 'Kunyu Wanguo Quantu', 'Matteo Ricci\'s map for the Ming court', year: '1602'),
    MapTheme.antique('hondius', 'Hondius World Map', 'Twin hemispheres from the Dutch golden age', year: '1630'),
    MapTheme.antique('verbiest', 'Kunyu Quantu', 'Two hemispheres full of strange animals', year: '1674'),
    MapTheme.antique('homann', 'Homann Double Globe', 'Baroque globes, angels and volcanoes', year: '1716'),
    MapTheme.antique('bellin', 'Bellin World Map', 'A French navy chart of the whole globe', year: '1755'),
    MapTheme.antique('shiba', 'Chikyu Zenzu', 'A Japanese copperplate of both hemispheres', year: '1792'),
    MapTheme.antique('cedid', 'Cedid Atlas', 'The first printed Ottoman world map', year: '1803'),
    MapTheme.antique('takahashi', 'Takahashi World Map', 'Shogunate surveyors chart the globe', year: '1810'),
    MapTheme.antique('colton', 'Colton World Map', 'A colorful American Mercator', year: '1855'),
    MapTheme.antique('imperial', 'Imperial Federation', 'A Victorian map in full ornament', year: '1886'),
    MapTheme.antique('bathy', 'Bathy-Orographical', 'Mountains and ocean depths from The Times Atlas', year: '1922'),
  ];
  static MapTheme? byId(String? id) {
    for (final theme in [...globes, ...modern, ...historic]) {
      if (theme.id == id) return theme;
    }
    return null;
  }
}

class _MapShapes {
  final Size size;
  final Map<String, Path> countries;
  const _MapShapes(this.size, this.countries);

  static Future<_MapShapes> load(String asset) async {
    final json = jsonDecode(await rootBundle.loadString(asset, cache: false)) as Map<String, dynamic>;
    final countries = <String, Path>{};
    (json['countries'] as Map<String, dynamic>).forEach((iso, value) {
      final path = Path()..fillType = PathFillType.evenOdd;
      for (final polygon in (value as Map)['polygons'] as List) {
        for (final ring in polygon as List) {
          path.addPolygon([
            for (final p in ring as List) Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
          ], true);
        }
      }
      countries[iso] = path;
    });
    return _MapShapes(
      Size((json['width'] as num).toDouble(), (json['height'] as num).toDouble()),
      countries,
    );
  }
}

/// 테마 하나의 그림과 나라 모양. 방문국이 바뀌면 [compose]만 다시 한다.
class _ThemeArt {
  static const _oldVisited = Color(0xFF8F5E36);
  static const _oldUnvisited = Color(0xFFFFFFBC);
  static const _oldBorder = Color(0x8C54341E);

  final MapTheme theme;
  final _MapShapes shapes;
  final ui.Image base;
  final ui.Image? visited;

  /// 현대 테마의 바다만 그린 그림. 지도와 같은 크기로, 가장자리끼리 이어진다.
  final ui.Image? sea;
  _ThemeArt(this.theme, this.shapes, this.base, this.visited, [this.sea, this.borders = true]);
  final bool borders;

  static Future<ui.Image> _image(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  }

  /// [borders]가 false면 국경선 없는 그림(<이름>_0n/_1n)을 쓴다. 고지도는 선을 그리지 않는 것으로 끝.
  static Future<ui.Image> _imageOr(String asset, String fallback) async {
    try {
      return await _image(asset);
    } catch (_) {
      return _image(fallback);
    }
  }

  static Future<_ThemeArt> load(MapTheme theme, {bool borders = true}) async {
    final shapes = await _MapShapes.load(theme.vector);
    if (theme.isOld) {
      return _ThemeArt(theme, shapes, await _image('assets/old_maps/${theme.id}.webp'), null, null, borders);
    }
    return _ThemeArt(
      theme,
      shapes,
      await _imageOr('assets/map_themes/${theme.id}_0${borders ? '' : 'n'}.webp', 'assets/map_themes/${theme.id}_0.webp'),
      await _imageOr('assets/map_themes/${theme.id}_1${borders ? '' : 'n'}.webp', 'assets/map_themes/${theme.id}_1.webp'),
      await _image('assets/map_themes/${theme.id}_bg.webp'),
      borders,
    );
  }

  Future<ui.Image> compose(Set<String> isoCodes, [Map<String, Color> tints = const {}]) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final full = Offset.zero & Size(base.width.toDouble(), base.height.toDouble());
    canvas.drawImage(base, Offset.zero, Paint());
    final scale = base.width / shapes.size.width;
    final transform = Matrix4.diagonal3Values(scale, scale, 1).storage;
    if (theme.isOld) {
      shapes.countries.forEach((iso, shape) {
        final path = shape.transform(transform);
        canvas.drawPath(
          path,
          Paint()
            ..color = !isoCodes.contains(iso)
                ? _oldUnvisited
                // 사용자 색은 잉크처럼 곱해지도록 조금 밝게
                : tints[iso] == null ? _oldVisited : Color.lerp(tints[iso], Colors.white, 0.2)!
            ..blendMode = BlendMode.multiply,
        );
      });
      final line = Paint()
        ..color = _oldBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      if (borders) {
        for (final shape in shapes.countries.values) {
          canvas.drawPath(shape.transform(transform), line);
        }
      }
    } else {
      final area = Path()..fillType = PathFillType.evenOdd;
      for (final iso in isoCodes) {
        final shape = shapes.countries[iso];
        if (shape != null) area.addPath(shape.transform(transform), Offset.zero);
      }
      final glow = theme.glow;
      if (glow != null) {
        canvas.drawPath(
          area,
          Paint()
            ..color = glow
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, theme.glowSigma),
        );
      }
      if (theme.softEdge > 0) {
        canvas.saveLayer(full, Paint());
        canvas.drawPath(
          area,
          Paint()..maskFilter = MaskFilter.blur(BlurStyle.solid, theme.softEdge),
        );
        canvas.drawImage(visited!, Offset.zero, Paint()..blendMode = BlendMode.srcIn);
        canvas.restore();
      } else {
        canvas.save();
        canvas.clipPath(area);
        canvas.drawImage(visited!, Offset.zero, Paint());
        canvas.restore();
      }
      // 사용자 색: 그림의 명암은 두고 색만 바꾼다.
      tints.forEach((iso, color) {
        final shape = shapes.countries[iso];
        if (shape == null || !isoCodes.contains(iso)) return;
        canvas.drawPath(
          shape.transform(transform),
          Paint()
            ..color = color
            ..blendMode = BlendMode.color,
        );
      });
      final border = theme.border;
      if (border != null && borders) {
        canvas.drawPath(
          area,
          Paint()
            ..color = border
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = theme.borderWidth,
        );
      }
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(base.width, base.height);
    picture.dispose();
    return image;
  }

  String? countryAt(Offset point) {
    for (final entry in shapes.countries.entries) {
      if (entry.value.contains(point)) return entry.key;
    }
    return null;
  }

  void dispose() {
    base.dispose();
    visited?.dispose();
    sea?.dispose();
  }
}

class ThemedMapView extends StatefulWidget {
  final MapTheme theme;

  /// 칠할 나라(ISO A3).
  final Set<String> visited;

  /// 이 지도에 실제로 그려진 나라 코드를 알려준다("지도에 없는 방문국" 안내용).
  final ValueChanged<Set<String>>? onCountriesLoaded;
  final ValueChanged<String?>? onTapCountry;

  /// 나라가 눌린 자리에 띄울 표시(국기 등). 지도와 함께 움직인다.
  final String? selectedIso;

  /// 사용자가 고른 나라별 색. 비어 있으면 테마 기본 색.
  final Map<String, Color> tints;

  /// 나라 사이 국경선을 그릴지(지도마다 따로 저장).
  final bool borders;

  /// false면 움직일 수 없는 미리보기(국가 메뉴 화면).
  final bool interactive;

  /// 위아래 도구 막대와 안내 카드에 가리지 않게 비워 둘 높이.
  final EdgeInsets overlayPadding;

  const ThemedMapView({
    super.key,
    required this.theme,
    required this.visited,
    this.onCountriesLoaded,
    this.onTapCountry,
    this.selectedIso,
    this.tints = const {},
    this.borders = true,
    this.interactive = true,
    this.overlayPadding = EdgeInsets.zero,
  });

  @override
  State<ThemedMapView> createState() => ThemedMapViewState();
}

class ThemedMapViewState extends State<ThemedMapView> {
  final _controller = TransformationController();
  _ThemeArt? _art;
  ui.Image? _image;
  Size? _placedFor;
  bool _failed = false;
  int _job = 0;
  int _composeJob = 0;

  /// 지도 그림이 준비되어 화면에 그려지는 중인지(시험용).
  bool get isReady => _image != null && !_failed;

  // 현대 지도의 바다 색. 지도 바깥을 사방으로 이 색으로 칠한다.
  Color? _sea;

  /// 바다 그림에서 가장 많이 쓰인 색(배경, 공유 그림 글자색 판단용).
  static Future<Color> _seaColor(ui.Image image) async {
    final w = image.width, h = image.height;
    final data = (await image.toByteData())!;
    final counts = <int, List<int>>{};
    for (var y = 0; y < h; y += 3) {
      for (var x = 0; x < w; x += 3) {
        final i = (y * w + x) * 4;
        final r = data.getUint8(i), g = data.getUint8(i + 1), b = data.getUint8(i + 2);
        final key = (r >> 4) << 8 | (g >> 4) << 4 | (b >> 4);
        final c = counts.putIfAbsent(key, () => [0, 0, 0, 0]);
        c[0]++;
        c[1] += r;
        c[2] += g;
        c[3] += b;
      }
    }
    if (counts.isEmpty) return Colors.black;
    final top = counts.values.reduce((a, b) => a[0] >= b[0] ? a : b);
    return Color.fromARGB(255, top[1] ~/ top[0], top[2] ~/ top[0], top[3] ~/ top[0]);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ThemedMapView old) {
    super.didUpdateWidget(old);
    if (old.theme.id != widget.theme.id || old.borders != widget.borders) {
      _load();
    } else if (old.visited.length != widget.visited.length ||
        !old.visited.containsAll(widget.visited) ||
        !_sameTints(old.tints, widget.tints)) {
      _compose();
    }
  }

  static bool _sameTints(Map<String, Color> a, Map<String, Color> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  Future<void> _load() async {
    final job = ++_job;
    _failed = false;
    try {
      final art = await _ThemeArt.load(widget.theme, borders: widget.borders);
      if (!mounted || job != _job) return art.dispose();
      final previous = _art;
      setState(() {
        _art = art;
        _image?.dispose();
        _image = null; // 새 테마 그림이 준비될 때까지 로딩 표시
        _sea = null;
        _placedFor = null;
      });
      await _compose();
      previous?.dispose();
      if (mounted && job == _job) widget.onCountriesLoaded?.call(art.shapes.countries.keys.toSet());
    } catch (error, stack) {
      debugPrint('Map theme ${widget.theme.id} failed: $error\n$stack');
      if (mounted && job == _job) setState(() => _failed = true);
    }
  }

  Future<void> _compose() async {
    final art = _art;
    if (art == null) return;
    // 방문국 집합은 부모가 빌드될 때마다 새로 만들어지므로 집합이 아니라 순번으로 최신 작업을 가린다.
    final job = ++_composeJob;
    final image = await art.compose(widget.visited, widget.tints);
    final sea = art.theme.isOld || _sea != null || art.sea == null ? null : await _seaColor(art.sea!);
    if (!mounted || job != _composeJob) return image.dispose();
    final previous = _image;
    setState(() {
      _image = image;
      if (sea != null) _sea = sea;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => previous?.dispose());
  }

  /// 공유용 그림: 지도 아래에 제목과 방문 수를 적은 띠를 붙인 PNG.
  Future<Uint8List?> exportPng(ShareCard card) async {
    final image = _image;
    if (image == null) return null;
    final scale = min(1.0, 2048 / image.width);
    final w = (image.width * scale).roundToDouble();
    final h = (image.height * scale).roundToDouble();
    final pad = widget.theme.isOld ? 36.0 : 0.0;
    final width = w + pad * 2;
    final band = card.layout(width);
    final height = h + pad * 2 + band;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Offset.zero & Size(width, height), Paint()..color = widget.theme.isOld ? Colors.white : (_sea ?? widget.theme.background));
    final mapRect = Rect.fromLTWH(pad, pad, w, h);
    final sea = _art?.sea;
    if (!widget.theme.isOld && sea != null) {
      // 앱 화면처럼 넓은 바다 그림을 지도와 같은 자리·배율로 깐다(지도 안 바다와 같은 무늬)
      canvas.drawImageRect(
        sea,
        Offset.zero & Size(sea.width.toDouble(), sea.height.toDouble()),
        _bgRect(Offset(pad, pad), w / image.width * image.width / _mapPx),
        Paint()..filterQuality = FilterQuality.high,
      );
    }
    if (widget.theme.isOld) {
      canvas.drawRect(mapRect.inflate(14), Paint()..color = const Color(0xFFB08A4A));
      canvas.drawRect(mapRect.inflate(6), Paint()..color = const Color(0xFF3B2A1A));
    }
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      mapRect,
      Paint()..filterQuality = FilterQuality.high,
    );
    await card.paint(canvas, Rect.fromLTWH(0, h + pad * 2, width, band));
    final picture = recorder.endRecording();
    final out = await picture.toImage(width.round(), height.round());
    picture.dispose();
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    return data?.buffer.asUint8List();
  }

  @override
  void dispose() {
    _job++;
    _controller.dispose();
    _image?.dispose();
    _art?.dispose();
    super.dispose();
  }

  void _place(Size view, Matrix4 start) {
    if (_placedFor == view) return;
    final first = _placedFor == null;
    _placedFor = view;
    if (first) {
      _controller.value = start;
    } else {
      // 이미 화면에 있는 InteractiveViewer를 빌드 중에 움직일 수 없다(회전 등).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.value = start;
      });
    }
  }

  void _tap(_ThemeArt art, Offset local, double mapWidth) {
    final onTap = widget.onTapCountry;
    if (onTap == null) return;
    final k = art.shapes.size.width / mapWidth;
    final iso = art.countryAt(local * k);
    onTap(iso == widget.selectedIso ? null : iso);
  }

  /// 고른 나라를 테두리로 강조한다(지도와 함께 움직이도록 지도 위에 그린다).
  Widget _highlight(_ThemeArt art, Size map) {
    final iso = widget.selectedIso;
    final shape = iso == null ? null : art.shapes.countries[iso];
    if (shape == null) return const SizedBox.shrink();
    final k = map.width / art.shapes.size.width;
    return IgnorePointer(
      child: CustomPaint(
        size: map,
        painter: _HighlightPainter(shape.transform(Matrix4.diagonal3Values(k, k, 1).storage), _controller),
      ),
    );
  }

  Widget _mapImage(ui.Image image, _ThemeArt art, Size map) => GestureDetector(
    onTapUp: (d) => _tap(art, d.localPosition, map.width),
    child: Stack(
      children: [
        RawImage(image: image, width: map.width, height: map.height, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
        _highlight(art, map),
      ],
    ),
  );

  Widget _modern(ui.Image image, _ThemeArt art, Size view) {
    // 클래식 지도처럼 세계를 한 번만, 화면 폭에 여백 25로 맞춰 가운데에 둔다.
    // 지도 둘레는 넓은 바다 그림 한 장(반복 없음)을 지도와 같은 자리·배율로 깐다. 그 끝까지만 움직일 수 있다.
    const margin = 25.0;
    final fit = min((view.width - margin * 2) / image.width, (view.height - margin * 2) / image.height);
    final map = Size(image.width * fit, image.height * fit);
    final origin = Offset((view.width - map.width) / 2, (view.height - map.height) / 2);
    final bg = _bgRect(origin, fit * image.width / _mapPx);
    final body = Positioned(
      left: origin.dx,
      top: origin.dy,
      child: GestureDetector(
        onTapUp: (d) => _tap(art, d.localPosition, map.width),
        child: Stack(
          children: [
            RawImage(image: image, width: map.width, height: map.height, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
            _highlight(art, map),
          ],
        ),
      ),
    );
    final sea = art.sea;
    final background = sea == null
        ? const SizedBox.shrink()
        : Positioned(
            left: bg.left,
            top: bg.top,
            child: IgnorePointer(
              child: RawImage(image: sea, width: bg.width, height: bg.height, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
            ),
          );
    final content = SizedBox.fromSize(size: view, child: Stack(clipBehavior: Clip.none, children: [background, body]));
    if (!widget.interactive) {
      return ClipRect(child: content);
    }
    _place(view, Matrix4.identity());
    return InteractiveViewer(
      transformationController: _controller,
      // 바다 그림이 화면을 늘 덮도록: 그보다 작게 줄이지 못하고, 그 끝 너머로 밀지 못한다.
      minScale: max(view.width / bg.width, view.height / bg.height),
      maxScale: 20,
      boundaryMargin: EdgeInsets.fromLTRB(
        max(0, -bg.left),
        max(0, -bg.top),
        max(0, bg.right - view.width),
        max(0, bg.bottom - view.height),
      ),
      child: content,
    );
  }

  Widget _framed(ui.Image image, _ThemeArt art, Size view) {
    final pad = widget.interactive ? widget.overlayPadding : EdgeInsets.zero;
    final frame = widget.interactive ? 12.0 : 6.0;
    final room = Size(
      view.width - pad.horizontal - (widget.interactive ? 32 : 16) - frame * 2,
      view.height - pad.vertical - (widget.interactive ? 32 : 16) - frame * 2,
    );
    final fit = min(room.width / image.width, room.height / image.height);
    final map = Size(image.width * fit, image.height * fit);
    final framed = Container(
      padding: EdgeInsets.all(frame),
      decoration: BoxDecoration(
        // 금박 테두리가 있는 나무 액자
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6B4A2B), Color(0xFFC9A464), Color(0xFF5A3C22), Color(0xFFB8914F)],
        ),
        borderRadius: BorderRadius.circular(3),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: const Color(0xFF2B1D10), width: 2)),
        child: _mapImage(image, art, map),
      ),
    );
    final body = Padding(padding: pad, child: Center(child: framed));
    if (!widget.interactive) return body;
    _place(view, Matrix4.identity());
    return InteractiveViewer(
      transformationController: _controller,
      minScale: 1,
      maxScale: 14,
      boundaryMargin: const EdgeInsets.all(24),
      child: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    final art = _art;
    final old = widget.theme.isOld;
    return DecoratedBox(
      // 고지도는 흰 벽에 걸린 액자처럼
      decoration: BoxDecoration(color: old ? Colors.white : (_sea ?? widget.theme.background)),
      child: _failed
          ? Center(child: Text(tr('Could not load this map'), style: TextStyle(color: old ? Colors.black54 : Colors.white70)))
          : image == null || art == null
          ? Center(child: CircularProgressIndicator(color: old ? Colors.black26 : Colors.white54))
          : LayoutBuilder(
              builder: (context, constraints) {
                final view = constraints.biggest;
                return old ? _framed(image, art, view) : _modern(image, art, view);
              },
            ),
    );
  }
}

class _HighlightPainter extends CustomPainter {
  final Path path;
  final TransformationController zoom;
  // 확대해도 화면에서 같은 굵기로 보이게 배율만큼 가늘게 그린다.
  _HighlightPainter(this.path, this.zoom) : super(repaint: zoom);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = max(1.0, zoom.value.getMaxScaleOnAxis());
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xCCFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5 / scale
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 / scale),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFC233)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.6 / scale,
    );
  }

  @override
  bool shouldRepaint(_HighlightPainter old) => old.path != path || old.zoom != zoom;
}

/// 디자인을 어디서 고르는가. 셋은 서로 따로다.
enum MapThemeShelf {
  /// 나라 지도 화면 안: 실제로 적용할 24개. null은 기본 지도.
  inside,

  /// 나라 메뉴: 구경하고 공유할 디자인.
  menu,

  /// 도시 메뉴: 간 도시를 얹어 구경하고 공유할 디자인.
  cities,
}

Future<void> showMapThemePicker(
  BuildContext context, {
  required MapTheme? selected,
  required ValueChanged<MapTheme?> onSelected,
  required MapThemeShelf shelf,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheetContext) {
      final old = shelf == MapThemeShelf.menu;
      Widget grid(List<MapTheme?> themes) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisExtent: 176,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          delegate: SliverChildListDelegate([
            for (final theme in themes)
              ListenableBuilder(
                listenable: SubscriptionService.instance,
                builder: (context, _) {
                  final locked = theme?.isLocked ?? false;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      _ThemeTile(
                        theme: theme,
                        picture: shelf == MapThemeShelf.cities ? theme?.cityThumbnail : null,
                        selected: theme?.id == selected?.id,
                        onTap: () {
                          if (locked) {
                            PremiumLock.paywall(sheetContext, 'map_theme');
                            return;
                          }
                          Navigator.of(sheetContext).pop();
                          onSelected(theme);
                        },
                      ),
                      if (locked)
                        const Positioned(right: 8, top: 8, child: LockBadge()),
                    ],
                  );
                },
              ),
          ]),
        ),
      );
      Widget page(List<MapTheme?> themes, ScrollController controller) => CustomScrollView(
        controller: controller,
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          grid(themes),
          SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.of(sheetContext).padding.bottom)),
        ],
      );
      // 고른 디자인이 있는 탭부터 연다. 역사 지도는 메뉴에만 있다.
      return DefaultTabController(
        length: old ? 3 : 2,
        initialIndex: old && selected?.isOld == true ? 2 : selected?.isGlobe == true ? 1 : 0,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.92,
          builder: (context, controller) => Column(
            children: [
              TabBar(
                labelColor: Colors.teal,
                indicatorColor: Colors.teal,
                tabs: [Tab(text: tr('Modern maps')), Tab(text: tr('Globes')), if (old) Tab(text: tr('Historic maps'))],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    page(switch (shelf) {
                      MapThemeShelf.inside => MapTheme.insideFlat,
                      MapThemeShelf.menu => MapTheme.menuFlat,
                      MapThemeShelf.cities => MapTheme.cityFlat,
                    }, controller),
                    page(switch (shelf) {
                      MapThemeShelf.inside => MapTheme.insideGlobes,
                      MapThemeShelf.menu => MapTheme.menuGlobes,
                      MapThemeShelf.cities => MapTheme.cityGlobes,
                    }, ScrollController()),
                    if (old) page(MapTheme.historic, ScrollController()),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// 지도 화면 안에서 고른 디자인의 저장 위치. 메뉴는 읽지도 쓰지도 않는다.
const mapThemePrefKey = 'countriesMapTheme';

/// 현대 테마 바다 배경(<이름>_bg.webp)이 덮는 범위. 지도 그림 픽셀(가로 2800) 단위로,
/// 지도 왼쪽 위에서 (-1400, -3000)부터 5600×7120. tool/old_maps/modern/seafield.py의 BX0·BY0·BW·BH와 같아야 한다.
const double _mapPx = 2800;
const Rect _bgArea = Rect.fromLTWH(-1400, -3000, 5600, 7120);

/// 지도 왼쪽 위가 [origin]이고 지도 1px이 [k]일 때 바다 배경이 놓일 자리.
Rect _bgRect(Offset origin, double k) => Rect.fromLTWH(
      origin.dx + _bgArea.left * k,
      origin.dy + _bgArea.top * k,
      _bgArea.width * k,
      _bgArea.height * k,
    );

class _ThemeTile extends StatelessWidget {
  final MapTheme? theme;
  final String? picture;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeTile({required this.theme, this.picture, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = this.theme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 104,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0xFFF1F3F4),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? Colors.teal : Colors.black12,
                  width: selected ? 3 : 1,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    picture ?? theme?.thumbnail ?? 'assets/map_themes/thumb_classic.webp',
                    fit: BoxFit.cover,
                  ),
                  if (theme?.year case final year?)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          year,
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr(theme?.name ?? 'Classic'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            Text(
              tr(theme?.description ?? 'Your colors and legend'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, height: 1.25, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

const _oldMapAbout = <String, String>{
  'rogeriana': "Sicily, 1154. Drawn by the Arab geographer al-Idrisi for King Roger II, with south at the top.",
  'catalan': "Majorca, 1375. A Jewish workshop's atlas of trade routes, kings and caravans across Europe, Africa and Asia.",
  'kangnido': "Joseon Korea, 1402. One of the oldest East Asian world maps, with a huge China and Korea beside Europe and Africa.",
  'genoese': "Genoa, 1457. An almond-shaped world drawn just before Columbus, mixing Ptolemy with travellers' reports.",
  'framauro': "Venice, 1459. A monk's giant round map with south on top, full of notes from Marco Polo and merchants.",
  'ptolemy': "Florence, 1467. A Renaissance copy of Ptolemy's 2nd-century world, with the Indian Ocean as a closed sea.",
  'cantino': "Portugal, 1502. A secret chart smuggled to Italy, showing new Portuguese and Spanish discoveries.",
  'wald': "Germany, 1507. Martin Waldseemüller's wall map, the first to name the New World \"America\".",
  'piri': "Ottoman Empire, 1513. Admiral Piri Reis drew the Atlantic coasts from earlier charts, including Columbus's.",
  'ortelius': "Antwerp, 1570. The world map from the first modern atlas, with a vast imagined southern continent.",
  'clover': "Germany, 1581. Heinrich Bünting drew Europe, Asia and Africa as a cloverleaf around Jerusalem.",
  'fool': "Flanders, about 1590. An anonymous satire that puts the whole world inside a jester's cap.",
  'kunyu': "Ming China, 1602. The Jesuit Matteo Ricci made this map with Chinese scholars, putting China near the center.",
  'hondius': "Amsterdam, 1630. Henricus Hondius's twin hemispheres, framed by Caesar, Ptolemy and Mercator.",
  'verbiest': "Qing China, 1674. The Jesuit Ferdinand Verbiest's map for the Kangxi court, full of exotic animals.",
  'homann': "Nuremberg, 1716. Johann Baptist Homann's baroque double globe with star charts, winds and volcanoes.",
  'bellin': "Paris, 1755. Jacques-Nicolas Bellin, hydrographer of the French navy, charted the whole known world on Mercator's projection.",
  'shiba': "Edo Japan, 1792. Shiba Kōkan's copperplate world map, made from Dutch sources during Japan's isolation.",
  'cedid': "Ottoman Empire, 1803. From the Cedid Atlas, the first printed Muslim atlas based on European maps.",
  'takahashi': "Edo Japan, 1810. The shogunate's official world map, drawn by the astronomer Takahashi Kageyasu.",
  'colton': "New York, 1855. J. H. Colton's hand-colored Mercator map from America's golden age of mapmaking.",
  'imperial': "London, 1886. A Victorian map that marks the British Empire in pink, wrapped in allegorical figures.",
  'bathy': "Edinburgh, 1922. A Times Atlas plate showing mountain heights and ocean depths in layered colors.",
};

