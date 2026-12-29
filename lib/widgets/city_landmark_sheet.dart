// 도시 모달에서 여는 랜드마크 창. 생김새는 도시 모달(손잡이·테마색 섹션)을 따르고,
// 할 수 있는 일은 국가 모달의 창(showLandmarkDetailSheet)과 같다.

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/landmark_visit_editor_card.dart';
import 'package:jidoapp/widgets/my_match_badge.dart';
import 'package:provider/provider.dart';

Future<void> showCityLandmarkSheet(BuildContext context, Landmark landmark, Color themeColor) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, sc) => _CityLandmarkSheet(landmark: landmark, themeColor: themeColor, controller: sc),
    ),
  );
}

class _CityLandmarkSheet extends StatelessWidget {
  const _CityLandmarkSheet({required this.landmark, required this.themeColor, required this.controller});

  final Landmark landmark;
  final Color themeColor;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<LandmarksProvider>();
    final item = provider.allLandmarks.firstWhereOrNull((l) => l.name == landmark.name) ?? landmark;
    final isVisited = provider.visitedLandmarks.contains(item.name);
    final isWishlisted = provider.wishlistedLandmarks.contains(item.name);
    bool has(String? text) => text != null && text.trim().isNotEmpty;
    final history = has(item.history) ? item.history : item.history_significance;
    final say = trTogether([item.overview, history, item.bestDishes, item.highlights].where(has));
    final noPhoto = Container(
      color: themeColor.withOpacity(0.08),
      alignment: Alignment.center,
      child: Icon(Icons.landscape_outlined, size: 48, color: themeColor.withOpacity(0.3)),
    );

    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Column(children: [
        Container(
          width: 36,
          height: 4,
          margin: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
        ),
        Expanded(
          child: ListView(
            controller: controller,
            padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              LandmarkFallbackImage(
                urls: landmarkImageUrlCandidates(item),
                aspectRatio: 1,
                placeholderBuilder: (_) => noPhoto,
                emptyBuilder: (_) => SizedBox(height: 180, child: noPhoto),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Text(item.name, style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold)),
                    ),
                    MyMatchBadge.landmark(landmark: item, padding: const EdgeInsets.only(left: 8, top: 4)),
                    IconButton(
                      tooltip: tr('Wishlist'),
                      onPressed: () => provider.toggleWishlistStatus(item.name),
                      icon: Icon(isWishlisted ? Icons.favorite : Icons.favorite_border,
                          color: isWishlisted ? Colors.red : Colors.grey.shade400),
                    ),
                  ]),
                  if (item.attributes.isNotEmpty)
                    Text(item.attributes.take(2).map(landmarkTypeLabel).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                  if (item.global_rank > 0 || (item.attribute_rank > 0 && item.attributes.isNotEmpty)) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      if (item.global_rank > 0) _chip('${tr('World')} #${item.global_rank}'),
                      if (item.attribute_rank > 0 && item.attributes.isNotEmpty)
                        _chip('${landmarkTypeLabel(item.attributes.first)} #${item.attribute_rank}'),
                    ]),
                  ],
                  const SizedBox(height: 14),

                  // 방문 · 별점
                  Row(children: [
                    Expanded(
                      child: Text(tr('Visited'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                    Switch(
                      value: isVisited,
                      activeThumbColor: Colors.white,
                      activeTrackColor: themeColor,
                      onChanged: (_) => toggleLandmarkVisited(context, provider, item),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: Text(tr('My rating'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.amber.shade200)),
                      child: RatingBar.builder(
                        initialRating: item.rating ?? 0.0,
                        minRating: 0,
                        allowHalfRating: true,
                        itemCount: 5,
                        itemSize: 28,
                        itemBuilder: (_, __) => const Icon(Icons.star, color: Colors.amber),
                        onRatingUpdate: (r) => provider.updateLandmarkRating(item.name, r),
                      ),
                    ),
                  ]),

                  // 방문 기록
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Flexible(
                      child: Text('${tr('Visit history')} (${item.visitDates.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(tr('Add date')),
                      onPressed: () => provider.addVisitDate(item.name),
                      style: OutlinedButton.styleFrom(foregroundColor: themeColor, side: BorderSide(color: themeColor)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (item.visitDates.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(tr('No visits recorded.'), style: TextStyle(color: Colors.grey.shade500)),
                    )
                  else
                    for (final (index, visit) in item.visitDates.indexed)
                      LandmarkVisitEditorCard(
                        key: ObjectKey(visit),
                        landmarkName: item.name,
                        visitDate: visit,
                        index: index,
                        onDelete: () => provider.removeVisitDate(item.name, index),
                        availableLocations: item.locations,
                      ),

                  if ((item.locations?.length ?? 0) > 1) ...[
                    const SizedBox(height: 16),
                    _secHead(
                        '${tr('Components / Locations')}  ${provider.getVisitedSubLocationCount(item.name)} / ${item.locations!.length}',
                        Icons.place_outlined),
                    for (final loc in item.locations!)
                      CheckboxListTile(
                        title: Text(loc.name, style: const TextStyle(fontSize: 14)),
                        value: provider.isSubLocationVisited(item.name, loc.name),
                        activeColor: themeColor,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (_) => provider.toggleSubLocation(item.name, loc.name),
                      ),
                  ],

                  Divider(color: Colors.grey.shade100, height: 36),
                  if (has(item.overview)) ..._section('Overview', Icons.info_outline, say(item.overview!)),
                  if (has(history))
                    ..._section('Historical Significance', Icons.account_balance_outlined, say(history!)),
                  if (has(item.bestDishes)) ..._section('Best Dishes', Icons.restaurant_outlined, say(item.bestDishes!)),
                  if (has(item.highlights)) ...[
                    _secHead(tr('Highlights'), Icons.star_outline),
                    const SizedBox(height: 8),
                    for (final line in say(item.highlights!)
                        .split('\n')
                        .map((l) => l.replaceFirst(RegExp(r'^\s*[•·\-*]\s*'), '').trim())
                        .where((l) => l.isNotEmpty))
                      _bullet(line),
                  ],
                  if (!has(item.overview) && !has(history) && !has(item.bestDishes) && !has(item.highlights))
                    Text(tr('No detailed information available.'), style: TextStyle(color: Colors.grey.shade500)),
                ]),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _chip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: themeColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: themeColor)),
      );

  /// [title]은 이미 번역한 글.
  Widget _secHead(String title, IconData icon) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: themeColor.withOpacity(0.06), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, size: 18, color: themeColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: themeColor)),
          ),
        ]),
      );

  List<Widget> _section(String title, IconData icon, String body) => [
        _secHead(tr(title), icon),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(body, style: const TextStyle(fontSize: 14, height: 1.5, color: Colors.black87)),
        ),
        const SizedBox(height: 16),
      ];

  Widget _bullet(String line) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              margin: const EdgeInsets.only(top: 7),
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: themeColor, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Expanded(child: Text(line, style: const TextStyle(fontSize: 14, height: 1.5, color: Colors.black87))),
        ]),
      );
}
