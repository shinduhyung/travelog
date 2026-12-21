import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/utils/storage_name.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';

/// 카드용 사진 후보: countrydex/(손으로 고른 사진, 일부 랜드마크에만 있음)를 먼저,
/// 없으면 상세 화면과 같은 new_countrydex/ 사진.
List<String> landmarkCardImageUrls(Landmark landmark) => [
  'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/countrydex%2F${legacySnake(landmark.name)}.jpg?alt=media',
  ...landmarkImageUrlCandidates(landmark),
];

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
