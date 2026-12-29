// lib/widgets/city_looks.dart
//
// 도시 지도 화면의 디자인 16종: 색, 핀, 도시 한 줄의 모양, 고르는 창.
// 자료와 동작은 CitiesScreen이 맡고, 여기는 겉모습만 맡는다.

import 'dart:math' as math;

import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_orb.dart' show OrbImages, Vec, unitVector;
import 'package:jidoapp/trips/trip_style.dart' show tripCount;
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:jidoapp/widgets/drawn_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

/// 안쪽 디자인 단추로 고른 것. 다시 바꿀 때까지 남는다.
const cityLookPrefKey = 'citiesMapLook';

/// 도시 한 줄의 모양.
enum CityRowKind { plain, card, bar, poster, strip, grouped, slide, tint, glass }

/// 지도 위 도시 표시. [user]는 설정의 국기·점 선택을 따른다.
enum CityPinKind { user, dots, photos, none }

enum CityLook {
  clean('Clear Sky', 'White land on a light blue sea', DrawnLook.sky, free: true),
  painted('Visited Countries', 'Countries turn yellow as you visit cities', DrawnLook.sky,
      paints: true, row: CityRowKind.card, sheet: Color(0xFFF4F5F7), soft: Colors.white, free: true),
  dots('City Dots', 'Dots with city names', DrawnLook.sky,
      row: CityRowKind.bar, pins: CityPinKind.dots, accent: Color(0xFF16202E), onAccent: Colors.white, check: Color(0xFFFFC21A), free: true),
  slate('Dark Slate', 'A dark map for the evening', DrawnLook.slate,
      paints: true, dark: true, sheet: Color(0xFF1E2228), ink: Color(0xFFF4F5F7), mute: Color(0xFFA3ABB7), soft: Color(0xFF2B3038),
      button: Color(0xF22B3038), top: Colors.white),
  poster('Yellow Poster', 'One continent at a time, in bold type', DrawnLook.mono,
      paints: true, row: CityRowKind.poster, pins: CityPinKind.dots, sheet: Color(0xFFFBC02D), ink: Color(0xFF181405), mute: Color(0xFF4A3F12),
      soft: Color(0x59FFFFFF), accent: Color(0xFF181405), onAccent: Colors.white, button: Color(0x8CFFFFFF), top: Color(0xFF181405)),
  lights('City Lights Globe', 'Every city you visited glows', DrawnLook.lights,
      paints: true, dark: true, row: CityRowKind.strip, pins: CityPinKind.none, sheet: Color(0xFF0A0C16), ink: Color(0xFFF6F3EA), mute: Color(0xFFA9AEC2),
      soft: Color(0xFF1A1E2F), accent: Color(0xFFFFC861), onAccent: Color(0xFF1D1503), button: Color(0x33FFFFFF), top: Colors.white),
  marble('Blue Marble', 'Green land, with cities listed by country', DrawnLook.marble,
      paints: true, row: CityRowKind.grouped, accent: Color(0xFF1565C0), onAccent: Colors.white),
  dusk('Sunset Relief', 'Swipe through large city pictures', DrawnLook.dusk,
      row: CityRowKind.slide, pins: CityPinKind.photos, soft: Color(0xF2FFFFFF), accent: Color(0xFF33203F), onAccent: Colors.white, check: Color(0xFFFFC21A)),
  atlas('School Atlas', 'Every country in its own color, with names', DrawnLook.atlas,
      paints: true, row: CityRowKind.tint),
  glass('Glass Globe', 'See the far side through the glass', DrawnLook.glass,
      paints: true, row: CityRowKind.glass, pins: CityPinKind.dots, sheet: Color(0xFFF0ECF8), ink: Color(0xFF27325C), mute: Color(0xFF56618C),
      soft: Color(0xB8FFFFFF), accent: Color(0xFF27325C), onAccent: Colors.white, button: Color(0xB8FFFFFF), top: Color(0xFF27325C)),
  neon('Neon Lines', 'Visited countries glow in neon colors', DrawnLook.neon,
      paints: true, dark: true, row: CityRowKind.bar, pins: CityPinKind.dots, sheet: Color(0xFF130D24), ink: Color(0xFFF7F4FF), mute: Color(0xFFADA3CC),
      soft: Color(0xFF241B40), accent: Color(0xFF3DE8FF), onAccent: Color(0xFF06222A), button: Color(0xF2241B40), top: Colors.white),
  paper('Paper Map', 'Soft paper with red ink', DrawnLook.paper,
      paints: true, sheet: Color(0xFFFBF5E6), ink: Color(0xFF3A2C1B), mute: Color(0xFF786547), soft: Color(0xFFF1E6CC),
      accent: Color(0xFFC8503C), onAccent: Colors.white, button: Color(0xF2FFF9EA), top: Color(0xFF3A2C1B)),
  stickers('Sticker Globe', 'A sticker for every city you visited', DrawnLook.stickers,
      paints: true, row: CityRowKind.glass, pins: CityPinKind.none, sheet: Color(0xFFFDF3DC), ink: Color(0xFF1D3557), mute: Color(0xFF5F6B7E),
      soft: Colors.white, accent: Color(0xFFD1495B), onAccent: Colors.white, button: Color(0xF2FDF3DC), top: Color(0xFF1D3557)),
  earth('Satellite Globe', 'The Earth seen from space', DrawnLook.earth,
      paints: true, dark: true, row: CityRowKind.strip, pins: CityPinKind.dots, sheet: Color(0xFF070B14), ink: Color(0xFFF1F6FB), mute: Color(0xFF9FB0C3),
      soft: Color(0xFF17202E), accent: Color(0xFF7CC7FF), onAccent: Color(0xFF06223A), button: Color(0x33FFFFFF), top: Colors.white),
  antique('Antique Globe', 'Hand-tinted paper in a brass stand', DrawnLook.antique,
      paints: true, row: CityRowKind.grouped, pins: CityPinKind.dots, sheet: Color(0xFFF7EEDB), ink: Color(0xFF3B2A17), mute: Color(0xFF77623F),
      soft: Color(0xFFFFFAEE), accent: Color(0xFF8A5A2B), onAccent: Colors.white, button: Color(0xF2FFF9EA), top: Color(0xFF3B2A17)),
  raised('Raised Globe', 'Your countries rise above the sea', DrawnLook.raised,
      paints: true, row: CityRowKind.card, sheet: Color(0xFFEAF5F0), ink: Color(0xFF14352C), mute: Color(0xFF52736A), soft: Colors.white,
      accent: Color(0xFF1F7A63), onAccent: Colors.white, top: Color(0xFF14352C));

