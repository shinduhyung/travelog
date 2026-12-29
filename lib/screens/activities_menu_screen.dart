import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/screens/login_prompt_screen.dart';
import 'package:jidoapp/screens/landmarks_list_screen.dart';
import 'package:jidoapp/screens/top_activities_menu_screen.dart';
import 'package:jidoapp/utils/premium_access_manager.dart';
import 'package:jidoapp/widgets/explore_art.dart';

class ActivitiesMenuScreen extends StatelessWidget {
  const ActivitiesMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final cultureAndArtsItems = [
      {'title': 'Painting & Artworks', 'imagePath': 'assets/explore_art/paintings.webp', 'attributes': ['Painting', 'Artwork']},
      {'title': 'Libraries & Bookstores', 'imagePath': 'assets/explore_art/library.webp', 'attributes': ['Library', 'Bookstore']},
      {'title': 'Filming Locations', 'imagePath': 'assets/explore_art/filming_locations.webp', 'attributes': ['Filming Location']},
      {'title': 'Theaters', 'imagePath': 'assets/explore_art/theaters.webp', 'attributes': ['Theater', 'Performing Art']},
    ];

    final lifestyleItems = [
      {'title': 'National Dishes', 'imagePath': 'assets/explore_art/food.webp', 'attributes': ['Food']},
      {'title': 'Restaurants', 'imagePath': 'assets/explore_art/restaurants.webp', 'attributes': ['Restaurant']},
      {'title': 'Breweries', 'imagePath': 'assets/explore_art/brewery.webp', 'attributes': ['Brewery', 'Winery']},
      {'title': 'Starbucks Reserve', 'imagePath': 'assets/explore_art/starbucks.webp', 'attributes': ['Starbucks Reserve']},
      {'title': 'Fast Food', 'imagePath': 'assets/explore_art/fast_food.webp', 'attributes': ['Fast Food']},
    ];

    final leisureItems = [
      {'title': 'Festivals & Events', 'imagePath': 'assets/explore_art/festival.webp', 'attributes': ['Festival', 'Event']},
      {'title': 'Amusement Parks', 'imagePath': 'assets/explore_art/amusement_parks.webp', 'attributes': ['Amusement Park']},
      {'title': 'Football Stadiums', 'imagePath': 'assets/explore_art/football_stadiums.webp', 'attributes': ['Football Stadium']},
      {'title': 'Zoos', 'imagePath': 'assets/explore_art/zoo.webp', 'attributes': ['Zoo']},
      {'title': 'Aquariums', 'imagePath': 'assets/explore_art/aquarium.webp', 'attributes': ['Aquarium']},
      {'title': 'Cruise Tours', 'imagePath': 'assets/explore_art/cruise_tours.webp', 'attributes': ['Cruise Tour']},
      {'title': 'Cable Cars', 'imagePath': 'assets/explore_art/cable_car.webp', 'attributes': ['Cable Car']},
    ];

    final Color bgColor = const Color(0xFFF8F9FA);
    final Color cultureColor = const Color(0xFFEC4899);
    final Color lifestyleColor = const Color(0xFFF59E0B);
    final Color leisureColor = const Color(0xFF10B981);
    final Color accentBlack = const Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('Activities'),
                                style: TextStyle(
                                  fontSize: 37,
                                  fontWeight: FontWeight.w900,
                                  color: cultureColor,
                                  letterSpacing: -1.5,
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 24)),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: GestureDetector(
                  onTap: () {
                    final authProvider = Provider.of<AuthProvider>(context, listen: false);
                    if (authProvider.user == null) {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const LoginPromptScreen(),
                      );
                      return;
                    }

                    Navigator.push(context, MaterialPageRoute(builder: (_) => const TopActivitiesMenuScreen()));
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.09),
                          offset: const Offset(0, 6),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ClipRRect(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                          child: SizedBox(
                            height: 150,
                            width: double.infinity,
                            child: ExploreArtView(ExploreArt.topActivities),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 13, 12, 15),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr('Top Activities'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900,
                                        color: accentBlack,
                                        letterSpacing: -0.6,
                                        height: 1.15,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      tr('Must-visit destinations'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 13, color: accentBlack.withOpacity(0.55)),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, color: accentBlack, size: 30),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 40)),

            SliverToBoxAdapter(
              child: _buildCategorySection(
                context,
                'Culture & Arts',
                cultureAndArtsItems,
                cultureColor,
                accentBlack,
                Icons.palette_outlined,
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 36)),

            SliverToBoxAdapter(
              child: _buildCategorySection(
                context,
                'Lifestyle',
                lifestyleItems,
                lifestyleColor,
                accentBlack,
                Icons.restaurant_outlined,
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 36)),

            SliverToBoxAdapter(
              child: _buildCategorySection(
                context,
                'Leisure & Entertainment',
                leisureItems,
                leisureColor,
                accentBlack,
                Icons.celebration_outlined,
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  Widget _buildCategorySection(
      BuildContext context,
      String title,
      List<Map<String, dynamic>> items,
      Color accentColor,
      Color textColor,
      IconData icon,
      ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accentColor.withOpacity(0.15),
                      accentColor.withOpacity(0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 22, color: accentColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  tr(title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              Text(
                tr('${items.length}'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: textColor.withOpacity(0.3),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 220,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            itemBuilder: (context, index) => Padding(
              padding: EdgeInsets.only(right: index == items.length - 1 ? 0 : 16),
              child: _buildActivityCard(context, items[index], accentColor, textColor),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActivityCard(
      BuildContext context,
      Map<String, dynamic> item,
      Color accentColor,
      Color textColor,
      ) {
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
        width: 170,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              offset: const Offset(0, 6),
              blurRadius: 16,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                child: Image.asset(
                  item['imagePath'] as String,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.grey[100],
                    child: Icon(Icons.image_outlined, color: Colors.grey[400], size: 36),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr(item['title'] as String),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  height: 1.3,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}