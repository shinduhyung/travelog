import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_pins.dart';
import 'package:jidoapp/trips/trip_style.dart';

const _bold = 'TripBold';

/// The city's sticker as it is; cities without one show their picture.
class PinSticker extends StatelessWidget {
  const PinSticker(this.spot, {super.key, required this.names, required this.nameScale});

  final PinSpot spot;
  final bool names;
  final double nameScale;

  @override
  Widget build(BuildContext context) {
    final source = ResizeImage(TripArt.stickerImage(spot.name, iso: spot.flag), width: 320);
    Widget picture() => Padding(padding: const EdgeInsets.all(5), child: PinPicture(spot, names: names, nameScale: nameScale));
    return Stack(
      fit: StackFit.expand,
      children: [
        Transform.translate(
          offset: const Offset(0, 3),
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3, tileMode: TileMode.decal),
            child: Image(
              image: source,
              fit: BoxFit.contain,
              color: spot.selected ? tripAccent : const Color(0x73000000),
              colorBlendMode: BlendMode.srcIn,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
        Image(image: source, fit: BoxFit.contain, excludeFromSemantics: true, errorBuilder: (_, _, _) => picture()),
      ],
    );
  }
}

/// The picture of a place, or its flag, or a plain dusk.
class _Art extends StatelessWidget {
  const _Art(this.spot);

  final PinSpot spot;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B5B84), tripNavy]),
    ),
    child: spot.images.isEmpty && spot.flag == null
        ? const SizedBox.expand()
        : SizedBox.expand(child: ArtImage(spot.images, square: true, flag: spot.flag, decode: 320, fallback: const SizedBox.shrink())),
  );
}

/// White paper in a shape, with its shadow.
class _Paper extends CustomPainter {
  const _Paper(this.shape, this.color);

  final Path Function(Size) shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = shape(size);
    canvas
      ..drawPath(path.shift(const Offset(0, 4)), Paint()
        ..color = const Color(0x59000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5))
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Paper old) => old.color != color;
}

class _Cut extends CustomClipper<Path> {
  const _Cut(this.shape);

  final Path Function(Size) shape;

  @override
  Path getClip(Size size) => shape(size);

  @override
  bool shouldReclip(_Cut old) => false;
}

Path _archPath(Size s) => Path()
  ..moveTo(0, s.height)
  ..lineTo(0, s.width / 2)
  ..arcToPoint(Offset(s.width, s.width / 2), radius: Radius.circular(s.width / 2))
  ..lineTo(s.width, s.height)
  ..close();

/// An arched window with the name on its sill.
class PinArch extends StatelessWidget {
  const PinArch(this.spot, {super.key, required this.names, required this.nameScale});