  const CityLook(
    this.title,
    this.about,
    this.map, {
    this.paints = false,
    this.dark = false,
    this.free = false,
    this.row = CityRowKind.plain,
    this.pins = CityPinKind.user,
    this.sheet = Colors.white,
    this.ink = const Color(0xFF16202E),
    this.mute = const Color(0xFF647084),
    this.soft = const Color(0xFFF1F3F6),
    this.accent = const Color(0xFFFFC21A),
    this.onAccent = const Color(0xFF1F1700),
    this.check,
    this.button = const Color(0xF2FFFFFF),
    this.top = const Color(0xFF16202E),
  });

  /// 영어 원문. 화면에서 tr().
  final String title, about;
  final DrawnLook map;

  /// 간 도시가 있는 나라를 칠한다.
  final bool paints;
  final bool dark, free;
  final CityRowKind row;
  final CityPinKind pins;

  /// 아래 판, 글자, 흐린 글자, 입력칸, 고른 단추, 체크, 지도 위 단추와 글자.
  final Color sheet, ink, mute, soft, accent, onAccent, button, top;
  final Color? check;

  Color get tick => check ?? accent;
  bool get globe => map.globe;

  /// 겹치는 핀을 하나로 모아 개수를 쓰는 것은 2번 지도뿐이다.
  bool get gathers => this == painted;
  bool get locked => !free && !PremiumLock.subscribed;
  String get thumbnail => 'assets/map_themes/thumb_city_$name.webp';

  /// 큰 그림이 있는 줄은 간 도시부터 보여 준다.
  bool get startsVisited => switch (row) { CityRowKind.strip || CityRowKind.grouped || CityRowKind.slide || CityRowKind.glass => true, _ => false };

