import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:jidoapp/widgets/top_masthead.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/utils/landmark_aliases.dart';
import 'package:jidoapp/widgets/building_elevation.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';

const _background = Color(0xFF101622);
const _text = Color(0xFFF4F4EF);
const _muted = Color(0xFFB0BFD3);
const _gold = Color(0xFFFFD888);
const _scale = 900.0;

class _Building {
  const _Building(this.name, this.height, this.country);

  final String name;
  final double height;
  final String country;

  String get landmarkName => canonicalLandmarkName(name);
  String get heightLabel =>
      '${height.toStringAsFixed(height % 1 == 0 ? 0 : 1)} m';
}

const _buildings = [
  _Building('Burj Khalifa', 828, 'AE'),
  _Building('Merdeka 118', 678.9, 'MY'),
  _Building('Shanghai Tower', 632, 'CN'),
  _Building('Abraj Al Bait', 601, 'SA'),
  _Building('Ping An International Finance Centre', 599.1, 'CN'),
  _Building('Lotte World Tower', 554.5, 'KR'),
  _Building('One World Trade Center', 541.3, 'US'),
  _Building('Guangzhou CTF Finance Centre', 530, 'CN'),
  _Building('Tianjin CTF Finance Centre', 530, 'CN'),
  _Building('China Zun', 527.7, 'CN'),
  _Building('Taipei 101', 508, 'TW'),
  _Building('Shanghai World Financial Center', 492, 'CN'),
  _Building('International Commerce Centre', 484, 'HK'),
  _Building('Wuhan Greenland Center', 475.6, 'CN'),
  _Building('Central Park Tower', 472.4, 'US'),
  _Building('Lakhta Center', 462, 'RU'),
  _Building('Landmark 81', 461.2, 'VN'),
  _Building('Chongqing International Land-Sea Center', 458, 'CN'),
  _Building('The Exchange 106', 453.6, 'MY'),
  _Building('Changsha IFS Tower T1', 452.1, 'CN'),
];

class TopBuildingsScreen extends StatefulWidget {
  const TopBuildingsScreen({super.key});

  @override
  State<TopBuildingsScreen> createState() => _TopBuildingsScreenState();
}

class _TopBuildingsScreenState extends State<TopBuildingsScreen> {
  int _page = 0;
  final _adding = <String>{};
  (String, bool)? _detailVisit;

