import 'package:flutter/material.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';

/// Designs and lists that only subscribers may use.
class PremiumLock {
  PremiumLock._();

  @visibleForTesting
  static bool? debugSubscribed;

  static bool get subscribed =>
      debugSubscribed ?? SubscriptionService.instance.isPremium;

  static void paywall(BuildContext context, String trigger) =>
      SubscriptionSheet.show(context, triggerContext: trigger);
}

/// The small padlock drawn on a locked tile.
class LockBadge extends StatelessWidget {
  const LockBadge({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: Color(0xCC16213E),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.lock_rounded, color: Colors.white, size: size * .58),
    ),
  );
}
