import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_style.dart';

/// The flags of a trip and its dates in one line. With many countries, "+6"
/// opens all flags in place of the dates, and an arrow closes them again.
class TripFlagLine extends StatefulWidget {
  const TripFlagLine({super.key, required this.flags, required this.dates, this.max = 5});

  final List<String> flags;
  final String dates;
  final int max;

  @override
  State<TripFlagLine> createState() => _TripFlagLineState();
}

class _TripFlagLineState extends State<TripFlagLine> {
  static const _size = 24.0;
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final rest = widget.flags.length - widget.max;
    final open = _open && rest > 0;
    final child = open ? _all() : _line(rest);
    // AnimatedSize cannot take a duration of zero.
    if (MediaQuery.disableAnimationsOf(context)) return child;
    const time = Duration(milliseconds: 240);
    return AnimatedSize(
      duration: time,
      curve: Curves.easeOutCubic,
      alignment: AlignmentDirectional.topStart,
      child: AnimatedSwitcher(
        duration: time,
        // Only the new one takes room, so the height follows it at once.
        layoutBuilder: (now, before) => Stack(
          alignment: AlignmentDirectional.topStart,
          children: [
            for (final b in before) Positioned(left: 0, right: 0, top: 0, child: b),
            ?now,
          ],
        ),
        child: child,
      ),
    );
  }

  Widget _line(int rest) => Row(
    key: const ValueKey('line'),
    children: [
      if (widget.flags.isNotEmpty) ...[
        TripFlags(widget.flags.take(widget.max).toList(), size: _size, max: widget.max),
        SizedBox(width: rest > 0 ? 4 : 10),
      ],
      if (rest > 0) ...[
        _button(
          tr('Show all countries'),
          Text('+${tripNumber(rest)}', style: TripText.meta.copyWith(color: tripInk, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 6),
      ],
      Expanded(child: Text(widget.dates, style: TripText.meta.copyWith(fontSize: 15))),
    ],
  );

  Widget _all() => SizedBox(
    key: const ValueKey('all'),
    width: double.infinity,
    child: Wrap(
      spacing: 6,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final f in widget.flags) TripFlag(f, size: 28),
        _button(tr('Show less'), const Icon(Icons.keyboard_arrow_up_rounded, size: 20, color: tripInk)),
      ],
    ),
  );

  Widget _button(String label, Widget child) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: tripPaper,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _open = !_open),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 42, minHeight: 34),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(widthFactor: 1, heightFactor: 1, child: child),
          ),
        ),
      ),
    ),
  );
}
