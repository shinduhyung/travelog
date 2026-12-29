import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/widgets/unesco_temple_art.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/services/app_open_notices.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/new_year_theme.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/utils/city_changes.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/widgets/city_change_art.dart';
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

/// The Top Landmarks list grew from 250 to 350 places.
class TopLandmarksAddedDialog extends StatelessWidget {
  const TopLandmarksAddedDialog({super.key, required this.added, required this.total});
  final int added;
  final int total;

  static const _pictures = [
    'assets/notices/top350_vatican_museums.jpg',
    'assets/notices/top350_sensoji.jpg',
    'assets/notices/top350_maasai_mara.jpg',
  ];

  Widget _card(String asset, double angle, double width) => Transform.rotate(
    angle: angle,
    child: Container(
      width: width,
      height: width * 4 / 7,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Image.asset(asset, fit: BoxFit.cover),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _NoticeFrame(
      color: const Color(0xFFF97316),
      header: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFDBA74), Color(0xFFEC4899)],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth * 0.46).clamp(120.0, 180.0);
            return Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(offset: Offset(-w * 0.55, 6), child: _card(_pictures[1], -0.12, w * 0.9)),
                Transform.translate(offset: Offset(w * 0.55, 6), child: _card(_pictures[2], 0.12, w * 0.9)),
                _card(_pictures[0], 0, w),
              ],
            );
          },
        ),
      ),
      title: tr('$added places added to Top Landmarks'),
      body: Text(
        tr('Top Landmarks now has $total places. See the new ones and mark those you have visited.'),
        textAlign: TextAlign.center,
        style: _bodyStyle,
      ),
      action: tr('View list'),
    );
  }
}

/// Small famous towns (Hallstatt, Zermatt, ...) added to the city list.
class NewCitiesDialog extends StatelessWidget {
  const NewCitiesDialog({super.key, required this.cities});
  final List<City> cities;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final perCountry = <String, int>{};
    for (final c in cities) {
      perCountry[c.countryIsoA2] = (perCountry[c.countryIsoA2] ?? 0) + 1;
    }
    final flags = perCountry.entries
        .sorted((a, b) => b.value.compareTo(a.value))
        .map((e) => e.key)
        .take(5)
        .toList();
    return _NoticeFrame(
      color: const Color(0xFFF08A24),
      header: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFC46B), Color(0xFFF08A24)],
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
                      width: i == flags.length ~/ 2 ? 80 : 62,
                      height: i == flags.length ~/ 2 ? 80 : 62,
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 10)],
                      ),
                      child: ClipOval(child: CountryFlag.fromCountryCode(iso)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      title: tr('${cities.length} new cities added'),
      body: Text(
        tr('Famous small towns like Hallstatt and Zermatt, across ${perCountry.length} countries. Mark the ones you have visited.'),
        textAlign: TextAlign.center,
        style: _bodyStyle,
      ),
      action: tr('View list'),
    );
  }
}

/// What the new city list did to this traveller's own cities.
class CityChangesDialog extends StatelessWidget {
  const CityChangesDialog({super.key, required this.changes, required this.now, required this.isoOf});
  final CityChanges changes;

  /// Cities visited, counted the new way.
  final int now;
  final String? Function(String key) isoOf;

  Widget _line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: const Color(0xFFF08A24)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: _bodyStyle.copyWith(height: 1.35, color: _ink, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final group = changes.merged.entries.firstOrNull;
    final names = changes.names;
    String? joined;
    if (group != null) {
      final first = plainCityName(group.value.first.from), to = cityLabel(group.key);
      final others = group.value.length - 1;
      joined = others == 0
          ? tr('$first is now part of $to', entities: [first, to])
          : tr('$first and $others more are now part of $to', entities: [first, to]);
    }
    return _NoticeFrame(
      color: const Color(0xFFF08A24),
      header: CityChangeArt(changes: changes, isoOf: isoOf),
      title: tr('Your city list was updated'),
      body: Column(
        children: [
          Text(
            tr('It now follows the latest official city boundaries.'),
            textAlign: TextAlign.center,
            style: _bodyStyle,
          ),
          const SizedBox(height: 4),
          if (joined != null) _line(Icons.call_merge_rounded, joined),
          if (names.firstOrNull case (final old, final name))
            _line(Icons.edit_rounded, tr('$old is now called $name', entities: [old, name])),
          if (now != changes.before)
            _line(Icons.location_city_rounded, tr('Your city count goes from ${changes.before} to $now')),
          if (joined != null)
            _line(Icons.tune_rounded, tr('You can keep any of these places separate')),
        ],
      ),
      action: tr('See my changes'),
    );
  }
}

/// Three pictures fanned out like postcards on a gradient.
class _FanHeader extends StatelessWidget {
  const _FanHeader({required this.pictures, required this.colors});

  /// Middle, left, right.
  final List<Widget> pictures;
  final List<Color> colors;