  Future<void> _openBuilding(_Building building, Landmark? landmark) async {
    if (landmark == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('${building.name} details not found in database', entities: [building.name])),
        ),
      );
      return;
    }
    if (_detailVisit != null) return;
    final provider = context.read<LandmarksProvider>();
    setState(() {
      _detailVisit = (
        landmark.name,
        provider.visitedLandmarks.contains(landmark.name),
      );
    });
    try {
      await showLandmarkDetailSheet(context, landmark, const Color(0xFFB5838D));
    } finally {
      if (mounted) setState(() => _detailVisit = null);
    }
  }

  Future<void> _markVisited(Landmark landmark) async {
    final provider = context.read<LandmarksProvider>();
    if (provider.visitedLandmarks.contains(landmark.name) ||
        !_adding.add(landmark.name))
      return;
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
    final names = _buildings.map((building) => building.landmarkName).toSet();
    final landmarks = {
      for (final landmark in provider.allLandmarks)
        if (names.contains(landmark.name)) landmark.name: landmark,
    };
    final visited = provider.visitedLandmarks;
    final visitedCount = names.where(visited.contains).length;
    final detailVisit = _detailVisit;
    bool isLit(_Building building) => detailVisit?.$1 == building.landmarkName
        ? detailVisit!.$2
        : visited.contains(building.landmarkName);

    Widget chart(int page) {
      final first = page * 10;
      return Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
          child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: const Color(0xFF344259)),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF111A2B),
                        Color(0xFF1A263D),
                        Color(0xFF3C3B54),
                      ],
                    ),
                  ),
                  child: Column(
                    children: [
                      if (TopPickCapture.of(context))
                        Padding(
                          padding: const EdgeInsets.only(top: 9),
                          child: Text(
                            page == 0 ? '01–10' : '11–20',
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2,
                            ),
                          ),
                        )
                      else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 3),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 5,
                          children: [
                            for (var other = 0; other < 2; other++)
                              Semantics(
                                selected: other == page,
                                child: TextButton(
                                  onPressed: () => setState(() => _page = other),
                                  style: TextButton.styleFrom(
                                    foregroundColor: other == page
                                        ? _background
                                        : _muted,
                                    backgroundColor: other == page
                                        ? const Color(0xFFE1EAF5)
                                        : const Color(0xFF192438),
                                    minimumSize: const Size(64, 44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                  ),
                                  child: Text(
                                    other == 0 ? '01–10' : '11–20',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      LayoutBuilder(
                        builder: (context, bounds) {
                          const axisWidth = 27.0;
                          const trailing = 8.0;
                          final plotWidth =
                              bounds.maxWidth - axisWidth - trailing;
                          final height = (plotWidth * 1.04).clamp(234.0, 658.0);
                          return Stack(
                            children: [
                              Positioned(
                                top: 17,
                                left: 0,
                                right: trailing,
                                height: height,
                                child: const CustomPaint(
                                  painter: _HeightAxis(axisWidth),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: axisWidth,
                                  right: trailing,
                                ),
                                child: Row(
                                  textDirection: TextDirection.ltr,
                                  children: [
                                    for (
                                      var index = first;
                                      index < first + 10;
                                      index++
                                    )
                                      Expanded(
                                        child: _BuildingColumn(
                                          key: ValueKey(index),
                                          index: index,
                                          building: _buildings[index],
                                          height: height,
                                          compact: plotWidth < 490,
                                          exactHeight: plotWidth >= 405,
                                          visited: isLit(_buildings[index]),
                                          onOpen: () => _openBuilding(
                                            _buildings[index],
                                            landmarks[_buildings[index]
                                                .landmarkName],
                                          ),
                                          onVisit: _visitAction(
                                            _buildings[index],
                                            landmarks,
                                            visited,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
        ),
      );
    }

    Widget row(int index) {
      final building = _buildings[index];
      return _BuildingRow(
        rank: index + 1,
        building: building,
        visited: visited.contains(building.landmarkName),
        onOpen: () =>
            _openBuilding(building, landmarks[building.landmarkName]),
        onVisit: _visitAction(building, landmarks, visited),
      );
    }

    Widget masthead({Future<void> Function()? onShare}) => TopMasthead(
      style: MastheadStyle.buildings,
      title: tr('Tallest Buildings'),
      visited: visitedCount,
      total: _buildings.length,
      onShare: onShare,
    );

    // The shared picture holds both charts and the list in two columns.
    Widget picture(BuildContext context) => Column(
      children: [
        masthead(),
        chart(0),
        chart(1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final start in const [0, 10]) ...[
                if (start > 0) const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    children: [
                      for (var i = start; i < start + 10; i++) row(i),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const TopPickSignature(color: _gold, rules: true),
      ],
    );

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Builder(
                builder: (context) => masthead(
                  onShare: () => TopPickShare.share(
                    context,
                    name: 'buildings',
                    title: tr('Tallest Buildings'),
                    background: _background,
                    width: 520,
                    builder: picture,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: chart(_page)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
              sliver: SliverList.builder(
                itemCount: _buildings.length,
                itemBuilder: (context, index) => row(index),
              ),
            ),
          ],
        ),
      ),
    );
  }

  VoidCallback? _visitAction(
    _Building building,
    Map<String, Landmark> landmarks,
    Set<String> visited,
  ) {
    final landmark = landmarks[building.landmarkName];
    if (landmark == null || _adding.contains(landmark.name)) return null;
    if (visited.contains(landmark.name))
      return () => _openBuilding(building, landmark);
    return () => _markVisited(landmark);
  }
}

class _BuildingColumn extends StatelessWidget {
  const _BuildingColumn({
    super.key,
    required this.index,
    required this.building,
    required this.height,
    required this.compact,
    required this.exactHeight,
    required this.visited,
    required this.onOpen,
    required this.onVisit,
  });

  final int index;
  final _Building building;
  final double height;
  final bool compact;
  final bool exactHeight;
  final bool visited;
  final VoidCallback onOpen;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) {
    final roof = height * building.height / _scale;
    return Column(
      children: [
        Semantics(
          button: true,
          label: '${building.name}, ${building.heightLabel}',
          child: ExcludeSemantics(
            child: GestureDetector(
              onTap: onOpen,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                height: height + 17,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      top: 17,
                      left: -5,
                      right: -5,
                      child: BuildingElevation(
                        index: index,
                        heightRatio: building.height / _scale,
                        visited: visited,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: roof + 4,
                      child: Text(
                        exactHeight
                            ? building.heightLabel
                            : '${building.height.round()}',
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: visited ? _gold : _text,
                          fontSize: compact ? 8.5 : 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '#${(index + 1).toString().padLeft(2, '0')}',
          textScaler: TextScaler.noScaling,
          style: const TextStyle(color: _muted, fontSize: 9),
        ),
        if (!compact)
          SizedBox(
            height: 37,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                building.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _text,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        _VisitButton(building: building, visited: visited, onPressed: onVisit),
      ],
    );
  }
}

class _VisitButton extends StatelessWidget {
  const _VisitButton({
    required this.building,
    required this.visited,
    required this.onPressed,
  });

  final _Building building;
  final bool visited;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final action = tr(visited ? 'Visited' : 'Add Visit');
    if (!visited && TopPickCapture.of(context)) {
      return const SizedBox(width: 44, height: 44);
    }
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: '$action · ${building.name}',
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Icon(
              visited
                  ? Icons.check_circle_rounded
                  : Icons.add_circle_outline_rounded,
              color: visited
                  ? _gold
                  : onPressed != null
                  ? _muted
                  : const Color(0xFF566273),
              size: 19,
            ),
          ),
        ),
      ),
    );
  }
}

class _BuildingRow extends StatelessWidget {
  const _BuildingRow({
    required this.rank,
    required this.building,
    required this.visited,
    required this.onOpen,
    required this.onVisit,
  });

  final int rank;
  final _Building building;
  final bool visited;
  final VoidCallback onOpen;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Color(0xFF283347))),
    ),
    child: Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: Text(
                      '$rank',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SizedBox(
                      width: 23,
                      height: 16,
                      child: CountryFlag.fromCountryCode(building.country),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          building.name,
                          style: const TextStyle(
                            color: _text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          building.heightLabel,
                          style: const TextStyle(color: _muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _VisitButton(building: building, visited: visited, onPressed: onVisit),
      ],
    ),
  );
}

class _HeightAxis extends CustomPainter {
  const _HeightAxis(this.left);

  final double left;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()..strokeWidth = .7;
    for (var meters = 0; meters <= _scale; meters += 150) {
      final y = size.height * (1 - meters / _scale);
      stroke.color = meters == 0
          ? const Color(0xFFA9BBD1)
          : const Color(0xFF46536A);
      if (meters == 0) {
        canvas.drawLine(Offset(left, y), Offset(size.width, y), stroke);
      } else {
        for (double x = left; x < size.width; x += 5) {
          canvas.drawLine(
            Offset(x, y),
            Offset((x + 2.5).clamp(x, size.width), y),
            stroke,
          );
        }
      }
      final label = TextPainter(
        text: TextSpan(
          text: '$meters',
          style: const TextStyle(
            color: _muted,
            fontSize: 8,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(left - label.width - 4, y - label.height / 2));
    }
  }

  @override
  bool shouldRepaint(_HeightAxis oldDelegate) => left != oldDelegate.left;
}
