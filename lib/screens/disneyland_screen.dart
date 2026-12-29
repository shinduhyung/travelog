// lib/screens/disneyland_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';

class DisneylandScreen extends StatelessWidget {
  const DisneylandScreen({super.key});

  static final List<Map<String, dynamic>> _disneyParks = [
    {'name': 'Disneyland',             'iso': 'US'},
    {'name': 'Disneyland Paris',       'iso': 'FR'},
    {'name': 'Shanghai Disneyland',    'iso': 'CN'},
    {'name': 'Hong Kong Disneyland',   'iso': 'HK'},
    {'name': 'Tokyo Disneyland',       'iso': 'JP'},
    {'name': 'Walt Disney World Resort','iso': 'US'},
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
                    color: Color(0xFFf5576c),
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
                          border: Border.all(color: const Color(0xFFf5576c), width: 2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.castle_outlined, color: Color(0xFFf5576c), size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr('Disneyland Parks'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                                  color: Color(0xFFf5576c), letterSpacing: 0.6)),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(tr('Disneyland Parks'),
                                maxLines: 1,
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900,
                                    color: Color(0xFF111827), letterSpacing: -0.5, height: 1.1)),
                          ),
                          const SizedBox(height: 4),
                          Text(tr('Magical theme parks around the world'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                        ]),
                      ),
                      const SizedBox(width: 12),
                      // seen 뱃지 — progress pill
                      Consumer<LandmarksProvider>(builder: (context, provider, _) {
                        final seen = _disneyParks.where((m) => provider.visitedLandmarks.contains(m['name'])).length;
                        final pct  = seen / _disneyParks.length;
                        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(tr('$seen'),
                                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900,
                                    color: Color(0xFFf5576c), height: 1.0)),
                            Padding(
                              padding: const EdgeInsets.only(left: 3, top: 6),
                              child: Text(tr(' / ${_disneyParks.length}'),
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                                      color: const Color(0xFFf5576c).withOpacity(0.45), height: 1.0)),
                            ),
                          ]),
                          const SizedBox(height: 5),
                          SizedBox(
                            width: 56,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: Stack(children: [
                                Container(height: 4, color: const Color(0xFFf5576c).withOpacity(0.12)),
                                FractionallySizedBox(
                                    widthFactor: pct,
                                    child: Container(height: 4, color: const Color(0xFFf5576c))),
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
                itemCount: _disneyParks.length,
                itemBuilder: (context, index) {
                  final data      = _disneyParks[index];
                  final name      = data['name'] as String;
                  final iso       = data['iso'] as String;
                  final isVisited = landmarksProvider.visitedLandmarks.contains(name);
                  final landmark  = allLandmarks.firstWhereOrNull((l) => l.name == name);

                  return GestureDetector(
                    onTap: () {
                      if (landmark != null) {
                        _showLandmarkDetailsModal(context, landmark, const Color(0xFFf5576c));
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('$name details not found in database', entities: [name]))));
                      }
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10.0),
                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: isVisited
                            ? Border.all(color: const Color(0xFFf5576c).withOpacity(0.5), width: 1.5)
                            : Border.all(color: Colors.grey[200]!),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2))],
                      ),
                      child: Row(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(5),
                            child: SizedBox(width: 32, height: 24, child: CountryFlag.fromCountryCode(iso))),
                        const SizedBox(width: 16),
                        Expanded(child: Text(name,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis)),
                        if (isVisited)
                          Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: const Color(0xFFf5576c).withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                              child: Text(tr('Visited'),
                                  maxLines: 1,
                                  style: TextStyle(fontSize: 11, color: const Color(0xFFf5576c), fontWeight: FontWeight.w700)))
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

  void _showLandmarkDetailsModal(BuildContext context, Landmark landmark, Color fallbackThemeColor) {
    showLandmarkDetailSheet(context, landmark, fallbackThemeColor);
  }

}

// ─── Visit Editor Card (title/memo 저장 + 날짜 변경 + edit/save/cancel) ──────

