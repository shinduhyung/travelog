// The outside of the passport: Travelog's own cover with the owner's routes in
// gold, or one drawn after a country's passport.

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/passport_cards.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_style.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/passport_provider.dart';
import 'package:provider/provider.dart';

const _folder = 'assets/flight_covers';

/// The country of the passport chosen elsewhere in the app.
String myPassport(BuildContext context) {
  try {
    return context.watch<PassportProvider>().selectedPassportIso;
  } on ProviderNotFoundException {
    return 'KOR';
  }
}

Map<String, String>? _names;

/// Countries that have a cover, by three-letter code.
Future<Map<String, String>> coverNames() async => _names ??= {
  for (final MapEntry(:key, :value) in (jsonDecode(await rootBundle.loadString('$_folder/names.json')) as Map<String, dynamic>).entries)
    key: value as String,
};

class PassportCover extends StatelessWidget {
  const PassportCover({super.key, required this.cover, required this.data, this.width = 360, this.shadow = false});

  /// See [PassportStyle.cover].
  final String cover;

  /// All flights: the cover does not change with the year shown inside.
  final CardData data;
  final double width;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final code = cover == PassportStyle.mine ? myPassport(context) : cover;
    final own = code == PassportStyle.travelog;
    final upper = code.toUpperCase();
    final issuer = PassportProvider.issuerOf(upper);
    final primary = !own &&
            _names != null &&
            !_names!.containsKey(upper) &&
            _names!.containsKey(issuer)
        ? issuer.toLowerCase()
        : code.toLowerCase();
    final backup = !own && issuer != upper && primary != issuer.toLowerCase()
        ? issuer.toLowerCase()
        : null;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final scale = width >= 300 ? math.max(3.0, dpr) : dpr;
    final pixels = (width * scale).ceil().clamp(60, 1200);
    Widget print() => CustomPaint(painter: _RoutesCover(data, DefaultTextStyle.of(context).style));
    Widget fallback() => ColoredBox(color: const Color(0xFF3B1E86), child: own ? null : print());
    Widget picture(String name, {String? fallbackAsset}) => Image.asset(
      '$_folder/$name.webp',
      fit: BoxFit.fill,
      cacheWidth: pixels,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) =>
          fallbackAsset != null ? picture(fallbackAsset) : fallback(),
    );
    return SizedBox(
      width: width,
      height: width * pageSize.height / pageSize.width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: pageShape * (width / 360),
          boxShadow: shadow
              ? [BoxShadow(color: const Color(0x591B1440), blurRadius: width * .09, offset: Offset(0, width * .04))]
              : null,
        ),
        child: ClipRRect(
          borderRadius: pageShape * (width / 360),
          child: Stack(
            fit: StackFit.expand,
            children: [
              picture(own ? 'blank' : primary, fallbackAsset: backup),
              if (own) print(),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoutesCover extends CustomPainter {
  _RoutesCover(this.data, this.base);
  final CardData data;
  final TextStyle base;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / pageSize.width);
    final pen = Pen(canvas, base);
    pen.text(187, 58, 'TRAVELOG', 25, bold: true, narrow: true, align: .5, spacing: 7, shader: goldFoil);
    data.routes.paint(
      canvas,
      const Offset(187, 232),
      134,
      land: hatch(const Color(0xFFEFC77A), step: 2.6),
      line: (w) => stroke(Colors.white, w)..shader = goldFoil,
      width: 1.9,
    );
    pen.text(187, 440, tr('Flight Passport'), 21, align: .5, max: 290, shader: goldFoil);
    pen.text(187, 470, data.home?.iataCode ?? '', 15, bold: true, narrow: true, align: .5, spacing: 4, shader: goldFoil);
  }

  @override
  bool shouldRepaint(_RoutesCover old) => old.data != data || old.base != base;
}

/// Every cover, with the two that are the owner's own on top.
class CoverPicker extends StatefulWidget {
  const CoverPicker({super.key, required this.data});
  final CardData data;

  @override
  State<CoverPicker> createState() => _CoverPickerState();
}

class _CoverPickerState extends State<CoverPicker> {
  String _search = '';
  Map<String, String> _all = _names ?? const {};

  @override
  void initState() {
    super.initState();
    if (_all.isEmpty) {
      coverNames().then((v) {
        if (mounted) setState(() => _all = v);
      });
    }
  }

  void _take(String cover) {
    HapticFeedback.selectionClick();
    PassportStyle.save(PassportStyle.current.value.copy(cover: cover));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final now = PassportStyle.current.value.cover;
    final search = _search.trim().toLowerCase();
    final found = [
      for (final e in _all.entries)
        if (search.isEmpty || tr(e.value).toLowerCase().contains(search) || e.value.toLowerCase().contains(search) || e.key.toLowerCase() == search)
          (e.key, tr(e.value)),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return Scaffold(
      backgroundColor: Pp.desk,
      appBar: AppBar(
        backgroundColor: Pp.desk,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Pp.ink,
        leading: const CloseButton(),
        title: Fit(tr('Passport cover'), ppText(20, bold: true)),
      ),
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: LayoutBuilder(
          builder: (context, box) {
            final columns = (box.maxWidth / 130).floor().clamp(3, 8);
            final small = (box.maxWidth - 48 - 15 * (columns - 1)) / columns;
            final large = ((box.maxWidth - 72) / 2).clamp(90.0, 170.0);
            return CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                if (search.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (final (id, label) in const [
                            (PassportStyle.travelog, 'Travelog'),
                            (PassportStyle.mine, 'My passport'),
                          ])
                            _tile(id, tr(label), large, now == id, bold: true),
                        ],
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
                    child: TextField(
                      key: const ValueKey('cover-search'),
                      onChanged: (v) => setState(() => _search = v),
                      style: ppText(16),
                      decoration: InputDecoration(
                        hintText: tr('Search country'),
                        hintStyle: ppText(16, color: Pp.muted),
                        prefixIcon: const Icon(Icons.search_rounded, color: Pp.muted),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                ),
                if (found.isEmpty && _all.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Text(tr('No country found'), textAlign: TextAlign.center, style: ppText(15, color: Pp.muted)),
                  ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.paddingOf(context).bottom),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 15,
                      mainAxisSpacing: 14,
                      mainAxisExtent: small * 512 / 360 + 44,
                    ),
                    itemCount: found.length,
                    itemBuilder: (context, i) => _tile(found[i].$1, found[i].$2, small, now == found[i].$1),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tile(String id, String label, double width, bool on, {bool bold = false}) => Semantics(
    button: true,
    selected: on,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      key: ValueKey('cover-$id'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _take(id),
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            Container(
              foregroundDecoration: on
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Pp.violet, width: 3, strokeAlign: BorderSide.strokeAlignOutside),
                    )
                  : null,
              child: PassportCover(cover: id, data: widget.data, width: width),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: ppText(bold ? 14.5 : 12.5, bold: bold || on, color: on ? Pp.violet : Pp.ink, height: 1.15),
            ),
          ],
        ),
      ),
    ),
  );
}
