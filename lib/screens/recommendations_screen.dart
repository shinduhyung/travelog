import 'package:jidoapp/services/discover_copy.dart';
import 'package:jidoapp/widgets/discover_scaffold.dart';
// lib/screens/recommendations_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:country_flags/country_flags.dart';
import 'package:intl/intl.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:collection/collection.dart';

// Models
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';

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
import 'package:jidoapp/widgets/landmark_info_card.dart';
import 'package:jidoapp/screens/country_detail_screen.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';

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

  void _showCityDetailSheet(
    BuildContext context,
    String cityName,
    String countryCode,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Consumer<CityProvider>(
        builder: (context, provider, child) {
          final cityVisitDetail =
              provider.getCityVisitDetail(cityName) ??
              CityVisitDetail(
                name: cityName,
                arrivalDate: '',
                departureDate: '',
                duration: '',
              );
          final countryProvider = context.read<CountryProvider>();
          final countryModel = countryProvider.allCountries.firstWhereOrNull(
            (c) => c.isoA2 == countryCode,
          );
          final cityModel = provider.allCities.firstWhereOrNull(
            (c) => c.name == cityName && c.countryIsoA2 == countryCode,
          );
          final themeColor = countryModel?.themeColor ?? _kYellow;
          const headerTextColor = Colors.white;

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: FractionallySizedBox(
              heightFactor: 0.9,
              child: Column(
                children: [
                  CityTourButton(city: cityName, countryCode: countryCode),
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  themeColor,
                                  themeColor.withOpacity(0.9),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withOpacity(0.3),
                                  Colors.black.withOpacity(0.8),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: Text(
                                      tr('Close'),
                                      style: TextStyle(
                                        color: headerTextColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  if (countryModel != null)
                                    Container(
                                      width: 40,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: headerTextColor.withOpacity(
                                            0.3,
                                          ),
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: CountryFlag.fromCountryCode(
                                          countryModel.isoA2,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      cityName,
                                      style: const TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w900,
                                        color: headerTextColor,
                                      ),
                                    ),
                                  ),
                                  if (cityVisitDetail
                                      .visitDateRanges
                                      .isNotEmpty)
                                    const Icon(
                                      Icons.verified,
                                      color: headerTextColor,
                                      size: 28,
                                    ),
                                ],
                              ),
                              Text(
                                tr(countryModel?.name ?? countryCode),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  color: headerTextColor.withOpacity(0.8),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tr('My Rating'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  RatingBar.builder(
                                    initialRating: cityVisitDetail.rating,
                                    allowHalfRating: true,
                                    itemCount: 5,
                                    itemSize: 24,
                                    itemBuilder: (context, _) => const Icon(
                                      Icons.star,
                                      color: Colors.amber,
                                    ),
                                    onRatingUpdate: (rating) =>
                                        provider.updateCityVisitDetail(
                                          cityName,
                                          cityVisitDetail.copyWith(
                                            rating: rating,
                                          ),
                                        ),
                                  ),
                                ],
                              ),
                              IconButton(
                                icon: Icon(
                                  cityVisitDetail.isWishlisted
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: cityVisitDetail.isWishlisted
                                      ? Colors.red
                                      : Colors.grey,
                                  size: 30,
                                ),
                                onPressed: () => provider.updateCityVisitDetail(
                                  cityName,
                                  cityVisitDetail.copyWith(
                                    isWishlisted: !cityVisitDetail.isWishlisted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 40),
                          if (cityModel != null) ...[
                            _buildCityStatRow(
                              'Population',
                              NumberFormat(
                                '#,###',
                              ).format(cityModel.population),
                              Icons.people_outline,
                              themeColor,
                            ),
                            const Divider(height: 40),
                          ],
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  tr('Visits'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                icon: const Icon(Icons.add),
                                label: Text(tr('Add')),
                                onPressed: () {
                                  final updated = cityVisitDetail.copyWith(
                                    visitDateRanges: [
                                      ...cityVisitDetail.visitDateRanges,
                                      DateRange(),
                                    ],
                                  );
                                  provider.updateCityVisitDetail(
                                    cityName,
                                    updated,
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (cityVisitDetail.visitDateRanges.isNotEmpty)
                            ...cityVisitDetail.visitDateRanges
                                .asMap()
                                .entries
                                .map(
                                  (entry) => _RecommendationCityVisitCard(
                                    key: ValueKey(
                                      '${cityName}_visit_${entry.key}',
                                    ),
                                    range: entry.value,
                                    onSave: (updated) =>
                                        provider.updateCityDateRange(
                                          cityName,
                                          entry.key,
                                          updated,
                                        ),
                                    onDelete: () =>
                                        provider.removeCityDateRange(
                                          cityName,
                                          entry.key,
                                        ),
                                  ),
                                )
                          else
                            Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 20),
                                child: Text(tr('No visits recorded.')),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCityStatRow(
    String label,
    String value,
    IconData icon,
    Color themeColor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: themeColor),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              tr(label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, color: Colors.black87),
            ),
          ),
          const Spacer(),
          Text(
            tr(value),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  // ── Landmark Modal ─────────────────────────────────────────────────────────

  void _showLandmarkDetailsModal(
    BuildContext context,
    Landmark landmark,
    Color fallbackThemeColor,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => Consumer<LandmarksProvider>(
        builder: (context, provider, child) {
          final freshLandmark =
              provider.allLandmarks.firstWhereOrNull(
                (l) => l.name == landmark.name,
              ) ??
              landmark;
          final isVisited = provider.visitedLandmarks.contains(
            freshLandmark.name,
          );
          final isWishlisted = provider.wishlistedLandmarks.contains(
            freshLandmark.name,
          );
          final countryNames = provider.getCountryNames(
            freshLandmark.countriesIsoA3,
          );
          final countryProvider = context.read<CountryProvider>();

          Color? themeColor;
          if (freshLandmark.countriesIsoA3.isNotEmpty) {
            final c = countryProvider.allCountries.firstWhereOrNull(
              (c) => c.isoA3 == freshLandmark.countriesIsoA3.first,
            );
            themeColor = c?.themeColor;
          }
          final finalColor = themeColor ?? fallbackThemeColor;
          const headerTextColor = Colors.white;

          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: FractionallySizedBox(
              heightFactor: 0.85,
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  finalColor,
                                  finalColor.withOpacity(0.9),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withOpacity(0.3),
                                  Colors.black.withOpacity(0.8),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(sheetContext),
                                    child: Text(
                                      tr('Cancel'),
                                      style: TextStyle(
                                        color: headerTextColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  ElevatedButton(
                                    onPressed: () =>
                                        Navigator.pop(sheetContext),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: headerTextColor,
                                    ),
                                    child: Text(
                                      tr('Done'),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: finalColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      freshLandmark.name,
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 26,
                                            color: headerTextColor,
                                          ),
                                    ),
                                  ),
                                  if (isVisited)
                                    const Icon(
                                      Icons.check_circle,
                                      color: headerTextColor,
                                      size: 24,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on,
                                    size: 14,
                                    color: headerTextColor.withOpacity(0.8),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      tr(countryNames),
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: headerTextColor.withOpacity(
                                              0.8,
                                            ),
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Row(
                                children: [
                                  Flexible(child: Text(tr('Wishlist:'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                  IconButton(
                                    icon: Icon(
                                      isWishlisted
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      color: isWishlisted
                                          ? Colors.red
                                          : Colors.grey,
                                    ),
                                    onPressed: () =>
                                        provider.toggleWishlistStatus(
                                          freshLandmark.name,
                                        ),
                                  ),
                                ],
                              ),
                              ),
                              RatingBar.builder(
                                initialRating: freshLandmark.rating ?? 0.0,
                                allowHalfRating: true,
                                itemSize: 28,
                                itemBuilder: (context, _) =>
                                    const Icon(Icons.star, color: Colors.amber),
                                onRatingUpdate: (rating) =>
                                    provider.updateLandmarkRating(
                                      freshLandmark.name,
                                      rating,
                                    ),
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  tr(
                                    'History (${freshLandmark.visitDates.length} entries)',
                                  ),
                                  style: Theme.of(
                                    sheetContext,
                                  ).textTheme.titleSmall,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.add),
                                label: Text(tr('Add Visit')),
                                onPressed: () =>
                                    provider.addVisitDate(freshLandmark.name),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (freshLandmark.visitDates.isNotEmpty)
                            ...freshLandmark.visitDates.asMap().entries.map(
                              (entry) => _LandmarkVisitEditorCard(
                                key: ValueKey(
                                  '${freshLandmark.name}_${entry.key}',
                                ),
                                landmarkName: freshLandmark.name,
                                visitDate: entry.value,
                                index: entry.key,
                                onDelete: () => provider.removeVisitDate(
                                  freshLandmark.name,
                                  entry.key,
                                ),
                              ),
                            )
                          else
                            Center(child: Text(tr('No visits recorded.'))),
                          const Divider(height: 24),
                          LandmarkInfoCard(
                            overview: freshLandmark.overview,
                            historySignificance:
                                freshLandmark.history_significance,
                            highlights: freshLandmark.highlights,
                            themeColor: finalColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─── Landmark Visit Editor Card ───────────────────────────────────────────────

class _LandmarkVisitEditorCard extends StatefulWidget {
  final String landmarkName;
  final VisitDate visitDate;
  final int index;
  final VoidCallback onDelete;

  const _LandmarkVisitEditorCard({
    super.key,
    required this.landmarkName,
    required this.visitDate,
    required this.index,
    required this.onDelete,
  });

  @override
  State<_LandmarkVisitEditorCard> createState() =>
      _LandmarkVisitEditorCardState();
}

class _LandmarkVisitEditorCardState extends State<_LandmarkVisitEditorCard> {
  late final TextEditingController _titleController;
  late final TextEditingController _memoController;
  late List<String> _currentPhotos;
  int? _year, _month, _day;
  late String _displayTitle, _displayMemo;
  bool _isEditing = false;
  final ExpansionTileController _expansionTileController =
      ExpansionTileController();

  @override
  void initState() {
    super.initState();
    _displayTitle = widget.visitDate.title;
    _displayMemo = widget.visitDate.memo ?? '';
    _titleController = TextEditingController(text: _displayTitle);
    _memoController = TextEditingController(text: _displayMemo);
    _currentPhotos = List.from(widget.visitDate.photos);
    _year = widget.visitDate.year;
    _month = widget.visitDate.month;
    _day = widget.visitDate.day;
    if (_displayTitle.isEmpty && _displayMemo.isEmpty && _currentPhotos.isEmpty)
      _isEditing = true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  void _saveChanges() {
    context.read<LandmarksProvider>().updateLandmarkVisit(
      widget.landmarkName,
      widget.index,
      title: _titleController.text,
      memo: _memoController.text,
      year: _year ?? -9999,
      month: _month ?? -9999,
      day: _day ?? -9999,
      photos: _currentPhotos,
    );
    setState(() {
      _displayTitle = _titleController.text;
      _displayMemo = _memoController.text;
      _isEditing = false;
    });
  }

  void _cancelEditing() {
    setState(() {
      _titleController.text = _displayTitle;
      _memoController.text = _displayMemo;
      _year = widget.visitDate.year;
      _month = widget.visitDate.month;
      _day = widget.visitDate.day;
      _currentPhotos = List.from(widget.visitDate.photos);
      _isEditing = false;
    });
  }

  Future<void> _selectDate(BuildContext context) async {
    final p = await showAppDatePicker(
      context: context,
      initialDate: DateTime(
        _year ?? DateTime.now().year,
        _month ?? 1,
        _day ?? 1,
      ),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (p != null && mounted)
      setState(() {
        _year = p.year;
        _month = p.month;
        _day = p.day;
      });
  }

  void _pickImage(ImageSource source) async {
    final f = await ImagePicker().pickImage(source: source);
    if (f != null && mounted) setState(() => _currentPhotos.add(f.path));
  }

  Widget _buildPhotoPreview(String path, int i) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        width: 60,
        height: 60,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(File(path), fit: BoxFit.cover),
        ),
      ),
      if (_isEditing)
        Positioned(
          top: -6,
          right: 6,
          child: GestureDetector(
            onTap: () => setState(() => _currentPhotos.removeAt(i)),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.cancel, color: Colors.red, size: 22),
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final tc = const Color(0xFFD946EF); // Landmark 테마색 적용 (핑크-보라)
    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        controller: _expansionTileController,
        initiallyExpanded: _isEditing,
        title: Text(
          tr(_displayTitle.isNotEmpty ? _displayTitle : 'Visit Record'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
        subtitle: Text(
          tr('Date: $_year-$_month-$_day'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Colors.grey[600], fontSize: 13),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.red, size: 22),
          onPressed: () => showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(tr('Delete Visit Record')),
              content: Text(
                tr('Are you sure you want to delete this visit record?'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(tr('Cancel')),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    widget.onDelete();
                  },
                  child: Text(
                    tr('Delete'),
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
          ),
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isEditing) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          tr('Visit Date: $_year-$_month-$_day'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.edit_calendar, size: 18),
                        label: Text(tr('Edit Date')),
                        onPressed: () => _selectDate(context),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      labelText: tr('Title'),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _memoController,
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(
                      labelText: tr('Memo'),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ] else if (_displayMemo.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      tr(_displayMemo),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[800],
                        height: 1.4,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (_currentPhotos.isNotEmpty || _isEditing)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      child: Row(
                        children: [
                          if (_isEditing)
                            Container(
                              margin: const EdgeInsets.only(right: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.add_photo_alternate,
                                  color: Colors.grey,
                                ),
                                onPressed: () =>
                                    _pickImage(ImageSource.gallery),
                              ),
                            ),
                          ..._currentPhotos
                              .asMap()
                              .entries
                              .map((e) => _buildPhotoPreview(e.value, e.key))
                              .toList(),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_isEditing) ...[
                      TextButton(
                        onPressed: _cancelEditing,
                        child: Text(
                          tr('Cancel'),
                          style: TextStyle(
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _saveChanges,
                        icon: const Icon(Icons.save, size: 18),
                        label: Text(tr('Save')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: tc,
                          foregroundColor: Colors.white,
                          elevation: 0,
                        ),
                      ),
                    ] else
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _isEditing = true),
                        icon: const Icon(Icons.edit, size: 16),
                        label: Text(tr('Edit Record')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: tc,
                          side: BorderSide(color: tc.withOpacity(0.5)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── City Visit Card ───────────────────────────────────────────────────────────

class _RecommendationCityVisitCard extends StatelessWidget {
  final DateRange range;
  final Function(DateRange) onSave;
  final VoidCallback onDelete;

  const _RecommendationCityVisitCard({
    super.key,
    required this.range,
    required this.onSave,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final dateFormat = DateFormat('yyyy-MM-dd');
    String displayDate = 'Select Dates';
    if (range.arrival != null || range.departure != null) {
      final arrival = range.arrival != null
          ? dateFormat.format(range.arrival!)
          : '...';
      final departure = range.departure != null
          ? dateFormat.format(range.departure!)
          : '...';
      displayDate = '$arrival – $departure';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: const Icon(
          Icons.calendar_month,
          color: Colors.amber,
        ), // City 테마색 적용
        title: Text(
          tr(displayDate),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        subtitle: range.userDefinedDuration != null
            ? Text(tr('${range.userDefinedDuration} days'))
            : null,
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
          onPressed: onDelete,
        ),
        onTap: () async {
          final picked = await showAppDateRangePicker(
            context: context,
            initialDateRange: (range.arrival != null && range.departure != null)
                ? DateTimeRange(start: range.arrival!, end: range.departure!)
                : null,
            firstDate: DateTime(1950),
            lastDate: DateTime.now(),
          );
          if (picked != null) {
            onSave(
              range.copyWith(
                arrival: picked.start,
                departure: picked.end,
                userDefinedDuration:
                    picked.end.difference(picked.start).inDays + 1,
              ),
            );
          }
        },
      ),
    );
  }
}
