// lib/screens/top_lakes_screen.dart

import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/widgets/top_masthead.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:jidoapp/data/lake_shapes.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/visit_check.dart';
import 'package:provider/provider.dart';

const Color _kTheme = Color(0xFF6B9DB8);
const Color _kDeep = Color(0xFF0C1B2E);
const Color _kVisited = Color(0xFF4FC3F7);
const Color _kVisitedLine = Color(0xFF9BD8F5);
const Color _kUnvisited = Color(0xFF27405C);
const Color _kUnvisitedLine = Color(0xFF8A95A3);
const Color _kMuted = Color(0xFF7D8798);

const double _kFlagWidth = 18, _kFlagHeight = 13;
const double _kFlagStepX = 7, _kFlagStepY = 4;

/// The largest lakes as real outlines, all drawn to one scale.
class TopLakesScreen extends StatelessWidget {
  const TopLakesScreen({super.key});

  static final List<Path> _shores = [
    for (final lake in kLakeShapes) _ringPath(lake.rings.first),
  ];

  static Path _ringPath(List<double> ring) {
    final path = Path()..moveTo(ring[0], ring[1]);
    for (var i = 2; i < ring.length; i += 2) {
      path.lineTo(ring[i], ring[i + 1]);
    }
    return path..close();
  }

  static Rect _labelRect(LakeShape lake) => Rect.fromLTWH(
      lake.labelLeft,
      lake.labelTop,
      lake.labelWidth,
      _flagsHeight(lake.flags.length) + 34);

  static double _flagsHeight(int count) =>
      _kFlagHeight + _kFlagStepY * (count - 1);

  /// A tap on a label wins over a tap on a shore, which may reach behind it.
  static LakeShape? _lakeAt(Offset point) =>
      kLakeShapes.firstWhereOrNull((l) => _labelRect(l).contains(point)) ??
      kLakeShapes
          .whereIndexed((i, _) => _shores[i].contains(point))
          .firstOrNull;

  void _open(BuildContext context, LakeShape lake) {
    final landmark = context
        .read<LandmarksProvider>()
        .allLandmarks
        .firstWhereOrNull((l) => l.name == lake.name);
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, _kTheme);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('${lake.name} details not found in database', entities: [lake.name]))));
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final visited = context.watch<LandmarksProvider>().visitedLandmarks;
    final visitedNames = {
      for (final lake in kLakeShapes)
        if (visited.contains(lake.name)) lake.name,
    };

    Widget masthead({Future<void> Function()? onShare}) => TopMasthead(
          style: MastheadStyle.lakes,
          title: tr('Largest Lakes'),
          visited: visitedNames.length,
          total: kLakeShapes.length,
          onShare: onShare,
        );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _kDeep,
        body: SafeArea(
          child: Column(children: [
            Builder(
              builder: (context) => masthead(
                onShare: () => TopPickShare.share(
                  context,
                  name: 'lakes',
                  title: tr('Largest Lakes'),
                  background: _kDeep,
                  builder: (context) => Column(children: [
                    masthead(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          child: _canvas(context, visitedNames),
                        ),
                      ),
                    ),
                    const TopPickSignature(color: _kUnvisitedLine),
                  ]),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.fitWidth,
                    child: _canvas(context, visitedNames),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _canvas(BuildContext context, Set<String> visitedNames) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final lake = _lakeAt(details.localPosition);
        if (lake != null) _open(context, lake);
      },
      child: SizedBox(
        width: kLakeCanvasWidth,
        height: kLakeCanvasHeight + 34,
        // The layout is a fixed drawing, so the system text size cannot
        // move labels into the lakes.
        child: MediaQuery.withNoTextScaling(
          child: Stack(children: [
            Positioned.fill(
              child: CustomPaint(painter: _LakePainter(visitedNames)),
            ),
            for (final lake in kLakeShapes)
              Positioned.fromRect(
                rect: _labelRect(lake),
                child: _label(context, lake, visitedNames.contains(lake.name)),
              ),
            const Positioned(
              right: 8,
              bottom: 2,
              width: kLakeScaleBar500Km,
              child: Text('500 km',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ),
          ]),
        ),
      ),
    );
  }

  /// Every one is a lake, so the word is left out.
  static String _shortName(String name) =>
      name.replaceFirst(RegExp(r'^Lake | Lake$'), '');

  Widget _label(BuildContext context, LakeShape lake, bool visited) {
    final count = lake.flags.length;
    final area = lake.areaKm2.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
    return Semantics(
      button: true,
      label: '${lake.rank} ${lake.name}',
      onTap: () => _open(context, lake),
      child: Column(children: [
        // Several countries: the flags overlap in a diagonal cascade.
        SizedBox(
          width: _kFlagWidth + _kFlagStepX * (count - 1),
          height: _flagsHeight(count),
          child: Stack(children: [
            for (var i = 0; i < count; i++)
              Positioned(
                left: _kFlagStepX * i,
                top: _kFlagStepY * i,
                width: _kFlagWidth,
                height: _kFlagHeight,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    border: Border.all(color: _kDeep, width: 1),
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2.5),
                    child: CountryFlag.fromCountryCode(lake.flags[i]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: 19,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: _line('${lake.rank} ${_shortName(lake.name)}', 9.5,
                  FontWeight.w900, Colors.white),
            ),
            VisitCheck(
              name: lake.name,
              visited: visited,
              onOpen: () => _open(context, lake),
              size: 13,
              padding: const EdgeInsets.all(3),
            ),
          ]),
        ),
        _line('$area km²', 8, FontWeight.w700, _kMuted),
      ]),
    );
  }

  Widget _line(String text, double size, FontWeight weight, Color color) {
    return SizedBox(
      height: size + 3,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text,
            maxLines: 1,
            style: TextStyle(
                fontSize: size, fontWeight: weight, color: color, height: 1.2)),
      ),
    );
  }
}

class _LakePainter extends CustomPainter {
  const _LakePainter(this.visitedNames);

  final Set<String> visitedNames;

  @override
  void paint(Canvas canvas, Size size) {
    for (final lake in kLakeShapes) {
      final visited = visitedNames.contains(lake.name);
      final path = Path()..fillType = PathFillType.evenOdd;
      for (final ring in lake.rings) {
        path.addPath(TopLakesScreen._ringPath(ring), Offset.zero);
      }
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..strokeJoin = StrokeJoin.round
        ..color = visited ? _kVisitedLine : _kUnvisitedLine;
      canvas.drawPath(
          path, Paint()..color = visited ? _kVisited : _kUnvisited);
      // Lake Vostok lies under the ice and its outline is only its size.
      canvas.drawPath(
          lake.name == 'Lake Vostok' ? _dashed(path) : path, line);
    }

    final bar = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.4;
    final right = size.width - 8, left = right - kLakeScaleBar500Km;
    final y = size.height - 18;
    canvas.drawLine(Offset(left, y), Offset(right, y), bar);
    canvas.drawLine(Offset(left, y - 5), Offset(left, y + 5), bar);
    canvas.drawLine(Offset(right, y - 5), Offset(right, y + 5), bar);
  }

  static Path _dashed(Path source) {
    final dashed = Path();
    for (final metric in source.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 7) {
        dashed.addPath(metric.extractPath(at, at + 4), Offset.zero);
      }
    }
    return dashed;
  }

  @override
  bool shouldRepaint(_LakePainter oldDelegate) =>
      !const SetEquality<String>()
          .equals(oldDelegate.visitedNames, visitedNames);
}
