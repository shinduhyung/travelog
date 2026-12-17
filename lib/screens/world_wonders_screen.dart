// lib/screens/world_wonders_screen.dart

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:collection/collection.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:country_flags/country_flags.dart';

import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/widgets/landmark_info_card.dart';
import 'package:jidoapp/widgets/landmark_visit_editor_card.dart';
import 'package:jidoapp/widgets/my_match_badge.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';

class WorldWondersScreen extends StatefulWidget {
  const WorldWondersScreen({super.key});

  @override
  State<WorldWondersScreen> createState() => _WorldWondersScreenState();
}

class _WorldWondersScreenState extends State<WorldWondersScreen>
    with TickerProviderStateMixin {
  late AnimationController _headerAnimController;
  late AnimationController _listAnimController;

  static const Map<String, String> _wonderIcons = {
    'Great Wall of China': 'assets/explore_art/wonder_great_wall.webp',
    'Petra': 'assets/explore_art/wonder_petra.webp',
    'Colosseum': 'assets/explore_art/wonder_colosseum.webp',
    'Chichen Itza': 'assets/explore_art/wonder_chichen_itza.webp',
    'Machu Picchu': 'assets/explore_art/wonder_machu_picchu.webp',
    'Taj Mahal': 'assets/explore_art/wonder_taj_mahal.webp',
    'Christ the Redeemer': 'assets/explore_art/wonder_christ_redeemer.webp',
  };

  final List<Map<String, String>> _wondersList = [
    {
      'name': 'Great Wall of China',
      'image':
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/wonders%2Fgreat_wall.png?alt=media',
      'iso': 'CN',
      'location': 'China',
    },
    {
      'name': 'Petra',
      'image':
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/wonders%2Fpetra.png?alt=media',
      'iso': 'JO',
      'location': 'Jordan',
    },
    {
      'name': 'Colosseum',
      'image':
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/wonders%2Fcolosseum.png?alt=media',
      'iso': 'IT',
      'location': 'Italy',
    },
    {
      'name': 'Chichen Itza',
      'image':
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/wonders%2Fchichen_itza.png?alt=media',
      'iso': 'MX',
      'location': 'Mexico',
    },
    {
      'name': 'Machu Picchu',
      'image':
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/wonders%2Fmachu_picchu.png?alt=media',
      'iso': 'PE',
      'location': 'Peru',
    },
    {
      'name': 'Taj Mahal',
      'image':
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/wonders%2Ftaj_mahal.png?alt=media',
      'iso': 'IN',
      'location': 'India',
    },
    {
      'name': 'Christ the Redeemer',
      'image':
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/wonders%2Fchrist_redeemer.png?alt=media',
      'iso': 'BR',
      'location': 'Brazil',
    },
  ];

  @override
  void initState() {
    super.initState();
    _headerAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();
    _listAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();
  }

  @override
  void dispose() {
    _headerAnimController.dispose();
    _listAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final landmarksProvider = context.watch<LandmarksProvider>();
    final allLandmarks = landmarksProvider.allLandmarks;
    final visitedCount = _wondersList
        .where((w) => landmarksProvider.visitedLandmarks.contains(w['name']))
        .length;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F5EF),
      // Keeps the list clear of the system navigation buttons.
      body: SafeArea(
        top: false,
        child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: _headerAnimController,
                curve: Curves.easeOut,
              ),
              child: _buildHeader(visitedCount, landmarksProvider),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                    (context, index) {
                  final data = _wondersList[index];
                  final name = data['name']!;
                  final imageUrl = data['image']!;
                  final iso = data['iso']!;
                  final location = data['location']!;
                  final isVisited =
                  landmarksProvider.visitedLandmarks.contains(name);
                  final landmark =
                  allLandmarks.firstWhereOrNull((l) => l.name == name);
                  final iconPath = _wonderIcons[name] ??
                      'assets/explore_art/wonder_petra.webp';

                  return _AnimatedWonderCard(
                    index: index,
                    controller: _listAnimController,
                    child: _buildWonderCard(
                      name,
                      imageUrl,
                      iso,
                      location,
                      iconPath,
                      isVisited,
                      landmark,
                    ),
                  );
                },
                childCount: _wondersList.length,
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  static const _night = Color(0xFF1C1B3A);
  static const _gold = Color(0xFFF2C14E);

  Widget _buildHeader(int visitedCount, LandmarksProvider provider) {
    return Container(
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 18, 20, 20),
      decoration: const BoxDecoration(
        color: _night,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  tr('World\nWonders'),
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -1.2,
                    height: 1.04,
                  ),
                ),
              ),
              Text(
                tr('7'),
                style: const TextStyle(
                  fontSize: 88,
                  fontWeight: FontWeight.w900,
                  color: _gold,
                  height: 0.92,
                  letterSpacing: -4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr("Humanity's greatest achievements"),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.65)),
          ),
          const SizedBox(height: 20),
          Row(
            children: _wondersList.map((w) {
              final name = w['name']!;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _WonderMedallion(
                      iconPath: _wonderIcons[name]!,
                      isVisited: provider.visitedLandmarks.contains(name),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (var i = 0; i < _wondersList.length; i++)
                Expanded(
                  child: Container(
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i < visitedCount ? _gold : Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              tr('$visitedCount VISITED'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _gold, letterSpacing: 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWonderCard(
      String name,
      String imageUrl,
      String iso,
      String location,
      String iconPath,
      bool isVisited,
      Landmark? landmark,
      ) {
    // The emblem stands in for the photo while it loads or when offline.
    Widget emblem() => Image.asset(iconPath, height: 220, width: double.infinity, fit: BoxFit.cover);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isVisited ? _gold : Colors.transparent, width: 3),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.09), blurRadius: 18, offset: const Offset(0, 7)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            Column(
              children: [
                Stack(
                  children: [
                    CachedNetworkImage(
                      imageUrl: imageUrl,
                      height: 220,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => emblem(),
                      errorWidget: (context, url, error) => emblem(),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, _night.withOpacity(0.85)],
                            stops: const [0.45, 1.0],
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: 18,
                      end: 18,
                      bottom: 14,
                      child: Text(
                        tr(name),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.6,
                          height: 1.15,
                        ),
                      ),
                    ),
                    if (isVisited)
                      PositionedDirectional(
                        top: 14,
                        end: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(20)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_rounded, color: _night, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                tr('VISITED'),
                                maxLines: 1,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _night, letterSpacing: 0.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                  child: Row(
                    children: [
                      SizedBox(width: 48, height: 48, child: _WonderMedallion(iconPath: iconPath, isVisited: isVisited)),
                      const SizedBox(width: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: SizedBox(width: 24, height: 17, child: CountryFlag.fromCountryCode(iso)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr(location),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _night),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 28, color: _night),
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    if (landmark != null) {
                      showLandmarkDetailSheet(context, landmark, const Color(0xFF1A1A1A)).then((_) { if (mounted) setState(() {}); });
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

}

/// Round illustration of a wonder, ringed in gold once it has been visited.
class _WonderMedallion extends StatelessWidget {
  final String iconPath;
  final bool isVisited;

  const _WonderMedallion({required this.iconPath, required this.isVisited});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isVisited ? const Color(0xFFF2C14E) : const Color(0x55A7A3C4),
      ),
      child: ClipOval(child: Image.asset(iconPath, fit: BoxFit.cover)),
    );
  }
}

class _AnimatedWonderCard extends StatelessWidget {
  final int index;
  final AnimationController controller;
  final Widget child;

  const _AnimatedWonderCard({
    required this.index,
    required this.controller,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final delay = index * 0.1;
    final animation = CurvedAnimation(
      parent: controller,
      curve: Interval(
        delay.clamp(0.0, 0.8),
        (delay + 0.4).clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, 30 * (1 - animation.value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
