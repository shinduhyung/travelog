import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_flat_looks.dart';
import 'package:jidoapp/trips/trip_globe_looks.dart';
import 'package:jidoapp/trips/trip_look.dart';
import 'package:jidoapp/trips/trip_style.dart';

/// The top of My Trip Logs in the look the traveller chose.
class TripLookHeader extends StatelessWidget {
  const TripLookHeader({super.key, required this.data, required this.onSearch});

  final TripLookData data;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: TripLook.chosen,
    builder: (context, chosen, _) {
      // Without trips there is nothing to lay out but the globe.
      final look = data.trips.isEmpty && !chosen.isGlobe ? TripLook.lights : chosen;
      final color = look.isGlobe ? TripGlobeLook.ink(look) : TripFlatLook.ink(look);
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: color.computeLuminance() > .5 ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Stack(
            children: [
              look.isGlobe
                  ? TripGlobeLook(key: ValueKey(look), look: look, data: data)
                  : TripFlatLook(key: ValueKey(look), look: look, data: data),
              Positioned(
                top: 0, left: 0, right: 0,
                child: TripLookBar(
                  color: color,
                  title: look.isGlobe ? look == TripLook.continents || look == TripLook.orbit : TripFlatLook.titled(look),
                  onSearch: onSearch,
                  onLook: () => showTripLooks(context),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Pictures of every look; a tap changes the screen behind at once.
Future<void> showTripLooks(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  barrierColor: const Color(0x14000000),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (context) => const TripLookSheet(),
);

class TripLookSheet extends StatelessWidget {
  const TripLookSheet({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TripHandle(),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(tr('Choose a style'), style: TripText.section)),
          _row('Globes', [for (final l in TripLook.values) if (l.isGlobe) l]),
          _row('Other styles', [for (final l in TripLook.values) if (!l.isGlobe) l]),
          const SizedBox(height: 14),
        ],
      ),
    ),
  );

  Widget _row(String title, List<TripLook> looks) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
        child: Text(tr(title), style: TripText.meta),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 17),
        child: ListenableBuilder(
          listenable: Listenable.merge([TripLook.chosen, TripLook.random]),
          builder: (_, _) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (looks.first.isGlobe) _tile(tr('Random'), TripLook.random.value, TripLook.chooseRandom, const _Mix()),
              for (final l in looks)
                _tile(tr(l.label), !TripLook.random.value && l == TripLook.chosen.value, () => TripLook.choose(l), _picture(l)),
            ],
          ),
        ),
      ),
    ],
  );

  static Widget _picture(TripLook l) => Image.asset('assets/trips/looks/${l.name}.webp', fit: BoxFit.cover, alignment: Alignment.topCenter,
      errorBuilder: (_, _, _) => const ColoredBox(color: tripPaper));

  Widget _tile(String label, bool on, VoidCallback choose, Widget picture) => Semantics(
                  button: true,
                  selected: on,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: choose,
                    child: SizedBox(
                      width: 96,
                      child: Column(
                        children: [
                          Container(
                            width: 88,
                            height: 128,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(17),
                              border: Border.all(color: on ? tripInk : Colors.transparent, width: 2.5),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: DecoratedBox(
                                position: DecorationPosition.foreground,
                                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: tripLine)),
                                child: picture,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                              style: TripText.label.copyWith(
                                  color: tripInk, fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                );
}

/// Strips of four globes, for one that is never the same.
class _Mix extends StatelessWidget {
  const _Mix();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, l) in const [TripLook.lights, TripLook.raised, TripLook.antique, TripLook.stickers].indexed)
            Expanded(
              child: ClipRect(
                child: OverflowBox(
                  maxWidth: 82, minWidth: 82,
                  alignment: Alignment(-1 + i * 2 / 3, 0),
                  child: SizedBox(height: 122, child: TripLookSheet._picture(l)),
                ),
              ),
            ),
        ],
      ),
      const Center(
        child: DecoratedBox(
          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: Padding(padding: EdgeInsets.all(8), child: Icon(Icons.shuffle_rounded, size: 20, color: tripInk)),
        ),
      ),
    ],
  );
}
