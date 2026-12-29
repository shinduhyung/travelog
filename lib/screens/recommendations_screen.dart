import 'package:jidoapp/services/discover_copy.dart';
import 'package:jidoapp/widgets/discover_scaffold.dart';
// lib/screens/recommendations_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:country_flags/country_flags.dart';
import 'package:collection/collection.dart';

// Models
import 'package:jidoapp/models/landmarks_model.dart';

// Providers
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/personality_provider.dart';

// Services & Screens
import 'package:jidoapp/services/discover_recommender.dart';
import 'package:jidoapp/services/discover_user_profile.dart';
import 'package:jidoapp/widgets/city_tour_navigation.dart';
import 'package:jidoapp/services/discover_recommendation_runtime.dart';
import 'package:jidoapp/screens/country_detail_screen.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/city_detail_modal.dart';
import 'package:jidoapp/models/city_model.dart';

class RecommendationMatch {
  final String name;
  final String countryCode;
  final double score;
  final double? latitude, longitude;
  final double popularityBonus;

  RecommendationMatch({
    required this.name,
    required this.countryCode,
    required this.score,
    this.latitude,
    this.longitude,
    this.popularityBonus = 0,
  });
}

class RecommendationsScreen extends StatefulWidget {
  const RecommendationsScreen({super.key});

  @override
  State<RecommendationsScreen> createState() => _RecommendationsScreenState();
}

class _RecommendationsScreenState extends State<RecommendationsScreen> {
  List<RecommendationMatch> _landmarkMatches = [];
  List<RecommendationMatch> _countryMatches = [];
  List<RecommendationMatch> _cityMatches = [];
  bool _isDataLoaded = false;

  static const Color _kBlue = Color(0xFF2563EB); // AI Picks 헤더용
  static const Color _kBg = Color(0xFFF8FAFC);
  static const Color _kMint = Color(0xFF00BFA5); // Countries 섹션 (민트)
  static const Color _kYellow = Colors.amber; // Cities 섹션 (노랑)
  static const Color _kLandmark = Color(0xFFD946EF); // Landmarks 섹션 (핑크-보라)

