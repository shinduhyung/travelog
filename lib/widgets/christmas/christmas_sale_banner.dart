import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/new_year_theme.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/christmas/christmas_header.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
import 'package:provider/provider.dart';

/// Home banner for the seasonal Lifetime sale. Renders nothing unless
/// [SubscriptionService.christmasOffer] is non-null, which is never the case
/// for Lifetime owners.
class ChristmasSaleBanner extends StatelessWidget {
  const ChristmasSaleBanner({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Consumer<SubscriptionService>(
      builder: (context, sub, _) {
        final offer = sub.christmasOffer;
        if (offer == null) return const SizedBox.shrink();
        final newYear = offer.season == SaleSeason.newYear;
        final accent = newYear ? NewYearTheme.gold : ChristmasColors.gold;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: GestureDetector(
            onTap: () => SubscriptionSheet.show(
              context,
              triggerContext: newYear
                  ? 'newyear_home_banner'
                  : 'christmas_home_banner',
            ),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: newYear ? NewYearTheme.sale : ChristmasColors.sale,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: (newYear ? NewYearTheme.teal : ChristmasColors.red)
                        .withValues(alpha: 0.28),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                    child: Row(
                      children: [
                        Icon(
                          newYear
                              ? Icons.celebration_rounded
                              : Icons.card_giftcard_rounded,
                          color: accent,
                          size: 34,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('Lifetime Premium, ${offer.percentOff}% off'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: offer.regular.price,
                                      style: const TextStyle(
                                        decoration: TextDecoration.lineThrough,
                                        decorationColor: Colors.white70,
                                        color: Colors.white70,
                                      ),
                                    ),
                                    TextSpan(
                                      text: '  ${offer.sale.price}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    TextSpan(
                                      text: '  ·  ${tr(offer.untilLabel)}',
                                    ),
                                  ],
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