  final PinSpot spot;
  final bool names;
  final double nameScale;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, sill = names && w > 40 ? w * .25 * math.min(nameScale, 1.4) : 0.0, edge = w * .05;
      return CustomPaint(
        painter: _Paper(_archPath, spot.selected ? tripAccent : Colors.white),
        child: Padding(
          padding: EdgeInsets.fromLTRB(edge, edge, edge, sill == 0 ? edge : 0),
          child: Column(
            children: [
              Expanded(child: ClipPath(clipper: const _Cut(_archPath), child: _Art(spot))),
              if (sill > 0)
                SizedBox(
                  height: sill,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        placeName(spot.name),
                        maxLines: 1,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(color: spot.selected ? Colors.white : tripInk, fontSize: sill * .72, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -.2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

Path _stampPath(Size s) {
  const across = 8, down = 10;
  final path = Path()..moveTo(0, 0);
  void edge(double dx, double dy, int count, double step) {
    final r = step * .3, straight = (step - 2 * r) / 2;
    for (var i = 0; i < count; i++) {
      path
        ..relativeLineTo(dx * straight, dy * straight)
        ..relativeArcToPoint(Offset(dx * 2 * r, dy * 2 * r), radius: Radius.circular(r), clockwise: false)
        ..relativeLineTo(dx * straight, dy * straight);
    }
  }

  edge(1, 0, across, s.width / across);
  edge(0, 1, down, s.height / down);
  edge(-1, 0, across, s.width / across);
  edge(0, -1, down, s.height / down);
  return path..close();
}

/// A postage stamp of the city, stuck on a little askew.
class PinStamp extends StatelessWidget {
  const PinStamp(this.spot, {super.key, required this.names, required this.nameScale});

  final PinSpot spot;
  final bool names;
  final double nameScale;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, words = names && w > 40;
      final tilt = const [-4, 3, -3, 4, -2][spot.name.codeUnits.fold(0, (a, b) => a + b) % 5];
      return Transform.rotate(
        angle: tilt * math.pi / 180,
        child: CustomPaint(
          painter: _Paper(_stampPath, spot.selected ? tripAccent : const Color(0xFFFFFDF7)),
          child: Padding(
            padding: EdgeInsets.fromLTRB(w * .085, w * .085, w * .085, words ? w * .06 : w * .085),
            child: Column(
              children: [
                Expanded(child: _Art(spot)),
                if (words)
                  SizedBox(
                    height: w * .27 * math.min(nameScale, 1.4),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          placeName(spot.name).toUpperCase(),
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(fontFamily: _bold, color: spot.selected ? Colors.white : tripInk, fontSize: w * .19 * nameScale, height: 1.1, letterSpacing: .3),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// How much longer than its head a drop is.
double dropTip(double head) => head * .19;

Path _dropPath(Size s) {
  final r = s.width / 2, h = s.height;
  return Path()
    ..moveTo(r, h)
    ..cubicTo(r * .76, h - r * .4, 0, r * 1.82, 0, r)
    ..arcToPoint(Offset(s.width, r), radius: Radius.circular(r))
    ..cubicTo(s.width, r * 1.82, r * 1.24, h - r * .4, r, h)
    ..close();
}

/// A round pin that points at its place, with the city or its flag in it.
class PinDrop extends StatelessWidget {
  const PinDrop(this.spot, {super.key, required this.flag});

  final PinSpot spot;
  final bool flag;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, edge = w * (flag ? .08 : .06), iso = spot.flag;
      return CustomPaint(
        painter: _Paper(_dropPath, spot.selected ? tripAccent : Colors.white),
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            width: w,
            height: w,
            padding: EdgeInsets.all(edge),
            child: ClipOval(child: flag && iso?.length == 2 ? TripFlagCover(iso!) : _Art(spot)),
          ),
        ),
      );
    },
  );
}

/// A disc with a figure in it: the turn of the city, or its nights.
class PinDisc extends StatelessWidget {
  const PinDisc(this.text, {super.key, required this.color, required this.ink});

  final String text;
  final Color color, ink;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final h = box.maxHeight;
      return Container(
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: h * .12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(h),
          border: Border.all(color: Colors.white, width: (h * .09).clamp(2.0, 3.0)),
          boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 7, offset: Offset(0, 3))],
        ),
        child: text.isEmpty
            ? null
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, maxLines: 1, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: _bold, color: ink, fontSize: h * .56, height: 1.1)),
              ),
      );
    },
  );
}

TextStyle _wordStyle(double size, bool poster) =>
    TextStyle(fontFamily: poster ? _bold : null, fontSize: size, height: 1.15, fontWeight: poster ? FontWeight.w400 : FontWeight.w700, letterSpacing: poster ? .2 : -.1);

final _sizes = <(String, double, bool), Size>{};

/// The room a name takes on the map.
Size pinWordSize(String text, double size, bool poster) {
  if (_sizes.length > 600) _sizes.clear();
  return _sizes[(text, size, poster)] ??= () {
    final painter = TextPainter(text: TextSpan(text: text, style: _wordStyle(size, poster)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    final room = Size(math.min(painter.width + 6, 190), painter.height + 2);
    painter.dispose();
    return room;
  }();
}

/// A name written on the map itself, with an edge that keeps it readable.
class PinWord extends StatelessWidget {
  const PinWord(this.text, {super.key, required this.lean, required this.size, required this.poster, required this.dark, required this.selected});

  final String text;
  final double size;
  final bool poster, dark, selected;

  /// Towards the mark it belongs to.
  final Alignment lean;

  @override
  Widget build(BuildContext context) {
    final style = _wordStyle(size, poster);
    Widget word(TextStyle style) => Text(text, maxLines: 1, textScaler: TextScaler.noScaling, style: style);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: lean,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
        child: Stack(
          children: [
            word(style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size * .28
                ..strokeJoin = StrokeJoin.round
                ..color = dark ? const Color(0xFF0B1830) : Colors.white,
            )),
            word(style.copyWith(color: selected ? tripAccent : dark ? Colors.white : tripInk)),
          ],
        ),
      ),
    );
  }
}
