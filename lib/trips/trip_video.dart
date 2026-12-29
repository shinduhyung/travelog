// The playing map of a trip as a small film. Every frame is drawn by the app
// itself, off the screen, and packed into an mp4: no screen recording.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter_quick_video_encoder/flutter_quick_video_encoder.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_pace.dart';
import 'package:path_provider/path_provider.dart';

/// How the route of a trip plays in its film.
class TripPlay {
  TripPlay._(this.rides, this.hours, this.ends, this.route);

  factory TripPlay.of(BuildContext context, TripLogEntry entry, TripFacts facts) {
    final rides = context.tripRideIcons(entry, facts);
    final hours = context.tripRideHours(entry, facts);
    final ends = context.tripEnds(entry, facts);
    final pace = TripPace(ends.around(facts.mapped), ends.rides(facts.mapped, rides),
        hours: ends.hours(facts.mapped, hours), back: ends.to != null);
    return TripPlay._(rides, hours, ends, pace.total.clamp(4000, 9000));
  }

  final List<IconData?> rides;
  final List<double?> hours;
  final TripEnds ends;

  /// How long the route takes to draw, in milliseconds.
  final int route;

  static const _before = 500, _after = 1800;

  /// The whole film, with the rest before and after the way.
  Duration get length => Duration(milliseconds: _before + route + _after);

  /// Turns the time of the film, from 0 to 1, into the time of the route.
  Curve get curve {
    final all = length.inMilliseconds;
    return Interval(_before / all, (_before + route) / all);
  }
}

abstract final class TripVideo {
  static const _fps = 30, _width = 400.0, _height = 711.0, _ratio = 1.8;

  /// Width and height of the film, both even as encoders want them.
  static const size = (720, 1280);

  static bool _busy = false;

  /// Draws [builder] frame by frame while the time it is given runs from 0 to 1.
  /// Null when [cancelled] or when another film is being made.
  static Future<File?> make(
    BuildContext context, {
    required TripPlay play,
    required Widget Function(ValueListenable<double> time) builder,
    required ValueChanged<double> onProgress,
    required bool Function() cancelled,
    List<ImageProvider> pictures = const [],
  }) async {
    if (_busy) return null;
    _busy = true;
    final overlay = Overlay.of(context, rootOverlay: true);
    final media = MediaQuery.of(context);
    final time = ValueNotifier<double>(0);
    final boundary = GlobalKey();
    OverlayEntry? entry;
    var encoding = false;
    File? file;
    try {
      // A picture that does not load leaves its place to the flag.
      await Future.wait([
        for (final p in [const AssetImage('assets/icons/app_logo_large.webp'), ...pictures])
          precacheImage(p, context, onError: (_, _) {}),
      ]).timeout(const Duration(seconds: 12), onTimeout: () => const []);
      final directory = await getTemporaryDirectory();
      file = File('${directory.path}/travelog_trip.mp4');
      if (await file.exists()) await file.delete();

      final added = OverlayEntry(
        builder: (context) => Positioned(
          left: -_width - 100,
          top: 0,
          width: _width,
          height: _height,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: MediaQuery(
                data: media.copyWith(
                  size: const Size(_width, _height),
                  padding: EdgeInsets.zero,
                  viewPadding: EdgeInsets.zero,
                  textScaler: TextScaler.noScaling,
                  disableAnimations: false,
                ),
                child: RepaintBoundary(
                  key: boundary,
                  child: Material(child: Builder(builder: (_) => builder(time))),
                ),
              ),
            ),
          ),
        ),
      );
      overlay.insert(added);
      entry = added;

      Future<void> frame() async {
        WidgetsBinding.instance.scheduleFrame();
        await WidgetsBinding.instance.endOfFrame;
      }

      // The map and its pictures arrive over several frames.
      for (var i = 0; i < 60 && !cancelled(); i++) {
        await frame();
        await Future<void>.delayed(const Duration(milliseconds: 80));
        if (i >= 10 && _ready(boundary.currentContext)) break;
      }

      await FlutterQuickVideoEncoder.setup(
        width: size.$1,
        height: size.$2,
        fps: _fps,
        videoBitrate: 6000000,
        profileLevel: ProfileLevel.mainAutoLevel,
        audioChannels: 0,
        audioBitrate: 0,
        sampleRate: 0,
        filepath: file.path,
      );
      encoding = true;

      final count = play.length.inMilliseconds * _fps ~/ 1000;
      final watch = Stopwatch()..start();
      // Drawing a frame takes longer than showing it, so the animations on the
      // map are slowed down to keep step with the film.
      timeDilation = 3;
      for (var i = 0; i <= count && !cancelled(); i++) {
        time.value = i / count;
        await frame();
        final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: _ratio);
        final ByteData? data;
        try {
          assert(image.width == size.$1 && image.height == size.$2);
          data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        } finally {
          image.dispose();
        }
        await FlutterQuickVideoEncoder.appendVideoFrame(data!.buffer.asUint8List());
        onProgress(i / count);
        final slow = (watch.elapsedMicroseconds * _fps / 1e6).clamp(1.0, 10.0);
        watch.reset();
        if ((slow - timeDilation).abs() > timeDilation * .25) timeDilation = slow;
      }
      await FlutterQuickVideoEncoder.finish();
      encoding = false;
      if (cancelled()) {
        await file.delete();
        return null;
      }
      return file;
    } finally {
      timeDilation = 1;
      if (encoding) await FlutterQuickVideoEncoder.finish().catchError((Object _) {});
      entry?.remove();
      entry?.dispose();
      time.dispose();
      _busy = false;
    }
  }

  static bool _ready(BuildContext? root) {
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
