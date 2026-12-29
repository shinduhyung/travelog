import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';

import 'package:jidoapp/screens/unesco_sites_screen.dart';
import 'package:jidoapp/screens/unesco_map_screen.dart';
import 'package:jidoapp/screens/unesco_stats_screen.dart';

import 'package:jidoapp/screens/landmarks_menu_screen.dart';
import 'package:jidoapp/screens/natural_menu_screen.dart';
import 'package:jidoapp/screens/top_picks_menu_screen.dart';
import 'package:jidoapp/screens/landmark_stats_screen.dart';
import 'package:jidoapp/screens/landmark_visit_log_screen.dart';

import 'package:jidoapp/screens/activities_menu_screen.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/screens/login_prompt_screen.dart';
import 'package:jidoapp/utils/premium_access_manager.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
import 'package:jidoapp/screens/new_landmarks_screen.dart';
import 'package:jidoapp/services/app_open_notices.dart';
import 'package:jidoapp/widgets/new_tag.dart';
import 'package:jidoapp/widgets/explore_art.dart';

class ExploreMenuScreen extends StatelessWidget {
  const ExploreMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    context.watch<SubscriptionService>();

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

    void premiumGated(VoidCallback action) {
      gated(action);
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.3,
              child: Image.asset(
                'assets/icons/app_wallpaper.webp',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
              ),
            ),
          ),

          SafeArea(
            child: CustomScrollView(
              physics: const ClampingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Consumer<UnescoProvider>(
                      builder: (context, unescoProvider, child) {
                        final total = unescoProvider.allSites.length;
                        final visited = unescoProvider.visitedSites.length;
                        final progress = total > 0 ? visited / total : 0.0;

                        return _buildUnescoSection(
                          context,
                          visited: visited,
                          total: total,
                          progress: progress,
                          onMainTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UnescoSitesScreen())),
                          onMapTap: () => premiumGated(() {
                            Navigator.push(context, MaterialPageRoute(
                              builder: (context) => UnescoMapScreen(
                                title: 'UNESCO Map',
                                allItems: unescoProvider.allSites,
                                visitedItems: unescoProvider.visitedSites,
                                onToggleVisited: unescoProvider.toggleVisitedStatus,
                              ),
                            ));
                          }),
                          // UNESCO stats are fully premium: skip the screen and go
                          // straight to the paywall for non-subscribers.
                          onStatsTap: () {
                            if (!SubscriptionService.instance.isPremium) {
                              SubscriptionSheet.show(context, triggerContext: 'unesco_stats');
                              return;
                            }
                            premiumGated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const UnescoStatsScreen())));
                          },
                        );
                      },
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    child: _buildLandmarksSection(context, gated: gated, premiumGated: premiumGated),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 50),
                    child: _buildActivitiesSection(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnescoSection(
      BuildContext context, {
        required int visited,
        required int total,
        required double progress,
        required VoidCallback onMainTap,
        required VoidCallback onMapTap,
        required VoidCallback onStatsTap,
      }) {
    const orange = Color(0xFFF2740F);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // The main entry: solid orange, with every number in one place.
            Ink(
              color: orange,
              child: InkWell(
                onTap: () {
                  NewTags.open('unesco');
                  onMainTap();
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 12, 20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.account_balance_rounded, size: 28, color: orange),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                tr('UNESCO sites'),
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const NewTag('unesco'),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right_rounded, size: 28, color: Colors.white),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$visited',
                              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                            Text(
                              ' / $total',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white.withOpacity(0.85)),
                            ),
                            const Spacer(),
                            Text(
                              '${(progress * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: Colors.white.withOpacity(0.35),
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _buildUnescoRow(icon: Icons.map_rounded, label: 'Map', onTap: onMapTap),
            const Divider(height: 1, thickness: 1, indent: 58, color: Color(0xFFEEEEEE)),
            _buildUnescoRow(icon: Icons.bar_chart_rounded, label: 'Stats', onTap: onStatsTap),
          ],
        ),
      ),
    );
  }

  Widget _buildUnescoRow({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0E3),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFFE8650A)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tr(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 22, color: Color(0xFFC4C4C8)),
          ],
        ),
      ),
    );
  }

  /// Opens the list of landmarks added in the latest update.
  Widget _buildNewLandmarksButton(VoidCallback onTap) {
    const teal = Color(0xFF0B8583);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: const Color(0xFFDDF6F5),
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tr('New landmarks'),
                        maxLines: 1,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: teal),
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: teal),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: -9,
          right: -16,
          child: ValueListenableBuilder<bool>(
            valueListenable: NewLandmarks.showNew,
            builder: (_, show, _) => show ? const IgnorePointer(child: NewTag('new_landmarks')) : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  /// The most important entry of the Landmarks section.
  Widget _buildTopPicksHero({required VoidCallback onTap}) {
    return _buildPosterCard(
      onTap: () {
        NewTags.open('top_picks');
        onTap();
      },
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 172, width: double.infinity, child: ExploreArtView(ExploreArt.topPicks)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tr('Top Picks'),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF172247),
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                ),
                const NewTag('top_picks'),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, size: 30, color: Color(0xFF172247)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// White tappable card with a soft shadow; the ripple paints above the art.
  Widget _buildPosterCard({required Widget child, required VoidCallback onTap, double radius = 18}) {
    final shape = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.09), blurRadius: 14, offset: const Offset(0, 5)),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            child,
            Positioned.fill(
              child: Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLandmarksSection(
      BuildContext context, {
        required void Function(VoidCallback) gated,
        required void Function(VoidCallback) premiumGated,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                tr('Landmarks'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _buildNewLandmarksButton(
              () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const NewLandmarksScreen()))),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildTopPicksHero(
          onTap: () => premiumGated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopPicksMenuScreen()))),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildCategoryPoster(
                title: 'Cultural',
                art: ExploreArt.cultural,
                onTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const LandmarksMenuScreen()))),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildCategoryPoster(
                title: 'Natural',
                art: ExploreArt.natural,
                onTap: () => gated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const NaturalMenuScreen()))),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildToolButton(
                title: 'Stats',
                icon: Icons.bar_chart_rounded,
                onTap: () => premiumGated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const LandmarkStatsScreen()))),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildToolButton(
                title: 'Logs',
                icon: Icons.history_edu_rounded,
                onTap: () => premiumGated(() => Navigator.push(context, MaterialPageRoute(builder: (_) => const LandmarkVisitLogScreen()))),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCategoryPoster({
    required String title,
    required ExploreArt art,
    required VoidCallback onTap,
  }) {
    return _buildPosterCard(
      onTap: onTap,
      child: SizedBox(
        height: 196,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(child: ExploreArtView(art)),
            Positioned(
              left: 14,
              right: 14,
              top: 12,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  tr(title),
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolButton({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return _buildPosterCard(
      onTap: onTap,
      radius: 14,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: const Color(0xFFEDF0F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF34406B)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr(title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF111827)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivitiesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
         Text(
          tr('Activities'),
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
          ),
        ),
        const SizedBox(height: 14),
        _buildPosterCard(
          radius: 22,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivitiesMenuScreen())),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 172, width: double.infinity, child: ExploreArtView(ExploreArt.activities)),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              tr('Browse Activities'),
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF2A1540),
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tr('Paintings, Foods, Amusement Parks & More'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right_rounded, size: 30, color: Color(0xFF2A1540)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
