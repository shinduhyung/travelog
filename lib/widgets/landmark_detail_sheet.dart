import 'package:cached_network_image/cached_network_image.dart';
import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/utils/storage_name.dart';
import 'package:jidoapp/widgets/landmark_visit_editor_card.dart';
import 'package:jidoapp/widgets/my_match_badge.dart';
import 'package:provider/provider.dart';

bool _isItemCategory(Landmark item, String category) => item.attributes.contains(category);

bool isNaturalLandmark(Landmark item) {
  return item.attributes.any((a) => [
    'Mountain', 'Waterfall', 'Falls', 'River', 'Lake', 'Sea', 'Beach', 'Island', 'Unique Landscape'
  ].contains(a));
}

String landmarkMetricText(Landmark item) {
  final fmt = NumberFormat('#,###');
  if (_isItemCategory(item, 'Mountain') || item.attributes.contains('Falls') || item.attributes.contains('Waterfall')) {
    if (item.height != null) return '${fmt.format(item.height)} m';
  } else if (_isItemCategory(item, 'River')) {
    if (item.length?.contains(RegExp(r'[0-9]')) ?? false) return '${item.length} km';
  } else if (_isItemCategory(item, 'Lake')) {
    if (item.area != null) return '${NumberFormat('#,##0.###').format(item.area)} km²';
  }
  return '';
}

String? landmarkDisplayIsoA2(Landmark site, CountryProvider countryProvider) {
  if (site.city.contains('Macao') || site.countriesIsoA3.contains('MAC')) return 'MO';
  if (site.city.contains('Hong Kong') || site.countriesIsoA3.contains('HKG')) return 'HK';
  if (site.countriesIsoA3.contains('GRL')) return 'GL';
  if (site.countriesIsoA3.contains('PYF')) return 'PF';
  if (site.countriesIsoA3.contains('PRI')) return 'PR';
  if (site.countriesIsoA3.contains('BMU')) return 'BM';
  if (site.countriesIsoA3.contains('GIB')) return 'GI';
  if (site.countriesIsoA3.contains('PCN')) return 'PN';
  if (site.countriesIsoA3.contains('ATA')) return 'AQ';

  if (site.countriesIsoA3.length == 1) {
    try {
      final c = countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == site.countriesIsoA3.first);
      return c?.isoA2;
    } catch (e) {
      return null;
    }
  }
  return null;
}

// ── Landmark Hero Image (Firebase Storage: new_countrydex/) ─────────────
// 이름 슬러그(파일명의 나머지 부분)만 뽑아내는 헬퍼.
String _nameSlug(Landmark landmark) {
  return foldedSnake(landmark.name);
}

// 시도할 후보 URL 리스트를 반환.
// 1) {iso}_{name} (기존 방식, iso 코드가 있을 때만)
// 2) m_{name} (다국적/미매칭 랜드마크 대비 fallback)
// 두 후보를 동시에 요청해서 먼저 성공하는 걸 사용한다 (아래 LandmarkFallbackImage 참고).
List<String> landmarkImageUrlCandidates(Landmark landmark) {
  final snake = _nameSlug(landmark);
  if (snake.isEmpty) return [];

  const base = 'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/new_countrydex%2F';
  const suffix = '.webp?alt=media';

  final List<String> fileNames = [];
  if (landmark.countriesIsoA3.isNotEmpty) {
    final iso = landmark.countriesIsoA3.first.toLowerCase();
    fileNames.add('${iso}_$snake');
  }
  fileNames.add('m_$snake');
  // 예전 방식(악센트 글자를 지움)으로 올라간 파일도 찾는다
  final legacy = legacySnake(landmark.name);
  if (legacy != snake) {
    if (landmark.countriesIsoA3.isNotEmpty) fileNames.add('${landmark.countriesIsoA3.first.toLowerCase()}_$legacy');
    fileNames.add('m_$legacy');
  }

  return fileNames.map((name) => '$base$name$suffix').toList();
}

