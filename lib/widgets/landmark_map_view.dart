import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/landmark_map_theme.dart';

/// The same photo the detail sheet shows, or a quiet icon while there is none.
class LandmarkMapPhoto extends StatelessWidget {
  const LandmarkMapPhoto({super.key, required this.theme, required this.item});

  final LandmarkMapTheme theme;

  final Landmark item;

  @override
  Widget build(BuildContext context) {
    Widget blank(BuildContext _) => ColoredBox(
      color: theme.line,
      child: Icon(theme.icon, color: theme.muted),
    );
    return KeyedSubtree(
      key: ValueKey(item.name),
      child: LandmarkFallbackImage(
        urls: landmarkImageUrlCandidates(item),
        placeholderBuilder: blank,
        emptyBuilder: blank,
      ),
    );
  }
}

enum LandmarkListFilter { all, visited, wishlist }

class LandmarkMapHeader extends StatelessWidget {
  const LandmarkMapHeader({
    super.key,
    required this.theme,
    required this.title,
    required this.visited,
    required this.total,
    required this.onSettings,
  });

  final LandmarkMapTheme theme;

  final String title;
  final int visited, total;
  final VoidCallback onSettings;

  Widget _round(IconData icon, String tooltip, VoidCallback onPressed) =>
      Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          icon: Icon(icon, size: 20, color: theme.ink),
          onPressed: onPressed,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _round(
                Icons.chevron_left,
                MaterialLocalizations.of(context).backButtonTooltip,
                () => Navigator.maybePop(context),
              ),
              const Spacer(),
              _round(Icons.tune, tr('Settings'), onSettings),
            ],
          ),
          CustomPaint(
            painter: LandmarkSkylinePainter(theme),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 4, 118, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tr(title),
                      style: GoogleFonts.getFont(
                        theme.font,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: theme.ink,
                      ),
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$visited',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: theme.accent,
                          ),
                        ),
                        TextSpan(
                          text: ' / $total',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LandmarkMapFilterBar extends StatelessWidget {
  const LandmarkMapFilterBar({
    super.key,
    required this.theme,
    required this.controller,
    required this.filter,
    required this.onFilter,
    this.hint = 'Search...',
    this.trailing,
  });

  final LandmarkMapTheme theme;
  final String hint;

  /// Shown beside the search field.
  final Widget? trailing;

  final TextEditingController controller;
  final LandmarkListFilter filter;
  final ValueChanged<LandmarkListFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    Widget segment(LandmarkListFilter value, String label) {
      final selected = filter == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => onFilter(value),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? theme.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              tr(label),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : theme.muted,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(children: [
        Expanded(child: TextField(
          controller: controller,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: tr(hint),
            hintStyle: TextStyle(color: theme.muted, fontSize: 14),
            prefixIcon: Icon(Icons.search, color: theme.muted, size: 19),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: theme.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: theme.accent),
            ),
          ),
        )),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: theme.track,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              segment(LandmarkListFilter.all, 'All'),
              segment(LandmarkListFilter.visited, 'Visited'),
              segment(LandmarkListFilter.wishlist, 'Wishlist'),
            ],
          ),
        ),
      ],
    );
  }
}

class LandmarkMapRow extends StatelessWidget {
  const LandmarkMapRow({
    super.key,
    required this.theme,
    required this.name,
    required this.photo,
    required this.meta,
    this.metaLeading,
    this.partly = false,
    required this.visited,
    required this.wished,
    required this.onTap,
    required this.onVisited,
    required this.onWish,
  });

  final LandmarkMapTheme theme;

  final String name, meta;
  final Widget photo;
  final Widget? metaLeading;
  final bool visited, wished, partly;
  final VoidCallback onTap, onVisited, onWish;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: theme.line)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: photo,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: theme.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (metaLeading != null) ...[
                          metaLeading!,
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: tr(
                  wished ? 'Remove from wishlist' : 'Add to wishlist',
                ),
                icon: Icon(
                  wished ? Icons.favorite : Icons.favorite_border,
                  size: 20,
                  color: wished ? theme.accent : theme.faint,
                ),
                onPressed: onWish,
              ),
              Semantics(
                checked: visited,
                label: tr('Visited'),
                child: InkResponse(
                  radius: 22,
                  onTap: onVisited,
                  child: Container(
                    width: 27,
                    height: 27,
                    margin: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: visited ? theme.accent : Colors.white,
                      border: Border.all(
                        width: 2,
                        color: visited || partly ? theme.accent : theme.faint,
                      ),
                    ),
                    child: visited
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : null,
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

/// The large card for the place picked on the map or in the list.
class LandmarkMapCard extends StatelessWidget {
  const LandmarkMapCard({
    super.key,
    required this.theme,
    required this.name,
    required this.photo,
    required this.meta,
    this.metaLeading,
    this.overview = '',
    required this.visited,
    required this.wished,
    required this.maxHeight,
    required this.onClose,
    required this.onVisited,
    required this.onWish,
    required this.onDetails,
  });

  final LandmarkMapTheme theme;

  final String name, meta, overview;
  final Widget photo;
  final Widget? metaLeading;
  final bool visited, wished;
  final double maxHeight;
  final VoidCallback onClose, onVisited, onWish, onDetails;

  Widget _button(IconData icon, String label, bool filled, VoidCallback onTap) {
    final color = filled ? Colors.white : theme.ink;
    return Expanded(
      child: Material(
        color: filled ? theme.accent : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: filled ? theme.accent : theme.line),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    tr(label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // The photo stays square and leaves room for the text beneath it.
        final side = math.max(
          160.0,
          math.min(constraints.maxWidth, maxHeight - 190),
        );
        return Material(
          color: theme.paper,
          elevation: 12,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: side,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: side,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      photo,
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Material(
                          color: Colors.black45,
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).closeButtonTooltip,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.close,
                              size: 18,
                              color: Colors.white,
                            ),
                            onPressed: onClose,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: theme.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (metaLeading != null) ...[
                            metaLeading!,
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (overview.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          tr(overview),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: Color(0xFF6B5E55),
                          ),
                        ),
                      ],
                      const SizedBox(height: 11),
                      Row(
                        children: [
                          _button(
                            visited ? Icons.check : Icons.flag_outlined,
                            'Visited',
                            visited,
                            onVisited,
                          ),
                          const SizedBox(width: 7),
                          _button(
                            wished ? Icons.favorite : Icons.favorite_border,
                            'Wishlist',
                            false,
                            onWish,
                          ),
                          const SizedBox(width: 7),
                          _button(
                            Icons.menu_book_outlined,
                            'Details',
                            false,
                            onDetails,
                          ),
                        ],
                      ),
                    ],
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
