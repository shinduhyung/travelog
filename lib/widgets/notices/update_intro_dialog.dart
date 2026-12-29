import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/new_year_theme.dart';
import 'package:jidoapp/widgets/christmas/christmas_header.dart';

const _ink = Color(0xFF172247);

const _rainbow = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [
    Color(0xFFEC4899),
    Color(0xFFF97316),
    Color(0xFFF59E0B),
    Color(0xFF22C55E),
    Color(0xFF0EA5E9),
    Color(0xFF8B5CF6),
  ],
);

/// Opens the update tour: the Christmas update and what is in it, drawn with
/// the app's own art. Pops true to see each change, false for no thanks. It
/// can't be dismissed otherwise.
class UpdateIntroDialog extends StatelessWidget {
  const UpdateIntroDialog({super.key});

  static Widget _cover(String asset) => Image.asset(asset, fit: BoxFit.cover);

  /// The rainbow star of the Top Landmarks list, over one of its pictures.
  static Widget _landmarks() => ColoredBox(
    color: const Color(0xFFFDF2F8),
    child: Center(
      child: ShaderMask(
        shaderCallback: _rainbow.createShader,
        child: const Icon(Icons.star_rounded, color: Colors.white, size: 40),
      ),
    ),
  );

  static Widget _flights() => _cover('assets/notices/update_jet.png');

  static Widget _cities() => ColoredBox(
    color: const Color(0xFFFBF3E2),
    child: Stack(
      children: [
        for (final (name, angle, at) in const [
          ('london', -0.2, Alignment.topLeft),
          ('kyoto', 0.15, Alignment.bottomRight),
        ])
          Align(
            alignment: at,
            child: Transform.rotate(
              angle: angle,
              child: Image.asset('assets/city_stamps/$name.png', width: 36),
            ),
          ),
      ],
    ),
  );

  Widget _card(Widget art, String title, Color color) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 5),
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 4)),
      ],
    ),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(width: 46, height: 46, child: art),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink),
              ),
              const SizedBox(height: 7),
              Container(
                height: 5,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          tr('NEW'),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: color),
        ),
        const SizedBox(width: 8),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    // Someone may update after the season: same tour, without the Christmas look.
    final christmas = ChristmasCampaign.themeActive;
    final newYear = NewYearTheme.active;
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: const Color(0xFFF8F9FA),
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 108,
                  width: double.infinity,
                  child: newYear
                      ? const Stack(
                          fit: StackFit.expand,
                          children: [
                            Image(image: AssetImage(NewYearTheme.header), fit: BoxFit.cover),
                            Center(child: Image(image: AssetImage(NewYearTheme.plane), height: 76)),
                          ],
                        )
                      : christmas
                      ? const Stack(
                          fit: StackFit.expand,
                          children: [
                            ChristmasHeaderBackground(),
                            Center(
                              child: Image(
                                image: AssetImage('assets/christmas/plane_santa.png'),
                                height: 82,
                              ),
                            ),
                          ],
                        )
                      : const DecoratedBox(
                          decoration: BoxDecoration(gradient: _rainbow),
                          child: Icon(Icons.flight_takeoff_rounded, color: Colors.white, size: 56),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      newYear
                          ? tr('Happy New Year!')
                          : christmas
                          ? tr('Christmas Update')
                          : 'Travelog',
                      maxLines: 1,
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _ink),
                    ),
                  ),
                ),
                _card(_landmarks(), tr('Top Landmarks'), const Color(0xFFEC4899)),
                _card(_cover('assets/explore_art/top_night_views.webp'), tr('Top Picks'), const Color(0xFF7B4DFF)),
                _card(_cover('assets/map_themes/thumb_globe.webp'), tr('World Maps'), const Color(0xFF12A5A2)),
                _card(_flights(), tr('Flights'), const Color(0xFF2575FC)),
                _card(_cover('assets/explore_art/top_wonders.webp'), tr('UNESCO'), const Color(0xFFF2740F)),
                _card(_cities(), tr('Cities'), const Color(0xFFC4572E)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 5, 22, 2),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: FilledButton.styleFrom(
                            backgroundColor: newYear
                                ? NewYearTheme.teal
                                : christmas
                                ? ChristmasColors.red
                                : _ink,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          child: Text(
                            tr("See what's new"),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFF8A91A1)),
                        child: Text(tr('Not interested')),
                      ),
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
}
