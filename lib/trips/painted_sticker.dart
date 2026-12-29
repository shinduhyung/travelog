import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A sticker cut out of a painting, for a city or place that has none of its
/// own: a rounded picture in a white edge. Fails where no painting loads.
@immutable
class PaintedSticker extends ImageProvider<PaintedSticker> {
  const PaintedSticker(this.sources);

  /// The first that loads is used.
  final List<ImageProvider> sources;

  static const _side = 360.0, _edge = 15.0, _round = 66.0;

  @override
  Future<PaintedSticker> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(PaintedSticker key, ImageDecoderCallback decode) => OneFrameImageStreamCompleter(_draw());

  Future<ImageInfo> _draw() async {
    for (final source in sources) {
      final ImageInfo info;
      try {
        info = await _load(ResizeImage(source, width: 640));
      } catch (_) {
        continue;
      }
      final art = info.image, recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
      final short = art.width < art.height ? art.width.toDouble() : art.height.toDouble();
      final from = Rect.fromCenter(center: Offset(art.width / 2, art.height / 2), width: short, height: short);
      const all = Rect.fromLTWH(8, 8, _side - 16, _side - 16);
      canvas.drawRRect(RRect.fromRectAndRadius(all, const Radius.circular(_round)), Paint()..color = const Color(0xFFFFFFFF));
      canvas.clipRRect(RRect.fromRectAndRadius(all.deflate(_edge), const Radius.circular(_round - _edge)));
      canvas.drawImageRect(art, from, all.deflate(_edge), Paint()..filterQuality = FilterQuality.medium);
      final picture = recorder.endRecording();
      try {
        return ImageInfo(image: await picture.toImage(_side.toInt(), _side.toInt()));
      } finally {
        picture.dispose();
        info.dispose();
      }
    }
    throw StateError('no painting');
  }

  static Future<ImageInfo> _load(ImageProvider source) {
    final done = Completer<ImageInfo>(), stream = source.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      stream.removeListener(listener);
      done.isCompleted ? info.dispose() : done.complete(info);
    }, onError: (e, s) {
      stream.removeListener(listener);
      if (!done.isCompleted) done.completeError(e, s);
    });
    stream.addListener(listener);
    return done.future;
  }

  @override
  bool operator ==(Object other) => other is PaintedSticker && listEquals(other.sources, sources);

  @override
  int get hashCode => Object.hashAll(sources);
}
