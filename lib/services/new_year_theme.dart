import 'package:flutter/material.dart';
import 'package:jidoapp/services/christmas_campaign.dart';

/// New Year 2027 theme: January 2027 on the user's own clock.
class NewYearTheme {
  NewYearTheme._();

  static bool isOn(DateTime localNow) => localNow.year == 2027 && localNow.month == 1;

  /// Debug builds: a `newyear...` value in files/xmas_preview shows it early.
  static bool get active => ChristmasCampaign.preview.isEmpty
      ? isOn(DateTime.now())
      : ChristmasCampaign.preview.startsWith('newyear');

  static const Color night = Color(0xFF062A3C); // top row of header.png
  static const Color teal = Color(0xFF0F7C8C);
  static const Color coral = Color(0xFFFF7A5C);
  static const Color water = Color(0xFF0D4B66); // bottom row of footer.png

  /// Sale banner, popup button and Lifetime card.
  static const List<Color> sale = [night, Color(0xFF0B5566), teal];
  static const Color gold = Color(0xFFFFD84D);

  static const String header = 'assets/newyear/header.png';
  static const String plane = 'assets/newyear/plane_hat.png';
  static const String hat = 'assets/newyear/party_hat.png';
  static const String footer = 'assets/newyear/footer.png';
  static const String newTag = 'assets/newyear/new_tag.png';

}
