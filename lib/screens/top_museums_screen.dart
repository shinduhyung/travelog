import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:jidoapp/widgets/top_masthead.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/utils/landmark_aliases.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';

const _background = Color(0xFF231C35);
const _ink = Color(0xFFFFF1F3);
const _muted = Color(0xFFD2BDDB);
const _accent = Color(0xFFF4BDDA);
const _line = Color(0xFF795E88);

class _Museum {
  const _Museum(this.name, this.city, this.country);

  final String name;
  final String city;
  final String country;

  String get landmarkName => canonicalLandmarkName(name);
}

const _museums = [
  _Museum('Louvre Museum', 'Paris', 'FR'),
  _Museum('Metropolitan Museum of Art', 'New York', 'US'),
  _Museum('British Museum', 'London', 'GB'),
  _Museum('Hermitage Museum', 'St. Petersburg', 'RU'),
  _Museum('Prado Museum', 'Madrid', 'ES'),
  _Museum('The Museum of Modern Art', 'New York', 'US'),
  _Museum('Pergamon Museum', 'Berlin', 'DE'),
  _Museum('Uffizi Gallery', 'Florence', 'IT'),
  _Museum("Musée d'Orsay", 'Paris', 'FR'),
  _Museum('Rijksmuseum', 'Amsterdam', 'NL'),
  _Museum('National Palace Museum', 'Taipei', 'TW'),
  _Museum('National Gallery', 'London', 'GB'),
  _Museum('Kunsthistorisches Museum', 'Vienna', 'AT'),
  _Museum('National Gallery of Art', 'Washington D.C.', 'US'),
  _Museum('National Museum of Anthropology', 'Mexico City', 'MX'),
  _Museum(
    'Smithsonian National Museum of Natural History',
    'Washington D.C.',
    'US',
  ),
  _Museum('Art Institute of Chicago', 'Chicago', 'US'),
  _Museum('Tate Modern', 'London', 'GB'),
  _Museum('Acropolis Museum', 'Athens', 'GR'),
  _Museum('Victoria and Albert Museum', 'London', 'GB'),
];

class TopMuseumsScreen extends StatefulWidget {
  const TopMuseumsScreen({super.key});

  @override
  State<TopMuseumsScreen> createState() => _TopMuseumsScreenState();
}

class _TopMuseumsScreenState extends State<TopMuseumsScreen> {
  final _adding = <String>{};

