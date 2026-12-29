// lib/screens/instagram_ranking_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/instagram_story.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:provider/provider.dart';

class InstagramRankingScreen extends StatefulWidget {
  const InstagramRankingScreen({super.key});

  @override
  State<InstagramRankingScreen> createState() => _InstagramRankingScreenState();
}

class _InstagramRankingScreenState extends State<InstagramRankingScreen> {
  static const List<InstagramPlace> _places = [
    InstagramPlace('Eiffel Tower',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Feiffel_tower.png?alt=media', 'FR', 800 / 533),
    InstagramPlace('Big Ben',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Fbig_ben.png?alt=media', 'GB', 800 / 548),
    InstagramPlace('Louvre Museum',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Flouvre.png?alt=media', 'FR', 800 / 507),
    InstagramPlace('Empire State Building',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Fempire_state.png?alt=media', 'US', 800 / 534),
    InstagramPlace('Burj Khalifa',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Fburj_khalifa.png?alt=media', 'AE', 800 / 593),
    InstagramPlace('Notre-Dame de Paris',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Fnotre_dame.png?alt=media', 'FR', 800 / 557),
    InstagramPlace("St. Peter's Basilica",
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Fst_peters.png?alt=media', 'VA', 800 / 588),
    InstagramPlace('Times Square',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Ftimes_square.png?alt=media', 'US', 800 / 588),
    InstagramPlace('Sagrada Familia',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Fsagrada_familia.png?alt=media', 'ES', 800 / 571),
    InstagramPlace('Colosseum',
        'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/instagram%2Fcolosseum.png?alt=media', 'IT', 800 / 533),
  ];

  // 10위부터 시작
  int _index = _places.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheAround();
  }

  /// 지금 장과 다음 장의 사진을 미리 받아 둔다
  void _precacheAround() {
    for (final i in [_index, _index - 1]) {
      if (i < 0) continue;
      precacheImage(CachedNetworkImageProvider(_places[i].image), context, onError: (_, __) {});
    }
  }

  /// +1은 다음 장(순위가 올라간다)
  void _step(int delta) {
    final next = (_index - delta).clamp(0, _places.length - 1);
    if (next == _index) return;
    setState(() => _index = next);
    _precacheAround();
  }

  /// 방문을 끄면 방문 기록도 지워지므로, 기록이 있으면 먼저 묻는다
  Future<void> _toggleVisited() async {
    final provider = context.read<LandmarksProvider>();
    final name = _places[_index].name;
    final landmark = provider.allLandmarks.where((l) => l.name == name).firstOrNull;
    if (landmark == null) return _notFound(name);
    if (provider.visitedLandmarks.contains(name) && landmark.visitDates.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(tr('Remove visit?')),
          content: Text(tr('This also deletes your visit records for this place.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(tr('Cancel'))),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(tr('Delete'), style: const TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    provider.toggleVisitedStatus(name);
  }

  void _showDetails() {
    final place = _places[_index];
    final landmark = context.read<LandmarksProvider>().allLandmarks.where((l) => l.name == place.name).firstOrNull;
    if (landmark == null) return _notFound(place.name);
    showLandmarkDetailSheet(context, landmark, kInstagramColors[1], leadingImageUrls: [place.image]);
  }

  void _notFound(String name) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Landmark data not found for $name', entities: [name]))));
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final visited = context.watch<LandmarksProvider>().visitedLandmarks;
    return InstagramStory(
      places: _places,
      index: _index,
      visited: visited,
      onStep: _step,
      onToggleVisited: _toggleVisited,
      onDetails: _showDetails,
      onClose: () => Navigator.maybePop(context),
    );
  }
}
