import 'package:flutter/material.dart';

/// A menu screen's design button, so a popup can lead people to it. The screen
/// puts [key] on the button and sets [open] to what the button does.
class DesignCoach {
  DesignCoach._();

  static final countries = DesignTarget('countries_design');
  static final flights = DesignTarget('flights_design');
}

class DesignTarget {
  DesignTarget(String label) : key = GlobalKey(debugLabel: label);

  final GlobalKey key;

  /// Completes when the design picker closes.
  Future<void> Function()? open;
}
