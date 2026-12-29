// lib/screens/top_mountains_screen.dart

import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/data/mountain_faces.dart';
import 'package:jidoapp/data/mountain_ridges.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:provider/provider.dart';

const Color _kTheme = Color(0xFF52796F);
const Color _kPaper = Color(0xFFF6E3C5);
const Color _kSeal = Color(0xFFD9472B);
const Color _kSnow = Color(0xFFFFF8EC);
const Color _kInk = Color(0xFF3A2A2A);

/// Back (highest) to front, fading from the sky colour to deep blue.
const List<Color> _kTones = [
  Color(0xFFE2B9A0),
  Color(0xFFC9A3A0),
  Color(0xFFAE8E9E),
  Color(0xFF94809B),
  Color(0xFF7B7396),
  Color(0xFF63698E),
  Color(0xFF4C5C82),
  Color(0xFF384E73),
  Color(0xFF263F62),
  Color(0xFF16304E),
];

const double _kWidth = 355, _kHeight = 742;
const double _kFirstBase = 140, _kStep = 60, _kRise = 88;
const double _kLabelWidth = 148;

/// The highest mountains as a woodblock print of their real skylines, the
/// highest at the top.
class TopMountainsScreen extends StatelessWidget {
  const TopMountainsScreen({super.key});

  static const List<(String, int, String)> _mountains = [
    ('Mount Everest', 8848, 'NP'),
    ('K2', 8611, 'PK'),
    ('Kangchenjunga', 8586, 'NP'),
    ('Lhotse', 8516, 'NP'),
    ('Makalu', 8485, 'NP'),
    ('Cho Oyu', 8188, 'NP'),
    ('Dhaulagiri', 8167, 'NP'),
    ('Manaslu', 8163, 'NP'),
    ('Nanga Parbat', 8126, 'PK'),
    ('Annapurna', 8091, 'NP'),
  ];

  static double _baseOf(int index) => _kFirstBase + _kStep * index;

  static List<Offset> _outline(int index) {
    final ridge = kMountainRidges[_mountains[index].$1]!;
    return [
      for (var i = 0; i < ridge.length; i++)
        Offset(_kWidth * i / (ridge.length - 1),
            _baseOf(index) - ridge[i] * _kRise),
    ];
  }

  static Path _shape(int index) => Path()
    ..addPolygon([
      ..._outline(index),
      const Offset(_kWidth, _kHeight),
      const Offset(0, _kHeight),
    ], true);

  /// Where the named summit stands on the canvas.
  static Offset _summit(int index) => Offset(
      _kWidth * kSummitAt[_mountains[index].$1]!, _baseOf(index) - _kRise);

  /// Each name sits right under its own summit, below the snow.
  static Rect _labelRect(int index) {
    final summit = _summit(index);
    return Rect.fromLTWH(summit.dx - _kLabelWidth / 2, summit.dy + 24,
        _kLabelWidth, 30);
  }

  static int? _mountainAt(Offset point) {
    for (var i = 0; i < _mountains.length; i++) {
      if (_labelRect(i).contains(point)) return i;
    }
    // The ridge drawn last lies on top.
    for (var i = _mountains.length - 1; i >= 0; i--) {
      if (_shape(i).contains(point)) return i;
    }
    return null;
  }