/// Turning a visit off also deletes its records, so ask first when there are any.
Future<void> toggleLandmarkVisited(BuildContext context, LandmarksProvider provider, Landmark item) async {
  final hasRecords = provider.visitedLandmarks.contains(item.name) && item.visitDates.isNotEmpty;
  if (hasRecords) {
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
  provider.toggleVisitedStatus(item.name);
}

const _ink = Color(0xFF172247);
const _soft = Color(0xFF64748B);

/// The detail sheet of a single landmark, shared by every list except the
/// Global Top Attractions ranking, which keeps its own.
///
/// [leadingImageUrls] are tried before the standard photo of the place.
Future<void> showLandmarkDetailSheet(
  BuildContext context,
  Landmark landmark,
  Color fallbackThemeColor, {
  List<String> leadingImageUrls = const [],
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _LandmarkDetailSheet(
      landmark: landmark,
      fallbackThemeColor: fallbackThemeColor,
      leadingImageUrls: leadingImageUrls,
    ),
  );
}

class _LandmarkDetailSheet extends StatelessWidget {
  final Landmark landmark;
  final Color fallbackThemeColor;
  final List<String> leadingImageUrls;

  const _LandmarkDetailSheet({
    required this.landmark,
    required this.fallbackThemeColor,
    required this.leadingImageUrls,
  });

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<LandmarksProvider>();
    final countryProvider = context.read<CountryProvider>();
    final item = provider.allLandmarks.firstWhere((l) => l.name == landmark.name);

    final themeColor = (item.countriesIsoA3.length == 1
            ? countryProvider.allCountries
                .firstWhereOrNull((c) => c.isoA3 == item.countriesIsoA3.first)
                ?.themeColor
            : null) ??
        fallbackThemeColor;

    final isWishlisted = provider.wishlistedLandmarks.contains(item.name);
    // The preferred photo is drawn last, on top of the others.
    final photos = [...leadingImageUrls, ...landmarkImageUrlCandidates(item)].reversed.toList();

    return FractionallySizedBox(
      heightFactor: 0.92,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Material(
          color: const Color(0xFFF3F5F9),
          // Keeps the content clear of the system navigation buttons.
          child: SafeArea(
          top: false,
          child: Stack(
            children: [
              ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  LandmarkFallbackImage(
                    urls: photos,
                    aspectRatio: 1,
                    placeholderBuilder: (context) => const ColoredBox(
                      color: Color(0xFFE4E8EF),
                      child: Center(
                        child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
                      ),
                    ),
                    emptyBuilder: (context) => Container(
                      height: 180,
                      color: themeColor,
                      alignment: Alignment.center,
                      child: const Icon(Icons.landscape_rounded, size: 56, color: Colors.white70),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _titleCard(context, provider, countryProvider, item),
                        const SizedBox(height: 10),
                        _statusCard(context, provider, item),
                        if (item.visitDates.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          for (final (index, visit) in item.visitDates.indexed)
                            LandmarkVisitEditorCard(
                              key: ObjectKey(visit),
                              landmarkName: item.name,
                              visitDate: visit,
                              index: index,
                              onDelete: () => provider.removeVisitDate(item.name, index),
                              availableLocations: item.locations,
                            ),
                        ],
                        if ((item.locations?.length ?? 0) > 1) ...[
                          const SizedBox(height: 10),
                          _componentsCard(provider, item, themeColor),
                        ],
                        const SizedBox(height: 10),
                        _aboutCard(item),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 14,
                left: 14,
                child: _roundButton(Icons.close_rounded, _ink, tr('Close'), () => Navigator.pop(context)),
              ),
              Positioned(
                top: 14,
                right: 14,
                child: _roundButton(
                  isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  isWishlisted ? Colors.red : _ink,
                  tr('Wishlist'),
                  () => provider.toggleWishlistStatus(item.name),
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  Widget _roundButton(IconData icon, Color color, String label, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: Colors.black38,
      child: IconButton(tooltip: label, onPressed: onTap, icon: Icon(icon, color: color, size: 22)),
    );
  }

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }

  Widget _titleCard(BuildContext context, LandmarksProvider provider, CountryProvider countryProvider, Landmark item) {
    var location = tr(provider.getCountryNames(item.countriesIsoA3));
    if (!isNaturalLandmark(item) && item.city != 'Unknown' && item.city != 'Unknown City') {
      location = '$location, ${item.city}';
    }
    if (_isItemCategory(item, 'Filming Location') && item.location != null) {
      location = '$location (${tr(item.location!)})';
    }

    final flag = landmarkDisplayIsoA2(item, countryProvider);
    // China first, as on the map.
    final isoA3s = [...item.countriesIsoA3]..sort((a, b) => a == 'CHN' ? -1 : (b == 'CHN' ? 1 : 0));
    final flags = flag != null && isoA3s.length <= 1
        ? [flag]
        : [
            for (final a3 in isoA3s)
              ?countryProvider.allCountries.firstWhereOrNull((c) => c.isoA3 == a3)?.isoA2,
          ];

    var title = item.name;
    if (_isItemCategory(item, 'Cafe') && item.opened != null) title = '$title (${item.opened})';

    final facts = <String>[
      if (_isItemCategory(item, 'Football Stadium')) ...[
        if (item.team != null) tr(item.team!),
        if (item.opened != null) tr('Opened ${item.opened}'),
      ] else if (_isItemCategory(item, 'Brewery') && item.brand != null)
        tr(item.brand!)
      else if (_isItemCategory(item, 'Filming Location')) ...[
        if (item.director != null) tr('Directed by ${item.director}'),
        if (item.releaseDate != null) tr(item.releaseDate!),
      ] else if (_isItemCategory(item, 'Festival') && item.month != null)
        tr(item.month!)
      else ...[
        if (item.type != null && item.type!.isNotEmpty) tr(item.type!),
        if (_isItemCategory(item, 'Fast Food') && item.numberOfLocations != null)
          tr('${NumberFormat('#,###').format(item.numberOfLocations)} locations'),
      ],
      if (landmarkMetricText(item).isNotEmpty) tr(landmarkMetricText(item)),
      if (_isItemCategory(item, 'Painting') || _isItemCategory(item, 'Artwork')) ...[
        if (item.artist != null) tr(item.artist!),
        if (item.created != null) tr(item.created!),
        if (item.museum != null) item.museum!,
      ],
    ];

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: _ink, height: 1.15, letterSpacing: -0.4),
                ),
              ),
              MyMatchBadge.landmark(landmark: item, padding: const EdgeInsets.only(left: 10, top: 2)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final iso in flags.take(4))
                Padding(
                  padding: const EdgeInsets.only(right: 6, top: 1),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SizedBox(width: 22, height: 15, child: CountryFlag.fromCountryCode(iso)),
                  ),
                ),
              const SizedBox(width: 2),
              Expanded(
                child: Text(
                  location,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF475569), height: 1.3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (item.global_rank > 0) _chip('${tr('World')} #${item.global_rank}'),
              if (item.attribute_rank > 0 && item.attributes.isNotEmpty)
                _chip('${landmarkTypeLabel(item.attributes.first)} #${item.attribute_rank}'),
              for (final fact in facts) _chip(fact),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: const Color(0xFFEEF1F7), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _ink)),
    );
  }

  Widget _statusCard(BuildContext context, LandmarksProvider provider, Landmark item) {
    final isVisited = provider.visitedLandmarks.contains(item.name);
    const divider = Divider(height: 1, thickness: 1, color: Color(0xFFF0F2F6));
    const label = TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink);

    Widget line(Widget leading, Widget trailing) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Expanded(child: leading),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        );

    return _card(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        children: [
          line(
            Row(
              children: [
                Icon(Icons.check_rounded, size: 22, color: isVisited ? const Color(0xFF16A34A) : const Color(0xFFCBD5E1)),
                const SizedBox(width: 8),
                Flexible(child: Text(tr('Visited'), style: label)),
              ],
            ),
            Switch(
              value: isVisited,
              activeThumbColor: Colors.white,
              activeTrackColor: const Color(0xFF16A34A),
              onChanged: (_) => toggleLandmarkVisited(context, provider, item),
            ),
          ),
          divider,
          line(
            Text(tr('My rating'), style: label),
            RatingBar.builder(
              initialRating: item.rating ?? 0.0,
              minRating: 0,
              allowHalfRating: true,
              itemCount: 5,
              itemSize: 30,
              itemBuilder: (context, _) => const Icon(Icons.star_rounded, color: Color(0xFFF5A524)),
              onRatingUpdate: (rating) => provider.updateLandmarkRating(item.name, rating),
            ),
          ),
          divider,
          line(
            Text(
              item.visitDates.isEmpty ? tr('Visits') : '${tr('Visits')} (${item.visitDates.length})',
              style: label,
            ),
            TextButton.icon(
              onPressed: () => provider.addVisitDate(item.name),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(tr('Add date')),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFF2563EB)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _componentsCard(LandmarksProvider provider, Landmark item, Color themeColor) {
    final visited = provider.getVisitedSubLocationCount(item.name);
    return _card(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _heading('${tr('Components / Locations')}  $visited / ${item.locations!.length}'),
          ),
          for (final loc in item.locations!)
            CheckboxListTile(
              title: Text(loc.name, style: const TextStyle(fontSize: 14)),
              value: provider.isSubLocationVisited(item.name, loc.name),
              activeColor: themeColor,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (_) => provider.toggleSubLocation(item.name, loc.name),
            ),
        ],
      ),
    );
  }

  Widget _heading(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: _soft),
      ),
    );
  }

  Widget _aboutCard(Landmark item) {
    bool has(String? text) => text != null && text.trim().isNotEmpty;
    const body = TextStyle(fontSize: 14.5, height: 1.55, color: Color(0xFF334155));
    const dots = [Color(0xFFEC4899), Color(0xFFEAB308), Color(0xFF22C55E), Color(0xFF3B82F6), Color(0xFF8B5CF6)];
    final history = has(item.history) ? item.history : item.history_significance;
    final say = trTogether([item.overview, history, item.bestDishes, item.highlights].where(has));
    final highlights = has(item.highlights)
        ? say(item.highlights!)
            .split('\n')
            .map((line) => line.replaceFirst(RegExp(r'^\s*[•·\-*]\s*'), '').trim())
            .where((line) => line.isNotEmpty)
            .toList()
        : const <String>[];

    final sections = <Widget>[
      if (has(item.overview)) Text(say(item.overview!), style: body),
      if (has(history))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_heading(tr('History')), Text(say(history!), style: body)],
        ),
      if (has(item.bestDishes))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_heading(tr('Best Dishes')), Text(say(item.bestDishes!), style: body)],
        ),
      if (highlights.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heading(tr('Highlights')),
            for (final (index, line) in highlights.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 7, right: 10),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: dots[index % dots.length], shape: BoxShape.circle),
                    ),
                    Expanded(child: Text(line, style: body.copyWith(color: _ink))),
                  ],
                ),
              ),
          ],
        ),
    ];

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sections.isEmpty) Text(tr('No detailed information available.'), style: body),
          for (final (index, section) in sections.indexed)
            Padding(padding: EdgeInsets.only(top: index == 0 ? 0 : 18), child: section),
        ],
      ),
    );
  }
}