  final Map<String, DiscoverResult> _results = {};
  Listenable? _sources;
  bool _refreshQueued = false;
  int _generation = 0;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sources != null) return;
    _sources = Listenable.merge([
      context.read<PersonalityProvider>(),
      context.read<CountryProvider>(),
      context.read<CityProvider>(),
      context.read<LandmarksProvider>(),
    ])..addListener(_scheduleRefresh);
    _scheduleRefresh();
  }

  @override
  void dispose() {
    _sources?.removeListener(_scheduleRefresh);
    super.dispose();
  }

  void _scheduleRefresh() {
    if (_refreshQueued || !mounted) return;
    _refreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshQueued = false;
      if (mounted) _calculateRecommendations();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _calculateRecommendations() async {
    final generation = ++_generation;
    final countries = context.read<CountryProvider>();
    final cities = context.read<CityProvider>();
    final landmarks = context.read<LandmarksProvider>();
    final personality = context.read<PersonalityProvider>();
    if (countries.isLoading || cities.isLoading || landmarks.isLoading) {
      if (_isDataLoaded) setState(() => _isDataLoaded = false);
      return;
    }
    try {
      final model = await DiscoverRecommendationRuntime.load();
      if (!mounted || generation != _generation) return;
      final profile = DiscoverUserProfile.capture(
        model,
        countries,
        cities,
        landmarks,
      );
      final next = {
        for (final kind in ['country', 'city', 'landmark'])
          kind: profile.recommend(model, kind, personality.responses),
      };
      List<RecommendationMatch> cards(String kind) => next[kind]!.matches
          .map(
            (m) => RecommendationMatch(
              name: m.place.name,
              countryCode: m.place.country,
              score: m.rankScore,
              latitude: (m.place.data['latitude'] as num?)?.toDouble(),
              longitude: (m.place.data['longitude'] as num?)?.toDouble(),
              popularityBonus: m.popularityBonus,
            ),
          )
          .toList();
      setState(() {
        _results
          ..clear()
          ..addAll(next);
        _countryMatches = cards('country');
        _cityMatches = cards('city');
        _landmarkMatches = cards('landmark');
        _error = null;
        _isDataLoaded = true;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = tr('Unable to load recommendations. Please try again.');
        _isDataLoaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    if (_error != null) {
      return DiscoverScaffold(
        appBar: AppBar(title: Text(tr('AI Recommendation'), maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!),
              TextButton(
                onPressed: _calculateRecommendations,
                child: Text(tr('Retry')),
              ),
            ],
          ),
        ),
      );
    }
    if (!_isDataLoaded) {
      return DiscoverScaffold(
        appBar: AppBar(title: Text(tr('AI Recommendation'), maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if ((_results['country']?.ratedCount ?? 0) < 5) {
      return DiscoverScaffold(
        appBar: AppBar(title: Text(tr('AI Recommendation'), maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Text(ratingPrompt('all', 0), textAlign: TextAlign.center),
            ),
          ),
        ),
      );
    }

    return DiscoverScaffold(
      appBar: AppBar(title: Text(tr('AI Recommendation'), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── 섹션들 ─────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: _buildSection(
                'Countries',
                Icons.public_rounded,
                _kMint,
                _countryMatches,
                _onCountryTap,
              ),
            ),
            SliverToBoxAdapter(
              child: _buildSection(
                'Cities',
                Icons.location_city_rounded,
                _kYellow,
                _cityMatches,
                _onCityTap,
              ),
            ),
            SliverToBoxAdapter(
              child: _buildSection(
                'Landmarks',
                Icons.explore_rounded,
                _kLandmark,
                _landmarkMatches,
                _onLandmarkTap,
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
    String title,
    IconData icon,
    Color color,
    List<RecommendationMatch> matches,
    Function(RecommendationMatch) onTap,
  ) {
    if (matches.isEmpty) {
      final kind = {
        'Countries': 'country',
        'Cities': 'city',
        'Landmarks': 'landmark',
      }[title]!;
      final result = _results[kind];
      final count = result?.ratedCount ?? 0;
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(title),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              count < 5 ? ratingPrompt(kind, count) : tr('No new matches yet.'),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 섹션 헤더
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 18,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    tr(title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF111827),
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    tr('Top ${matches.length}'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                for (var index = 0; index < matches.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildCard(matches[index], index, color, onTap),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(
    RecommendationMatch match,
    int index,
    Color color,
    Function(RecommendationMatch) onTap,
  ) {
    final leading = index == 0;
    final countries = context.read<CountryProvider>().allCountries;
    final country = countries
        .firstWhereOrNull((c) => c.isoA2 == match.countryCode)
        ?.name;
    final ink = color == _kYellow
        ? const Color(0xFF9A6700)
        : color == _kMint
        ? const Color(0xFF007F73)
        : const Color(0xFF9333B8);
    return InkWell(
      onTap: () => onTap(match),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: leading ? 22 : 18),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: Row(
          children: [
            if (match.countryCode.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  width: leading ? 48 : 36,
                  height: leading ? 34 : 26,
                  child: CountryFlag.fromCountryCode(match.countryCode),
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocale.instance.countryName(match.name),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: leading ? 24 : 18,
                      fontWeight: leading ? FontWeight.w800 : FontWeight.w600,
                      color: const Color(0xFF172B35),
                      height: 1.2,
                      letterSpacing: -.4,
                    ),
                  ),
                  if (country != null && country != match.name) ...[
                    const SizedBox(height: 5),
                    Text(
                      tr(country),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              (match.score * 100).toStringAsFixed(1),
              style: TextStyle(
                fontSize: leading ? 31 : 22,
                color: ink,
                fontWeight: leading ? FontWeight.w500 : FontWeight.w400,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(width: 12),
            Icon(
              Icons.north_east_rounded,
              size: 17,
              color: ink.withValues(alpha: .65),
            ),
          ],
        ),
      ),
    );
  }

  // ── Tap handlers ──────────────────────────────────────────────────────────

  void _onLandmarkTap(RecommendationMatch match) {
    final provider = context.read<LandmarksProvider>();
    final landmark = provider.allLandmarks.firstWhereOrNull(
      (l) =>
          l.name == match.name &&
          (match.latitude == null ||
              (l.latitude - match.latitude!).abs() < .01) &&
          (match.longitude == null ||
              (l.longitude - match.longitude!).abs() < .01),
    );
    if (landmark != null)
      _showLandmarkDetailsModal(context, landmark, _kLandmark);
  }

  void _onCountryTap(RecommendationMatch match) {
    final countryProvider = context.read<CountryProvider>();
    final country = countryProvider.allCountries.firstWhereOrNull(
      (c) => c.isoA2 == match.countryCode,
    );
    if (country != null)
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CountryDetailScreen(country: country),
        ),
      );
  }

  void _onCityTap(RecommendationMatch match) {
    openCityTour(
      context,
      match.name,
      countryCode: match.countryCode,
      latitude: match.latitude,
      longitude: match.longitude,
    );
  }

  // ── City Modal ─────────────────────────────────────────────────────────────

  void _showCityDetailSheet(BuildContext context, String cityName, String countryCode) {
    final city = context.read<CityProvider>().allCities.firstWhereOrNull((c) => c.name == cityName) ??
        City(name: cityName, country: '', countryIsoA2: countryCode, continent: '', population: 0, latitude: 0, longitude: 0);
    showCityDetailModal(context, city);
  }


  // ── Landmark Modal ─────────────────────────────────────────────────────────

  void _showLandmarkDetailsModal(BuildContext context, Landmark landmark, Color fallbackThemeColor) {
    showLandmarkDetailSheet(context, landmark, fallbackThemeColor);
  }
}

// ─── Landmark Visit Editor Card ───────────────────────────────────────────────



// ── City Visit Card ───────────────────────────────────────────────────────────