  void _open(_Museum museum, Landmark? landmark) {
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, const Color(0xFF6B9B9E));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('${museum.name} details not found in database', entities: [museum.name])),
      ),
    );
  }

  Future<void> _addVisit(Landmark landmark) async {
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
    final names = _museums.map((museum) => museum.landmarkName).toSet();
    final landmarks = {
      for (final landmark in provider.allLandmarks)
        if (names.contains(landmark.name)) landmark.name: landmark,
    };
    final visits = provider.visitedLandmarks;
    final visitedCount = names.where(visits.contains).length;

    Widget list(BuildContext context, {bool picture = false}) =>
        CustomScrollView(
              shrinkWrap: picture,
              primary: !picture,
              slivers: [
                SliverToBoxAdapter(
                  child: TopMasthead(
                    style: MastheadStyle.museums,
                    title: tr('Top Museums'),
                    visited: visitedCount,
                    total: _museums.length,
                    onShare: () => TopPickShare.share(
                      context,
                      name: 'museums',
                      title: tr('Top Museums'),
                      background: _background,
                      builder: (context) => Column(
                        children: [
                          list(context, picture: true),
                          const TopPickSignature(
                            color: _muted,
                            font: 'serif',
                            rules: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(color: _line, height: 1),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(13, 8, 13, picture ? 0 : 16),
                  sliver: SliverList.builder(
                    itemCount: _museums.length,
                    itemBuilder: (context, index) {
                      final museum = _museums[index];
                      final landmark = landmarks[museum.landmarkName];
                      final visited = visits.contains(museum.landmarkName);
                      final busy = _adding.contains(museum.landmarkName);
                      void open() => _open(museum, landmark);
                      return _MuseumEntry(
                        index: index,
                        museum: museum,
                        visited: visited,
                        onOpen: open,
                        onVisit: busy || landmark == null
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

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 985),
            child: Builder(builder: list),
          ),
        ),
      ),
    );
  }
}

class _MuseumEntry extends StatelessWidget {
  const _MuseumEntry({
    required this.index,
    required this.museum,
    required this.visited,
    required this.onOpen,
    required this.onVisit,
  });

  final int index;
  final _Museum museum;
  final bool visited;
  final VoidCallback onOpen;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) {
    final photoFirst = index.isEven;
    final name = museum.name;
    final action = tr(visited ? 'Visited' : 'Add Visit');
    final art = Expanded(
      child: AspectRatio(
        aspectRatio: 1.57,
        child: Semantics(
          button: true,
          label: name,
          child: Material(
            color: const Color(0xFF392A4F),
            borderRadius: BorderRadius.circular(9),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpen,
              // An unvisited gallery has its lights off.
              child: ColorFiltered(
                colorFilter: visited ? _kLightsOn : _kLightsOff,
                child: Image.asset(
                  'assets/top_museum_walk/${(index + 1).toString().padLeft(2, '0')}.webp',
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stack) =>
                      const Icon(Icons.museum_outlined, color: _muted),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final caption = Expanded(
      child: Column(
        crossAxisAlignment: photoFirst
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Text(
            '${museum.city} / ${museum.country}',
            textAlign: photoFirst ? TextAlign.start : TextAlign.end,
            style: const TextStyle(
              color: _muted,
              fontSize: 10,
              letterSpacing: .3,
            ),
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: onOpen,
            child: Text(
              name,
              textAlign: photoFirst ? TextAlign.start : TextAlign.end,
              style: const TextStyle(
                color: _ink,
                fontFamily: 'serif',
                fontSize: 19,
                height: 1.04,
                letterSpacing: -.48,
              ),
            ),
          ),
          const SizedBox(height: 6),
          // The shared picture shows a tick for a visit, not a button.
          if (TopPickCapture.of(context) && visited)
            const Icon(Icons.check_circle_rounded, size: 18, color: _accent),
          if (!TopPickCapture.of(context))
          Semantics(
            label: '$action · $name',
            child: TextButton(
              onPressed: onVisit,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                foregroundColor: visited ? const Color(0xFF3B2035) : _ink,
                backgroundColor: visited ? _accent : const Color(0xFF30223F),
                disabledForegroundColor: _muted,
                side: BorderSide(color: visited ? _accent : _line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              child: Text(
                '${visited ? '✓' : '+'} $action',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _GallerySpine(
              first: index == 0,
              last: index == _museums.length - 1,
              visited: visited,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              if (photoFirst) art else caption,
              const SizedBox(width: 21),
              if (photoFirst) caption else art,
            ],
          ),
        ),
      ],
    );
  }
}

const _kLightsOn = ColorFilter.mode(Colors.transparent, BlendMode.dst);

/// Dim, nearly colourless, with a cold night tint.
const _kLightsOff = ColorFilter.matrix([
  .085, .140, .025, 0, 4, //
  .050, .180, .025, 0, 4, //
  .050, .140, .085, 0, 12, //
  0, 0, 0, 1, 0,
]);

class _GallerySpine extends CustomPainter {
  const _GallerySpine({
    required this.first,
    required this.last,
    required this.visited,
  });

  final bool first;
  final bool last;
  final bool visited;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.drawLine(
      Offset(center.dx, first ? center.dy : 0),
      Offset(center.dx, last ? center.dy : size.height),
      Paint()
        ..color = _line
        ..strokeWidth = .75,
    );
    if (visited) {
      canvas.drawCircle(
        center,
        7,
        Paint()
          ..color = const Color(0x6AF4BDDA)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    canvas.drawCircle(
      center,
      3.5,
      Paint()..color = visited ? _accent : _background,
    );
    canvas.drawCircle(
      center,
      3.5,
      Paint()
        ..color = _accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );
  }

  @override
  bool shouldRepaint(_GallerySpine oldDelegate) =>
      first != oldDelegate.first ||
      last != oldDelegate.last ||
      visited != oldDelegate.visited;
}
