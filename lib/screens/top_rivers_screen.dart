// lib/screens/top_rivers_screen.dart

import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/widgets/top_masthead.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:jidoapp/data/river_map.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/visit_check.dart';
import 'package:provider/provider.dart';

const Color _kTheme = Color(0xFF5B8FA3);
const Color _kSea = Color(0xFF0C2A44);
const Color _kLand = Color(0xFF1F4766);
const Color _kCoast = Color(0xFF4C7C9E);
const Color _kRiver = Color(0xFFC3D3DF);
const Color _kRiverVisited = Color(0xFF63E0FF);
const Color _kGold = Color(0xFFFFC94A);
const Color _kChip = Color(0xFF173B5A);
const Color _kChipVisited = Color(0xFF1E88C8);

/// The longest rivers on their real courses. Lengths include the headstreams
/// (Mississippi with the Missouri); the Murray is without the Darling.
class TopRiversScreen extends StatelessWidget {
  const TopRiversScreen({super.key});

  static const List<(String, int, String)> _rivers = [
    ('Nile River', 6650, 'EG'),
    ('Amazon River', 6400, 'BR'),
    ('Yangtze River', 6300, 'CN'),
    ('Mississippi River', 6275, 'US'),
    ('Yenisei River', 5539, 'RU'),
    ('Yellow River', 5464, 'CN'),
    ('Ob River', 5410, 'RU'),
    ('Parana River', 4880, 'AR'),
    ('Congo River', 4700, 'CD'),
    ('Amur River', 4444, 'RU'),
    ('Lena River', 4400, 'RU'),
    ('Mekong River', 4350, 'VN'),
    ('Mackenzie River', 4241, 'CA'),
    ('Niger River', 4180, 'NG'),
    ('Volga River', 3530, 'RU'),
    ('Murray River', 2508, 'AU'),
  ];

  static int _rankOf(String name) =>
      _rivers.indexWhere((r) => r.$1 == name) + 1;

  void _open(BuildContext context, String name) {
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

  /// The river whose number or course is under the finger.
  static String? _riverAt(Offset point) {
    double toBadge(RiverShape r) =>
        (point - Offset(r.badgeX, r.badgeY)).distance;
    double toCourse(RiverShape r) {
      var best = double.infinity;
      for (final line in r.lines) {
        for (var i = 0; i + 3 < line.length; i += 2) {
          final a = Offset(line[i], line[i + 1]);
          final ab = Offset(line[i + 2], line[i + 3]) - a;
          final length = ab.distanceSquared;
          final t = length == 0
              ? 0.0
              : (((point - a).dx * ab.dx + (point - a).dy * ab.dy) / length)
                  .clamp(0.0, 1.0);
          best = math.min(best, (point - a - ab * t).distance);
        }
      }
      return best;
    }

    final badge = minBy(kRiverShapes, toBadge)!;
    if (toBadge(badge) <= 11) return badge.name;
    final course = minBy(kRiverShapes, toCourse)!;
    return toCourse(course) <= 9 ? course.name : null;
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final visited = context.watch<LandmarksProvider>().visitedLandmarks;
    final visitedNames = {
      for (final river in _rivers)
        if (visited.contains(river.$1)) river.$1,
    };

    Widget page(BuildContext context, {bool picture = false}) {
      final chips = GridView.builder(
        shrinkWrap: picture,
        primary: !picture,
        padding: EdgeInsets.fromLTRB(12, 0, 12, picture ? 0 : 12),
        physics: const BouncingScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            mainAxisExtent: 46),
        itemCount: _rivers.length,
        itemBuilder: (context, i) =>
            _chip(context, i, visitedNames.contains(_rivers[i].$1)),
      );
      return Column(mainAxisSize: MainAxisSize.min, children: [
        TopMasthead(
          style: MastheadStyle.rivers,
          title: tr('Longest Rivers'),
          visited: visitedNames.length,
          total: _rivers.length,
          onShare: () => TopPickShare.share(
            context,
            name: 'rivers',
            title: tr('Longest Rivers'),
            background: _kSea,
            builder: (context) => page(context, picture: true),
          ),
        ),
        _map(context, visitedNames),
        const SizedBox(height: 10),
        if (picture) ...[
          chips,
          const TopPickSignature(color: _kRiver, font: 'serif', rules: true),
        ] else
          Expanded(child: chips),
      ]);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _kSea,
        body: SafeArea(child: Builder(builder: page)),
      ),
    );
  }

  /// Pinch to look closer at a river.
  Widget _map(BuildContext context, Set<String> visitedNames) {
    return AspectRatio(
      aspectRatio: kRiverMapWidth / kRiverMapHeight,
      child: InteractiveViewer(
        maxScale: 5,
        child: FittedBox(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final name = _riverAt(details.localPosition);
              if (name != null) _open(context, name);
            },
            child: CustomPaint(
              size: const Size(kRiverMapWidth, kRiverMapHeight),
              painter: _RiverMapPainter(visitedNames),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, int index, bool visited) {
    final (name, length, iso) = _rivers[index];
    final km = length.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
    return Material(
      color: visited ? _kChipVisited : _kChip,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _open(context, name),
        child: Padding(
          padding: const EdgeInsets.only(left: 9, right: 2),
          child: Row(children: [
            SizedBox(
              width: 20,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('${index + 1}',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFFD88A))),
              ),
            ),
            const SizedBox(width: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(2.5),
              child: SizedBox(
                  width: 20,
                  height: 14,
                  child: CountryFlag.fromCountryCode(iso)),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Every one is a river, so the word is left out.
                    Text(name.replaceAll(' River', ''),
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    Text('$km km',
                        style: const TextStyle(
                            fontSize: 10, color: Color(0xFFBFD9EC))),
                  ],
                ),
              ),
            ),
            VisitCheck(
                name: name,
                visited: visited,
                onOpen: () => _open(context, name)),
          ]),
        ),
      ),
    );
  }
}

