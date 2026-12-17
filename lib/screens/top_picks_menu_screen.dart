// lib/screens/top_picks_menu_screen.dart

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/utils/premium_lock.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/screens/login_prompt_screen.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/screens/landmarks_list_screen.dart';
import 'package:jidoapp/screens/instagram_ranking_screen.dart';
import 'package:jidoapp/screens/top_landmarks_screen.dart';
import 'package:jidoapp/screens/top_buildings_screen.dart';
import 'package:jidoapp/screens/top_statues_screen.dart';
import 'package:jidoapp/screens/top_falls_screen.dart';
import 'package:jidoapp/screens/top_mountains_screen.dart';
import 'package:jidoapp/screens/top_rivers_screen.dart';
import 'package:jidoapp/screens/top_lakes_screen.dart';
import 'package:jidoapp/screens/top_museums_screen.dart';
import 'package:jidoapp/screens/top_public_squares_screen.dart';
import 'package:jidoapp/screens/landmark_cities_screen.dart';
import 'package:jidoapp/screens/top_universities_screen.dart';
import 'package:jidoapp/screens/top_alps_screen.dart';
import 'package:jidoapp/screens/top_greek_islands_screen.dart';
import 'package:jidoapp/screens/top_mosques_screen.dart';
import 'package:jidoapp/screens/top_cathedrals_screen.dart';
import 'package:jidoapp/screens/top_stadiums_screen.dart';
import 'package:jidoapp/screens/top_night_views_screen.dart';
import 'package:jidoapp/screens/world_wonders_screen.dart';

class TopPicksMenuScreen extends StatelessWidget {
  const TopPicksMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    context.watch<SubscriptionService>(); // locks follow the subscription
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Consumer<LandmarksProvider>(
          builder: (context, landmarksProvider, child) {
            // Global Rank가 0보다 큰 모든 아이템을 가져옵니다.
            final globalTopItems = landmarksProvider.allLandmarks
                .where((l) => l.global_rank > 0)
                .toList();
            final globalTotal = globalTopItems.length;
            final globalVisited = globalTopItems
                .where((l) => landmarksProvider.visitedLandmarks.contains(l.name))
                .length;

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
                    child: _buildTitle(),
                  ),
                ),