  TextStyle display(double size, {Color? color}) => switch (row) {
    CityRowKind.poster || CityRowKind.strip => GoogleFonts.barlowCondensed(fontSize: size, height: 1.05, fontWeight: FontWeight.w800, color: color ?? ink),
    _ => TextStyle(fontSize: size, height: 1.15, fontWeight: FontWeight.w700, color: color ?? ink),
  };

  static CityLook read(String? name) {
    for (final l in values) {
      if (l.name == name && !l.locked) return l;
    }
    return clean;
  }
}

/// 지도에 찍히는 도시.
class CityPin {
  CityPin(this.city, {required this.color, required this.size, this.heart = false})
    : at = LatLng(city.latitude, city.longitude),
      ball = unitVector(city.latitude, city.longitude);

  final City city;
  final Color color;

  /// 화면에서의 반지름.
  final double size;

  /// 가고 싶은 도시.
  final bool heart;
  final LatLng at;
  final Vec ball;
}

/// 겹치는 핀을 한데 모은 자리.
class PinSpot {
  PinSpot(this.pin, this.at, this.radius);

  final CityPin pin;
  final Offset at;
  final double radius;
  int count = 1;
}

/// [places]를 앞에서부터 놓고, 이미 놓인 핀을 많이 가리는 것은 그 핀에 센다.
List<PinSpot> gatherPins(Iterable<(CityPin, Offset)> places, double Function(CityPin) radius, {bool gather = true}) {
  final spots = <PinSpot>[], grid = <(int, int), List<PinSpot>>{};
  const cell = 48.0;
  for (final (pin, at) in places) {
    final r = radius(pin), x = (at.dx / cell).floor(), y = (at.dy / cell).floor();
    PinSpot? over;
    if (gather) {
      search:
      for (var i = -1; i <= 1; i++) {
        for (var j = -1; j <= 1; j++) {
          for (final s in grid[(x + i, y + j)] ?? const <PinSpot>[]) {
            if (s.pin.heart == pin.heart && (s.at - at).distance < (s.radius + r) * .62) {
              over = s;
              break search;
            }
          }
        }
      }
    }
    if (over != null) {
      over.count++;
      continue;
    }
    final spot = PinSpot(pin, at, r);
    spots.add(spot);
    (grid[(x, y)] ??= []).add(spot);
  }
  return spots;
}

enum PinDress { flags, dots, photos, none }

/// 지도 화면의 반지름: 국기와 사진은 알아볼 수 있을 만큼은 크게.
double pinRadius(CityPin pin, PinDress dress) => pin.heart
    ? math.max(6.5, pin.size)
    : switch (dress) {
        PinDress.flags => math.max(4, 5 + pin.size * 1.3),
        PinDress.photos => math.max(14, pin.size * 4.6),
        _ => math.max(2, pin.size),
      };

final _names = <(String, CityLook), TextPainter>{};

