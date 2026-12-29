// lib/screens/top_paintings_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/widgets/landmark_info_card.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:jidoapp/widgets/my_match_badge.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';

class TopPaintingsScreen extends StatelessWidget {
  const TopPaintingsScreen({super.key});

  static final List<Map<String, dynamic>> _top20Paintings = [
    {'rank': 1,  'name': 'Mona Lisa',                          'info': 'Louvre Museum',                          'iso': 'FR'},
    {'rank': 2,  'name': 'Girl With A Pearl Earring',          'info': 'Mauritshuis',                            'iso': 'NL'},
    {'rank': 3,  'name': 'The Starry Night',                   'info': 'MoMA',                                   'iso': 'US'},
    {'rank': 4,  'name': 'The Last Supper',                    'info': 'Santa Maria delle Grazie',               'iso': 'IT'},
    {'rank': 5,  'name': 'The Birth of Venus',                 'info': 'Uffizi Gallery',                         'iso': 'IT'},
    {'rank': 6,  'name': 'The Creation of Adam',               'info': 'Sistine Chapel',                         'iso': 'VA'},
    {'rank': 7,  'name': 'The Kiss',                           'info': 'Österreichische Galerie Belvedere',      'iso': 'AT'},
    {'rank': 8,  'name': 'Guernica',                           'info': 'Museo Reina Sofía',                      'iso': 'ES'},
    {'rank': 9,  'name': 'Wanderer above the Sea of Fog',      'info': 'Kunsthalle Hamburg',                     'iso': 'DE'},
    {'rank': 10, 'name': 'School of Athens',                   'info': 'Vatican Museums',                        'iso': 'VA'},
    {'rank': 11, 'name': 'Sunflowers',                         'info': 'National Gallery',                       'iso': 'GB'},
    {'rank': 12, 'name': 'Irises',                             'info': 'J. Paul Getty Museum',                   'iso': 'US'},
    {'rank': 13, 'name': 'View of Toledo',                     'info': 'Metropolitan Museum of Art',             'iso': 'US'},
    {'rank': 14, 'name': 'Persistence of Memory',              'info': 'MoMA',                                   'iso': 'US'},
    {'rank': 15, 'name': 'Café Terrace at Night',              'info': 'Kröller-Müller Museum',                  'iso': 'NL'},
    {'rank': 16, 'name': 'Las Meninas',                        'info': 'Museo del Prado',                        'iso': 'ES'},
    {'rank': 17, 'name': 'The Hay Wain',                       'info': 'National Gallery',                       'iso': 'GB'},
    {'rank': 18, 'name': 'The Transfiguration',                'info': 'Vatican Museums',                        'iso': 'VA'},
    {'rank': 19, 'name': 'Arnolfini Portrait',                 'info': 'National Gallery',                       'iso': 'GB'},
    {'rank': 20, 'name': 'American Gothic',                    'info': 'Art Institute of Chicago',               'iso': 'US'},
  ];

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final landmarksProvider = context.watch<LandmarksProvider>();
    final allLandmarks      = landmarksProvider.allLandmarks;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ── A 스타일 헤더 ─────────────────────────────────────────────
            Container(
              color: Colors.white,
              child: Column(children: [
                // 상단 액센트 바
                Container(
                  height: 4,
                  decoration: const BoxDecoration(
                    color: Color(0xFFC06C84),
                    borderRadius: BorderRadius.only(topLeft: Radius.circular(0), topRight: Radius.circular(0)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 액자형 아이콘 박스
                      Container(
                        width: 52, height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFC06C84), width: 2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.palette_outlined, color: Color(0xFFC06C84), size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr('Best Paintings'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                                  color: Color(0xFFC06C84), letterSpacing: 0.6)),
                          const SizedBox(height: 3),
                           Text(tr('Top 20 Paintings'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900,
                                  color: Color(0xFF111827), letterSpacing: -0.5, height: 1.1)),
                          const SizedBox(height: 4),
                          Text(tr('Most renowned artworks in history'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                        ]),
                      ),
                      const SizedBox(width: 12),
                      // seen 뱃지 — progress pill
                      Consumer<LandmarksProvider>(builder: (context, provider, _) {
                        final seen = _top20Paintings.where((m) => provider.visitedLandmarks.contains(m['name'])).length;
                        final pct  = 20 > 0 ? seen / 20 : 0.0;
                        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(tr('$seen'),
                                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900,
                                    color: Color(0xFFC06C84), height: 1.0)),
                            Padding(
                              padding: const EdgeInsets.only(left: 3, top: 6),
                              child: Text(tr(' / 20'),
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                                      color: const Color(0xFFC06C84).withOpacity(0.45), height: 1.0)),
                            ),
                          ]),
                          const SizedBox(height: 5),
                          SizedBox(
                            width: 56,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: Stack(children: [
                                Container(height: 4, color: const Color(0xFFC06C84).withOpacity(0.12)),
                                FractionallySizedBox(
                                    widthFactor: pct,
                                    child: Container(height: 4, color: const Color(0xFFC06C84))),
                              ]),
                            ),
                          ),
                        ]);
                      }),
                    ],
                  ),
                ),
              ]),
            ),
            Container(height: 1, color: const Color(0xFFF3F4F6)),

            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                physics: const BouncingScrollPhysics(),
                itemCount: _top20Paintings.length,
                itemBuilder: (context, index) {
                  final data    = _top20Paintings[index];
                  final name    = data['name'] as String;
                  final info    = data['info'] as String;
                  final iso     = data['iso'] as String;
                  final rank    = data['rank'] as int;
                  final isVisited = landmarksProvider.visitedLandmarks.contains(name);
                  final landmark  = allLandmarks.firstWhereOrNull((l) => l.name == name);

                  return GestureDetector(
                    onTap: () {
                      if (landmark != null) {
                        showLandmarkDetailSheet(context, landmark, const Color(0xFFC06C84));
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('$name details not found in database', entities: [name]))));
                      }
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10.0),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: isVisited
                            ? Border.all(color: const Color(0xFFC06C84).withOpacity(0.5), width: 1.5)
                            : Border.all(color: Colors.grey[200]!),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2))],
                      ),
                      child: Row(children: [
                        // 랭크 박스
                        Container(
                          width: 40, height: 40,
                          decoration: BoxDecoration(
                            color: rank <= 3 ? const Color(0xFFC06C84).withOpacity(0.12) : Colors.grey[100],
                            border: Border.all(
                              color: rank <= 3 ? const Color(0xFFC06C84).withOpacity(0.4) : Colors.grey[300]!,
                              width: rank <= 3 ? 1.5 : 1,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(tr('$rank'),
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900,
                                  color: rank <= 3 ? const Color(0xFFC06C84) : Colors.grey[600])),
                        ),
                        const SizedBox(width: 12),
                        ClipRRect(borderRadius: BorderRadius.circular(4),
                            child: SizedBox(width: 30, height: 22, child: CountryFlag.fromCountryCode(iso))),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111827)), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Text(tr(info), style: TextStyle(fontSize: 12, color: Colors.grey[500]), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ])),
                        if (isVisited)
                          Container(padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(color: const Color(0xFFC06C84), shape: BoxShape.circle),
                              child: const Icon(Icons.check, color: Colors.white, size: 14))
                        else
                          Container(width: 22, height: 22,
                              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.grey[300]!))),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

}

// ─── Visit Editor Card (title/memo 저장 + 날짜 변경 + edit/save/cancel) ──────