class _RiverMapPainter extends CustomPainter {
  const _RiverMapPainter(this.visitedNames);

  final Set<String> visitedNames;

  static Path _line(List<double> points) {
    final path = Path()..moveTo(points[0], points[1]);
    for (var i = 2; i < points.length; i += 2) {
      path.lineTo(points[i], points[i + 1]);
    }
    return path;
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final land = Paint()..color = _kLand;
    final coast = _stroke(_kCoast, .5);
    for (final island in kRiverMapIslands) {
      final path = _line(island)..close();
      canvas.drawPath(path, land);
      canvas.drawPath(path, coast);
    }
    for (final shore in kRiverMapCoasts) {
      final path = _line(shore);
      canvas.drawPath(path, land);
      canvas.drawPath(path, coast);
    }

    // Visited rivers go last so that they stay on top.
    final ordered = [...kRiverShapes]
      ..sortBy<num>((r) => visitedNames.contains(r.name) ? 1 : 0);
    for (final river in ordered) {
      final visited = visitedNames.contains(river.name);
      final paint = visited
          ? _stroke(_kRiverVisited, 2.1)
          : _stroke(_kRiver, 1.1);
      for (final line in river.lines) {
        canvas.drawPath(_line(line), paint);
      }
    }

    // Numbers sit beside the rivers, never on them.
    for (final river in ordered) {
      final color =
          visitedNames.contains(river.name) ? _kGold : Colors.white;
      final anchor = Offset(river.anchorX, river.anchorY);
      final badge = Offset(river.badgeX, river.badgeY);
      canvas.drawLine(anchor, badge, _stroke(color.withValues(alpha: .7), .6));
      canvas.drawCircle(anchor, 1.3, Paint()..color = color);
      canvas.drawCircle(badge, 6.4, Paint()..color = color);
      final number = TextPainter(
        text: TextSpan(
            text: '${TopRiversScreen._rankOf(river.name)}',
            style: const TextStyle(
                fontSize: 7.2,
                fontWeight: FontWeight.w900,
                color: Color(0xFF112233))),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(
          canvas, badge - Offset(number.width / 2, number.height / 2));
      number.dispose();
    }
  }

  @override
  bool shouldRepaint(_RiverMapPainter oldDelegate) =>
      !const SetEquality<String>()
          .equals(oldDelegate.visitedNames, visitedNames);
}
