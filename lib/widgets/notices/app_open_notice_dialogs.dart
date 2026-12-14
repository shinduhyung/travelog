import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/services/app_open_notices.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/christmas/christmas_header.dart';
import 'package:provider/provider.dart';

const _ink = Color(0xFF16213E);

/// Shared frame: picture on top, text, then action (left) and Close (right).
/// Pops true for the action, false for Close, null when dismissed.
class _NoticeFrame extends StatelessWidget {
  const _NoticeFrame({
    required this.header,
    required this.title,
    required this.body,
    required this.action,
    required this.color,
  });

  final Widget header;
  final String title;
  final Widget body;
  final String action;
  final Color color;

  Widget _label(String text) => Text(
    text,
    maxLines: 2,
    textAlign: TextAlign.center,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 14);
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 150, width: double.infinity, child: header),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                child: Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    body,
                    const SizedBox(height: 22),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 3,
                            child: FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: FilledButton.styleFrom(
                                backgroundColor: color,
                                foregroundColor: Colors.white,
                                padding: padding,
                                shape: shape,
                              ),
                              child: _label(action),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              style: TextButton.styleFrom(
                                backgroundColor: const Color(0xFFF0F2F5),
                                foregroundColor: const Color(0xFF4A5264),
                                padding: padding,
                                shape: shape,
                              ),
                              child: _label(tr('Close')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _bodyStyle = TextStyle(
  fontSize: 14,
  height: 1.5,
  color: Color(0xFF5B6478),
);

class NewLandmarksDialog extends StatelessWidget {
  const NewLandmarksDialog({super.key, required this.names});
  final Set<String> names;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final added = context.watch<LandmarksProvider>().allLandmarks.where(
      (l) => names.contains(l.name),
    );
    final perCountry = <String, int>{};
    for (final landmark in added) {
      for (final iso in landmark.countriesIsoA3) {
        perCountry[iso] = (perCountry[iso] ?? 0) + 1;
      }
    }
    final countries = NewLandmarks.byIso(
      context.watch<CountryProvider>().allCountries,
    );
    final flags = perCountry.entries
        .sorted((a, b) => b.value.compareTo(a.value))
        .map((e) => countries[e.key]?.isoA2)
        .nonNulls
        .take(5)
        .toList();
    return _NoticeFrame(
      color: const Color(0xFF12A5A2),
      header: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3DDAD7), Color(0xFF12A5A2)],
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                for (final (i, iso) in flags.indexed)
                  Align(
                    widthFactor: 0.82,
                    child: Container(
                      // The middle flag stands a little larger.
                      width: i == flags.length ~/ 2 ? 80 : 62,
                      height: i == flags.length ~/ 2 ? 80 : 62,
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Color(0x33000000), blurRadius: 10),
                        ],
                      ),
                      child: ClipOval(child: CountryFlag.fromCountryCode(iso)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      title: tr('${names.length} new landmarks added'),
      body: Text(
        tr('Find new places in ${perCountry.length} countries and territories, and mark the ones you have visited.'),
        textAlign: TextAlign.center,
        style: _bodyStyle,
      ),
      action: tr('View list'),
    );
  }
}

class ChristmasSaleDialog extends StatelessWidget {
  const ChristmasSaleDialog({super.key, required this.offer});
  final ChristmasOffer offer;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SubscriptionService.instance,
    builder: (context, _) {
      if (SubscriptionService.instance.christmasOffer != null) {
        return _content(context);
      }
      // Lifetime turned up (a restore, another account): close right away.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
          Navigator.of(context).pop(false);
        }
      });
      return const SizedBox.shrink();
    },
  );

  Widget _content(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _NoticeFrame(
      color: ChristmasColors.red,
      header: const Stack(
        fit: StackFit.expand,
        children: [
          ChristmasHeaderBackground(),
          Center(
            child: Image(
              image: AssetImage('assets/christmas/plane_santa.png'),
              height: 92,
            ),
          ),
        ],
      ),
      title: tr('Lifetime Premium, ${offer.percentOff}% off'),
      body: Column(
        children: [
          Text(
            tr('Pay once, yours forever'),
            textAlign: TextAlign.center,
            style: _bodyStyle,
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Text(
                offer.regular.price,
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF8A91A1),
                  decoration: TextDecoration.lineThrough,
                ),
              ),
              Text(
                offer.sale.price,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: ChristmasColors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(tr('Until Dec 31'), style: _bodyStyle),
        ],
      ),
      action: tr('Upgrade now'),
    );
  }
}
