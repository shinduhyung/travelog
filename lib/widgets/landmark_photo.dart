import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// [urls]를 차례로 시도하고, 모두 실패하면 [fallback]을 보여 준다.
class LandmarkPhoto extends StatelessWidget {
  const LandmarkPhoto({
    super.key,
    required this.urls,
    required this.placeholder,
    required this.fallback,
    this.width,
    this.height,
  });

  final List<String> urls;
  final Widget placeholder;
  final Widget fallback;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => _try(0);

  Widget _try(int i) {
    if (i >= urls.length) return fallback;
    return CachedNetworkImage(
      key: ValueKey(urls[i]),
      imageUrl: urls[i],
      width: width,
      height: height,
      fit: BoxFit.cover,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => _try(i + 1),
    );
  }
}
