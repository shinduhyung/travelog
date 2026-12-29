import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_style.dart';

/// A map with a sheet over it. The top of the sheet always stays in view, so
/// it can be dragged to any height from anywhere in the text; its buttons show
/// the map alone, both, or the text alone.
class TripSplit extends StatefulWidget {
  const TripSplit({super.key, required this.map, required this.bar, required this.child});

  /// [covered] is how much of the bottom the resting sheet lies over.
  final Widget Function(BuildContext context, double covered) map;

  /// The buttons on top. [alone] when no map is left under them.
  final Widget Function(BuildContext context, bool alone) bar;
  final Widget child;

  @override
  State<TripSplit> createState() => TripSplitState();
}

enum _View {
  map(Icons.map_outlined, 'Map only'),
  both(Icons.horizontal_split_rounded, 'Map and trip'),
  trip(Icons.notes_rounded, 'Trip only');

  const _View(this.icon, this.label);

  final IconData icon;
  final String label;
}

class TripSplitState extends State<TripSplit> with SingleTickerProviderStateMixin {
  static const _half = .57, _head = 62.0;

  /// Height of the sheet, as a part of the screen.
  late final _size = AnimationController(vsync: this, value: _half);

  /// Where it rests; the map follows only then, not every step of a drag.
  double _rest = _half;

  /// The last height that showed both.
  double _both = _half;
  double _height = 1, _least = .1;
  bool _pulled = false;

  @override
  void dispose() {
    _size.dispose();
    super.dispose();
  }

  _View get _view => _rest <= _least + .01 ? _View.map : _rest > .99 ? _View.trip : _View.both;

  void _moveTo(double size) {
    size = size.clamp(_least, 1.0);
    setState(() {
      _rest = size;
      if (_view == _View.both) _both = size;
    });
    MediaQuery.disableAnimationsOf(context)
        ? _size.value = size
        : _size.animateTo(size, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  void _show(_View view) => _moveTo(switch (view) { _View.map => _least, _View.both => _both, _View.trip => 1 });

  void _drag(double dy) => _size.value = (_size.value - dy / _height).clamp(_least, 1.0);

  /// Stays where it was let go; close to an end it goes all the way.
  void _drop([double velocity = 0]) {
    final at = _size.value;
    _moveTo(switch (velocity) {
      > 1100 => at > _half + .08 ? _half : _least,
      < -1100 => at < _half - .08 ? _half : 1,
      _ => at < _least + .1 ? _least : at > .88 ? 1 : at,
    });
  }

  /// Pulling the text down from its beginning lowers the sheet, too.
  bool _scrolled(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 0) return false;
    if (n is OverscrollNotification && n.overscroll < 0 && n.dragDetails != null) {
      _pulled = true;
      _drag(-n.overscroll);
    } else if (n is ScrollEndNotification && _pulled) {
      _pulled = false;
      _drop();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final inset = MediaQuery.paddingOf(context);
    return LayoutBuilder(builder: (context, box) {
      _height = math.max(box.maxHeight, 1);
      _least = math.min((_head + inset.bottom) / _height, .5);
      final view = _view;
      // Hidden behind the text the map keeps still.
      final covered = view == _View.trip ? _both : math.max(_rest, _least);
      final sheet = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(view),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: _scrolled,
              // All of it at once, so a city tapped on the map can be scrolled to.
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                padding: EdgeInsets.only(bottom: inset.bottom + 40),
                child: widget.child,
              ),
            ),
          ),
        ],
      );
      return Stack(
        children: [
          Positioned.fill(child: widget.map(context, covered * _height)),
          AnimatedBuilder(
            animation: _size,
            child: sheet,
            builder: (context, child) {
              final top = _height * (1 - math.max(_size.value, _least));
              final near = (1 - top / (inset.top + 60)).clamp(0.0, 1.0);
              return Positioned(
                left: 0,
                right: 0,
                top: top,
                bottom: 0,
                child: Material(
                  color: Colors.white,
                  elevation: 12,
                  shadowColor: Colors.black,
                  clipBehavior: Clip.antiAlias,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30 * (1 - near))),
                  // As high as it goes, its head lies between the buttons.
                  child: Padding(padding: EdgeInsets.only(top: inset.top * near), child: child),
                ),
              );
            },
          ),
          PositionedDirectional(
            top: inset.top + 8,
            start: 16,
            end: 16,
            child: widget.bar(context, view == _View.trip),
          ),
        ],
      );
    });
  }

  Widget _header(_View view) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onVerticalDragStart: (_) => _size.stop(),
    onVerticalDragUpdate: (d) => _drag(d.delta.dy),
    onVerticalDragEnd: (d) => _drop(d.primaryVelocity ?? 0),
    child: SizedBox(
      height: _head,
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 7),
            width: 38,
            height: 4.5,
            decoration: BoxDecoration(color: const Color(0xFFC3CBD6), borderRadius: BorderRadius.circular(3)),
          ),
          DecoratedBox(
            decoration: const ShapeDecoration(color: tripPaper, shape: StadiumBorder()),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final v in _View.values)
                  Semantics(
                    button: true,
                    selected: v == view,
                    child: Tooltip(
                      message: tr(v.label),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _show(v),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 56,
                          height: 38,
                          decoration: ShapeDecoration(
                            color: v == view ? tripInk : tripInk.withValues(alpha: 0),
                            shape: const StadiumBorder(),
                          ),
                          child: Icon(v.icon, size: 20, color: v == view ? Colors.white : tripMuted),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
