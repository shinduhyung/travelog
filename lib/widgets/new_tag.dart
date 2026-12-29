// lib/widgets/new_tag.dart
import 'package:flutter/material.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/new_year_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The NEW tags already followed, one id per feature.
class NewTags {
  NewTags._();
  static const _key = 'new_tags_seen_2026_12';

  static final ValueNotifier<Set<String>> seen = ValueNotifier(const {});

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    seen.value = {...seen.value, ...?prefs.getStringList(_key)};
  }

  /// Takes the [id] tag off for good; call it where its button is tapped.
  static Future<void> open(String id) async {
    if (seen.value.contains(id)) return;
    seen.value = {...seen.value, id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, seen.value.toList());
  }
}

/// The Christmas "NEW" tag: a red ribbon pill under a Santa hat. "NEW" stays
/// untranslated, and every tag goes away with the Christmas theme.
class NewTag extends StatelessWidget {
  const NewTag(this.id, {super.key});

  final String id;

  /// Tags added for the New Year release: they wear the party hat already.
  static const _partyIds = {
    'trip_logs', 'flight_hub', 'passport', 'cities_add', 'cities_design', 'flight_logs_2027',
  };

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Set<String>>(
    valueListenable: NewTags.seen,
    builder: (_, seen, _) =>
        !(ChristmasCampaign.themeActive || NewYearTheme.active) || seen.contains(id)
        ? const SizedBox.shrink()
        : NewYearTheme.active || _partyIds.contains(id)
        ? _partyTag()
        : _tag(),
  );

  /// The New Year tag: a teal pill in a party hat with a small firework.
  Widget _partyTag() => Transform.translate(
    offset: const Offset(3, -5),
    child: Image.asset(NewYearTheme.newTag, width: 45, height: 30, semanticLabel: 'NEW'),
  );

  Widget _tag() {
    return CustomPaint(
      foregroundPainter: const _SantaHat(),
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 2, 6, 2),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF0424B), Color(0xFFB3121F)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFFD66B), width: 1.3),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66B3121F),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'NEW',
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 9,
                height: 1.2,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: .5,
              ),
            ),
            SizedBox(width: 2),
            Icon(Icons.ac_unit_rounded, size: 8, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

/// A small hat tipped over the left end of the tag.
class _SantaHat extends CustomPainter {
  const _SantaHat();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(4, 1);
    canvas.rotate(-.42);
    final cone = Path()
      ..moveTo(-5.5, 0)
      ..quadraticBezierTo(-3, -9, 2.5, -9)
      ..quadraticBezierTo(6.5, -8.5, 7, -3.5)
      ..quadraticBezierTo(4, -6, 3.5, -4)
      ..lineTo(5.5, 0)
      ..close();
    canvas.drawPath(cone, Paint()..color = const Color(0xFFD81E2C));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-7, -1.5, 7, 2),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(const Offset(7, -3), 2.3, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SantaHat old) => false;
}

/// [child] with a [NewTag] on its top right corner; it never takes taps.
class NewTagged extends StatelessWidget {
  const NewTagged({
    super.key,
    required this.id,
    required this.child,
    this.top = -7,
    this.right = -10,
  });

  final String id;
  final Widget child;
  final double top, right;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    // The child keeps the size it would have had without the tag.
    fit: StackFit.passthrough,
    children: [
      child,
      Positioned(
        top: top,
        right: right,
        child: IgnorePointer(child: NewTag(id)),
      ),
    ],
  );
}
