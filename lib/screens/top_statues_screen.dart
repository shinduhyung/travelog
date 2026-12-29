import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/widgets/top_masthead.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/utils/landmark_aliases.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:provider/provider.dart';

part 'top_statue_cutouts.dart';

const _background = Color(0xFFE0E1D9);
const _card = Color(0xFFF0F0E9);
const _muted = Color(0xFF505B53);
const _line = Color(0xFFADB4A7);
const _heightLimit = 200.0;
const _visitedCard = Color(0xFF111A33);
const _visitedGold = Color(0xFFF2CF73);

/// An unvisited statue is a faint grey shape: colour is the reward for going.
const _unvisitedArt = ColorFilter.matrix([
  .12, .40, .04, 0, 78, //
  .12, .40, .04, 0, 82,
  .12, .40, .04, 0, 78,
  0, 0, 0, .62, 0,
]);

class _Statue {
  const _Statue(this.name, this.height, this.country, this.art);

  final String name;
  final double height;
  final String country;
  final int art;

  String get landmarkName => canonicalLandmarkName(name);
  String get heightLabel =>
      '${height.toStringAsFixed(height % 1 == 0 ? 0 : 1)} m';
}

/// Highest first. [_Statue.art] numbers the painting and its cut-out.
const _statues = [
  _Statue('Statue of Unity', 182, 'IN', 0),
  _Statue('Spring Temple Buddha', 128, 'CN', 1),
  _Statue('Laykyun Sekkya', 116, 'MM', 2),
  _Statue('Guanyin of Nanshan', 108, 'CN', 6),
  _Statue('Vishwas Swaroopam', 106, 'IN', 3),
  _Statue('Ushiku Daibutsu', 100, 'JP', 4),
  _Statue('Sendai Daikannon', 100, 'JP', 5),
  _Statue('Great Buddha of Thailand', 92, 'TH', 7),
  _Statue('Dai Kannon of Kita no Miyako Park', 88, 'JP', 8),
  _Statue('Grand Buddha at Ling Shan', 88, 'CN', 11),
  _Statue('Mamayev Kurgan', 85, 'RU', 9),
  _Statue('Awaji Kannon', 80, 'JP', 10),
  _Statue('Leshan Giant Buddha', 71, 'CN', 12),
  _Statue('African Renaissance Monument', 49, 'SN', 13),
  _Statue('Statue of Liberty', 46, 'US', 14),
  _Statue('Lord Murugan Statue', 42.7, 'MY', 16),
  _Statue('Ataturk Mask', 42, 'TR', 15),
  _Statue('Genghis Khan Statue Complex', 40, 'MN', 17),
  _Statue('Adiyogi Shiva Statue', 34, 'IN', 19),
  _Statue('Christ the Redeemer', 30, 'BR', 18),
];

class TopStatuesScreen extends StatefulWidget {
  const TopStatuesScreen({super.key});

  static final landmarkNames = List<String>.unmodifiable(
    _statues.map((statue) => statue.landmarkName),
  );

  @override
  State<TopStatuesScreen> createState() => _TopStatuesScreenState();
}

class _TopStatuesScreenState extends State<TopStatuesScreen> {
  final _adding = <String>{};

