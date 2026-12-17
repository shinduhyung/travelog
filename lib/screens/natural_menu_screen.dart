// lib/screens/natural_menu_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/screens/landmarks_list_screen.dart';
import 'package:jidoapp/widgets/explore_art.dart';

class NaturalMenuScreen extends StatelessWidget {
  const NaturalMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final categories = [
      {'title': 'Seas', 'imagePath': 'assets/explore_art/seas.webp', 'attributes': ['Sea']},
      {'title': 'Beaches', 'imagePath': 'assets/explore_art/beaches.webp', 'attributes': ['Beach']},
      {'title': 'Rivers', 'imagePath': 'assets/explore_art/rivers.webp', 'attributes': ['River']},
      {'title': 'Lakes', 'imagePath': 'assets/explore_art/lakes.webp', 'attributes': ['Lake']},
      {'title': 'Waterfalls', 'imagePath': 'assets/explore_art/falls.webp', 'attributes': ['Falls']},
      {'title': 'Islands', 'imagePath': 'assets/explore_art/islands.webp', 'attributes': ['Island']},
      {'title': 'Mountains', 'imagePath': 'assets/explore_art/mountains.webp', 'attributes': ['Mountain']},
      {'title': 'Deserts', 'imagePath': 'assets/explore_art/deserts.webp', 'attributes': ['Desert']},
      {'title': 'Volcanic & Lava', 'imagePath': 'assets/explore_art/volcanoes.webp', 'attributes': ['Volcano']},
      {'title': 'Canyons & Cliffs', 'imagePath': 'assets/explore_art/canyons.webp', 'attributes': ['Canyon']},
      {'title': 'Caves & Underground', 'imagePath': 'assets/explore_art/caves.webp', 'attributes': ['Cave']},
      {'title': 'Geothermal', 'imagePath': 'assets/explore_art/geothermal.webp', 'attributes': ['Geothermal']},
      {'title': 'Glaciers', 'imagePath': 'assets/explore_art/glaciers.webp', 'attributes': ['Glacier']},
      {'title': 'Forests & Jungles', 'imagePath': 'assets/explore_art/forests.webp', 'attributes': ['Jungle']},
      {'title': 'Unique Landscapes', 'imagePath': 'assets/explore_art/unique_landscapes.webp', 'attributes': ['Unique Landscape']},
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
                    child: const SizedBox(width: 56, height: 56, child: ExploreArtView(ExploreArt.natural)),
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
                            tr('Natural Wonders'),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1,
                              color: Color(0xFF155A52),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(color: const Color(0xFF155A52), borderRadius: BorderRadius.circular(2)),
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