/// 핀을 그린다. 평면과 지구본이 함께 쓴다.
void paintPins(Canvas canvas, Rect area, List<PinSpot> spots, {required CityLook look, required PinDress dress, required bool names, required OrbImages images}) {
  final used = <Rect>[];
  // 앞에 놓인 큰 도시가 위에 오도록 거꾸로 그린다.
  for (final s in spots.reversed) {
    final at = s.at, r = s.radius;
    if (!area.inflate(r + 4).contains(at)) continue;
    if (s.pin.heart) {
      _heart(canvas, at, r, s.pin.color);
      continue;
    }
    switch (dress) {
      case PinDress.none:
        continue;
      case PinDress.dots:
        final ring = look == CityLook.poster;
        canvas
          ..drawCircle(at, r + 1.4, Paint()..color = ring ? look.ink : Colors.white)
          ..drawCircle(at, ring ? r * .45 : r, Paint()..color = ring ? Colors.white : s.pin.color);
      case PinDress.flags || PinDress.photos:
        final circle = Rect.fromCircle(center: at, radius: r);
        canvas
          ..drawCircle(at + const Offset(0, 1.5), r + 1.5, Paint()
            ..color = const Color(0x55000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2))
          ..drawCircle(at, r + (dress == PinDress.photos ? 2.4 : 1.3), Paint()..color = Colors.white);
        final photo = dress == PinDress.photos ? images[s.pin.city.name]?.info.image : null;
        final picture = photo ?? FlagPictures.instance[s.pin.city.countryIsoA2];
        if (picture == null) {
          canvas.drawCircle(at, r, Paint()..color = s.pin.color);
          break;
        }
        final side = math.min(picture.width, picture.height).toDouble();
        canvas
          ..save()
          ..clipPath(Path()..addOval(circle))
          ..drawImageRect(
            picture,
            Rect.fromCenter(center: Offset(picture.width / 2, picture.height / 2), width: side, height: side),
            circle,
            Paint()..filterQuality = FilterQuality.medium,
          )
          ..restore();
    }
  }
  for (final s in spots) {
    if (s.count > 1 && !s.pin.heart && dress != PinDress.dots && dress != PinDress.none) {
      final text = TextPainter(
        text: TextSpan(text: '${s.count}', style: const TextStyle(fontFamily: 'Roboto', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800, height: 1)),
        textDirection: TextDirection.ltr,
      )..layout();
      final c = s.at + Offset(s.radius * .85, -s.radius * .85), half = math.max(7.0, text.width / 2 + 3.5);
      final box = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: half * 2, height: 14), const Radius.circular(7));
      canvas
        ..drawRRect(box, Paint()..color = const Color(0xFF16202E))
        ..drawRRect(box, Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white);
      text.paint(canvas, c - Offset(text.width / 2, text.height / 2));
    }
  }
  if (!names) return;
  for (final s in spots) {
    if (s.pin.heart || !area.contains(s.at)) continue;
    final text = _names.putIfAbsent((cityLabel(s.pin.city.name), look), () => TextPainter(
      text: TextSpan(
        text: cityLabel(s.pin.city.name),
        style: look.display(look == CityLook.poster ? 16 : 12.5, color: look.dark ? Colors.white : look.ink).copyWith(
          shadows: [for (var i = 0; i < 3; i++) Shadow(color: look == CityLook.poster ? const Color(0xFFFBC02D) : look.dark ? Colors.black : Colors.white, blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 130));
    for (final right in const [true, false]) {
      final box = Offset(right ? s.at.dx + s.radius + 5 : s.at.dx - s.radius - 5 - text.width, s.at.dy - text.height / 2) & text.size;
      if (used.any((u) => u.overlaps(box)) || spots.any((o) => o != s && box.contains(o.at))) continue;
      used.add(box);
      text.paint(canvas, box.topLeft);
      break;
    }
  }
}

void _heart(Canvas canvas, Offset at, double r, Color color) {
  final icon = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(Icons.favorite.codePoint),
      style: TextStyle(
        fontFamily: Icons.favorite.fontFamily, fontSize: r * 2, height: 1, color: color,
        shadows: const [Shadow(color: Colors.white, blurRadius: 1.5), Shadow(color: Color(0x88000000), blurRadius: 3)],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  icon.paint(canvas, at - Offset(icon.width / 2, icon.height / 2));
}

/// 평면 지도의 핀. FlutterMap의 자식으로 쓴다.
class CityPinLayer extends StatefulWidget {
  const CityPinLayer({super.key, required this.pins, required this.look, required this.dress});

  final List<CityPin> pins;
  final CityLook look;
  final PinDress dress;

  @override
  State<CityPinLayer> createState() => CityPinLayerState();
}

class CityPinLayerState extends State<CityPinLayer> {
  final _images = OrbImages();
  List<PinSpot>? _spots;
  double _zoom = -1;

  /// 지도 좌표(확대 [_zoom])에서의 묶음이라 지도를 끌 때는 다시 셀 필요가 없다.
  List<PinSpot> _gathered(MapCamera camera) {
    final zoom = (camera.zoom * 8).round() / 8;
    if (_spots != null && zoom == _zoom) return _spots!;
    _zoom = zoom;
    return _spots = gatherPins(
      [for (final p in widget.pins) (p, _at(camera, p.at, zoom))],
      (p) => pinRadius(p, widget.dress),
      gather: widget.look.gathers,
    );
  }

  static Offset _at(MapCamera camera, LatLng p, double zoom) {
    final q = camera.project(p, zoom);
    return Offset(q.x, q.y);
  }

  List<PinSpot> _onScreen(MapCamera camera) {
    final spots = _gathered(camera), k = math.pow(2, camera.zoom - _zoom).toDouble(), o = camera.pixelOrigin;
    return [for (final s in spots) PinSpot(s.pin, Offset(s.at.dx * k - o.x, s.at.dy * k - o.y), s.radius)..count = s.count];
  }

  /// 누른 자리의 핀.
  PinSpot? hit(MapCamera camera, Offset at) => nearestPin(_onScreen(camera), at);

  @override
  void didUpdateWidget(CityPinLayer old) {
    super.didUpdateWidget(old);
    _spots = null;
  }

  @override
  void dispose() {
    _images.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context), spots = _onScreen(camera);
    if (widget.dress == PinDress.photos) {
      final area = (Offset.zero & Size(camera.size.x, camera.size.y)).inflate(40);
      for (final s in spots.where((s) => !s.pin.heart && area.contains(s.at)).take(60)) {
        final picture = TripArt.painting(s.pin.city.name, iso: s.pin.city.countryIsoA2, thumb: true);
        if (picture != null) _images.ask(s.pin.city.name, picture, width: 160);
      }
    }
    return IgnorePointer(
      child: MobileLayerTransformer(
        child: CustomPaint(painter: _FlatPins(spots, widget.look, widget.dress, camera.zoom, _images)),
      ),
    );
  }
}

PinSpot? nearestPin(List<PinSpot> spots, Offset at) {
  PinSpot? best;
  var near = double.infinity;
  for (final s in spots) {
    final d = (s.at - at).distance;
    if (d < s.radius + 10 && d < near) {
      near = d;
      best = s;
    }
  }
  return best;
}

class _FlatPins extends CustomPainter {
  _FlatPins(this.spots, this.look, this.dress, this.zoom, this.images) : super(repaint: Listenable.merge([FlagPictures.instance, images]));

  final List<PinSpot> spots;
  final CityLook look;
  final PinDress dress;
  final double zoom;
  final OrbImages images;

  @override
  void paint(Canvas canvas, Size size) => paintPins(canvas, Offset.zero & size, spots,
      look: look, dress: dress, names: zoom > 2.4 && (look == CityLook.dots || look == CityLook.poster), images: images);

  @override
  bool shouldRepaint(_FlatPins old) => true;
}

/// 도시 한 줄. 모양만 다르고 하는 일은 모두 같다.
class CityLookRow extends StatelessWidget {
  const CityLookRow({
    super.key,
    required this.look,
    required this.city,
    required this.detail,
    required this.visited,
    required this.onTap,
    required this.onCenter,
    required this.onWish,
    required this.onVisited,
    required this.wishColor,
    required this.barColor,
    this.showWish = true,
    this.tint,
  });

  final CityLook look;
  final City city;
  final CityVisitDetail? detail;
  final bool visited, showWish;
  final VoidCallback onTap, onCenter, onWish;
  final ValueChanged<bool> onVisited;
  final Color wishColor, barColor;

  /// 나라마다 색이 다른 지도에서 그 나라의 색.
  final Color? tint;

  /// 간 때와 머문 날. 기록이 없으면 나라와 인구.
  String _line() {
    if (visited && look.startsVisited) {
      final days = detail?.totalDurationInDays() ?? 0;
      DateTime? last;
      for (final r in detail?.visitDateRanges ?? const []) {
        final d = r.arrival as DateTime?;
        if (d != null && (last == null || d.isAfter(last))) last = d;
      }
      final parts = [
        if (last != null) monthLabel(last, AppLocale.instance.locale.languageCode),
        if (days > 0) tripCount(days, '1 day', '{0} days'),
      ];
      if (parts.isNotEmpty) return parts.join(', ');
    }
    final people = NumberFormat.compact().format(city.population);
    return '${AppLocale.instance.countryName(city.country)}, $people';
  }

  Widget _flag(double w, double h) => CountryFlag.fromCountryCode(city.countryIsoA2, theme: ImageTheme(width: w, height: h));

  Widget _round(double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: look.ink.withValues(alpha: .12))),
    child: ClipOval(child: CountryFlag.fromCountryCode(city.countryIsoA2)),
  );

  /// 도시 그림. 없으면 국기.
  Widget _picture({double? width, double? height, double radius = 14, bool wide = false}) {
    final image = TripArt.painting(city.name, iso: city.countryIsoA2, thumb: !wide);
    final flag = FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: _flag(90, 60));
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: image == null
            ? flag
            : Image(image: image, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => flag),
      ),
    );
  }

  bool get _wished => detail?.isWishlisted ?? false;

  Widget _center() => IconButton(
    icon: Icon(Icons.location_on_outlined, size: 21, color: look.mute),
    visualDensity: VisualDensity.compact,
    onPressed: onCenter,
    tooltip: tr('Center map'),
  );

  Widget _wish() => !showWish ? const SizedBox.shrink() : IconButton(
    icon: Icon(_wished ? Icons.favorite : Icons.favorite_border, size: 21, color: _wished ? wishColor : look.mute),
    visualDensity: VisualDensity.compact,
    onPressed: onWish,
    tooltip: tr(_wished ? 'Remove from wishlist' : 'Add to wishlist'),
  );

  Widget _check({Color? off}) => IconButton(
    visualDensity: VisualDensity.compact,
    tooltip: tr('Visited'),
    onPressed: () => onVisited(!visited),
    icon: Container(
      width: 27,
      height: 27,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: visited ? look.tick : null,
        border: visited ? null : Border.all(color: off ?? look.mute.withValues(alpha: .5), width: 1.8),
      ),
      child: visited ? Icon(Icons.check_rounded, size: 18, color: look.tick.computeLuminance() > .5 ? const Color(0xFF1F1700) : Colors.white) : null,
    ),
  );

  Widget _words({bool flag = false, double size = 16.5}) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(cityLabel(city.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: look.display(size)),
        const SizedBox(height: 3),
        Row(
          children: [
            if (flag) ...[ClipRRect(borderRadius: BorderRadius.circular(3), child: _flag(19, 13)), const SizedBox(width: 5)],
            Flexible(child: Text(_line(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: look.mute))),
          ],
        ),
      ],
    ),
  );

  Widget _box({required Widget child, Color? color, double radius = 18, EdgeInsets padding = const EdgeInsets.fromLTRB(12, 8, 6, 8), EdgeInsets margin = const EdgeInsets.fromLTRB(16, 0, 16, 8), BorderSide? side}) => Padding(
    padding: margin,
    child: Material(
      color: color ?? Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: side ?? BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    const gap = SizedBox(width: 13);
    return switch (look.row) {
      CityRowKind.plain => InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: look.ink.withValues(alpha: .07)))),
          child: Row(children: [_round(42), gap, _words(), _center(), _wish(), _check()]),
        ),
      ),
      CityRowKind.card => _box(
        color: look.soft,
        child: Row(children: [
          _round(42), gap, _words(), _center(), _wish(),
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 4),
            child: Material(
              color: visited ? look.accent : const Color(0xFFEEF0F4),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => onVisited(!visited),
                child: Container(
                  height: 36,
                  constraints: const BoxConstraints(maxWidth: 104),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (visited) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.check_rounded, size: 16, color: look.onAccent)),
                    Flexible(child: Text(tr(visited ? 'Visited' : 'Visited?'), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: visited ? look.onAccent : look.mute))),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
      CityRowKind.bar => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 16, 8),
          child: Row(children: [
            Container(width: 5, height: 40, decoration: BoxDecoration(color: visited ? barColor : _wished ? wishColor : const Color(0xFFD8DCE3), borderRadius: BorderRadius.circular(3))),
            gap, _words(flag: true), _center(), _wish(), _check(),
          ]),
        ),
      ),
      CityRowKind.poster => _box(
        color: Colors.white,
        child: Row(children: [_picture(width: 54, height: 54), gap, _words(flag: true, size: 23), _center(), _wish(), _check()]),
      ),
      CityRowKind.strip => _box(
        color: look.soft,
        padding: EdgeInsets.zero,
        radius: 20,
        child: SizedBox(
          height: 78,
          child: Stack(fit: StackFit.expand, children: [
            Positioned(right: 0, top: 0, bottom: 0, width: 230, child: _picture(radius: 0, wide: true)),
            DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [look.soft, look.soft, look.soft.withValues(alpha: 0)], stops: const [0, .34, .85]))),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 8, 0),
              child: Row(children: [
                Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(cityLabel(city.name).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: look.display(25, color: Colors.white).copyWith(shadows: const [Shadow(blurRadius: 6)])),
                  Text(_line(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Colors.white, shadows: [Shadow(blurRadius: 5)])),
                ])),
                if (showWish) IconButton(
                  onPressed: onWish,
                  visualDensity: VisualDensity.compact,
                  tooltip: tr(_wished ? 'Remove from wishlist' : 'Add to wishlist'),
                  icon: Icon(_wished ? Icons.favorite : Icons.favorite_border, size: 22, color: _wished ? wishColor : Colors.white, shadows: const [Shadow(blurRadius: 5)]),
                ),
                _check(off: Colors.white),
              ]),
            ),
          ]),
        ),
      ),
      CityRowKind.grouped => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
          child: Row(children: [_picture(width: 48, height: 48), gap, _words(), _center(), _wish(), _check()]),
        ),
      ),
      CityRowKind.slide => _box(
        color: Colors.white,
        radius: 26,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: EdgeInsets.zero,
        child: Column(children: [
          Expanded(child: _picture(width: double.infinity, radius: 0, wide: true)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 8, 12),
            child: Row(children: [_words(flag: true, size: 21), _wish(), _check()]),
          ),
        ]),
      ),
      CityRowKind.tint => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 16, 6),
          child: Row(children: [
            Container(
              width: 58,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: tint ?? look.soft, borderRadius: BorderRadius.circular(14)),
              child: ClipRRect(borderRadius: BorderRadius.circular(4), child: _flag(34, 23)),
            ),
            gap, _words(), _center(), _wish(), _check(),
          ]),
        ),
      ),
      CityRowKind.glass => _box(
        color: look.soft,
        radius: 22,
        side: const BorderSide(color: Colors.white),
        child: Row(children: [_picture(width: 52, height: 52, radius: 16), gap, _words(), _center(), _wish(), _check()]),
      ),
    };
  }
}

