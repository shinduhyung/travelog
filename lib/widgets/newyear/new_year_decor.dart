import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/services/new_year_theme.dart';

/// [child] (a card with [radius] corners) wearing a party hat on its top right
/// corner. The hat's brim sits on the arc and leans with it.
class PartyCorner extends StatelessWidget {
  const PartyCorner({super.key, required this.child, this.radius = 24});

  final Widget child;
  final double radius;

  // party_hat.png: the brim is 46/60 of the width, its middle 80/94 down.
  static const double _width = 31;
  static const double _height = _width * 94 / 60;
  static const double _brim = 80 / 94;
  static const double _lean = math.pi / 6;

  @override
  Widget build(BuildContext context) {
    final inset = radius * (1 - math.sin(_lean));
    final drop = radius * (1 - math.cos(_lean));
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned(
          right: inset - _width / 2,
          top: drop - _height * _brim,
          width: _width,
          height: _height,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: _lean,
              alignment: const Alignment(0, _brim * 2 - 1),
              child: Image.asset(NewYearTheme.hat, fit: BoxFit.contain),
            ),
          ),
        ),
      ],
    );
  }
}