  void _open(BuildContext context, int index) {
    final name = _mountains[index].$1;
    final landmark = context
        .read<LandmarksProvider>()
        .allLandmarks
        .firstWhereOrNull((l) => l.name == name);
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, _kTheme);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('$name details not found in database', entities: [name]))));
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final visited = context.watch<LandmarksProvider>().visitedLandmarks;
    final visitedNames = {
      for (final mountain in _mountains)
        if (visited.contains(mountain.$1)) mountain.$1,
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _kPaper,
        body: SafeArea(
          child: Column(children: [
            Builder(
              builder: (context) => _Masthead(
                climbed: visitedNames.length,
                total: _mountains.length,
                onShare: () => TopPickShare.share(
                  context,
                  name: 'mountains',
                  title: tr('Highest Mountains'),
                  background: _kPaper,
                  builder: (context) => Column(children: [
                    _Masthead(
                        climbed: visitedNames.length,
                        total: _mountains.length),
                    SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.fitWidth,
                        child: _print(context, visitedNames),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            Expanded(
              // The front ridge runs on to the bottom of a tall screen.
              child: ColoredBox(
                color: _kPaper,
                child: LayoutBuilder(builder: (context, constraints) {
                  final drawn = constraints.maxWidth * _kHeight / _kWidth;
                  return Stack(children: [
                    if (drawn < constraints.maxHeight)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: drawn - 1,
                        bottom: 0,
                        child: ColoredBox(color: _kTones.last),
                      ),
                    SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: SizedBox(
                        width: constraints.maxWidth,
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          child: _print(context, visitedNames),
                        ),
                      ),
                    ),
                  ]);
                }),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _print(BuildContext context, Set<String> visitedNames) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final index = _mountainAt(details.localPosition);
        if (index != null) _open(context, index);
      },
      child: SizedBox(
        width: _kWidth,
        height: _kHeight,
        child: MediaQuery.withNoTextScaling(
          child: Stack(children: [
            Positioned.fill(
              child: CustomPaint(painter: _PrintPainter(visitedNames)),
            ),
            // The imprint sits on the nearest ridge of a shared print.
            if (TopPickCapture.of(context))
              Positioned(
                left: 0,
                right: 0,
                bottom: 14,
                child: TopPickSignature(
                  color: _kPaper.withValues(alpha: .85),
                  font: 'serif',
                  rules: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
            for (var i = 0; i < _mountains.length; i++)
              Positioned.fromRect(
                rect: _labelRect(i),
                child: _label(
                    context, i, visitedNames.contains(_mountains[i].$1)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, int index, bool visited) {
    final (name, height, iso) = _mountains[index];
    const ink = Colors.white;
    final metres = height.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
    return Semantics(
      button: true,
      label: '${index + 1} ${name}${visited ? ', ${tr('Visited')}' : ''}',
      onTap: () => _open(context, index),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
              color: const Color(0xB31E2440),
              borderRadius: BorderRadius.circular(9)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 17,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                  width: 17,
                  height: 12,
                  child: CountryFlag.fromCountryCode(iso)),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('${index + 1} ${name}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: ink)),
              ),
            ),
          ]),
        ),
        Text('$metres m',
            style: TextStyle(
                fontSize: 9,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: ink.withValues(alpha: .85))),
          ]),
        ),
      ),
    );
  }
}

/// A poster title: a small line above, a serif headline and the summit count.
class _Masthead extends StatelessWidget {
  const _Masthead(
      {required this.climbed, required this.total, this.onShare});

  final int climbed, total;
  final Future<void> Function()? onShare;

  @override
  Widget build(BuildContext context) {
    Widget rule() => Container(width: 22, height: 1.5, color: _kSeal);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (TopPickCapture.of(context))
          const SizedBox(width: 48)
        else
          const BackButton(color: _kInk),
        Expanded(
          child: Column(children: [
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                rule(),
                const SizedBox(width: 8),
                Text(tr('THE ROOF OF THE WORLD'),
                    style: const TextStyle(
                        fontSize: 10,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w800,
                        color: _kSeal)),
                const SizedBox(width: 8),
                rule(),
              ]),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(tr('Highest Mountains'),
                  maxLines: 1,
                  style: const TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.5,
                      color: _kInk)),
            ),
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                  color: _kInk, borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.flag_rounded, size: 13, color: _kPaper),
                const SizedBox(width: 5),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$climbed / $total ${tr('summited')}',
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _kPaper)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
        // Balances the back button so the title stays centred.
        SizedBox(
          width: 48,
          child: onShare == null
              ? null
              : TopPickShareButton(color: _kInk, onShare: onShare!),
        ),
      ]),
    );
  }
}

class _PrintPainter extends CustomPainter {
  const _PrintPainter(this.visitedNames);

  final Set<String> visitedNames;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawCircle(const Offset(300, 62), 30, Paint()..color = _kSeal);
    for (var i = 0; i < TopMountainsScreen._mountains.length; i++) {
      final shape = TopMountainsScreen._shape(i);
      canvas.drawPath(shape, Paint()..color = _kTones[i]);

      // Sunlit ridges and snow where they lie on the real face.
      canvas.save();
      canvas.clipPath(shape);
      final faces = kMountainFaces[TopMountainsScreen._mountains[i].$1]!;
      final top = TopMountainsScreen._baseOf(i) - kFaceAbove;
      final colours = [
        Color.lerp(_kTones[i], _kSnow, .2)!,
        Color.lerp(_kTones[i], _kSnow, .56)!,
        _kSnow,
      ];
      for (var layer = 0; layer < faces.length; layer++) {
        final path = Path()..fillType = PathFillType.evenOdd;
        for (final loop in faces[layer]) {
          path.addPolygon([
            for (var k = 0; k + 1 < loop.length; k += 2)
              Offset(loop[k].toDouble(), top + loop[k + 1]),
          ], true);
        }
        canvas.drawPath(path, Paint()..color = colours[layer]);
      }
      canvas.restore();

      // Drawn with its own ridge, so nearer mountains can stand in front.
      if (visitedNames.contains(TopMountainsScreen._mountains[i].$1)) {
        _plantFlag(canvas, TopMountainsScreen._summit(i));
      }
    }
  }

  void _plantFlag(Canvas canvas, Offset summit) {
    final tip = summit.translate(0, -26);
    canvas.drawLine(
        summit.translate(0, 2),
        tip,
        Paint()
          ..color = _kInk
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round);
    final cloth = Path()
      ..moveTo(tip.dx, tip.dy)
      ..quadraticBezierTo(tip.dx + 13, tip.dy - 3, tip.dx + 27, tip.dy + 3)
      ..lineTo(tip.dx + 21, tip.dy + 8)
      ..lineTo(tip.dx + 27, tip.dy + 15)
      ..quadraticBezierTo(tip.dx + 13, tip.dy + 11, tip.dx, tip.dy + 15)
      ..close();
    canvas.drawPath(cloth, Paint()..color = _kSeal);
    canvas.drawPath(
        Path()
          ..moveTo(tip.dx + 6, tip.dy + 7)
          ..lineTo(tip.dx + 10, tip.dy + 11)
          ..lineTo(tip.dx + 17, tip.dy + 3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white);
    canvas.drawCircle(tip, 1.8, Paint()..color = _kInk);
  }

  @override
  bool shouldRepaint(_PrintPainter oldDelegate) =>
      !const SetEquality<String>()
          .equals(oldDelegate.visitedNames, visitedNames);
}
