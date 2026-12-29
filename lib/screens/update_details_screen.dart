import 'package:flutter/material.dart';

const _ink = Color(0xFF16213E);
const _body = Color(0xFF4F586B);

/// One part of an update: what it is, how to use it and how it looks.
class UpdatePart {
  const UpdatePart(this.title, this.text, {this.points = const [], this.pictures = const [], this.tall = false, this.demo});

  final String title, text;

  /// Short facts and steps under the text.
  final List<String> points;

  /// Files in assets/notices. One fills the width, more of them scroll sideways.
  final List<String> pictures;

  /// A whole phone screen instead of a part of one.
  final bool tall;

  /// A piece of the app to try out, in place of a picture of it.
  final Widget? demo;
}

/// Everything about one update, opened from "See details" in its popup.
class UpdateDetailsScreen extends StatelessWidget {
  const UpdateDetailsScreen({
    super.key,
    required this.title,
    required this.line,
    required this.color,
    required this.parts,
    this.onColor = Colors.white,
    this.action,
    this.onAction,
  });

  /// Already translated, like the texts of [parts].
  final String title, line;
  final Color color, onColor;
  final List<UpdatePart> parts;

  /// The button that opens the feature itself, if it can be opened now.
  final String? action;
  final void Function(BuildContext context)? onAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        backgroundColor: color,
        surfaceTintColor: Colors.transparent,
        foregroundColor: onColor,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: parts.length + 1,
        itemBuilder: (_, i) => i == 0 ? _head() : _Part(i, parts[i - 1], color),
      ),
      bottomNavigationBar: action == null
          ? null
          : Material(
              color: Colors.white,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: FilledButton(
                    onPressed: () => onAction?.call(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: onColor,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: Text(
                      action!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _head() => Container(
    color: color,
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
    child: _Centered(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 32,
              height: 1.12,
              letterSpacing: -.8,
              fontWeight: FontWeight.w900,
              color: onColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(line, style: TextStyle(fontSize: 16, height: 1.4, color: onColor.withValues(alpha: .85))),
        ],
      ),
    ),
  );
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

class _Part extends StatelessWidget {
  const _Part(this.number, this.part, this.color);

  final int number;
  final UpdatePart part;
  final Color color;

  Widget _picture(String name) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x1A000000)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Image.asset('assets/notices/$name.webp', fit: BoxFit.contain),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pictures = part.pictures;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: _Centered(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    part.title,
                    style: const TextStyle(
                      fontSize: 22,
                      height: 1.2,
                      letterSpacing: -.4,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(part.text, style: const TextStyle(fontSize: 15.5, height: 1.5, color: _body)),
                ],
              ),
            ),
            if (part.demo case final demo?)
              Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 0), child: demo),
            if (pictures.length == 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: part.tall
                    ? Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 250),
                          child: _picture(pictures.single),
                        ),
                      )
                    : _picture(pictures.single),
              )
            else if (pictures.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: SizedBox(
                  height: part.tall ? 330 : 150,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: pictures.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => _picture(pictures[i]),
                  ),
                ),
              ),
            if (part.points.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Column(
                  children: [
                    for (final point in part.points)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(Icons.check_circle_rounded, size: 20, color: color),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(point, style: const TextStyle(fontSize: 15, height: 1.45, color: _ink)),
                            ),
                          ],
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
}
