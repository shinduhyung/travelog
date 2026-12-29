import 'dart:math' as math;

import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/utils/landmark_aliases.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:provider/provider.dart';

part 'top_mosque_plates.dart';

const _paper = Color(0xFFF4EFE3);
const _ink = Color(0xFF2B2A26);
const _soft = Color(0xFF6E6A5E);
const _leader = Color(0xFF7A2E1D);
const _green = Color(0xFF1F7A5A);
const _edge = Color(0xFFCDBF9F);

const _titleStyle = TextStyle(
  color: _ink,
  fontFamily: 'serif',
  fontStyle: FontStyle.italic,
  fontWeight: FontWeight.w700,
  fontSize: 13,
  height: 1.2,
);
const _noteStyle = TextStyle(color: _soft, fontSize: 10.5, height: 1.25);

/// A real feature of the building and where it is in the artwork.
class _Note {
  const _Note(this.x, this.y, this.title, this.text);

  final double x;
  final double y;
  final String title;
  final String text;
}

class _Mosque {
  const _Mosque(this.name, this.place, this.width, this.height, this.notes);

  final String name;
  final String place;
  final double width;
  final double height;
  final List<_Note> notes;

  String get landmarkName => canonicalLandmarkName(name);
}

String _asset(String kind, int index) =>
    'assets/top_mosques/$kind${index.toString().padLeft(2, '0')}.webp';

/// One callout on a plate: its text box and the two ends of its leader line.
@visibleForTesting
class MosqueCallout {
  const MosqueCallout({
    required this.title,
    required this.text,
    required this.box,
    required this.start,
    required this.anchor,
    required this.above,
  });

  final String title;
  final String text;
  final Rect box;
  final Offset start;
  final Offset anchor;
  final bool above;
}

/// The geometry of a plate: a row of notes, the artwork, a second row of notes.
/// Anchors are placed relative to the drawn image, so they hold at any size.
@visibleForTesting
class MosquePlateLayout {
  const MosquePlateLayout(this.size, this.art, this.callouts);

  /// [maxHeight] shrinks the artwork so the whole plate fits the screen.
  factory MosquePlateLayout.of(
    int index,
    double width,
    TextScaler scaler, [
    double maxHeight = double.infinity,
  ]) {
    final mosque = _mosques[index];
    const side = 10.0;
    const gap = 18.0;
    final column = (width - side * 2 - 12) / 2;
    final band = (scaler.scale(13) * 1.2 * 2 + scaler.scale(10.5) * 1.25 * 3)
        .ceilToDouble();
    final artHeight = math.max(
      200.0,
      math.min(
        (width * .82).clamp(240.0, 400.0),
        maxHeight - (band + gap) * 2,
      ),
    );
    final area = Rect.fromLTWH(side, band + gap, width - side * 2, artHeight);
    final scale = math.min(
      area.width / mosque.width,
      area.height / mosque.height,
    );
    final drawn = Size(mosque.width * scale, mosque.height * scale);
    // Centred, so a short and wide building stays near both rows of notes.
    final art = Alignment.center.inscribe(drawn, area);
    final height = area.bottom + gap + band;

    Offset anchorOf(_Note note) =>
        art.topLeft + Offset(note.x, note.y) * (art.width / 100);

    final byHeight = [...mosque.notes]..sort((a, b) => a.y.compareTo(b.y));
    final callouts = <MosqueCallout>[];
    for (final (row, above) in [
      (byHeight.sublist(0, 2), true),
      (byHeight.sublist(2), false),
    ]) {
      row.sort((a, b) => a.x.compareTo(b.x));
      for (var i = 0; i < row.length; i++) {
        final anchor = anchorOf(row[i]);
        final left = row.length == 1
            ? (anchor.dx - column / 2).clamp(side, width - side - column)
            : side + i * (column + 12);
        final centre = left + column / 2;
        callouts.add(
          MosqueCallout(
            title: row[i].title,
            text: row[i].text,
            box: Rect.fromLTWH(left, above ? 0 : height - band, column, band),
            start: Offset(
              anchor.dx.clamp(centre - 32, centre + 32),
              above ? band + 2 : height - band - 2,
            ),
            anchor: anchor,
            above: above,
          ),
        );
      }
    }
    return MosquePlateLayout(Size(width, height), art, callouts);
  }

  final Size size;
  final Rect art;
  final List<MosqueCallout> callouts;
}

class TopMosquesScreen extends StatefulWidget {
  const TopMosquesScreen({super.key});

