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

const _paper = Color(0xFFF6F1E6);
const _ink = Color(0xFF2B2620);
const _visitedRed = Color(0xFFA5442B);
const _line = Color(0xFFBDA982);
const _faded = Color(0xFF7D705A);

class _Cathedral {
  const _Cathedral(this.name, this.shortName, this.began, this.art);

  final String name;
  final String shortName;

  /// Year construction of the present building began.
  final int began;
  final String art;

  String get landmarkName => canonicalLandmarkName(name);
}

/// In the order construction began.
const _cathedrals = [
  _Cathedral('Mezquita-Cathedral of Córdoba', 'Córdoba', 785, 'cordoba'),
  _Cathedral("St. Mark's Basilica", "St. Mark's", 1063, 'st_marks'),
  _Cathedral('Canterbury Cathedral', 'Canterbury', 1070, 'canterbury'),
  _Cathedral(
    'Cathedral of Santiago de Compostela',
    'Santiago',
    1075,
    'santiago',
  ),
  _Cathedral("St Stephen's Cathedral", "St Stephen's", 1137, 'st_stephens'),
  _Cathedral('Notre-Dame de Paris', 'Notre-Dame', 1163, 'notre_dame'),
  _Cathedral('Chartres Cathedral', 'Chartres', 1194, 'chartres'),
  _Cathedral('Reims Cathedral', 'Reims', 1211, 'reims'),
  _Cathedral('Westminster Abbey', 'Westminster', 1245, 'westminster'),
  _Cathedral('Cologne Cathedral', 'Cologne', 1248, 'cologne'),
  _Cathedral('Florence Cathedral', 'Florence Duomo', 1296, 'florence'),
  _Cathedral('St. Vitus Cathedral', 'St. Vitus', 1344, 'st_vitus'),
  _Cathedral('Duomo di Milano', 'Milan Duomo', 1386, 'milan'),
  _Cathedral('Seville Cathedral', 'Seville', 1402, 'seville'),
  _Cathedral("St. Peter's Basilica", "St. Peter's", 1506, 'st_peters'),
  _Cathedral("St. Basil's Cathedral", "St. Basil's", 1555, 'st_basils'),
  _Cathedral(
    'Metropolitan Cathedral of Mexico City',
    'Mexico City',
    1573,
    'mexico_city',
  ),
  _Cathedral("St Paul's Cathedral", "St Paul's", 1675, 'st_pauls'),
  _Cathedral("St. Isaac's Cathedral", "St. Isaac's", 1818, 'st_isaacs'),
  _Cathedral('Sagrada Familia', 'Sagrada Família', 1882, 'sagrada_familia'),
];

const Map<String, String> _flags = {
  'cordoba': 'ES',
  'st_marks': 'IT',
  'canterbury': 'GB',
  'st_stephens': 'AT',
  'notre_dame': 'FR',
  'chartres': 'FR',
  'reims': 'FR',
  'westminster': 'GB',
  'cologne': 'DE',
  'florence': 'IT',
  'st_vitus': 'CZ',
  'milan': 'IT',
  'seville': 'ES',
  'st_peters': 'VA',
  'st_basils': 'RU',
  'mexico_city': 'MX',
  'st_pauls': 'GB',
  'st_isaacs': 'RU',
  'sagrada_familia': 'ES',
  'santiago': 'ES',
};

class TopCathedralsScreen extends StatefulWidget {
  const TopCathedralsScreen({super.key});

  static final landmarkNames = List<String>.unmodifiable(
    _cathedrals.map((cathedral) => cathedral.landmarkName),
  );

  @override
  State<TopCathedralsScreen> createState() => _TopCathedralsScreenState();
}

class _TopCathedralsScreenState extends State<TopCathedralsScreen> {
  final _adding = <String>{};

