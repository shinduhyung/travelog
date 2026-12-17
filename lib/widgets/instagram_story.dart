// Instagram Top 10을 스토리처럼 한 장씩 보여준다. 10위에서 1위로 내려가는 카운트다운.
// 사진이 모두 가로형이라 화면에 꽉 채우지 않고, 원본 비율 그대로 가운데에 두고
// 같은 사진을 흐리게 깔아 세로 화면의 나머지를 채운다.
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

const List<Color> kInstagramColors = [Color(0xFFF77737), Color(0xFFE1306C), Color(0xFF833AB4)];

class InstagramPlace {
  const InstagramPlace(this.name, this.image, this.iso, this.aspectRatio);

  final String name;
  final String image;
  final String iso;

  /// 원본 사진의 가로/세로 비율
  final double aspectRatio;

  /// '#StPetersBasilica'
  String get hashtag => '#${name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}';
}

class InstagramStory extends StatelessWidget {
  const InstagramStory({
    super.key,
    required this.places,
    required this.index,
    required this.visited,
    required this.onStep,
    required this.onToggleVisited,
    required this.onDetails,
    required this.onClose,
    this.imageBuilder,
  });

  /// 1위부터의 순서
  final List<InstagramPlace> places;

  /// 지금 보여주는 곳 ([places]의 위치)
  final int index;
  final Set<String> visited;

  /// +1이면 다음 장(더 높은 순위), -1이면 이전 장
  final ValueChanged<int> onStep;
  final VoidCallback onToggleVisited;
  final VoidCallback onDetails;
  final VoidCallback onClose;

  /// 테스트에서 네트워크 사진을 바꿔 끼운다
  final Widget Function(String url)? imageBuilder;

  Widget _image(String url) =>
      imageBuilder?.call(url) ??
      CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        placeholder: (_, __) => const ColoredBox(color: Color(0xFF26212C)),
        errorWidget: (_, __, ___) => const ColoredBox(
          color: Color(0xFF26212C),
          child: Center(child: Icon(Icons.camera_alt_rounded, color: Colors.white38, size: 40)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final place = places[index];
    final rank = index + 1;
    final isVisited = visited.contains(place.name);
    final visitedCount = places.where((p) => visited.contains(p.name)).length;
    // 카운트다운: 10위가 첫 장
    final page = places.length - rank;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(
          builder: (context, screen) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            // 화면 왼쪽 1/3을 누르면 이전, 나머지는 다음
            onTapUp: (d) => onStep(d.localPosition.dx < screen.maxWidth / 3 ? -1 : 1),
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v != 0) onStep(v < 0 ? 1 : -1);
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(
                  child: ClipRect(
                    child: ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.clamp),
                      child: _image(place.image),
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xB3000000), Color(0x66000000), Color(0xCC000000)],
                    ),
                  ),
                ),
                SafeArea(
                  child: Column(
                    children: [
                      _header(page, visitedCount),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: _card(place, rank, isVisited),
                        ),
                      ),
                      _actions(isVisited),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(int page, int visitedCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                for (var i = 0; i < places.length; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: i <= page ? Colors.white : Colors.white30,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: kInstagramColors,
                  ),
                ),
                child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Most Instagrammed'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      tr('Visited: {0}').replaceAll('{0}', '$visitedCount / ${places.length}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('story-close'),
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card(InstagramPlace place, int rank, bool isVisited) {
    // 가로로 눕힌 낮은 화면에서는 글씨를 줄인다
    return LayoutBuilder(
      key: ValueKey(place.name),
      builder: (context, box) {
        final compact = box.maxHeight < 330;
        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: compact ? 2 : 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    '#$rank',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 34 : 80,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -4,
                    ),
                  ),
                ),
                SizedBox(height: compact ? 2 : 10),
                // 낮은 화면에서는 사진이 비율을 지킨 채 줄어든다
                Flexible(
                  child: Center(
                    heightFactor: 1,
                    child: AspectRatio(
                      aspectRatio: place.aspectRatio,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _image(place.image),
                          if (isVisited)
                            Positioned(
                              right: 12,
                              top: 12,
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(colors: kInstagramColors),
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                                child: const Icon(Icons.check_rounded, color: Colors.white, size: 20),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, compact ? 4 : 14, 20, 0),
                  child: Text(
                    tr(place.name),
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 18 : 28,
                      height: 1.15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, compact ? 4 : 10, 20, 0),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(width: 28, height: 20, child: CountryFlag.fromCountryCode(place.iso)),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            place.hashtag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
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

  Widget _actions(bool isVisited) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              key: const ValueKey('story-visited'),
              behavior: HitTestBehavior.opaque,
              onTap: onToggleVisited,
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: isVisited ? null : Colors.white,
                  gradient: isVisited ? const LinearGradient(colors: kInstagramColors) : null,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Icon(Icons.check_rounded, size: 22, color: isVisited ? Colors.white : const Color(0xFF16A34A)),
                      const SizedBox(width: 8),
                      Text(
                        tr(isVisited ? 'Visited' : 'Mark as visited'),
                        style: TextStyle(
                          color: isVisited ? Colors.white : const Color(0xFF111827),
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            key: const ValueKey('story-details'),
            behavior: HitTestBehavior.opaque,
            onTap: onDetails,
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
              child: const Icon(Icons.info_outline_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