  void _open(_Statue statue, Landmark? landmark) {
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, const Color(0xFF8E7BA3));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('${statue.name} details not found in database', entities: [statue.name])),
      ),
    );
  }

  Future<void> _addVisit(Landmark landmark) async {
    final provider = context.read<LandmarksProvider>();
    if (provider.visitedLandmarks.contains(landmark.name) ||
        !_adding.add(landmark.name)) {
      return;
    }
    setState(() {});
    try {
      await provider.addVisitDate(landmark.name);
    } finally {
      _adding.remove(landmark.name);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<LandmarksProvider>();
    final names = TopStatuesScreen.landmarkNames;
    final landmarks = {
      for (final landmark in provider.allLandmarks)
        if (names.contains(landmark.name)) landmark.name: landmark,
    };
    final visits = provider.visitedLandmarks;
    final visitedCount = names.where(visits.contains).length;

    Widget list(BuildContext context, {bool picture = false}) => LayoutBuilder(
              builder: (context, constraints) {
                const padding = 12.0;
                const gap = 8.0;
                final width = constraints.maxWidth;
                final columns = width >= 880
                    ? 4
                    : width >= 590
                    ? 3
                    : 2;
                final cardWidth =
                    (width - padding * 2 - gap * (columns - 1)) / columns;
                final chartHeight = (cardWidth * 1.25).clamp(150.0, 290.0);
                final labelHeight =
                    MediaQuery.textScalerOf(context).scale(13) * 1.12 * 3;
                return CustomScrollView(
                  shrinkWrap: picture,
                  primary: !picture,
                  slivers: [
                    SliverToBoxAdapter(
                      child: TopMasthead(
                        style: MastheadStyle.statues,
                        title: tr('Tallest Statues'),
                        visited: visitedCount,
                        total: _statues.length,
                        onShare: () => TopPickShare.share(
                          context,
                          name: 'statues',
                          title: tr('Tallest Statues'),
                          background: _background,
                          width: 900,
                          builder: (context) => Column(
                            children: [
                              list(context, picture: true),
                              const TopPickSignature(
                                color: _muted,
                                font: 'serif',
                                rules: true,
                                scale: 1.6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: Divider(height: 1, color: _line),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        padding,
                        9,
                        padding,
                        picture ? 0 : 16,
                      ),
                      sliver: SliverGrid.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: gap,
                          mainAxisSpacing: gap,
                          mainAxisExtent: chartHeight + labelHeight + 61,
                        ),
                        itemCount: _statues.length,
                        itemBuilder: (context, index) {
                          final statue = _statues[index];
                          final landmark = landmarks[statue.landmarkName];
                          final visited = visits.contains(statue.landmarkName);
                          void open() => _open(statue, landmark);
                          return _StatueTile(
                            statue: statue,
                            chartHeight: chartHeight,
                            visited: visited,
                            onOpen: open,
                            onVisit:
                                landmark == null ||
                                    _adding.contains(statue.landmarkName)
                                ? null
                                : visited
                                ? open
                                : () => _addVisit(landmark),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: Builder(builder: list),
          ),
        ),
      ),
    );
  }
}

class _StatueTile extends StatelessWidget {
  const _StatueTile({
    required this.statue,
    required this.chartHeight,
    required this.visited,
    required this.onOpen,
    required this.onVisit,
  });

  final _Statue statue;
  final double chartHeight;
  final bool visited;
  final VoidCallback onOpen;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) {
    final name = statue.name;
    return Material(
      color: visited ? _visitedCard : _card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: visited ? _visitedCard : _line),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: chartHeight,
                child: _StatueArt(statue.art, statue.height, visited),
              ),
              Row(
                children: [
                  Semantics(
                    label: statue.country,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: SizedBox(
                        width: 23,
                        height: 15,
                        child: CountryFlag.fromCountryCode(statue.country),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      statue.heightLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: visited ? _visitedGold : _muted,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (TopPickCapture.of(context))
                    SizedBox(
                      height: 44,
                      child: visited
                          ? const Icon(Icons.check_circle_rounded,
                              color: _visitedGold, size: 22)
                          : null,
                    )
                  else
                  IconButton(
                    onPressed: onVisit,
                    tooltip: '${tr(visited ? 'Visited' : 'Add Visit')} · $name',
                    style: IconButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: EdgeInsets.zero,
                      foregroundColor: visited ? _visitedGold : _muted,
                      disabledForegroundColor: _line,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      visited
                          ? Icons.check_circle_rounded
                          : Icons.add_circle_outline_rounded,
                      size: visited ? 26 : 20,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Text(
                  name,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: visited ? Colors.white : _muted,
                    fontFamily: 'serif',
                    fontSize: 13,
                    height: 1.12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The statue, cut out of its painting and stood on a height scale.
class _StatueArt extends StatelessWidget {
  const _StatueArt(this.index, this.height, this.visited);

  final int index;
  final double height;
  final bool visited;

  static const _left = 23.0;
  static const _top = 9.0;

  Widget _tint(Widget art) =>
      visited ? art : ColorFiltered(colorFilter: _unvisitedArt, child: art);

  static Rect _bounds(int index) {
    var left = 1000.0, top = 1000.0, right = 0.0, bottom = 0.0;
    for (final polygon in _cutouts[index]) {
      for (var i = 0; i < polygon.length; i += 2) {
        left = math.min(left, polygon[i].toDouble());
        right = math.max(right, polygon[i].toDouble());
        top = math.min(top, polygon[i + 1].toDouble());
        bottom = math.max(bottom, polygon[i + 1].toDouble());
      }
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final base = size.height - 8;
          final plotHeight = base - _top;
          final children = <Widget>[
            Positioned.fill(
              child: CustomPaint(painter: _HeightScale(visited)),
            ),
          ];
          if (plotHeight > 0 && size.width > _left + 10) {
            final bounds = _bounds(index);
            final scale = math.min(
              plotHeight * height / _heightLimit / bounds.height,
              (size.width - _left - 10) / bounds.width,
            );
            final art = bounds.size * scale;
            final middle = (_left + size.width - 4) / 2;
            if (visited) {
              children.add(Positioned(
                left: middle - art.width / 2,
                top: base - art.height,
                width: art.width,
                height: art.height,
                child: CustomPaint(painter: _Halo(_CutoutClipper(index, bounds))),
              ));
            }
            children.add(Positioned(
              left: middle - art.width / 2,
              top: base - art.height,
              width: art.width,
              height: art.height,
              child: _tint(
                ClipPath(
                clipper: _CutoutClipper(index, bounds),
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 1000 * scale,
                  maxWidth: 1000 * scale,
                  minHeight: 1000 * scale,
                  maxHeight: 1000 * scale,
                  child: Transform.translate(
                    offset: -bounds.topLeft * scale,
                    child: Image.asset(
                      'assets/statue_art/${index.toString().padLeft(2, '0')}.webp',
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              ),
            ));
          }
          return Stack(children: children);
        },
      );
}

class _CutoutClipper extends CustomClipper<Path> {
  const _CutoutClipper(this.index, this.bounds);

  final int index;
  final Rect bounds;

  @override
  Path getClip(Size size) {
    final scale = size.width / bounds.width;
    final path = Path();
    for (final polygon in _cutouts[index]) {
      path.addPolygon([
        for (var i = 0; i < polygon.length; i += 2)
          (Offset(polygon[i].toDouble(), polygon[i + 1].toDouble()) -
                  bounds.topLeft) *
              scale,
      ], true);
    }
    // Later polygons are holes: the sky between an arm and the body.
    return path..fillType = PathFillType.evenOdd;
  }

  @override
  bool shouldReclip(_CutoutClipper old) => index != old.index;
}

/// The gold glow around a lit statue.
class _Halo extends CustomPainter {
  const _Halo(this.clipper);

  final _CutoutClipper clipper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      clipper.getClip(size),
      Paint()
        ..color = const Color(0xE6FFD466)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  @override
  bool shouldRepaint(_Halo old) => clipper.index != old.clipper.index;
}

class _HeightScale extends CustomPainter {
  const _HeightScale(this.visited);

  final bool visited;

  static const _ticks = [0, 50, 100, 150, 200];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, size.height),
          visited
              ? const [Color(0xFF0A1128), Color(0xFF27365F)]
              : const [Color(0xFFEBEEE6), Color(0xFFD2D7CD)],
        ),
    );
    const left = _StatueArt._left;
    final base = size.height - 8;
    final plotHeight = base - _StatueArt._top;
    if (plotHeight <= 0 || size.width <= left) return;
    if (visited) _paintLights(canvas, size, (left + size.width - 4) / 2, base);
    final guide = Paint()
      ..strokeWidth = .55
      ..color = visited ? const Color(0x33C9D4F0) : const Color(0x9CA3AEA1);
    for (final mark in _ticks) {
      final y = base - plotHeight * mark / _heightLimit;
      canvas.drawLine(Offset(left, y), Offset(size.width - 4, y), guide);
      final label = TextPainter(
        text: TextSpan(
          text: '$mark',
          style: TextStyle(
              color: visited ? const Color(0xFFB9C4E0) : _muted,
              fontSize: 8),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        Offset(left - label.width - 4, y - label.height / 2),
      );
    }
    canvas.drawLine(
      Offset(left, base),
      Offset(size.width - 4, base),
      Paint()
        ..color = visited ? _visitedGold : const Color(0xFF899B8D)
        ..strokeWidth = .82,
    );
  }

  /// Floodlights: two beams crossing on the statue and a pool of light below.
  void _paintLights(Canvas canvas, Size size, double middle, double base) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final side in const [-1.0, 1.0]) {
      final from = Offset(middle + side * size.width * .34, base);
      final to = Offset(middle - side * size.width * .12, 0);
      final spread = size.width * .2;
      canvas.drawPath(
        Path()
          ..moveTo(from.dx - 3, from.dy)
          ..lineTo(to.dx - spread, to.dy)
          ..lineTo(to.dx + spread, to.dy)
          ..lineTo(from.dx + 3, from.dy)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(
            from,
            to,
            const [Color(0xB3FFE7A3), Color(0x0DFFE7A3)],
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(from, 3, Paint()..color = const Color(0xFFFFF6D6));
    }
    final pool = Rect.fromCenter(
      center: Offset(middle, base),
      width: size.width * .9,
      height: 26,
    );
    canvas.drawOval(
      pool,
      Paint()
        ..color = const Color(0x99FFD978)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeightScale old) => visited != old.visited;
}
