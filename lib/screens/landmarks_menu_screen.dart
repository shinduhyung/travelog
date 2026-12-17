// lib/screens/landmarks_menu_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/screens/landmarks_list_screen.dart';
import 'package:jidoapp/widgets/explore_art.dart';

class LandmarksMenuScreen extends StatelessWidget {
  const LandmarksMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final categories = [
      {'title': 'Ancient & Medieval', 'imagePath': 'assets/explore_art/ancient_ruins.webp', 'attributes': ['Ancient Site']},
      {'title': 'Modern History', 'imagePath': 'assets/explore_art/historical_sites.webp', 'attributes': ['Modern History']},
      {'title': 'Archaeological Sites', 'imagePath': 'assets/explore_art/archaeological_sites.webp', 'attributes': ['Archaeological Site']},
      {'title': 'Traditional Villages', 'imagePath': 'assets/explore_art/traditional_villages.webp', 'attributes': ['Traditional Village']},
      {'title': 'Castles & Forts', 'imagePath': 'assets/explore_art/castles.webp', 'attributes': ['Castle']},
      {'title': 'Palaces', 'imagePath': 'assets/explore_art/palaces.webp', 'attributes': ['Palace']},
      {'title': 'Modern Architecture', 'imagePath': 'assets/explore_art/modern_architecture.webp', 'attributes': ['Modern Architecture']},
      {'title': 'Towers', 'imagePath': 'assets/explore_art/towers_skyscrapers.webp', 'attributes': ['Tower', 'Skyscraper']},
      {'title': 'Bridges', 'imagePath': 'assets/explore_art/bridges.webp', 'attributes': ['Bridge']},
      {'title': 'Arches & Gates', 'imagePath': 'assets/explore_art/gates.webp', 'attributes': ['Gate']},
      {'title': 'Christian', 'imagePath': 'assets/explore_art/christian.webp', 'attributes': ['Christian']},
      {'title': 'Islamic', 'imagePath': 'assets/explore_art/islamic.webp', 'attributes': ['Islamic']},
      {'title': 'Buddhist', 'imagePath': 'assets/explore_art/buddhist.webp', 'attributes': ['Buddhist']},
      {'title': 'Hindu', 'imagePath': 'assets/explore_art/hindu.webp', 'attributes': ['Hindu']},
      {'title': 'Other Religions', 'imagePath': 'assets/explore_art/other_religion.webp', 'attributes': ['Other Religion']},
      {'title': 'Tombs & Cemeteries', 'imagePath': 'assets/explore_art/tombs.webp', 'attributes': ['Tomb']},
      {'title': 'Museums & Galleries', 'imagePath': 'assets/explore_art/museums.webp', 'attributes': ['Museum']},
      {'title': 'Squares & Old Towns', 'imagePath': 'assets/explore_art/historical_squares.webp', 'attributes': ['Historical Square', 'Old Town']},
      {'title': 'Urban Hubs', 'imagePath': 'assets/explore_art/urban_hubs.webp', 'attributes': ['Urban Hub']},
      {'title': 'Universities', 'imagePath': 'assets/explore_art/universities.webp', 'attributes': ['University']},
      {'title': 'Markets', 'imagePath': 'assets/explore_art/markets.webp', 'attributes': ['Market']},
      {'title': 'Statues', 'imagePath': 'assets/explore_art/statues.webp', 'attributes': ['Statue']},
      {'title': 'Parks & Gardens', 'imagePath': 'assets/explore_art/parks.webp', 'attributes': ['Park', 'Garden']},
      {'title': 'Harbors & Waterfronts', 'imagePath': 'assets/explore_art/harbors.webp', 'attributes': ['Harbor']},
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: const SizedBox(width: 56, height: 56, child: ExploreArtView(ExploreArt.cultural)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            tr('Cultural Wonders'),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1,
                              color: Color(0xFF8E2F10),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(color: const Color(0xFF8E2F10), borderRadius: BorderRadius.circular(2)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Grid - 3 columns
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                physics: const BouncingScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.0,
                ),
                itemCount: categories.length,
                itemBuilder: (context, index) => _buildCard(context, categories[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, Map<String, dynamic> item) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LandmarksListScreen(
              title: item['title'] as String,
              attributes: item['attributes'] as List<String>,
            ),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              // Image
              Positioned.fill(
                child: Image.asset(
                  item['imagePath'] as String,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.grey[100],
                    child: Icon(Icons.image_outlined, color: Colors.grey[300], size: 28),
                  ),
                ),
              ),
              // Gradient
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.45),
                      ],
                      stops: const [0.6, 1.0],
                    ),
                  ),
                ),
              ),
              // Title
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Text(
                  tr(item['title'] as String),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}