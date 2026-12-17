// lib/screens/badges_screen.dart

import 'package:jidoapp/services/badge_alerts.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/badge_model.dart';
import 'package:jidoapp/providers/badge_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/economy_provider.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart'; // [수정 1] 추가
import 'package:provider/provider.dart';
import 'badge_detail_screen.dart';
import 'package:jidoapp/screens/badge_share.dart';
import 'dart:math';
import 'package:jidoapp/widgets/premium_badge_shimmer.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/firebase_badge_image.dart';

class BadgesScreen extends StatefulWidget {
  const BadgesScreen({super.key});

  @override
  State<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends State<BadgesScreen> {
  bool _showUnlocked = true;
  bool _showLocked = true;
  bool _showPremiumOnly = true; // [추가] 구독 전용 뱃지만 보기 필터 (비구독자에게만 노출) — 기본값 ON
  AchievementCategory? _selectedCategory; // null이면 전체 표시

  static const double _cardWidth = 128;

  static const _levels = <(String, int)>[
    ('Rookie', 0),
    ('Explorer', 10),
    ('Nomad', 50),
    ('Adventurer', 100),
    ('Globetrotter', 200),
    ('Worldmaster', 400),
    ('Legend', 600),
  ];

  @override
  void initState() {
    super.initState();
    context.read<EconomyProvider>().loadEconomyData();
  }

  // [수정됨] 색상 매핑 업데이트
  Color _getCategoryColor(AchievementCategory category) {
    switch (category) {
      case AchievementCategory.Country:
        return const Color(0xFF3B82F6); // Blue (변경됨: 민트 -> 파랑)
      case AchievementCategory.City:
        return const Color(0xFFFBBF24); // Orange/Yellow
      case AchievementCategory.Landmarks:
        return const Color(0xFF66BB6A); // Green (변경됨: 드롭다운과 일치)
      case AchievementCategory.Flight:
        return const Color(0xFFAB47BC); // Purple (변경됨: 드롭다운과 일치)
    }
  }

  String _formatPopulation(int? value) {
    if (value == null || value == 0) return '0.00B';
    const int billion = 1000000000;
    return '${(value / billion).toStringAsFixed(2)}B';
  }

  String _formatArea(int? value) {
    if (value == null || value == 0) return '0.00M km²';
    const int million = 1000000;
    return '${(value / million).toStringAsFixed(2)}M km²';
  }

  String _formatGdp(int? value) {
    if (value == null || value == 0) return '0.00T USD';
    double val = value.toDouble();
    const double trillion = 1000000000000.0;
    return '${(val / trillion).toStringAsFixed(2)}T USD';
  }

  String _progressText(Achievement achievement, int current, int total) {
    if (achievement.targetPopulationLimit != null) {
      return '${_formatPopulation(current)} / ${_formatPopulation(total)}';
    }
    if (achievement.targetAreaLimit != null) {
      return '${_formatArea(current)} / ${_formatArea(total)}';
    }
    if (achievement.targetGdpLimit != null) {
      return '${_formatGdp(current)} / ${_formatGdp(total)}';
    }
    return '$current / $total';
  }

  // Level theme colors
  Color _getLevelColor(String level) {
    switch (level) {
      case 'Explorer':
        return const Color(0xFFFFA726); // Orange/Yellow
      case 'Nomad':
        return const Color(0xFF66BB6A); // Green
      case 'Adventurer':
        return const Color(0xFF26A69A); // Mint
      case 'Globetrotter':
        return const Color(0xFF5C6BC0); // Navy/Indigo
      case 'Worldmaster':
        return const Color(0xFFAB47BC); // Purple
      case 'Legend':
        return const Color(0xFFEC407A); // Pink
      default:
        return const Color(0xFF8B4513); // Brown (Rookie)
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final badgeProvider = context.watch<BadgeProvider>();
    final countryProvider = context.watch<CountryProvider>();
    final cityProvider = context.watch<CityProvider>();
    final economyProvider = context.watch<EconomyProvider>();
    final airlineProvider = context.watch<AirlineProvider>();
    final airportProvider = context.watch<AirportProvider>();
    final landmarksProvider = context.watch<LandmarksProvider>();
    final unescoProvider = context.watch<UnescoProvider>();

    if (economyProvider.isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final input = _ProgressInput(
      badgeProvider,
      countryProvider,
      cityProvider,
      economyProvider,
      airlineProvider,
      airportProvider,
      landmarksProvider,
      unescoProvider,
    );
    final allAchievements = badgeProvider.achievements;
    final currentPoints = allAchievements
        .where((a) => a.isUnlocked)
        .fold<int>(0, (sum, a) => sum + a.points);
    final sections = _sections(allAchievements);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _buildJourneyCard(currentPoints),
                  _buildCategoryChips(),
                  if (sections.isEmpty) _buildEmpty(),
                  for (final section in sections) _buildSection(section, input),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Top bar ---

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
      child: Row(
        children: [
          if (Navigator.canPop(context)) const BackButton() else const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr('Badges'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF14161C)),
            ),
          ),
          _buildFilterMenu(),
          const SizedBox(width: 8),
          const BadgeAlertBell(boxed: true),
        ],
      ),
    );
  }

  Widget _buildFilterMenu() {
    final isPremiumUser = SubscriptionService.instance.isPremium;
    final bool isFiltering =
        !_showUnlocked || !_showLocked || (!isPremiumUser && _showPremiumOnly);

    PopupMenuItem<String> item(String value, IconData icon, Color color, String label, bool on) {
      return CheckedPopupMenuItem<String>(
        value: value,
        checked: on,
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Flexible(child: Text(tr(label), overflow: TextOverflow.ellipsis)),
          ],
        ),
      );
    }

    return PopupMenuButton<String>(
      tooltip: tr('Filter'),
      color: Colors.white,
      onSelected: (value) => setState(() {
        if (value == 'unlocked') _showUnlocked = !_showUnlocked;
        if (value == 'locked') _showLocked = !_showLocked;
        if (value == 'premium') _showPremiumOnly = !_showPremiumOnly;
      }),
      itemBuilder: (_) => [
        item('unlocked', Icons.check_circle_rounded, const Color(0xFF14B8A6), 'Unlocked', _showUnlocked),
        item('locked', Icons.close_rounded, Colors.red[600]!, 'Locked', _showLocked),
        // 구독자한테는 아예 안 보임 — 이 기능의 존재 자체를 몰라야 하기 때문.
        if (!isPremiumUser)
          item('premium', Icons.lock_rounded, const Color(0xFFFFC107), 'Premium', _showPremiumOnly),
      ],
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: isFiltering ? const Color(0xFF14161C) : const Color(0xFFF3F4F7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.tune_rounded, size: 20, color: isFiltering ? Colors.white : Colors.grey[600]),
      ),
    );
  }

  // --- Rank journey (winding path) ---

  Widget _buildJourneyCard(int points) {
    var index = 0;
    for (var i = 0; i < _levels.length; i++) {
      if (points >= _levels[i].$2) index = i;
    }
    final level = _levels[index].$1;
    final color = _getLevelColor(level);
    final next = index + 1 < _levels.length ? _levels[index + 1] : null;
    final double step = next == null
        ? 0
        : ((points - _levels[index].$2) / (next.$2 - _levels[index].$2)).clamp(0.0, 1.0);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('My score'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white70),
                      ),
                      Text(
                        '$points',
                        style: const TextStyle(fontSize: 48, height: 1.15, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                Image.asset(ChristmasCampaign.levelImage(level), width: 112, height: 76, fit: BoxFit.contain),
              ],
            ),
          ),
          // Full width, so long rank names wrap instead of being cut off.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(level),
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                if (next != null)
                  Text(
                    tr('${next.$2 - points} pts to ${next.$1}'),
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 148,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                const top = 24.0, bottom = 96.0, edge = 40.0;
                final right = width - edge;
                // Rookie..Adventurer run left to right, the rest come back.
                Offset position(int i) => i < 4
                    ? Offset(edge + (right - edge) * i / 3, top)
                    : Offset(right - (right - edge) * (i - 4) / 2, bottom);

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _JourneyPainter(
                          points: [for (var i = 0; i < _levels.length; i++) position(i)],
                          progress: index + step,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    for (var i = 0; i < _levels.length; i++)
                      Positioned(
                        left: position(i).dx - 38,
                        top: position(i).dy - 24,
                        width: 76,
                        child: _buildLevelNode(_levels[i], points, i == index),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLevelNode((String, int) level, int points, bool isCurrent) {
    final bool reached = points >= level.$2;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showLevelDialog(context, level.$1, level.$2, points, _getLevelColor(level.$1)),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: reached ? Colors.white : Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(color: reached ? Colors.white : Colors.white38, width: 2.5),
              boxShadow: [
                if (isCurrent) const BoxShadow(color: Colors.white38, spreadRadius: 5),
              ],
            ),
            child: Opacity(
              opacity: reached ? 1 : 0.45,
              child: ColorFiltered(
                // A colour matrix, not a blend: a blend would also paint the
                // transparent pixels around the vehicle grey.
                colorFilter: reached
                    ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                    : const ColorFilter.matrix(<double>[
                        0.2126, 0.7152, 0.0722, 0, 0,
                        0.2126, 0.7152, 0.0722, 0, 0,
                        0.2126, 0.7152, 0.0722, 0, 0,
                        0, 0, 0, 1, 0,
                      ]),
                child: Image.asset(ChristmasCampaign.levelImage(level.$1), fit: BoxFit.contain),
              ),
            ),
          ),
          SizedBox(height: isCurrent ? 6 : 2),
          Text(
            tr(level.$1),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              height: 1.2,
              fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
              color: isCurrent ? Colors.white : Colors.white70,
            ),
          ),
        ],
      ),
    );
  }

  // --- Category chips ---

  Widget _buildCategoryChips() {
    const categories = <(String, AchievementCategory?)>[
      ('All', null),
      ('Country', AchievementCategory.Country),
      ('City', AchievementCategory.City),
      ('Landmarks', AchievementCategory.Landmarks),
      ('Flight', AchievementCategory.Flight),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          for (final (label, category) in categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _selectedCategory = category),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: category == _selectedCategory ? const Color(0xFF14161C) : const Color(0xFFF3F4F7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    tr(label),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: category == _selectedCategory ? Colors.white : const Color(0xFF14161C),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --- Badge rows ---

  bool _isVisible(Achievement a) {
    if (_showPremiumOnly && !SubscriptionService.instance.isPremium && !a.requiresSubscription) {
      return false;
    }
    // 조건은 다 채웠지만 프리미엄 미구독이라 isUnlocked가 false인 뱃지도
    // "달성" 쪽 필터에 같이 보여준다.
    final achieved = a.isUnlocked || a.conditionsMet;
    return achieved ? _showUnlocked : _showLocked;
  }

  List<_Section> _sections(List<Achievement> all) {
    bool isCityBest(Achievement a) => a.id.startsWith('best_of_');
    bool isSingleLandmark(Achievement a) => a.id.startsWith('landmark_') && a.id != 'landmark_rating';
    bool landmarks(Achievement a) => a.category == AchievementCategory.Landmarks;

    final groups = <(String, AchievementCategory, bool Function(Achievement))>[
      ('City Landmarks', AchievementCategory.Landmarks, (a) => landmarks(a) && isCityBest(a)),
      ('Countries', AchievementCategory.Country, (a) => a.category == AchievementCategory.Country),
      ('Cities', AchievementCategory.City, (a) => a.category == AchievementCategory.City),
      ('Flights', AchievementCategory.Flight, (a) => a.category == AchievementCategory.Flight),
      ('Landmark Collections', AchievementCategory.Landmarks,
          (a) => landmarks(a) && !isCityBest(a) && !isSingleLandmark(a)),
      ('Landmarks', AchievementCategory.Landmarks, (a) => landmarks(a) && isSingleLandmark(a)),
    ];

    final result = <_Section>[];
    for (final (title, category, test) in groups) {
      if (_selectedCategory != null && _selectedCategory != category) continue;
      final members = all.where(test).toList();
      final visible = members.where(_isVisible).toList();
      if (visible.isEmpty) continue;
      result.add(_Section(
        title,
        _getCategoryColor(category),
        members.where((a) => a.isUnlocked).length,
        members.length,
        visible,
      ));
    }
    return result;
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Icon(Icons.filter_list_off, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            tr("No badges match filters"),
            style: TextStyle(color: Colors.grey[600], fontSize: 16, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(_Section section, _ProgressInput input) {
    final textHeight = MediaQuery.textScalerOf(context).scale(44);
    return Column(
      key: ValueKey(section.title),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => _sectionPage(section.title)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(section.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF14161C)),
                      ),
                    ),
                    Text(
                      tr('${section.earned} of ${section.total}'),
                      style: TextStyle(fontSize: 12.5, color: Colors.grey[600]),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 18, color: Colors.grey[500]),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: section.total == 0 ? 0 : section.earned / section.total,
                    minHeight: 6,
                    color: section.color,
                    backgroundColor: const Color(0xFFE9EAEE),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: _cardWidth + 4 + textHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: section.badges.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => SizedBox(
              width: _cardWidth,
              child: _buildBadgeCard(section.badges[i], input),
            ),
          ),
        ),
      ],
    );
  }

  // The full grid of one row, opened from its header.
  Widget _sectionPage(String title) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(tr(title)),
      ),
      body: Builder(
        builder: (context) {
          // Watched here so the grid follows visits made from a detail screen.
          final input = _ProgressInput(
            context.watch<BadgeProvider>(),
            context.watch<CountryProvider>(),
            context.watch<CityProvider>(),
            context.watch<EconomyProvider>(),
            context.watch<AirlineProvider>(),
            context.watch<AirportProvider>(),
            context.watch<LandmarksProvider>(),
            context.watch<UnescoProvider>(),
          );
          final matching = _sections(input.badges.achievements).where((s) => s.title == title);
          if (matching.isEmpty) return _buildEmpty();
          final badges = matching.first.badges;
          final textHeight = MediaQuery.textScalerOf(context).scale(44);
          return LayoutBuilder(
            builder: (context, constraints) {
              final cell = (constraints.maxWidth - 40 - 24) / 3;
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: cell + 4 + textHeight,
                ),
                itemCount: badges.length,
                itemBuilder: (context, i) => _buildBadgeCard(badges[i], input),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildBadgeCard(Achievement achievement, _ProgressInput input) {
    final String status;
    if (achievement.isUnlocked) {
      status = tr('Earned');
    } else if (achievement.conditionsMet) {
      status = tr('Ready to claim');
    } else {
      final progress = input.of(achievement);
      final left = progress.total - progress.current;
      final plain = achievement.targetPopulationLimit == null &&
          achievement.targetAreaLimit == null &&
          achievement.targetGdpLimit == null;
      if (!plain) {
        status = _progressText(achievement, progress.current, progress.total);
      } else if (progress.total <= 1) {
        status = tr('Locked');
      } else {
        status = '${tr('$left to go')} · ${progress.current}/${progress.total}';
      }
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showBadgeDialog(achievement, input),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _buildBadgeImage(achievement),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr(achievement.name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF14161C)),
          ),
          Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  void _showLevelDialog(BuildContext context, String levelName, int points, int currentPoints, Color levelColor) {
    final isUnlocked = currentPoints >= points;
    final displayColor = isUnlocked ? levelColor : Colors.grey[400]!;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close_rounded, size: 20, color: Colors.grey[600]),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: displayColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: displayColor, width: 3),
                ),
                padding: const EdgeInsets.all(16),
                child: Image.asset(
                  ChristmasCampaign.levelImage(levelName),
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                tr(levelName),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: displayColor,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: displayColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  tr('$points Points Required'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: displayColor,
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // [수정] 뱃지 이미지 상태 처리:
  // - 정상 해금: 컬러
  // - 미완료(일반): 흑백
  // - 구독 필요한 뱃지 (비구독자, 미획득) -> 달성 여부와 무관하게 항상 가운데
  //   자물쇠 아이콘이 뜬다. 그 중에서:
  //     · 조건 미충족: 흑백 바탕 + 자물쇠
  //     · 조건 충족(달성했지만 미구독): 반짝이는(컬러↔흑백) 바탕 + 자물쇠
  //   두 경우 다 isUnlocked는 false로 남아 포인트에 안 잡히고 실제 획득도 안 됨.
  // - 구독자에게는 이 특수 처리가 전부 안 뜨고 평범한 컬러/흑백 두 상태만 보임.
  Widget _buildBadgeImage(Achievement achievement) {
    final bool isPremiumUser = SubscriptionService.instance.isPremium;

    final bool isLockedPremium = achievement.requiresSubscription &&
        !achievement.isUnlocked &&
        !isPremiumUser;

    if (isLockedPremium) {
      final Widget base = achievement.conditionsMet
          ? PremiumBadgeShimmer(
        child: FirebaseBadgeImage(
          imagePath: achievement.imagePath,
          fit: BoxFit.cover,
        ),
      )
          : ColorFiltered(
        colorFilter: const ColorFilter.mode(Colors.grey, BlendMode.saturation),
        child: FirebaseBadgeImage(
          imagePath: achievement.imagePath,
          fit: BoxFit.cover,
        ),
      );

      return Stack(
        fit: StackFit.expand,
        children: [
          base,
          Positioned(
            right: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.55),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_rounded, color: Colors.white, size: 14),
            ),
          ),
        ],
      );
    }

    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        achievement.isUnlocked ? Colors.transparent : Colors.grey,
        achievement.isUnlocked ? BlendMode.dst : BlendMode.saturation,
      ),
      child: FirebaseBadgeImage(
        imagePath: achievement.imagePath,
        fit: BoxFit.cover,
      ),
    );
  }

  void _showBadgeDialog(Achievement achievement, _ProgressInput input) {
    final progress = input.of(achievement);
    final int current = progress.current;
    final int total = progress.total;
    final double progressVal = total > 0 ? (current / total).clamp(0.0, 1.0) : 0.0;
    final categoryColor = _getCategoryColor(achievement.category);
    final bool isPremiumPendingClaim = achievement.requiresSubscription &&
        !achievement.isUnlocked &&
        achievement.conditionsMet;

    final progressString = _progressText(achievement, current, total);

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Container(
            padding: const EdgeInsets.all(24.0),
            child: Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 5)),
                        ],
                      ),
                      child: ClipRect(
                        child: _buildBadgeImage(achievement),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            tr(achievement.name),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: categoryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tr('+ ${achievement.points}'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: categoryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      tr(achievement.description),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[700], fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 24),
                    Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(child: Text(tr('Progress'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey[600]))),
                            Text(tr(progressString), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progressVal,
                            backgroundColor: Colors.grey[200],
                            color: categoryColor,
                            minHeight: 8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          if (isPremiumPendingClaim) {
                            SubscriptionSheet.show(context, triggerContext: 'badge_moment_claim');
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => BadgeDetailScreen(achievement: achievement)),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isPremiumPendingClaim ? const Color(0xFFFFC107) : categoryColor,
                          foregroundColor: isPremiumPendingClaim ? Colors.black87 : Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tr(isPremiumPendingClaim ? 'Subscribe to Claim' : 'View Checklist'),
                            maxLines: 1,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.close_rounded, size: 20, color: Colors.grey[600]),
                    ),
                  ),
                ),

                // 우측 상단 공유 버튼
                Positioned(
                  right: 0,
                  top: 0,
                  child: _BadgeShareButton(
                    achievement: achievement,
                    progress: progressVal,
                    progressDetailText: progressString,
                    color: categoryColor,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Section {
  _Section(this.title, this.color, this.earned, this.total, this.badges);

  final String title;
  final Color color;
  final int earned;
  final int total;
  final List<Achievement> badges;
}

/// Everything a badge's progress is measured against, gathered once per build
/// and shared by every card.
class _ProgressInput {
  _ProgressInput(
    this.badges,
    this.countries,
    this.cities,
    this.economy,
    this.airlines,
    this.airports,
    this.landmarks,
    this.unesco,
  );

  final BadgeProvider badges;
  final CountryProvider countries;
  final CityProvider cities;
  final EconomyProvider economy;
  final AirlineProvider airlines;
  final AirportProvider airports;
  final LandmarksProvider landmarks;
  final UnescoProvider unesco;

  late final Set<String> _isos = countries.visitedCountries
      .map((name) => countries.countryNameToIsoMap[name])
      .whereType<String>()
      .toSet();
  late final Set<String> _cities = cities.visitedCities.toSet();
  late final int _flights = airlines.allFlightLogs.fold<int>(0, (sum, log) => sum + log.times);
  late final _flown = airlines.airlines.where((a) => a.totalTimes > 0).toList();
  late final Set<String> _codes = _flown.map((a) => a.code).toSet();
  late final Set<String> _names = _flown.map((a) => a.name).toSet();
  late final Set<String> _code3s = _flown.where((a) => a.code3 != null).map((a) => a.code3!).toSet();
  late final Set<String> _airports = airports.visitedAirports;

  ({int current, int total}) of(Achievement achievement) {
    final data = badges.getAchievementProgress(
      achievement,
      _isos,
      countries.allCountries,
      economy.economyData,
      visitedCities: _cities,
      allCities: cities.allCities,
      totalFlights: _flights,
      visitedAirlines: _codes,
      visitedAirlineNames: _names,
      visitedAirlineCode3s: _code3s,
      visitedAirports: _airports,
      visitedLandmarks: landmarks.visitedLandmarks,
      allLandmarks: landmarks.allLandmarks,
      unescoProvider: unesco,
    );
    var current = data['current'] ?? 0;
    final total = data['total'] ?? 1;

    if (achievement.category == AchievementCategory.Landmarks && achievement.targetCount != null) {
      final attribute = badges.getAttributeForAchievement(achievement.id);
      if (attribute != null) {
        final matching = landmarks.allLandmarks
            .where((l) => l.attributes.contains(attribute))
            .map((l) => l.name)
            .toSet();
        current = landmarks.visitedLandmarks.intersection(matching).length;
      }
    }
    return (current: min(current, total), total: total);
  }
}

/// The path through the ranks: a row to the right, a turn, a row back.
/// [progress] is the current rank's index plus the share of the way to the next.
class _JourneyPainter extends CustomPainter {
  _JourneyPainter({required this.points, required this.progress, required this.color});

  final List<Offset> points;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final turn = (points[4].dy - points[3].dy) / 2;
    final paths = <Path>[
      for (var i = 0; i < points.length - 1; i++)
        if (i == 3)
          (Path()
            ..moveTo(points[3].dx, points[3].dy)
            ..cubicTo(points[3].dx + turn * 1.1, points[3].dy, points[4].dx + turn * 1.1, points[4].dy,
                points[4].dx, points[4].dy))
        else
          (Path()
            ..moveTo(points[i].dx, points[i].dy)
            ..lineTo(points[i + 1].dx, points[i + 1].dy)),
    ];

    final paintLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;

    for (final path in paths) {
      canvas.drawPath(path, paintLine..color = const Color(0x2BFFFFFF));
    }
    paintLine.color = color;
    for (var i = 0; i < paths.length; i++) {
      final share = (progress - i).clamp(0.0, 1.0);
      if (share == 0) break;
      for (final metric in paths[i].computeMetrics()) {
        canvas.drawPath(metric.extractPath(0, metric.length * share), paintLine);
      }
    }
  }

  @override
  bool shouldRepaint(_JourneyPainter old) =>
      old.progress != progress || old.color != color || old.points.last != points.last;
}

// ─────────────────────────────────────────────
// 공유 버튼 위젯
// ─────────────────────────────────────────────

class _BadgeShareButton extends StatefulWidget {
  final Achievement achievement;
  final double progress;
  final String progressDetailText;
  final Color color;

  const _BadgeShareButton({
    required this.achievement,
    required this.progress,
    required this.progressDetailText,
    required this.color,
  });

  @override
  State<_BadgeShareButton> createState() => _BadgeShareButtonState();
}

class _BadgeShareButtonState extends State<_BadgeShareButton> {
  bool _isSharing = false;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return GestureDetector(
      onTap: _isSharing
          ? null
          : () async {
        setState(() => _isSharing = true);
        await BadgeShare.share(
          context: context,
          achievement: widget.achievement,
          progress: widget.progress,
          progressDetailText: widget.progressDetailText,
        );
        if (mounted) {
          setState(() => _isSharing = false);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: widget.color.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: _isSharing
            ? SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: widget.color,
          ),
        )
            : Icon(
          Icons.ios_share_rounded,
          color: widget.color,
          size: 20,
        ),
      ),
    );
  }
}