import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/utils/landmark_aliases.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:provider/provider.dart';

/// The painting is laid out on a fixed canvas and scaled to the screen width,
/// so labels keep their distance from each other on every phone.
const _canvas = Size(390, 880);
const _tagSize = Size(120, 36);

const _sky = Color(0xFF3A6FAE);
const _red = Color(0xFF9E2A20);
const _paper = Color(0xFFFAF9F4);
const _ink = Color(0xFF34435A);

/// Unvisited peaks fade into the haze: full colour is the reward for going.
const _unvisitedArt = ColorFilter.matrix([
  .17, .40, .05, 0, 76, //
  .14, .43, .05, 0, 83,
  .14, .40, .08, 0, 96,
  0, 0, 0, .94, 0,
]);

class _Peak {
  const _Peak(
    this.name,
    this.label,
    this.height,
    this.image,
    this.art,
    this.tag,
    this.leader,
  );

  final String name, label, height, image;

  /// Where the painted massif sits; it rests on the bottom of this box.
  final Rect art;

  /// Top centre of the name tag.
  final Offset tag;

  /// From the peak's true position on the panorama to its painting or tag.
  final List<Offset> leader;

  String get landmarkName => canonicalLandmarkName(name);
}

// The first point of each leader is projected from the real coordinates with the
// same camera that rendered panorama.webp (looking east from Mont Blanc).
const _peaks = [
  _Peak(
    'Zugspitze',
    'Zugspitze',
    '2,962 m',
    'zugspitze',
    Rect.fromLTWH(0, 92, 130, 84),
    Offset(62, 168),
    [Offset(136, 330), Offset(131, 230), Offset(112, 186)],
  ),
  _Peak(
    'Grossglockner',
    'Grossglockner',
    '3,798 m',
    'grossglockner',
    Rect.fromLTWH(131, 92, 128, 84),
    Offset(195, 168),
    [Offset(187.6, 313), Offset(195, 190)],
  ),
  _Peak(
    'Triglav',
    'Triglav',
    '2,864 m',
    'triglav',
    Rect.fromLTWH(261, 92, 128, 84),
    Offset(328, 168),
    [Offset(238.4, 312), Offset(255, 232), Offset(278, 186)],
  ),
  _Peak(
    'Mount Pilatus',
    'Mount Pilatus',
    '2,128 m',
    'mount_pilatus',
    Rect.fromLTWH(0, 204, 128, 72),
    Offset(62, 266),
    [Offset(81.9, 387), Offset(62, 290)],
  ),
  _Peak(
    'Tre Cime di Lavaredo',
    'Tre Cime',
    '2,999 m',
    'tre_cime_di_lavaredo',
    Rect.fromLTWH(262, 204, 128, 72),
    Offset(328, 266),
    [Offset(209.8, 322), Offset(280, 284)],
  ),
  _Peak(
    'Eiger',
    'Eiger',
    '3,967 m',
    'eiger',
    Rect.fromLTWH(1, 432, 174, 126),
    Offset(90, 546),
    [Offset(112.8, 380), Offset(88, 490)],
  ),
  _Peak(
    'Dufourspitze',
    'Dufourspitze',
    '4,634 m',
    'dufourspitze',
    Rect.fromLTWH(215, 432, 174, 126),
    Offset(300, 546),
    [Offset(185.6, 387), Offset(300, 490)],
  ),
  _Peak(
    'Jungfrau',
    'Jungfrau',
    '4,158 m',
    'jungfrau',
    Rect.fromLTWH(1, 584, 174, 126),
    Offset(90, 698),
    [
      Offset(115.4, 381),
      Offset(178, 470),
      Offset(178, 716),
      Offset(140, 716),
    ],
  ),
  _Peak(
    'Matterhorn',
    'Matterhorn',
    '4,478 m',
    'matterhorn',
    Rect.fromLTWH(215, 584, 174, 126),
    Offset(300, 698),
    [
      Offset(173.1, 397),
      Offset(212, 470),
      Offset(212, 716),
      Offset(250, 716),
    ],
  ),
  _Peak(
    'Mont Blanc',
    'Mont Blanc',
    '4,807 m',
    'mont_blanc',
    Rect.fromLTWH(84, 716, 222, 130),
    Offset(195, 834),
    [Offset(160.6, 431), Offset(195, 500), Offset(195, 780)],
  ),
];