/// 여러 후보 URL을 동시에 요청해서, 먼저 성공하는 것을 보여주는 위젯.
/// 후보 파일들은 서로 배타적으로만 존재한다는 전제(iso와 m이 동시에 있지 않음).
class LandmarkFallbackImage extends StatefulWidget {
  final List<String> urls;
  final WidgetBuilder placeholderBuilder;
  final WidgetBuilder emptyBuilder;
  final double? aspectRatio;

  const LandmarkFallbackImage({
    required this.urls,
    required this.placeholderBuilder,
    required this.emptyBuilder,
    this.aspectRatio,
  });

  @override
  State<LandmarkFallbackImage> createState() => _LandmarkFallbackImageState();
}

class _LandmarkFallbackImageState extends State<LandmarkFallbackImage> {
  Set<String> _failed = {};

  @override
  void didUpdateWidget(covariant LandmarkFallbackImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 랜드마크(후보 리스트)가 바뀌면 실패 기록 초기화
    if (!listEquals(oldWidget.urls, widget.urls)) {
      _failed = {};
    }
  }

  void _markFailed(String url) {
    if (!_failed.contains(url)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _failed = {..._failed, url});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    if (widget.urls.isEmpty) return widget.emptyBuilder(context);

    final allFailed = widget.urls.every(_failed.contains);
    if (allFailed) {
      return widget.emptyBuilder(context);
    }

    final stack = Stack(
      fit: StackFit.expand,
      children: [
        // 모두 로딩/실패 상태일 때 보일 기본 배경 (스피너)
        widget.placeholderBuilder(context),
        // 후보들을 동시에 겹쳐서 요청 — 성공한 것만 위에 그려짐
        for (final url in widget.urls)
          if (!_failed.contains(url))
            CachedNetworkImage(
              key: ValueKey(url),
              imageUrl: url,
              fit: BoxFit.cover,
              fadeInDuration: Duration.zero,
              placeholder: (context, _) => const SizedBox.shrink(),
              errorWidget: (context, _, __) {
                _markFailed(url);
                return const SizedBox.shrink();
              },
            ),
      ],
    );
    final ratio = widget.aspectRatio;
    return ratio == null ? stack : AspectRatio(aspectRatio: ratio, child: stack);
  }
}
