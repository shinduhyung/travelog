// lib/screens/top_falls_screen.dart

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_masthead.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:jidoapp/widgets/visit_check.dart';
import 'package:provider/provider.dart';

part 'top_falls_courses.dart';
part 'top_falls_water.dart';

const Color _kTheme = Color(0xFF2F6F93);
const Color _kInk = Color(0xFF14304F);
const Color _kSkyTop = Color(0xFF7FB6E6);
const Color _kSkyFoot = Color(0xFFF1E6D2);
const Color _kVisitedGreen = Color(0xFF2E7D32);

/// The ten highest falls stand side by side at one scale.
class TopFallsScreen extends StatelessWidget {
  const TopFallsScreen({super.key});

  static final List<Map<String, dynamic>> _falls = [
    {'rank': 1,  'name': 'Angel Falls',             'height': '979 m', 'iso': 'VE'},
    {'rank': 2,  'name': 'Tugela Falls',            'height': '948 m', 'iso': 'ZA'},
    {'rank': 3,  'name': 'Tres Hermanas Falls',     'height': '914 m', 'iso': 'PE'},
    {'rank': 4,  'name': 'Olo\'upena Falls',       'height': '900 m', 'iso': 'US'},
    {'rank': 5,  'name': 'Yumbilla Falls',          'height': '896 m', 'iso': 'PE'},
    {'rank': 6,  'name': 'Skorga',                  'height': '864 m', 'iso': 'NO'},
    {'rank': 7,  'name': 'Vinnufossen',             'height': '860 m', 'iso': 'NO'},
    {'rank': 8,  'name': 'Pu\'uka\'oku Falls',      'height': '840 m', 'iso': 'US'},
    {'rank': 9,  'name': 'James Bruce Falls',       'height': '840 m', 'iso': 'CA'},
    {'rank': 10, 'name': 'Browne Falls',            'height': '836 m', 'iso': 'NZ'},
  ];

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

  static String _short(String name) =>
      name.replaceFirst(RegExp(r' Falls$'), '');

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final visited = context.watch<LandmarksProvider>().visitedLandmarks;
    final count =
        _falls.where((f) => visited.contains(f['name'])).length;

    Widget masthead({Future<void> Function()? onShare}) => TopMasthead(
          style: MastheadStyle.falls,
          title: tr('Highest Waterfalls'),
          visited: count,
          total: _falls.length,
          onShare: onShare,
        );

    return Scaffold(
      backgroundColor: _kSkyTop,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: masthead(
                  onShare: () => TopPickShare.share(
                    context,
                    name: 'waterfalls',
                    title: tr('Highest Waterfalls'),
                    background: _kSkyFoot,
                    width: 520,
                    builder: (context) => Column(children: [
                      ColoredBox(color: _kSkyTop, child: masthead()),
                      _panorama(context, visited, 520),
                      const TopPickSignature(
                        color: _kInk,
                        padding: EdgeInsets.fromLTRB(16, 6, 16, 12),
                      ),
                    ]),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _panorama(context, visited,
                    math.min(constraints.maxWidth, 620)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Dry cliffs until a fall is checked; then its water pours down.
  Widget _panorama(BuildContext context, Set<String> visited, double width) {
    final scale = width / _paintingSize.width;
    final height = _paintingSize.height * scale;
    int metres(int i) => int.parse(
        (_falls[i]['height'] as String).replaceAll(RegExp(r'[^0-9]'), ''));
    return Container(
      color: _kSkyFoot,
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: width,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: height,
            child: ColoredBox(
              color: _kSkyTop,
              child: Stack(children: [
                Positioned.fill(
                  child: Image.asset('assets/falls_panorama/cliffs.webp',
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true),
                ),
                Positioned.fill(
                  child: _Water(running: [
                    for (var i = 0; i < 10; i++)
                      visited.contains(_falls[i]['name']),
                  ]),
                ),
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < 10; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            _open(context, _falls[i]['name'] as String),
                        child: Stack(children: [
                          Positioned(
                            left: 0,
                            right: 0,
                            top: (_paintingGround -
                                        metres(i) * _pixelsPerMetre) *
                                    scale -
                                19,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('${metres(i)}',
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      color: _kInk)),
                            ),
                          ),
                        ]),
                      ),
                    ),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < 10; i++)
              Expanded(
                child: _foot(
                    context, i, visited.contains(_falls[i]['name'])),
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _foot(BuildContext context, int i, bool visited) {
    final name = _falls[i]['name'] as String;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
            width: 17,
            height: 12,
            child: CountryFlag.fromCountryCode(_falls[i]['iso'])),
      ),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context, name),
        child: SizedBox(
          height: 76,
          width: double.infinity,
          child: RotatedBox(
            quarterTurns: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${i + 1}  ${_short(name)}',
                      style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: _kInk)),
                ),
              ),
            ),
          ),
        ),
      ),
      VisitCheck(
        name: name,
        visited: visited,
        onOpen: () => _open(context, name),
        size: 18,
        padding: const EdgeInsets.symmetric(vertical: 5),
        color: _kVisitedGreen,
        ring: const Color(0xFFA9B4C6),
      ),
    ]);
  }
}
