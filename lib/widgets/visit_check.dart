import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:provider/provider.dart';

/// A round check box that marks a landmark as visited without opening it.
class VisitCheck extends StatelessWidget {
  const VisitCheck({
    super.key,
    required this.name,
    required this.visited,
    required this.onOpen,
    this.size = 22,
    this.padding = const EdgeInsets.all(6),
    this.color = const Color(0xFF12A594),
    this.ring = Colors.white54,
  });

  /// The landmark's name in the data, not the text on screen.
  final String name;
  final bool visited;

  /// Opens the landmark's sheet; used when it is already checked.
  final VoidCallback onOpen;
  final double size;
  final EdgeInsets padding;
  final Color color, ring;

  Future<void> _tap(BuildContext context) async {
    if (visited) {
      // A visit is only removed from the landmark's own sheet.
      onOpen();
      return;
    }
    await context.read<LandmarksProvider>().addVisitDate(name);
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    // A shared picture keeps the ticks but not the empty boxes to tap.
    if (!visited && TopPickCapture.of(context)) {
      return SizedBox(
        width: size + padding.horizontal,
        height: size + padding.vertical,
      );
    }
    return Semantics(
      button: true,
      checked: visited,
      label: '${tr('Visited')} · ${tr(name)}',
      child: GestureDetector(
        key: ValueKey('visit-$name'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(context),
        child: Padding(
          padding: padding,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: visited ? color : Colors.transparent,
              border: Border.all(
                  color: visited ? Colors.white : ring,
                  width: size > 16 ? 1.6 : 1),
            ),
            child: visited
                ? Icon(Icons.check_rounded,
                    size: size * .7, color: Colors.white)
                : null,
          ),
        ),
      ),
    );
  }
}
