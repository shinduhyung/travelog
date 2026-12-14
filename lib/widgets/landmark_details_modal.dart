import 'package:cached_network_image/cached_network_image.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/utils/storage_name.dart';
import 'package:jidoapp/widgets/landmark_info_card.dart';
import 'package:jidoapp/widgets/landmark_visit_editor_card.dart';
import 'package:jidoapp/widgets/my_match_badge.dart';
import 'package:provider/provider.dart';

/// The landmark sheet used across the app: country header, wishlist, rating,
/// visit history and description.
Future<void> showLandmarkDetailsModal(
  BuildContext context,
  Landmark landmark, {
  required Map<String, Country> countries,
  Color fallbackColor = const Color(0xFF12A5A2),
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _LandmarkDetails(
    name: landmark.name,
    countries: countries,
    fallbackColor: fallbackColor,
  ),
);

class _LandmarkDetails extends StatelessWidget {
  const _LandmarkDetails({
    required this.name,
    required this.countries,
    required this.fallbackColor,
  });

  final String name;
  final Map<String, Country> countries;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<LandmarksProvider>();
    context.watch<CountryProvider>();
    final landmark = provider.allLandmarks.firstWhere((l) => l.name == name);
    final places = [for (final iso in landmark.countriesIsoA3) ?countries[iso]];
    final color =
        (places.length == 1 ? places.first.themeColor : null) ?? fallbackColor;
    final location = [
      for (final c in places) AppLocale.instance.countryName(c.name),
      if (landmark.city.isNotEmpty && !landmark.city.startsWith('Unknown'))
        tr(landmark.city),
    ].join(', ');
    final parts = landmark.locations ?? const [];
    final visited =
        provider.visitedLandmarks.contains(name) ||
        provider.getVisitedSubLocationCount(name) > 0;
    final text = Theme.of(context).textTheme;

    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Column(
          children: [
            _header(context, landmark, places, location, color, visited),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  32 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _image(landmark),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(tr('Wishlist:')),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                provider.toggleWishlistStatus(name),
                            icon: provider.wishlistedLandmarks.contains(name)
                                ? const Icon(Icons.favorite, color: Colors.red)
                                : const Icon(
                                    Icons.favorite_border,
                                    color: Colors.grey,
                                  ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(tr('My Rating:')),
                          const SizedBox(width: 8),
                          RatingBar.builder(
                            initialRating: landmark.rating ?? 0,
                            allowHalfRating: true,
                            itemSize: 28,
                            itemBuilder: (_, _) =>
                                const Icon(Icons.star, color: Colors.amber),
                            onRatingUpdate: (rating) =>
                                provider.updateLandmarkRating(name, rating),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (parts.length > 1) ...[
                    Text(tr('Components / Locations'), style: text.titleMedium),
                    for (final part in parts)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: color,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(part.name),
                        value: provider.isSubLocationVisited(name, part.name),
                        onChanged: (_) =>
                            provider.toggleSubLocation(name, part.name),
                      ),
                    const Divider(height: 24),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('History (${landmark.visitDates.length} entries)'),
                          style: text.titleSmall,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => provider.addVisitDate(name),
                        icon: const Icon(Icons.add),
                        label: Text(tr('Add Visit')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (landmark.visitDates.isEmpty)
                    Center(child: Text(tr('No visits recorded.'))),
                  for (final (i, visit) in landmark.visitDates.indexed)
                    LandmarkVisitEditorCard(
                      key: ValueKey('${name}_$i'),
                      landmarkName: name,
                      visitDate: visit,
                      index: i,
                      onDelete: () => provider.removeVisitDate(name, i),
                      availableLocations: landmark.locations,
                    ),
                  const Divider(height: 24),
                  LandmarkInfoCard(
                    overview: landmark.overview,
                    historySignificance: landmark.history_significance,
                    highlights: landmark.highlights,
                    themeColor: color,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Illustration from Storage; takes no space until it has loaded.
  Widget _image(Landmark landmark) {
    if (landmark.countriesIsoA3.isEmpty) return const SizedBox.shrink();
    final file =
        '${landmark.countriesIsoA3.first.toLowerCase()}_${foldedSnake(landmark.name)}';
    return CachedNetworkImage(
      imageUrl:
          'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/new_countrydex%2F$file.webp?alt=media',
      imageBuilder: (_, image) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 1,
            child: Image(image: image, fit: BoxFit.cover),
          ),
        ),
      ),
      placeholder: (_, _) => const SizedBox.shrink(),
      errorWidget: (_, _, _) => const SizedBox.shrink(),
    );
  }

  Widget _header(
    BuildContext context,
    Landmark landmark,
    List<Country> places,
    String location,
    Color color,
    bool visited,
  ) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        // Same dark overlay as the other landmark sheets.
        colors: [
          Color.alphaBlend(Colors.black.withValues(alpha: 0.3), color),
          Color.alphaBlend(Colors.black.withValues(alpha: 0.8), color),
        ],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            MyMatchBadge.landmark(landmark: landmark, onDark: true),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: color,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: Text(
                tr('Done'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          landmark.name,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            height: 1.15,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final c in places)
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  width: 33,
                  height: 23,
                  child: CountryFlag.fromCountryCode(c.isoA2),
                ),
              ),
            Text(
              location,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            if (visited)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  tr('Visited'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
