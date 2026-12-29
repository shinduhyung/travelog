// Turns a widget on screen into a picture and hands it to the share sheet.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// The picture under [key] (a RepaintBoundary), [ratio] times its size.
Future<ui.Image?> snapshotOf(GlobalKey key, {double ratio = 3}) async {
  final object = key.currentContext?.findRenderObject();
  if (object is! RenderRepaintBoundary) return null;
  if (kDebugMode && object.debugNeedsPaint) {
    await WidgetsBinding.instance.endOfFrame;
  }
  try {
    return await object.toImage(pixelRatio: ratio);
  } catch (_) {
    await WidgetsBinding.instance.endOfFrame;
    final retry = key.currentContext?.findRenderObject();
    if (retry is! RenderRepaintBoundary) return null;
    if (kDebugMode && retry.debugNeedsPaint) return null;
    try {
      return await retry.toImage(pixelRatio: ratio);
    } catch (error) {
      debugPrint('flight deck snapshot: $error');
      return null;
    }
  }
}

/// The card centred on [size] over its own blurred colours, for feeds.
Future<ui.Image> framedOf(ui.Image card, Size size) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final box = Offset.zero & size;
  final source = Rect.fromLTWH(
    0,
    0,
    card.width.toDouble(),
    card.height.toDouble(),
  );
  final cover = math.max(size.width / card.width, size.height / card.height) * 1.2;
  canvas.drawColor(const Color(0xFF101218), BlendMode.src);
  canvas.drawImageRect(
    card,
    source,
    Rect.fromCenter(
      center: box.center,
      width: card.width * cover,
      height: card.height * cover,
    ),
    Paint()
      ..imageFilter = ui.ImageFilter.blur(sigmaX: 60, sigmaY: 60)
      ..color = Colors.white.withValues(alpha: .75),
  );
  final fit = math.min(size.width * .86 / card.width, size.height * .92 / card.height);
  final place = Rect.fromCenter(
    center: box.center,
    width: card.width * fit,
    height: card.height * fit,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(place, const Radius.circular(44)),
    Paint()
      ..color = Colors.black54
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
  );
  canvas.drawImageRect(
    card,
    source,
    place,
    Paint()..filterQuality = FilterQuality.high,
  );
  return recorder.endRecording().toImage(size.width.round(), size.height.round());
}

Future<Uint8List?> pngOf(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.png))
        ?.buffer
        .asUint8List();

Rect? _originOf(BuildContext context) {
  // iPad needs a place for the sheet to point at.
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}

Future<void> shareBytes(
  BuildContext context,
  String name,
  List<int> bytes, {
  String? text,
  String? mimeType,
}) => shareFiles(context, [(name, bytes)], text: text, mimeType: mimeType);

/// Several files in one go, in this order.
Future<void> shareFiles(
  BuildContext context,
  List<(String, List<int>)> files, {
  String? text,
  String? mimeType,
}) async {
  final origin = _originOf(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final folder = await getTemporaryDirectory();
    final paths = [
      for (final (name, bytes) in files) (await File('${folder.path}/$name').writeAsBytes(bytes)).path,
    ];
    await SharePlus.instance.share(
      ShareParams(
        files: [for (final path in paths) XFile(path, mimeType: mimeType)],
        text: text,
        sharePositionOrigin: origin,
      ),
    );
  } catch (error) {
    debugPrint('flight deck share: $error');
    messenger?.showSnackBar(
      SnackBar(content: Text(tr('Could not share. Please try again.'))),
    );
  }
}

Future<void> shareSnapshot(
  BuildContext context,
  GlobalKey key, {
  Size? frame,
  String name = 'travelog_flights',
}) async {
  var image = await snapshotOf(key);
  if (image == null) return;
  if (frame != null) image = await framedOf(image, frame);
  final bytes = await pngOf(image);
  if (bytes == null || !context.mounted) return;
  await shareBytes(context, '$name.png', bytes, mimeType: 'image/png');
}

/// Shows [card] large with a share button below it.
Future<void> showShareSheet(BuildContext context, Widget card, {required String name}) {
  final key = GlobalKey();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Deck.ink,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: FittedBox(child: RepaintBoundary(key: key, child: card)),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Deck.text, foregroundColor: Deck.ink),
                onPressed: () => shareSnapshot(context, key, name: name),
                icon: const Icon(Icons.ios_share_rounded),
                label: Text(tr('Share')),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// What to share: one picture, every page as pictures, or one PDF.
enum ShareAs { one, story, square, all, pdf }

Future<ShareAs?> askShare(BuildContext context, {required int pages, required String one, bool frames = false}) =>
    showModalBottomSheet<ShareAs>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (kind, label, icon) in [
                (ShareAs.one, one, Icons.image_outlined),
                if (frames) ...[
                  (ShareAs.story, tr('Story 9:16'), Icons.crop_portrait_rounded),
                  (ShareAs.square, tr('Square 1:1'), Icons.crop_square_rounded),
                ],
                (ShareAs.all, tr('All $pages pages'), Icons.photo_library_outlined),
                (ShareAs.pdf, tr('PDF, $pages pages'), Icons.picture_as_pdf_outlined),
              ])
                ListTile(
                  key: ValueKey('share-${kind.name}'),
                  leading: Icon(icon, color: Pp.ink),
                  title: Text(label, style: ppText(16)),
                  onTap: () => Navigator.pop(context, kind),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );

