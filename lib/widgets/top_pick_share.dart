// lib/widgets/top_pick_share.dart
//
// Top Picks 목록을 그림 한 장으로 공유한다. 화면에 보이는 부분만이 아니라
// 목록 전체를 화면 밖에서 다시 그려 찍는다. 그림 안에서는 [TopPickCapture]가
// 참이므로 버튼류는 각자 숨는다.

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Marks the off-screen copy of a list that is being turned into a picture.
class TopPickCapture extends InheritedWidget {
  const TopPickCapture({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TopPickCapture>() != null;

  @override
  bool updateShouldNotify(TopPickCapture oldWidget) => false;
}

class TopPickShare {
  static const _logo = AssetImage('assets/icons/app_logo_large.webp');

  /// Keeps a long list within what a phone can hold and encode.
  static const _maxPixels = 9000000.0, _maxSide = 8000.0;

  /// Tests take the picture from here instead of the share sheet.
  @visibleForTesting
  static void Function(String name, Uint8List png)? debugOnImage;

  static bool _busy = false;

  /// Draws [builder] at [width] logical pixels, as tall as it needs to be, and
  /// opens the share sheet with the picture.
  static Future<void> share(
    BuildContext context, {
    required String name,
    required String title,
    required Color background,
    required WidgetBuilder builder,
    double width = 420,
  }) async {
    if (_busy) return;
    _busy = true;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final box = context.findRenderObject() as RenderBox?;
    // iPad는 공유 시트 위치가 없으면 뜨지 않는다.
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    try {
      final png = await _render(context, builder, background, width);
      if (debugOnImage case final hook?) {
        hook(name, png);
        return;
      }
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/travelog_$name.png');
      await file.writeAsBytes(png);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: '$title · Travelog',
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      debugPrint('Share Error: $e');
      messenger?.showSnackBar(
        SnackBar(content: Text(tr('Failed to generate share image: $e'))),
      );
    } finally {
      _busy = false;
    }
  }

  static Future<Uint8List> _render(
    BuildContext context,
    WidgetBuilder builder,
    Color background,
    double width,
  ) async {
    final overlay = Overlay.of(context, rootOverlay: true);
    final media = MediaQuery.of(context);
    await precacheImage(_logo, context);
    final boundary = GlobalKey();
    final entry = OverlayEntry(
      builder: (context) => Positioned(
        left: -width - 100,
        top: 0,
        width: width,
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: MediaQuery(
              data: media.copyWith(
                size: Size(width, media.size.height),
                padding: EdgeInsets.zero,
                viewPadding: EdgeInsets.zero,
                textScaler: TextScaler.noScaling,
                disableAnimations: true,
              ),
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false, overscroll: false),
                child: RepaintBoundary(
                  key: boundary,
                  child: Material(
                    color: background,
                    child: TopPickCapture(child: Builder(builder: builder)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
    try {
      // Pictures, flags and SVGs arrive over several frames.
      for (var i = 0; i < 100; i++) {
        WidgetsBinding.instance.scheduleFrame();
        await WidgetsBinding.instance.endOfFrame;
        await Future<void>.delayed(const Duration(milliseconds: 80));
        if (i >= 8 && _picturesReady(boundary.currentContext)) break;
      }
      WidgetsBinding.instance.scheduleFrame();
      await WidgetsBinding.instance.endOfFrame;

      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final size = render.size;
      final ratio = [
        3.0,
        math.sqrt(_maxPixels / (size.width * size.height)),
        _maxSide / size.longestSide,
      ].reduce(math.min);
      final image = await render.toImage(pixelRatio: ratio);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      entry.remove();
      entry.dispose();
    }
  }

  static bool _picturesReady(BuildContext? root) {
    if (root == null) return false;
    var ready = true;
    void visit(Element element) {
      final widget = element.widget;
      if (widget is RawImage && widget.image == null) ready = false;
      if (ready) element.visitChildren(visit);
    }

    (root as Element).visitChildren(visit);
    return ready;
  }
}

/// The share button every list puts in its own header.
class TopPickShareButton extends StatefulWidget {
  const TopPickShareButton({
    super.key,
    required this.color,
    required this.onShare,
  });

  final Color color;
  final Future<void> Function() onShare;

  @override
  State<TopPickShareButton> createState() => _TopPickShareButtonState();
}

class _TopPickShareButtonState extends State<TopPickShareButton> {
  bool _busy = false;

  Future<void> _tap() async {
    setState(() => _busy = true);
    try {
      await widget.onShare();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return IconButton(
      onPressed: _busy ? null : _tap,
      tooltip: tr('Share'),
      icon: _busy
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: widget.color,
              ),
            )
          : Icon(Icons.ios_share_rounded, size: 22, color: widget.color),
    );
  }
}

/// The app's signature inside a shared picture: small, on the list's own
/// ground, in the list's own ink, like a printer's imprint.
class TopPickSignature extends StatelessWidget {
  const TopPickSignature({
    super.key,
    required this.color,
    this.font,
    this.rules = false,
    this.shadows,
    this.scale = 1,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 14),
  });

  final Color color;
  final String? font;

  /// A short rule on each side, for the printed styles.
  final bool rules;
  final List<Shadow>? shadows;
  final EdgeInsets padding;

  /// Larger for the pictures drawn wider than a phone.
  final double scale;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: color,
      fontFamily: font,
      fontSize: 10,
      height: 1.2,
      letterSpacing: .4,
      fontWeight: FontWeight.w600,
      shadows: shadows,
    );
    Widget rule() => Container(
      width: 20,
      height: .8,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: color.withValues(alpha: .6),
    );
    Widget store(IconData icon, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: color, shadows: shadows),
        const SizedBox(width: 2),
        Text(label, style: style),
      ],
    );
    return Padding(
      padding: padding,
      child: SizedBox(
        width: double.infinity,
        height: 16 * scale,
        child: FittedBox(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (rules) rule(),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: const Image(
                  image: TopPickShare._logo,
                  width: 16,
                  height: 16,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'Travelog',
                style: style.copyWith(fontSize: 12, fontWeight: FontWeight.w800),
              ),
              Text('  ·  ${tr('Free download')}  ', style: style),
              store(Icons.apple, 'App Store'),
              const SizedBox(width: 7),
              store(Icons.play_arrow_rounded, 'Google Play'),
              if (rules) rule(),
            ],
          ),
        ),
      ),
    );
  }
}
