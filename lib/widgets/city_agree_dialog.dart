import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/utils/city_changes.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

const _orange = Color(0xFFF08A24);
const _ink = Color(0xFF16213E);
const _muted = Color(0xFF6B7385);
const _red = Color(0xFFD6402B);

/// The go-ahead for combining places: the traveller's own bigger city with the
/// places that drop into it, the new count, and what may be lost.
class CityAgreeDialog extends StatelessWidget {
  const CityAgreeDialog({super.key, required this.changes, required this.now, required this.isoOf});

  final CityChanges changes;

  /// Cities visited, counted the new way.
  final int now;
  final String? Function(String key) isoOf;

  Widget _picture(BuildContext context) {
    final MapEntry(:key, value: moves) = changes.merged.entries
        .map((e) => MapEntry(e.key, [for (final m in e.value) if (m.separate == null) m]))
        .firstWhere((e) => e.value.isNotEmpty);
    final iso = isoOf(key);
    final names = [for (final m in moves) plainCityName(m.from)];
    final shown = names.length > 3 ? names.take(2) : names;
    final chips = [...shown, if (names.length > shown.length) '+${names.length - shown.length}'];
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      // A short phone keeps the warning in view above the buttons.
      height: MediaQuery.sizeOf(context).height < 760 ? 168 : 216,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ArtImage([?TripArt.painting(key, iso: iso)], flag: iso),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66101830), Color(0x33101830), Color(0xE6101830)],
                stops: [0, 0.4, 1],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
            // The old names settle down towards the city once.
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : 0, end: 1),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (_, t, child) => Column(
                children: [
                  Expanded(
                    child: Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, -14 * (1 - t)),
                        // Names on two or three rows shrink to the space left.
                        child: LayoutBuilder(
                          builder: (_, box) => FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.topCenter,
                            child: SizedBox(width: box.maxWidth, child: child),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(color: _orange, shape: BoxShape.circle),
                    child: const Icon(Icons.arrow_downward_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      cityLabel(key),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 30,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final name in chips)
                    Container(
                      constraints: const BoxConstraints(maxWidth: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _ink),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _count() {
    Widget side(String label, int n, Color color) => Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _muted)),
        Text('$n', style: TextStyle(fontSize: 42, height: 1.15, fontWeight: FontWeight.w900, color: color)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            side(tr('Cities before'), changes.before, const Color(0xFFA3AABA)),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 11),
              child: Icon(Icons.arrow_forward_rounded, size: 26, color: Color(0xFFC3C9D4)),
            ),
            side(tr('Cities now'), now, _orange),
          ],
        ),
      ),
    );
  }

  Widget _warning() => Container(
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFFFFEEEA), borderRadius: BorderRadius.circular(16)),
    child: Row(
      children: [
        const Icon(Icons.warning_rounded, size: 30, color: _red),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Some notes or photos may be deleted'),
                style: const TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w800, color: _red),
              ),
              const SizedBox(height: 3),
              Text(
                tr('This can happen when places are combined into a bigger city.'),
                style: const TextStyle(fontSize: 13, height: 1.35, color: Color(0xFF6B4A44)),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buttons(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    Text label(String text) => Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: _orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
              shape: shape,
            ),
            child: label(tr('Agree')),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFF0F2F5),
              foregroundColor: const Color(0xFF4A5264),
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
              shape: shape,
            ),
            child: label(tr('Review changes')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The picture has a fixed height, so its labels only grow a little.
                    MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: Builder(builder: _picture)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Column(
                        children: [
                          Text(
                            tr('Apply the new city list?'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w900, color: _ink),
                          ),
                          if (now != changes.before) _count(),
                          _warning(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Both answers stay in view, however long the text is.
            _buttons(context),
          ],
        ),
      ),
    );
  }
}