/// Pictures of [pages], drawn for a moment under a cover that says so.
Future<List<ui.Image>> picturesOf(BuildContext context, List<Widget> pages, {double ratio = 3}) async {
  final keys = [for (final _ in pages) GlobalKey()];
  final entry = OverlayEntry(
    builder: (_) => Material(
      color: Pp.desk,
      child: Stack(
        children: [
          for (final (i, page) in pages.indexed)
            Positioned(
              left: 0,
              top: 0,
              child: RepaintBoundary(key: keys[i], child: page),
            ),
          Positioned.fill(
            child: ColoredBox(
              color: Pp.desk,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Pp.violet),
                    const SizedBox(height: 18),
                    Text(tr('Preparing ${pages.length} pages'), style: ppText(16)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  try {
    // Logos and covers may still be on their way from disk.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await WidgetsBinding.instance.endOfFrame;
    final out = <ui.Image>[];
    for (final key in keys) {
      final image = await snapshotOf(key, ratio: ratio);
      if (image != null) out.add(image);
    }
    return out;
  } finally {
    entry.remove();
  }
}

/// Every page as pictures or as one PDF.
Future<void> sharePages(BuildContext context, List<Widget> pages, {required String name, required bool pdf}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final images = await picturesOf(context, pages);
    if (images.isEmpty) return;
    if (pdf) {
      final raw = <(int, int, Uint8List)>[];
      for (final i in images) {
        final data = await i.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        if (data != null) raw.add((i.width, i.height, data.buffer.asUint8List()));
      }
      if (raw.isEmpty) return;
      final bytes = await compute(pdfOf, raw);
      if (!context.mounted) return;
      return shareBytes(context, '$name.pdf', bytes, mimeType: 'application/pdf');
    }
    final files = <(String, List<int>)>[];
    for (final (n, i) in images.indexed) {
      final png = await pngOf(i);
      if (png != null) files.add(('${name}_${two(n + 1)}.png', png));
    }
    if (files.isEmpty || !context.mounted) return;
    await shareFiles(context, files, mimeType: 'image/png');
  } catch (error) {
    debugPrint('flight deck sharePages: $error');
    messenger?.showSnackBar(
      SnackBar(content: Text(tr('Could not share. Please try again.'))),
    );
  }
}

/// A PDF with one picture filling each page. Pictures are RGBA, 3 dots to
/// the point; what is see-through turns white.
Uint8List pdfOf(List<(int, int, Uint8List)> pictures) {
  final out = BytesBuilder();
  final offsets = <int>[];
  void write(String text) => out.add(text.codeUnits);
  void object(int id, void Function() body) {
    offsets.add(out.length);
    write('$id 0 obj\n');
    body();
    write('\nendobj\n');
  }

  write('%PDF-1.4\n%\u00e2\u00e3\u00cf\u00d3\n');
  final n = pictures.length;
  object(1, () => write('<< /Type /Catalog /Pages 2 0 R >>'));
  object(2, () => write('<< /Type /Pages /Count $n /Kids [${[for (var i = 0; i < n; i++) '${3 + i * 3} 0 R'].join(' ')}] >>'));
  for (final (i, (w, h, rgba)) in pictures.indexed) {
    final id = 3 + i * 3, x = (w / 3).toStringAsFixed(2), y = (h / 3).toStringAsFixed(2);
    object(id, () => write(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $x $y] '
      '/Resources << /XObject << /P ${id + 1} 0 R >> >> /Contents ${id + 2} 0 R >>',
    ));
    final rgb = Uint8List(w * h * 3);
    for (var p = 0, q = 0; q < rgb.length; p += 4, q += 3) {
      final a = rgba[p + 3];
      for (var c = 0; c < 3; c++) {
        rgb[q + c] = a == 255 ? rgba[p + c] : (rgba[p + c] * a + 255 * (255 - a)) ~/ 255;
      }
    }
    final jpg = img.encodeJpg(img.Image.fromBytes(width: w, height: h, bytes: rgb.buffer, numChannels: 3), quality: 90);
    object(id + 1, () {
      write(
        '<< /Type /XObject /Subtype /Image /Width $w /Height $h /ColorSpace /DeviceRGB '
        '/BitsPerComponent 8 /Filter /DCTDecode /Length ${jpg.length} >>\nstream\n',
      );
      out.add(jpg);
      write('\nendstream');
    });
    final draw = 'q $x 0 0 $y 0 0 cm /P Do Q';
    object(id + 2, () => write('<< /Length ${draw.length} >>\nstream\n$draw\nendstream'));
  }
  final start = out.length;
  write('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    write('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  write('trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R >>\nstartxref\n$start\n%%EOF\n');
  return out.toBytes();
}