  static final landmarkNames = List<String>.unmodifiable(
    _mosques.map((mosque) => mosque.landmarkName),
  );

  @override
  State<TopMosquesScreen> createState() => _TopMosquesScreenState();
}

class _TopMosquesScreenState extends State<TopMosquesScreen> {
  static const _thumbStep = 80.0;

  final _pages = PageController();
  final _strip = ScrollController();
  final _adding = <String>{};
  var _selected = 0;

  @override
  void dispose() {
    _pages.dispose();
    _strip.dispose();
    super.dispose();
  }

  void _showPage(int index) {
    setState(() => _selected = index);
    if (!_strip.hasClients) return;
    final position = _strip.position;
    final target =
        14 + index * _thumbStep + 37 - position.viewportDimension / 2;
    _strip.animateTo(
      target.clamp(0.0, position.maxScrollExtent),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _open(_Mosque mosque, Landmark? landmark) {
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, _green);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('${mosque.name} details not found in database', entities: [mosque.name])),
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
    final names = TopMosquesScreen.landmarkNames;
    final landmarks = {
      for (final landmark in provider.allLandmarks)
        if (names.contains(landmark.name)) landmark.name: landmark,
    };
    final visits = provider.visitedLandmarks;
    final visitedCount = names.where(visits.contains).length;

    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(
                  context,
                  visitedCount,
                  onShare: () => TopPickShare.share(
                    context,
                    name: 'mosques',
                    title: tr('Mosques'),
                    background: _paper,
                    width: 760,
                    builder: (context) =>
                        _wall(context, visitedCount, visits.toSet()),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    onPageChanged: _showPage,
                    itemCount: _mosques.length,
                    itemBuilder: (context, index) {
                      final mosque = _mosques[index];
                      final landmark = landmarks[mosque.landmarkName];
                      final visited = visits.contains(mosque.landmarkName);
                      void open() => _open(mosque, landmark);
                      // Name and Add Visit on top, so neither needs a scroll.
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _TitleBlock(
                            index: index,
                            visited: visited,
                            onOpen: open,
                            onVisit:
                                landmark == null ||
                                    _adding.contains(mosque.landmarkName)
                                ? null
                                : visited
                                ? open
                                : () => _addVisit(landmark),
                          ),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, box) => SingleChildScrollView(
                                child: _Plate(
                                  index,
                                  visited,
                                  open,
                                  maxHeight: box.maxHeight,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                SizedBox(
                  height: 108,
                  child: ListView.builder(
                    controller: _strip,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
                    itemExtent: _thumbStep,
                    itemCount: _mosques.length,
                    itemBuilder: (context, index) => _Thumb(
                      index: index,
                      visited: visits.contains(_mosques[index].landmarkName),
                      selected: index == _selected,
                      onTap: () => _pages.jumpToPage(index),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The shared picture: every plate's building, five rows of four.
  Widget _wall(BuildContext context, int count, Set<String> visits) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _header(context, count),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Divider(height: 1, color: _ink),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: Column(
          children: [
            for (var row = 0; row < _mosques.length; row += 4)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = row; i < row + 4; i++)
                    Expanded(
                      child: _WallPlate(
                        i,
                        visits.contains(_mosques[i].landmarkName),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
      const TopPickSignature(
        color: _soft,
        font: 'serif',
        rules: true,
        scale: 1.4,
      ),
    ],
  );

  Widget _header(
    BuildContext context,
    int visited, {
    Future<void> Function()? onShare,
  }) => Padding(
    padding: EdgeInsets.fromLTRB(8, 4, onShare == null ? 16 : 4, 6),
    child: Row(
      children: [
        if (onShare != null && Navigator.of(context).canPop())
          const BackButton(color: _ink)
        else
          const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  tr('Mosques'),
                  style: const TextStyle(
                    color: _ink,
                    fontFamily: 'serif',
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                tr('$visited of ${_mosques.length} visited'),
                style: const TextStyle(color: _soft, fontSize: 12.5),
              ),
            ],
          ),
        ),
        if (onShare != null) TopPickShareButton(color: _ink, onShare: onShare),
      ],
    ),
  );
}

/// One building on the shared sheet.
class _WallPlate extends StatelessWidget {
  const _WallPlate(this.index, this.visited);

  final int index;
  final bool visited;

  @override
  Widget build(BuildContext context) {
    final mosque = _mosques[index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
      child: Column(
        children: [
          SizedBox(
            height: 140,
            child: Image.asset(
              _asset(visited ? 'c' : 'l', index),
              alignment: Alignment.bottomCenter,
              filterQuality: FilterQuality.medium,
              cacheWidth: 520,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            mosque.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: _titleStyle.copyWith(color: visited ? _ink : _soft),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 15,
                height: 10,
                child: CountryFlag.fromCountryCode(_flagFor(mosque.place)),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  tr(mosque.place),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: _noteStyle,
                ),
              ),
              if (visited) ...const [
                SizedBox(width: 4),
                Icon(Icons.check_circle_rounded, size: 13, color: _green),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The building in colour once visited, a line drawing until then.
class _Plate extends StatelessWidget {
  const _Plate(this.index, this.visited, this.onTap, {required this.maxHeight});

  final double maxHeight;
  final int index;
  final bool visited;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = MosquePlateLayout.of(
        index,
        constraints.maxWidth,
        MediaQuery.textScalerOf(context),
        maxHeight,
      );
      return SizedBox.fromSize(
        size: layout.size,
        child: Stack(
          children: [
            Positioned.fromRect(
              rect: layout.art,
              child: GestureDetector(
                onTap: onTap,
                child: Image.asset(
                  _asset(visited ? 'c' : 'l', index),
                  key: ValueKey('art$index'),
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  semanticLabel: _mosques[index].name,
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _Leaders(layout.callouts)),
              ),
            ),
            for (final callout in layout.callouts)
              Positioned.fromRect(
                rect: callout.box,
                child: Column(
                  mainAxisAlignment: callout.above
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(callout.title),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: _titleStyle,
                    ),
                    Text(
                      tr(callout.text),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: _noteStyle,
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _Leaders extends CustomPainter {
  const _Leaders(this.callouts);

  final List<MosqueCallout> callouts;

  @override
  void paint(Canvas canvas, Size size) {
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final callout in callouts) {
      // A pale edge keeps the line readable over dark parts of the art.
      final line = callout.anchor - callout.start;
      final end = callout.anchor - line / math.max(line.distance, 1) * 4;
      canvas.drawLine(callout.start, end, stroke(const Color(0xB3F4EFE3), 3));
      canvas.drawLine(callout.start, end, stroke(_leader, 1.1));
    }
    for (final callout in callouts) {
      canvas.drawCircle(
        callout.anchor,
        4,
        stroke(const Color(0xE6FFFFFF), 3.5),
      );
      canvas.drawCircle(callout.anchor, 4, stroke(_leader, 1.7));
    }
  }

  @override
  bool shouldRepaint(_Leaders old) => callouts != old.callouts;
}

String _flagFor(String place) => const {
  'Saudi Arabia': 'SA',
  'Türkiye': 'TR',
  'United Arab Emirates': 'AE',
  'Jerusalem': 'PS',
  'Syria': 'SY',
  'Morocco': 'MA',
  'Mali': 'ML',
  'Pakistan': 'PK',
  'India': 'IN',
  'Iran': 'IR',
  'Tunisia': 'TN',
  'Oman': 'OM',
  'Indonesia': 'ID',
  'Egypt': 'EG',
}[place.split(', ').last]!;

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({
    required this.index,
    required this.visited,
    required this.onOpen,
    required this.onVisit,
  });

  final int index;
  final bool visited;
  final VoidCallback onOpen;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) {
    final mosque = _mosques[index];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _ink)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mosque.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _ink,
                      fontFamily: 'serif',
                      fontSize: 20,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      SizedBox(
                        width: 15,
                        height: 10,
                        child: CountryFlag.fromCountryCode(
                          _flagFor(mosque.place),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${tr('Plate ${index + 1} of ${_mosques.length}')} · '
                          '${tr(mosque.place)}',
                          style: const TextStyle(color: _soft, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (!visited) ...[
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: onVisit,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: _green,
                side: const BorderSide(color: _green, width: 1.4),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(44, 44),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(tr('Add Visit')),
            ),
          ],
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.index,
    required this.visited,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final bool visited;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: Semantics(
      button: true,
      selected: selected,
      label: _mosques[index].name,
      child: Material(
        color: const Color(0xFFFAF6EA),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(
            color: selected ? _leader : _edge,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: ValueKey('thumb$index'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Column(
              children: [
                Expanded(
                  child: Image.asset(
                    _asset(visited ? 'c' : 'l', index),
                    alignment: Alignment.bottomCenter,
                    cacheWidth: 200,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(height: 4),
                Icon(
                  visited ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 15,
                  color: visited ? _green : _soft,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