  Widget _card(Widget picture, double angle, double width) => Transform.rotate(
    angle: angle,
    child: Container(
      width: width,
      height: width * 3 / 4,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(9), child: picture),
    ),
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth * 0.42).clamp(110.0, 160.0);
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.translate(offset: Offset(-w * 0.62, 6), child: _card(pictures[1], -0.12, w * 0.85)),
            Transform.translate(offset: Offset(w * 0.62, 6), child: _card(pictures[2], 0.12, w * 0.85)),
            _card(pictures[0], 0, w),
          ],
        );
      },
    ),
  );
}

Widget _asset(String name) => Image.asset(name, fit: BoxFit.cover);

class TopPicksUpdatedDialog extends StatelessWidget {
  const TopPicksUpdatedDialog({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _NoticeFrame(
      color: const Color(0xFF7B4DFF),
      header: _FanHeader(
        colors: const [Color(0xFFA78BFA), Color(0xFF4F62A8)],
        pictures: [
          _asset('assets/explore_art/top_night_views.webp'),
          _asset('assets/explore_art/top_alps.webp'),
          _asset('assets/explore_art/top_mosques.webp'),
        ],
      ),
      title: tr('Top Picks has a new look'),
      body: Text(
        tr('Newly designed rankings, plus new lists such as the Alps, the Greek Islands, cathedrals, mosques and night views.'),
        textAlign: TextAlign.center,
        style: _bodyStyle,
      ),
      action: tr('See Top Picks'),
    );
  }
}

class WorldMapsDialog extends StatelessWidget {
  const WorldMapsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _NoticeFrame(
      color: const Color(0xFF12A5A2),
      header: _FanHeader(
        colors: const [Color(0xFF67E8F9), Color(0xFF0E7490)],
        pictures: [
          _asset('assets/map_themes/thumb_globe.webp'),
          _asset('assets/map_themes/thumb_glass.webp'),
          _asset('assets/map_themes/thumb_ukiyoe.webp'),
        ],
      ),
      title: tr('New world maps'),
      body: Text(
        tr('See your visited countries on a 3D globe, a woodblock print, a historic map and more.'),
        textAlign: TextAlign.center,
        style: _bodyStyle,
      ),
      action: tr('Show me'),
    );
  }
}

class FlightsUpdatedDialog extends StatelessWidget {
  const FlightsUpdatedDialog({super.key});

  Widget _tile(IconData icon, List<Color> colors) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
    ),
    child: Icon(icon, color: Colors.white, size: 46),
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _NoticeFrame(
      color: const Color(0xFF5B2BC9),
      header: _FanHeader(
        colors: const [Color(0xFF8B5CF6), Color(0xFF24357A)],
        pictures: [
          _tile(Icons.public_rounded, const [Color(0xFF2575FC), Color(0xFF0B1033)]),
          _tile(Icons.airplane_ticket_rounded, const [Color(0xFFFF9A62), Color(0xFFC2416B)]),
          _tile(Icons.flight_takeoff_rounded, const [Color(0xFF34D399), Color(0xFF0E7490)]),
        ],
      ),
      title: tr('Flights has been redesigned'),
      body: Text(
        tr('Choose a new look for your Flights tab, flight log and route map.'),
        textAlign: TextAlign.center,
        style: _bodyStyle,
      ),
      action: tr('Show me'),
    );
  }
}

class UnescoUpdatedDialog extends StatelessWidget {
  const UnescoUpdatedDialog({super.key, required this.sites});
  final List<UnescoSite> sites;

  static const _famous = ['Taj Mahal', 'Petra', 'Venice and its Lagoon'];

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return _NoticeFrame(
      color: const Color(0xFFE8710A),
      header: _FanHeader(
        colors: const [Color(0xFFFFCB72), Color(0xFFB9430F)],
        pictures: [
          for (final name in _famous)
            switch (sites.firstWhereOrNull((s) => s.name == name)) {
              final site? => UnescoArt(
                site,
                fallback: const ColoredBox(color: Color(0xFFF08A1D)),
              ),
              null => const ColoredBox(color: Color(0xFFF08A1D)),
            },
        ],
      ),
      title: tr('World Heritage updated'),
      body: Text(
        tr('All ${sites.length} UNESCO sites, now with new art and detailed descriptions.'),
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
    final newYear = offer.season == SaleSeason.newYear;
    final color = newYear ? NewYearTheme.teal : ChristmasColors.red;
    return _NoticeFrame(
      color: color,
      header: Stack(
        fit: StackFit.expand,
        children: [
          if (newYear)
            const Image(
              image: AssetImage(NewYearTheme.header),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            )
          else
            const ChristmasHeaderBackground(),
          Center(
            child: Image(
              image: AssetImage(
                newYear ? NewYearTheme.plane : 'assets/christmas/plane_santa.png',
              ),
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
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(tr(offer.untilLabel), style: _bodyStyle),
        ],
      ),
      action: tr('Upgrade now'),
    );
  }
}
