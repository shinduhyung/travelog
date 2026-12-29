// The light look of the flight screens that open from Flight Hub and the logs.

import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';

/// The same names as [Deck], for a light page.
abstract final class Day {
  static const ink = Color(0xFFF4F5F8);
  static const sheet = Colors.white;
  static const tile = Color(0xFFF0EDF9);
  static const line = Color(0xFFDFE2EA);
  static const text = Color(0xFF1C2030);
  static const muted = Color(0xFF6B7180);
  static const green = Color(0xFF14854A);
  static const amber = Color(0xFFB26200);
  static const red = Color(0xFFCF352B);
  static const blue = Color(0xFF2F74E8);
  static const violet = Color(0xFF673AB7);
}

TextStyle dayText(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = Day.text,
  double? height,
  double? spacing,
}) => deckText(size, weight: weight, color: color, height: height, spacing: spacing);

const dayMap = MapSkin(
  sea: Color(0xFFDCEAF7),
  land: Colors.white,
  border: Color(0xFFC3D2E6),
  route: Day.violet,
  dot: Day.violet,
  plane: Day.violet,
  glow: false,
);

/// [phaseLabel] in colours that read on white.
({String text, Color color}) dayPhase(FlightTiming timing, DateTime now) {
  final p = phaseLabel(timing, now);
  return (
    text: p.text,
    color: switch (p.color) {
      Deck.red => Day.red,
      Deck.amber => Day.amber,
      Deck.muted => Day.muted,
      _ => Day.green,
    },
  );
}