class TopAlpsScreen extends StatefulWidget {
  const TopAlpsScreen({super.key});

  static final landmarkNames = List<String>.unmodifiable(
    _peaks.map((peak) => peak.landmarkName),
  );

  @override
  State<TopAlpsScreen> createState() => _TopAlpsScreenState();
}

class _TopAlpsScreenState extends State<TopAlpsScreen> {
  final _adding = <String>{};

  void _open(_Peak peak, Landmark? landmark) {
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, const Color(0xFF4F79A8));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('${peak.name} details not found in database', entities: [peak.name]))),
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
    final names = TopAlpsScreen.landmarkNames;
    final landmarks = {
      for (final landmark in provider.allLandmarks)
        if (names.contains(landmark.name)) landmark.name: landmark,
    };
    final visits = provider.visitedLandmarks;
    final visitedCount = names.where(visits.contains).length;

    final art = <Widget>[];
    final tags = <Widget>[];
    for (final peak in _peaks) {
      final landmark = landmarks[peak.landmarkName];
      final visited = visits.contains(peak.landmarkName);
      void open() => _open(peak, landmark);
      art.add(
        Positioned.fromRect(
          rect: peak.art,
          child: _PeakArt(peak, visited: visited, onTap: open),
        ),
      );
      tags.add(
        Positioned(
          left: peak.tag.dx - _tagSize.width / 2,
          top: peak.tag.dy,
          width: _tagSize.width,
          height: _tagSize.height,
          child: _PeakTag(
            peak: peak,
            visited: visited,
            onOpen: open,
            onVisit: landmark == null || _adding.contains(peak.landmarkName)
                ? null
                : visited
                    ? open
                    : () => _addVisit(landmark),
          ),
        ),
      );
    }

    Widget painting(BuildContext context) {
      final picture = TopPickCapture.of(context);
      return SizedBox.fromSize(
        size: _canvas,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/top_alps/panorama.webp',
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
            ),
            Positioned.fill(
              child: CustomPaint(painter: _Leaders(visits)),
            ),
            ...art,
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _Dots(visits)),
              ),
            ),
            ...tags,
            Positioned(
              left: 46,
              right: 46,
              top: 10,
              child: _Title(visitedCount),
            ),
            if (picture)
              // In the open sky under the title.
              const Positioned(
                left: 0,
                right: 0,
                top: 77,
                child: TopPickSignature(
                  color: Colors.white,
                  font: 'serif',
                  shadows: _Title._shadow,
                  padding: EdgeInsets.symmetric(horizontal: 16),
                ),
              )
            else ...[
              if (Navigator.canPop(context))
                const Positioned(
                  left: 0,
                  top: 6,
                  child: BackButton(color: Colors.white),
                ),
              Positioned(
                right: 0,
                top: 6,
                child: TopPickShareButton(
                  color: Colors.white,
                  onShare: () => TopPickShare.share(
                    context,
                    name: 'alps',
                    title: tr('Best of the Alps'),
                    background: _sky,
                    width: _canvas.width,
                    builder: painting,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: _sky,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(constraints.maxWidth, 480.0);
            final inset = MediaQuery.paddingOf(context).bottom;
            return SingleChildScrollView(
              child: Column(
                children: [
                  Center(
                    child: SizedBox(
                      width: width,
                      child: FittedBox(
                        child: Builder(builder: painting),
                      ),
                    ),
                  ),
                  // Lets the foot of the panorama scroll above the system
                  // navigation bar, with the meadow carrying on behind it.
                  if (inset > 0)
                    Container(
                      width: width,
                      height: inset,
                      color: const Color(0xFF687C45),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.visited);

  final int visited;

  static const _shadow = [
    Shadow(color: Color(0x99143258), offset: Offset(0, 2), blurRadius: 6),
  ];

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tr('Best of the Alps'),
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'serif',
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w700,
                fontSize: 31,
                shadows: _shadow,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${tr('Looking east from Mont Blanc')} · '
              '${tr('$visited of ${_peaks.length} visited')}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                letterSpacing: .6,
                fontWeight: FontWeight.w600,
                shadows: _shadow,
              ),
            ),
          ),
        ],
      );
}

class _PeakArt extends StatelessWidget {
  const _PeakArt(this.peak, {required this.visited, required this.onTap});

  final _Peak peak;
  final bool visited;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final painting = Image.asset(
      'assets/top_alps/${peak.image}.webp',
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    Widget image = painting;
    if (!visited) {
      image = ColorFiltered(colorFilter: _unvisitedArt, child: image);
    }
    // The tag already announces the peak, so the painting stays silent.
    return GestureDetector(
      onTap: onTap,
      excludeFromSemantics: true,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          // A visited massif catches a golden sunrise; a soft shadow lifts
          // every massif off the relief.
          if (visited)
            for (final blur in const [9.0, 3.0])
              _silhouette(painting, const Color(0xFFFFC53D), blur, Offset.zero),
          _silhouette(
            painting,
            const Color(0x8C0B1B33),
            4,
            const Offset(4, 3),
          ),
          image,
        ],
      ),
    );
  }

  static Widget _silhouette(
    Widget painting,
    Color color,
    double blur,
    Offset offset,
  ) =>
      Transform.translate(
        offset: offset,
        child: ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            child: painting,
          ),
        ),
      );
}

