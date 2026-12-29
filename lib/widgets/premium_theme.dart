import 'package:flutter/material.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/new_year_theme.dart';
import 'package:jidoapp/services/subscription_service.dart';

/// Shared color palette for the three premium tiers, kept in sync with
/// subscription_sheet.dart's paywall: Monthly = green, Yearly = mint/teal
/// (brand color), Lifetime = purple→violet→pink.
class PremiumTheme {
  PremiumTheme._();

  static const List<Color> monthly = [Color(0xFF34D399), Color(0xFF10B981)];
  static const List<Color> yearly = [Color(0xFF3DDAD7), Color(0xFF00A39F)];
  static const List<Color> lifetime = [
    Color(0xFF6D28D9),
    Color(0xFFA855F7),
    Color(0xFFEC4899),
  ];

  /// Colors for [kind]. Falls back to [yearly] for [PremiumPlanKind.none]
  /// so call sites don't need a null-check just to pick a default tone.
  static List<Color> colorsFor(PremiumPlanKind kind) {
    switch (kind) {
      case PremiumPlanKind.monthly:
        return monthly;
      case PremiumPlanKind.yearly:
        return yearly;
      case PremiumPlanKind.lifetime:
        return lifetime;
      case PremiumPlanKind.none:
        return yearly;
    }
  }

  /// Rudolph in the plan's colours while the Christmas theme is on, otherwise
  /// null (use the normal icon).
  static String? christmasAvatar(PremiumPlanKind kind) {
    if (kind == PremiumPlanKind.none) return null;
    if (NewYearTheme.active) return 'assets/newyear/owl_${kind.name}.png';
    return ChristmasCampaign.themeActive ? 'assets/christmas/rudolph_${kind.name}.png' : null;
  }

  /// Only Lifetime gets the vivid-fill treatment.
  static bool isVivid(PremiumPlanKind kind) => kind == PremiumPlanKind.lifetime;
}

/// Wraps [child] in a static gradient border of constant [borderWidth].
///
/// Works for circular avatars too: pass a square [child]/size and set
/// [borderRadius] to half the side length.
class PremiumGradientBorder extends StatelessWidget {
  final Widget child;
  final List<Color> colors;
  final double borderWidth;
  final double borderRadius;

  const PremiumGradientBorder({
    super.key,
    required this.child,
    required this.colors,
    this.borderWidth = 2.5,
    this.borderRadius = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: EdgeInsets.all(borderWidth),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - borderWidth),
        child: child,
      ),
    );
  }
}