                // Global Top Attractions — 로그인 없이 접근 가능
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                    child: _buildHeroCard(
                      context,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const TopLandmarksScreen(),
                          ),
                        );
                      },
                      visited: globalVisited,
                      total: globalTotal,
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 24)),

                // Quick Access 카드들 — 순서 변경: Wonders -> Cities -> Instagram
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Builder(builder: (context) {
                      void gated(VoidCallback action) {
                        final auth = Provider.of<AuthProvider>(context, listen: false);
                        if (auth.user == null) {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const LoginPromptScreen(),
                          );
                          return;
                        }
                        action();
                      }
                      return Row(
                        children: [
                          Expanded(
                            child: _buildQuickAccessCard(
                              context,
                              title: '7 Wonders',
                              art: 'wonders',
                              attributes: [],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorldWondersScreen()))),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildQuickAccessCard(
                              context,
                              title: 'Cities',
                              art: 'cities',
                              attributes: ['City'],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const LandmarkCitiesScreen()))),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildQuickAccessCard(
                              context,
                              title: 'Instagram',
                              art: 'instagram',
                              attributes: [],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const InstagramRankingScreen()))),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 32)),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      tr('Cultural Wonders'),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: Color(0xFF8E2F10),
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 12)),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Builder(builder: (context) {
                        void gated(VoidCallback action) {
                          final auth = Provider.of<AuthProvider>(context, listen: false);
                          if (auth.user == null) {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => const LoginPromptScreen(),
                            );
                            return;
                          }
                          action();
                        }
                        return Column(
                          children: [
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Highest Buildings',
                              art: 'buildings',
                              color: const Color(0xFF1F4E96),
                              attributes: ['Tower', 'Skyscraper'],
                              filterBySpecificNames: [
                                'Burj Khalifa',
                                'Merdeka 118',
                                'Shanghai Tower',
                                'Abraj Al Bait',
                                'Ping An International Finance Centre',
                                'Lotte World Tower',
                                'One World Trade Center',
                                'Guangzhou CTF Finance Centre',
                                'Tianjin CTF Finance Centre',
                                'China Zun',
                                'Taipei 101',
                                'Shanghai World Financial Center',
                                'International Commerce Centre',
                                'Wuhan Greenland Center',
                                'Central Park Tower',
                                'Lakhta Center',
                                'Landmark 81',
                                'Chongqing International Land-Sea Center',
                                'The Exchange 106',
                                'Changsha IFS Tower T1',
                              ],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopBuildingsScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Top Museums',
                              art: 'museums',
                              color: const Color(0xFF2F7F86),
                              attributes: ['Museum'],
                              filterBySpecificNames: [
                                'Louvre Museum',
                                'Metropolitan Museum of Art',
                                'British Museum',
                                'Hermitage Museum',
                                'Prado Museum',
                                'The Museum of Modern Art',
                                'Pergamon Museum',
                                'Uffizi Gallery',
                                'Musée d\'Orsay',
                                'Rijksmuseum',
                                'National Palace Museum',
                                'National Gallery',
                                'Kunsthistorisches Museum',
                                'National Gallery of Art',
                                'National Museum of Anthropology',
                                'Smithsonian National Museum of Natural History',
                                'Art Institute of Chicago',
                                'Tate Modern',
                                'Acropolis Museum',
                                'Victoria and Albert Museum',
                              ],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopMuseumsScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Cathedrals',
                              art: 'cathedrals',
                              color: const Color(0xFF8A4B3A),
                              attributes: const [],
                              filterBySpecificNames: TopCathedralsScreen.landmarkNames,
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopCathedralsScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Mosques',
                              art: 'mosques',
                              color: const Color(0xFF1F7A6B),
                              attributes: const [],
                              filterBySpecificNames: TopMosquesScreen.landmarkNames,
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopMosquesScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Best Public Squares',
                              art: 'squares',
                              color: const Color(0xFFC2654A),
                              attributes: ['Square', 'Plaza'],
                              filterBySpecificNames: [
                                'Times Square',
                                'Red Square',
                                'Tiananmen Square',
                                'St. Mark\'s Square',
                                'Place de la Concorde',
                                'Plaza Mayor',
                                'Piazza del Duomo',
                                'St. Peter\'s Square',
                                'Trafalgar Square',
                                'Grand Place',
                              ],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopPublicSquaresScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Tallest Statues',
                              art: 'statues',
                              color: const Color(0xFF7A5A90),
                              attributes: ['Statue'],
                              filterBySpecificNames:
                                  TopStatuesScreen.landmarkNames,
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopStatuesScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Football Stadiums',
                              art: 'stadiums',
                              color: const Color(0xFF2F5A9E),
                              attributes: const [],
                              filterBySpecificNames: TopStadiumsScreen.landmarkNames,
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopStadiumsScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Top Universities',
                              art: 'universities',
                              color: const Color(0xFF4F62A8),
                              attributes: ['University'],
                              useAttributeRankFilter: true,
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopUniversitiesScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Night Views',
                              art: 'night_views',
                              color: const Color(0xFF2B3566),
                              attributes: const [],
                              filterBySpecificNames: TopNightViewsScreen.landmarkNames,
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopNightViewsScreen()))),
                            ),
                          ],
                        );
                      }),
                    ]),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 32)),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      tr('Natural Wonders'),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: Color(0xFF155A52),
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 12)),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Builder(builder: (context) {
                        void gated(VoidCallback action) {
                          final auth = Provider.of<AuthProvider>(context, listen: false);
                          if (auth.user == null) {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => const LoginPromptScreen(),
                            );
                            return;
                          }
                          action();
                        }
                        return Column(
                          children: [
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Highest Mountains',
                              art: 'mountains',
                              color: const Color(0xFF1C4C9C),
                              attributes: ['Mountain'],
                              filterBySpecificNames: [
                                'Mount Everest',
                                'K2',
                                'Kangchenjunga',
                                'Lhotse',
                                'Makalu',
                                'Cho Oyu',
                                'Dhaulagiri',
                                'Manaslu',
                                'Nanga Parbat',
                                'Annapurna'
                              ],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopMountainsScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Best of the Alps',
                              art: 'alps',
                              color: const Color(0xFF3D6FA8),
                              attributes: const [],
                              filterBySpecificNames: TopAlpsScreen.landmarkNames,
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopAlpsScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Longest Rivers',
                              art: 'rivers',
                              color: const Color(0xFF2F7A46),
                              attributes: ['River'],
                              filterBySpecificNames: [
                                'Nile River',
                                'Amazon River',
                                'Yangtze River',
                                'Mississippi River',
                                'Yenisei River',
                                'Yellow River',
                                'Ob River',
                                'Parana River',
                                'Congo River',
                                'Amur River',
                                'Lena River',
                                'Mekong River',
                                'Mackenzie River',
                                'Niger River',
                                'Murray River',
                                'Volga River'
                              ],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopRiversScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Largest Lakes',
                              art: 'lakes',
                              color: const Color(0xFF157F8C),
                              attributes: ['Lake'],
                              filterBySpecificNames: [
                                'Caspian Sea',
                                'Lake Superior',
                                'Lake Victoria',
                                'Lake Huron',
                                'Lake Michigan',
                                'Lake Tanganyika',
                                'Lake Baikal',
                                'Great Bear Lake',
                                'Lake Malawi',
                                'Great Slave Lake',
                                'Lake Erie',
                                'Lake Winnipeg',
                                'Lake Ontario',
                                'Lake Ladoga',
                                'Lake Balkhash',
                                'Lake Vostok',
                                'Lake Onega',
                                'Lake Titicaca',
                                'Lake Nicaragua',
                                'Lake Athabasca',
                              ],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopLakesScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'Highest Falls',
                              art: 'falls',
                              color: const Color(0xFF3A7FB0),
                              attributes: ['Waterfall'],
                              filterBySpecificNames: [
                                'Angel Falls',
                                'Tugela Falls',
                                'Tres Hermanas Falls',
                                'Olo\'upena Falls',
                                'Yumbilla Falls',
                                'Vinnufossen',
                                'Skorga',
                                'Pu\'uka\'oku Falls',
                                'James Bruce Falls',
                                'Browne Falls',
                                'Strupenfossen',
                                'Ramnefjellsfossen',
                                'Waihilau Falls',
                                'Colonial Creek Falls',
                                'Mongefossen',
                                'Gocta Falls',
                                'Mutarazi Falls',
                                'Kjelfossen',
                                'Johannesburg Falls',
                                'Yosemite Falls',
                              ],
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopFallsScreen()))),
                            ),
                            const SizedBox(height: 10),
                            _buildCompactCard(
                              context,
                              landmarksProvider,
                              title: 'The Greek Islands',
                              art: 'greek_islands',
                              color: const Color(0xFFC4572E),
                              attributes: const [],
                              filterBySpecificNames: TopGreekIslandsScreen.landmarkNames,
                              customOnTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopGreekIslandsScreen()))),
                            ),
                          ],
                        );
                      }),
                    ]),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            );
          },
        ),
      ),
    );
  }

  static const _ink = Color(0xFF172247);

  static const _rainbow = LinearGradient(
    colors: [
      Color(0xFFEC4899),
      Color(0xFFF97316),
      Color(0xFFF59E0B),
      Color(0xFF22C55E),
      Color(0xFF0EA5E9),
      Color(0xFF8B5CF6),
    ],
  );

  Widget _art(String name) => Image.asset('assets/explore_art/top_$name.webp', fit: BoxFit.cover);

  /// White card with a soft shadow and a tap ripple drawn over its content.
  Widget _card({required Widget child, required VoidCallback onTap, double radius = 20}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          children: [
            child,
            Positioned.fill(child: Material(color: Colors.transparent, child: InkWell(onTap: onTap))),
          ],
        ),
      ),
    );
  }

  /// Title standing on a skyline of famous landmarks, one colour each.
  Widget _buildTitle() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                tr('Top Picks'),
                maxLines: 1,
                style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: _ink, letterSpacing: -1.5, height: 1.1),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Explore the world\'s finest landmarks'),
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13.5, color: _ink.withOpacity(0.6), fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        const FittedBox(
          fit: BoxFit.scaleDown,
          child: CustomPaint(size: Size(360, 64), painter: _SkylinePainter()),
        ),
      ],
    );
  }

  /// The main list of the screen: framed and measured in rainbow colours.
  Widget _buildHeroCard(BuildContext context, {
    required VoidCallback onTap,
    required int visited,
    required int total,
  }) {
    final progress = total > 0 ? (visited / total).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        gradient: _rainbow,
        borderRadius: BorderRadius.circular(27),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: _HeroCarousel(
        builder: (pictures) => _card(
          radius: 24,
          onTap: onTap,
          child: Column(
            children: [
              AspectRatio(aspectRatio: 2, child: pictures),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _rainbowMask(const Icon(Icons.star_rounded, color: Colors.white, size: 46)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('Global Top Attractions'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  color: _ink,
                                  letterSpacing: -0.6,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tr('World\'s Most Iconic'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: _ink.withOpacity(0.55), fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: _ink, size: 30),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            tr('$visited / $total'),
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _ink, height: 1),
                          ),
                        ),
                        Text(
                          tr('${(progress * 100).toStringAsFixed(0)}%'),
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _ink, height: 1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildRainbowBar(progress),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rainbowMask(Widget child) => ShaderMask(shaderCallback: _rainbow.createShader, child: child);

  /// The filled part reveals a rainbow that spans the whole bar.
  Widget _buildRainbowBar(double progress) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(decoration: BoxDecoration(color: Color(0xFFECEEF3))),
            ClipRect(
              clipper: _ProgressClipper(progress),
              child: const DecoratedBox(decoration: BoxDecoration(gradient: _rainbow)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccessCard(
      BuildContext context, {
        required String title,
        required String art,
        required List<String> attributes,
        VoidCallback? customOnTap,
      }) {
    return _card(
      radius: 18,
      onTap: customOnTap ?? () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LandmarksListScreen(
              title: 'Top $title',
              attributes: attributes,
            ),
          ),
        );
      },
      child: Column(
        children: [
          AspectRatio(aspectRatio: 1, child: _art(art)),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 9, 6, 11),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tr(title),
                maxLines: 1,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.3),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactCard(
      BuildContext context,
      LandmarksProvider provider, {
        required String title,
        required String art,
        required Color color,
        required List<String> attributes,
        List<String>? filterBySpecificNames,
        bool useAttributeRankFilter = false,
        VoidCallback? customOnTap,
      }) {

    final List<Landmark> items;
    if (filterBySpecificNames != null) {
      items = provider.allLandmarks
          .where((l) => filterBySpecificNames.contains(l.name))
          .toList();
    } else if (useAttributeRankFilter) {
      items = provider.allLandmarks.where((l) {
        final bool hasAttr = attributes.any((attr) => l.attributes.contains(attr));
        final int rank = l.attribute_rank;
        return hasAttr && rank >= 1 && rank <= 100;
      }).toList();
    } else {
      items = provider.getLandmarksByAttributes(attributes);
    }

    final total = useAttributeRankFilter ? 100 : (filterBySpecificNames?.length ?? items.length);
    final visited = items.where((l) => provider.visitedLandmarks.contains(l.name)).length;
    final progress = total > 0 ? visited / total : 0.0;

    // Subscribers get every list; these four are open to everyone.
    final locked = !PremiumLock.subscribed &&
        !const {'buildings', 'mosques', 'lakes', 'greek_islands'}.contains(art);

    return _card(
      onTap: locked ? () => PremiumLock.paywall(context, 'top_picks_$art') : customOnTap ?? () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LandmarksListScreen(
              title: title,
              attributes: attributes,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 82,
                height: 82,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _art(art),
                    if (locked) const Center(child: LockBadge(size: 34)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.3, height: 1.2),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('{0} of {1}').replaceAll('{0}', '$visited').replaceAll('{1}', '$total'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: _ink.withOpacity(0.55), fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        tr('${(progress * 100).toStringAsFixed(0)}%'),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: color.withOpacity(0.14),
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class _ProgressClipper extends CustomClipper<Rect> {
  const _ProgressClipper(this.progress);

  final double progress;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * progress, size.height);

  @override
  bool shouldReclip(_ProgressClipper old) => old.progress != progress;
}

/// The pictures of the main card: they take turns on their own, and a swipe
/// moves to the next or previous one.
class _HeroCarousel extends StatefulWidget {
  const _HeroCarousel({required this.builder});

  /// Builds the card around the changing picture.
  final Widget Function(Widget pictures) builder;

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  static const _names = [
    'eiffel', 'great_wall', 'pyramids', 'liberty', 'taj_mahal',
    'colosseum', 'machu_picchu', 'parthenon', 'sydney', 'big_ben',
  ];
  static const _stay = Duration(seconds: 4);

  // A different sight greets the visitor each time the screen opens.
  int _index = Random().nextInt(_names.length);
  Timer? _timer;

  static AssetImage _image(int i) => AssetImage('assets/explore_art/top_hero_${_names[i % _names.length]}.webp');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(_image(_index + 1), context);
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    // No self-moving pictures for people who turned animations off.
    if (MediaQuery.of(context).disableAnimations) return;
    _timer = Timer.periodic(_stay, (_) {
      // Stand still while another screen covers this one.
      if (!TickerMode.of(context) || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      _show(_index + 1);
    });
  }

  void _show(int i) {
    setState(() => _index = i % _names.length);
    precacheImage(_image(_index + 1), context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pictures = AnimatedSwitcher(
      duration: const Duration(milliseconds: 900),
      switchInCurve: Curves.easeInOut,
      switchOutCurve: Curves.easeInOut,
      layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
      // The new picture fades in over the old one while easing out of a slight zoom.
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: Tween(begin: 1.05, end: 1.0).animate(animation), child: child),
      ),
      child: Image(key: ValueKey(_index), image: _image(_index), fit: BoxFit.cover, gaplessPlayback: true),
    );

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity == 0) return;
        _show(velocity < 0 ? _index + 1 : _index + _names.length - 1);
        _restart();
      },
      child: widget.builder(ClipRect(child: pictures)),
    );
  }
}

class _SkylinePainter extends CustomPainter {
  const _SkylinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const pink = Color(0xFFEC4899), orange = Color(0xFFF97316), amber = Color(0xFFF59E0B);
    const green = Color(0xFF22C55E), blue = Color(0xFF0EA5E9), violet = Color(0xFF8B5CF6);
    final base = size.height - 3;
    final mid = size.width / 2;

    // All coordinates are measured from the middle of the ground line, upwards.
    void box(double x, double y, double w, double h, Color color) =>
        canvas.drawRect(Rect.fromLTWH(mid + x, base - y - h, w, h), Paint()..color = color);
    void shape(List<double> points, Color color) {
      final path = Path()..moveTo(mid + points[0], base - points[1]);
      for (var i = 2; i < points.length; i += 2) {
        path.lineTo(mid + points[i], base - points[i + 1]);
      }
      canvas.drawPath(path..close(), Paint()..color = color);
    }

    // Pyramids
    shape([-170, 0, -140, 34, -110, 0], amber);
    shape([-134, 0, -115, 22, -96, 0], const Color(0xFFD98A06));
    // Taj Mahal
    box(-84, 0, 44, 20, pink);
    canvas.drawOval(Rect.fromLTWH(mid - 75, base - 40, 26, 26), Paint()..color = pink);
    box(-63, 38, 2, 8, pink);
    box(-90, 0, 4, 34, pink);
    box(-38, 0, 4, 34, pink);
    // Eiffel Tower
    shape([-22, 0, -4, 30, -2, 58, 2, 58, 4, 30, 22, 0, 12, 0, 0, 16, -12, 0], violet);
    box(-9, 24, 18, 4, violet);
    // Clock tower
    box(36, 0, 16, 42, blue);
    shape([34, 42, 44, 56, 54, 42], blue);
    canvas.drawCircle(Offset(mid + 44, base - 33), 5, Paint()..color = Colors.white);
    // Pagoda
    for (var i = 0; i < 3; i++) {
      final w = 24.0 - i * 6, y = i * 13.0;
      box(84 - w / 2, y, w, 9, orange);
      shape([84 - w / 2 - 8, y + 9, 84 - w / 2 + 2, y + 15, 84 + w / 2 - 2, y + 15, 84 + w / 2 + 8, y + 9], const Color(0xFFC2410C));
    }
    // Torii gate
    box(118, 0, 5, 30, green);
    box(146, 0, 5, 30, green);
    box(112, 30, 45, 5, green);
    box(118, 20, 33, 4, green);
    // Ground
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(mid - 180, base, 360, 3), const Radius.circular(2)),
      Paint()..color = const Color(0xFF172247),
    );
  }

  @override
  bool shouldRepaint(_SkylinePainter old) => false;
}