/// 날짜 말이 없는 언어도 있어, 그때는 기본 표기로 쓴다.
String monthLabel(DateTime d, String language) => DateFormat.yMMM(DateFormat.localeExists(language) ? language : null).format(d);

/// 안쪽 디자인 단추로 여는 고르는 창.
Future<void> showCityLookPicker(BuildContext context, {required CityLook selected, required ValueChanged<CityLook> onSelected}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: Colors.white,
  builder: (sheet) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .75,
    maxChildSize: .92,
    builder: (context, controller) => ListenableBuilder(
      listenable: SubscriptionService.instance,
      builder: (context, _) => GridView.builder(
        controller: controller,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(sheet).bottom),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 200, mainAxisExtent: 292, crossAxisSpacing: 12, mainAxisSpacing: 14),
        itemCount: CityLook.values.length,
        itemBuilder: (context, i) {
          final look = CityLook.values[i], on = look == selected;
          return Semantics(
            button: true,
            selected: on,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                if (look.locked) return PremiumLock.paywall(sheet, 'city_map_design');
                Navigator.of(sheet).pop();
                onSelected(look);
              },
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: on ? Colors.teal : Colors.black12, width: on ? 3 : 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: look.sheet),
                    child: Stack(fit: StackFit.expand, children: [
                      Image.asset(look.thumbnail, fit: BoxFit.cover, alignment: Alignment.topCenter),
                      if (look.locked) const Positioned(right: 8, top: 8, child: LockBadge()),
                    ]),
                  ),
                ),
                const SizedBox(height: 6),
                Text(tr(look.title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                SizedBox(height: 32, child: Text(tr(look.about), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, height: 1.25, color: Colors.black54))),
              ]),
            ),
          );
        },
      ),
    ),
  ),
);