  void _open(_Cathedral cathedral, Landmark? landmark) {
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, _visitedRed);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('${cathedral.name} details not found in database', entities: [cathedral.name])),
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
    final names = TopCathedralsScreen.landmarkNames;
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
            // The timeline is a drawing: very large text would tear it apart.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                children: [
                  _Header(
                    visited: visitedCount,
                    total: _cathedrals.length,
                    onShare: () => TopPickShare.share(
                      context,
                      name: 'cathedrals',
                      title: tr('Cathedrals'),
                      background: _paper,
                      builder: (context) => Column(
                        children: [
                          _Header(
                            visited: visitedCount,
                            total: _cathedrals.length,
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                            child: _timeline(
                              context,
                              412,
                              landmarks,
                              visits.toSet(),
                            ),
                          ),
                          const TopPickSignature(
                            color: _faded,
                            font: 'serif',
                            rules: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                        child: _timeline(
                          context,
                          constraints.maxWidth - 8,
                          landmarks,
                          visits.toSet(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _timeline(
    BuildContext context,
    double width,
    Map<String, Landmark> landmarks,
    Set<String> visits,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final side = width / 2;
    final labelWidth = (side * .42).clamp(74.0, 96.0);
    // Room between a label and the dot on the centre line.
    const gutter = 11.0;
    final artWidth = math.min(side - labelWidth - gutter, 170.0);
    final artHeight = (artWidth * .98).clamp(84.0, 138.0);
    final itemHeight = math.max(artHeight, 52.0 * textScale);
    // Sides alternate, so a row only has to clear half of the one above it
    // on the other side.
    final pitch = (itemHeight + 14) / 2;
    // The last dot sits on the last ground line and needs half its tap area.
    final height = pitch * (_cathedrals.length - 1) + itemHeight + 24;

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned(
            left: side - 1,
            top: 0,
            bottom: 0,
            width: 2,
            child: const ColoredBox(color: _line),
          ),
          for (var i = 0; i < _cathedrals.length; i++)
            ..._entry(
              _cathedrals[i],
              left: i.isEven,
              top: pitch * i,
              side: side,
              itemHeight: itemHeight,
              artWidth: artWidth,
              artHeight: artHeight,
              labelWidth: side - artWidth - gutter,
              landmark: landmarks[_cathedrals[i].landmarkName],
              visited: visits.contains(_cathedrals[i].landmarkName),
            ),
          // Above every row: the next row on the other side reaches up to
          // the centre line and would swallow half of each dot's taps.
          for (var i = 0; i < _cathedrals.length; i++)
            _dot(
              _cathedrals[i],
              ground: pitch * i + itemHeight,
              side: side,
              landmark: landmarks[_cathedrals[i].landmarkName],
              visited: visits.contains(_cathedrals[i].landmarkName),
            ),
        ],
      ),
    );
  }

  List<Widget> _entry(
    _Cathedral cathedral, {
    required bool left,
    required double top,
    required double side,
    required double itemHeight,
    required double artWidth,
    required double artHeight,
    required double labelWidth,
    required Landmark? landmark,
    required bool visited,
  }) {
    final name = cathedral.name;
    final ground = top + itemHeight;
    void open() => _open(cathedral, landmark);
    return [
      // The ground line: the building stands on it and it runs to its date.
      Positioned(
        left: left ? 0 : side,
        top: ground,
        width: side,
        height: 1.2,
        child: ColoredBox(color: visited ? _visitedRed : _line),
      ),
      Positioned(
        left: left ? 0 : side,
        top: top,
        width: side,
        height: itemHeight,
        child: Semantics(
          button: true,
          label: '$name, ${cathedral.began}',
          child: InkWell(
            key: ValueKey('cathedral-${cathedral.art}'),
            onTap: open,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              textDirection: left ? TextDirection.ltr : TextDirection.rtl,
              children: [
                SizedBox(
                  width: artWidth,
                  height: artHeight,
                  child: Image.asset(
                    'assets/top_cathedrals/${cathedral.art}'
                    '${visited ? '' : '_sketch'}.webp',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                ),
                SizedBox(
                  width: labelWidth,
                  child: ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 0, 2, 3),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: left
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.end,
                        children: [
                          // Flag and year share the narrow label on small phones.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 15,
                                  height: 10,
                                  child: CountryFlag.fromCountryCode(
                                    _flags[cathedral.art]!,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${cathedral.began}',
                                  style: TextStyle(
                                    color: visited ? _visitedRed : _faded,
                                    fontFamily: 'serif',
                                    fontSize: 14,
                                    height: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            cathedral.shortName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: left ? TextAlign.left : TextAlign.right,
                            style: TextStyle(
                              color: visited ? _ink : _faded,
                              fontSize: 11,
                              height: 1.15,
                              fontWeight: visited
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  Widget _dot(
    _Cathedral cathedral, {
    required double ground,
    required double side,
    required Landmark? landmark,
    required bool visited,
  }) {
    final onDot = landmark == null || _adding.contains(cathedral.landmarkName)
        ? null
        : visited
        ? () => _open(cathedral, landmark)
        : () => _addVisit(landmark);
    return Positioned(
      left: side - 22,
      top: ground - 22,
      width: 44,
      height: 44,
      child: IconButton(
        key: ValueKey('visit-${cathedral.art}'),
        onPressed: onDot,
        tooltip:
            '${tr(visited ? 'Visited' : 'Add Visit')} · ${cathedral.name}',
        padding: EdgeInsets.zero,
        icon: Container(
          width: 19,
          height: 19,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: visited ? _visitedRed : _paper,
            border: Border.all(color: visited ? _visitedRed : _line, width: 2),
          ),
          // A shared picture has no "+" to tap: an empty dot says enough.
          child: Builder(
            builder: (context) => !visited && TopPickCapture.of(context)
                ? const SizedBox()
                : Icon(
                    visited ? Icons.check_rounded : Icons.add_rounded,
                    size: 13,
                    color: visited ? Colors.white : _faded,
                  ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.visited, required this.total, this.onShare});

  final int visited;
  final int total;
  final Future<void> Function()? onShare;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(4, 6, onShare == null ? 16 : 4, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (TopPickCapture.of(context))
          const SizedBox(width: 16)
        else
          IconButton(
          onPressed: () => Navigator.maybePop(context),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          color: _ink,
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tr('Cathedrals'),
                    style: const TextStyle(
                      color: _ink,
                      fontFamily: 'serif',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  tr('In the order construction began'),
                  style: const TextStyle(color: _faded, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 14),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$visited',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(text: ' / $total'),
              ],
            ),
            style: const TextStyle(color: _ink, fontSize: 14),
          ),
        ),
        if (onShare != null)
          TopPickShareButton(color: _ink, onShare: onShare!),
      ],
    ),
  );
}
