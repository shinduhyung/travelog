// My Trips 프로필 카드의 아이콘 도크: 프로필 / 친구 / 통계 / 데일리 퀴즈 / 게임
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/christmas_campaign.dart';

enum DockQuizState { loading, waiting, solved }

class MyTripsDock extends StatelessWidget {
  const MyTripsDock({
    super.key,
    required this.duelInvites,
    required this.quiz,
    this.quizExpert = false,
    required this.onFriends,
    required this.onStats,
    required this.onProfile,
    required this.onQuiz,
    required this.onGames,
    this.christmas,
  });

  /// 진저브레드 쿠키 모양. 지정하지 않으면 크리스마스 테마 기간에만.
  final bool? christmas;

  /// 받은 대결 신청 수. 대결은 Friends 화면에서 시작하므로 배지도 거기에 단다.
  final int duelInvites;
  final DockQuizState quiz;
  final bool quizExpert;
  final VoidCallback onFriends;
  final VoidCallback onStats;
  final VoidCallback onProfile;
  final VoidCallback onQuiz;
  final VoidCallback onGames;

  static const Color _solved = Color(0xFF10B981);
  static const List<Color> _expertGradient = [Color(0xFF7C3AED), Color(0xFFDB2777)];

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final expertWaiting = quiz == DockQuizState.waiting && quizExpert;
    final cookie = christmas ?? ChristmasCampaign.themeActive;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DockItem(
            cookie: cookie,
            icing: Colors.white,
            icon: Icons.account_circle_rounded, color: const Color(0xFF8E6AC8), label: tr('Profile'), onTap: onProfile),
        _DockItem(
          cookie: cookie,
          icing: const Color(0xFFFFE1E5),
          icon: Icons.people_alt_rounded,
          color: const Color(0xFFB0445F),
          label: tr('Friends'),
          badge: duelInvites > 0 ? '$duelInvites' : null,
          onTap: onFriends,
        ),
        _DockItem(
            cookie: cookie,
            icing: Colors.white,
            icon: Icons.bar_chart_rounded, color: const Color(0xFFC8566F), label: tr('Stats'), onTap: onStats),
        _DockItem(
          cookie: cookie,
          icing: quiz == DockQuizState.solved ? const Color(0xFFC9F7DE) : const Color(0xFFFFF3C4),
          icon: quiz == DockQuizState.solved
              ? Icons.check_circle_rounded
              : quizExpert
                  ? Icons.local_fire_department_rounded
                  : Icons.help_rounded,
          color: quiz == DockQuizState.solved
              ? _solved
              : quizExpert
                  ? _expertGradient.first
                  : const Color(0xFF6366F1),
          // 아직 안 푼 Expert 퀴즈는 원 전체를 그라디언트로 강조한다
          gradient: expertWaiting ? _expertGradient : null,
          loading: quiz == DockQuizState.loading,
          label: tr('Quiz'),
          badge: quiz == DockQuizState.waiting ? '!' : null,
          onTap: onQuiz,
        ),
        _DockItem(
            cookie: cookie,
            icing: const Color(0xFFDDF7E8),
            icon: Icons.sports_esports_rounded, color: const Color(0xFF12A594), label: tr('Games'), onTap: onGames),
      ],
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
    this.badge,
    this.gradient,
    this.loading = false,
    required this.cookie,
    required this.icing,
  });

  final bool cookie;

  /// 쿠키 위 아이콘 색
  final Color icing;

  final IconData icon;
  final Color color;
  final String label;
  final String? badge;
  final List<Color>? gradient;
  final bool loading;
  final VoidCallback onTap;

  Widget _spinner(Color color) => Center(
        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: color)),
      );

  Widget _circle() => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: gradient == null ? color.withOpacity(0.10) : null,
          gradient: gradient == null ? null : LinearGradient(colors: gradient!),
        ),
        child: loading
            ? _spinner(Colors.grey.shade400)
            : Icon(icon, size: 24, color: gradient == null ? color : Colors.white),
      );

  Widget _cookie() => CustomPaint(
        painter: const _CookiePainter(),
        child: SizedBox(
          width: 50,
          height: 50,
          child: loading ? _spinner(Colors.white) : Icon(icon, size: 23, color: icing),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          children: [
            // 좁은 화면에서는 원이 함께 줄어든다
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Badge(
                isLabelVisible: badge != null,
                label: Text(badge ?? ''),
                backgroundColor: const Color(0xFFEF4444),
                child: cookie ? _cookie() : _circle(),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF4B5563)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 흰 아이싱 점을 두른 진저브레드 쿠키.
class _CookiePainter extends CustomPainter {
  const _CookiePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c.translate(0, 2.5), r - 1, Paint()..color = const Color(0x33000000));
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFB86F36));
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF9A5826),
    );
    final dot = Paint()..color = Colors.white;
    const count = 16;
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(c + Offset.fromDirection(i * 2 * math.pi / count, r - 5), 1.4, dot);
    }
  }

  @override
  bool shouldRepaint(_CookiePainter old) => false;
}
