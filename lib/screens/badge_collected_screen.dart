import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/badge_model.dart';
import 'package:jidoapp/screens/badge_detail_screen.dart';
import 'package:jidoapp/screens/badge_share.dart';
import 'package:jidoapp/services/badge_alerts.dart';
import 'package:jidoapp/widgets/firebase_badge_image.dart';

class BadgeCollectedScreen extends StatefulWidget {
  final Achievement achievement;

  /// 아직 확인하지 않은 뱃지 수(현재 뱃지 포함). 2개 이상이면 "모두 닫기"를 보여준다.
  final int pendingCount;

  const BadgeCollectedScreen({
    Key? key,
    required this.achievement,
    this.pendingCount = 1,
  }) : super(key: key);

  @override
  State<BadgeCollectedScreen> createState() => _BadgeCollectedScreenState();
}

class _BadgeCollectedScreenState extends State<BadgeCollectedScreen> {
  bool _isSharing = false;

  Future<void> _handleShare(Color categoryColor) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      await BadgeShare.share(
        context: context,
        achievement: widget.achievement,
        progress: 1.0,
        progressDetailText: 'Completed',
      );
    } catch (e) {
      debugPrint('Badge share error: $e');
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    // 뱃지 카테고리별 색상
    Color categoryColor;
    switch (widget.achievement.category) {
      case AchievementCategory.Country:
        categoryColor = Colors.teal;
        break;
      case AchievementCategory.City:
        categoryColor = Colors.orange;
        break;
      case AchievementCategory.Flight:
        categoryColor = Colors.blue;
        break;
      case AchievementCategory.Landmarks:
        categoryColor = Colors.purple;
        break;
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 0,
      backgroundColor: Colors.transparent,
      child: Stack(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.only(left: 20, top: 40, right: 20, bottom: 20),
            margin: const EdgeInsets.only(top: 20),
            decoration: BoxDecoration(
              shape: BoxShape.rectangle,
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(color: Colors.black26, offset: Offset(0, 10), blurRadius: 10),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // 상단 문구 (수정됨: 더 세련된 스타일 적용)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                    tr("NEW BADGE UNLOCKED!"),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 20, // 크기 키움
                      fontWeight: FontWeight.w900, // 두께를 더 굵게
                      color: categoryColor, // 카테고리 색상 적용하여 통일감 부여
                      letterSpacing: 1.5, // 자간을 넓혀 고급스러운 느낌
                      shadows: const [
                        Shadow(
                          color: Colors.black12,
                          offset: Offset(1, 1),
                          blurRadius: 2,
                        ),
                      ],
                    ),
                  ),
                  ),
                  const SizedBox(height: 20),
                  // 뱃지 이미지
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey[200],
                      border: Border.all(color: categoryColor, width: 3),
                    ),
                    child: ClipOval(
                      child: FirebaseBadgeImage(
                        imagePath: widget.achievement.imagePath,
                        fit: BoxFit.cover,
                        width: 100,
                        height: 100,
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  // 이름 및 설명
                  Text(
                    tr(widget.achievement.name),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tr(widget.achievement.description),
                    style: const TextStyle(fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 22),
                  // 버튼
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => BadgeDetailScreen(achievement: widget.achievement),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: categoryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child:  Text(
                        tr("View Details"),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Share My Badge 버튼
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isSharing ? null : () => _handleShare(categoryColor),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: categoryColor),
                        foregroundColor: categoryColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: _isSharing
                          ? SizedBox(
                        width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: categoryColor),
                      )
                          : const Icon(Icons.share_rounded, size: 18),
                      label:  Text(
                        tr("Share My Badge"),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  if (widget.pendingCount > 1) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop('all'),
                        child: Text(
                          tr("Close All ({0})").replaceAll('{0}', '${widget.pendingCount}'),
                          style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // 뱃지 알림 켜기/끄기 (X 왼쪽)
          const Positioned(
            right: 46,
            top: 30,
            child: BadgeAlertBell(),
          ),
          // 닫기(X) 아이콘
          Positioned(
            right: 10,
            top: 30,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: const Icon(Icons.close, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}