class _PeakTag extends StatelessWidget {
  const _PeakTag({
    required this.peak,
    required this.visited,
    required this.onOpen,
    required this.onVisit,
  });

  final _Peak peak;
  final bool visited;
  final VoidCallback onOpen;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) {
    final color = visited ? Colors.white : _ink;
    return Material(
      color: visited ? _red : _paper,
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(5, 2, 0, 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tr(peak.label),
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: color,
                          fontFamily: 'serif',
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        peak.height,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (TopPickCapture.of(context))
            SizedBox(
              width: visited ? 26 : 5,
              child: visited
                  ? Icon(Icons.check_circle_rounded, color: color, size: 18)
                  : null,
            )
          else
          IconButton(
            onPressed: onVisit,
            tooltip:
                '${tr(visited ? 'Visited' : 'Add Visit')} · ${peak.name}',
            style: IconButton.styleFrom(
              minimumSize: const Size(34, 36),
              maximumSize: const Size(34, 36),
              padding: EdgeInsets.zero,
              foregroundColor: color,
              disabledForegroundColor: color.withValues(alpha: .35),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(
              visited
                  ? Icons.check_circle_rounded
                  : Icons.add_circle_outline_rounded,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _Leaders extends CustomPainter {
  _Leaders(Set<String> visits)
      : visited = [
          for (final peak in _peaks) visits.contains(peak.landmarkName),
        ];

  final List<bool> visited;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _peaks.length; i++) {
      final path = _curve(_peaks[i].leader);
      for (final (color, width) in [
        (Colors.white.withValues(alpha: .75), 2.3),
        (visited[i] ? _red : const Color(0xFF5A6A84), 1.0),
      ]) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = width
            ..color = color,
        );
      }
    }
  }

  /// Rounds the corners of a leader so the lines read as drawn by hand.
  static Path _curve(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final end = i == points.length - 2
          ? points.last
          : Offset.lerp(points[i], points[i + 1], .5)!;
      path.quadraticBezierTo(points[i].dx, points[i].dy, end.dx, end.dy);
    }
    if (points.length == 2) path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  @override
  bool shouldRepaint(_Leaders old) => true;
}

/// The true position of every peak.
class _Dots extends CustomPainter {
  _Dots(Set<String> visits)
      : visited = [
          for (final peak in _peaks) visits.contains(peak.landmarkName),
        ];

  final List<bool> visited;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _peaks.length; i++) {
      final point = _peaks[i].leader.first;
      canvas.drawCircle(
        point,
        4.4,
        Paint()..color = visited[i] ? Colors.white : _ink,
      );
      canvas.drawCircle(
        point,
        3,
        Paint()..color = visited[i] ? const Color(0xFFB2281E) : Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_Dots old) => true;
}
