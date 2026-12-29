import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/painted_sticker.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_landmarks.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/storage_name.dart';
import 'package:jidoapp/utils/trip_places.dart';
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart' show landmarkImageUrlCandidates;

/// Pictures for a trip: the traveller's photos, then the app's own city
/// paintings, then a sight of the city, and its flag when there is nothing
/// else. Pins on a map start with the painting.
abstract final class TripArt {
  static const _storage =
      'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/';

  /// Tests and previews have no network.
  @visibleForTesting
  static ImageProvider Function(String url)? debugProvider;

  static ImageProvider network(String url) =>
      debugProvider?.call(url) ?? CachedNetworkImageProvider(url);

  /// Null when only a city of that name in another country has a painting.
  static String? city(String name, {String? iso, bool thumb = false}) {
    // A place that is no city has its own folder; a city of its name in
    // another country may have a painting.
    if (TripPlaces.find(name, iso) case final p?) {
      return p.file.isEmpty ? null : '$_storage${thumb ? 'square_' : ''}trip_places%2F${p.file}.jpg?alt=media';
    }
    final file = cityPhotoFileOf(name, iso);
    return file == null ? null : '$_storage${thumb ? 'thumb_' : ''}ranked_cities%2F$file.jpg.jpg?alt=media';
  }

  static ImageProvider? painting(String name, {String? iso, bool thumb = false}) {
    final url = city(name, iso: iso, thumb: thumb);
    if (url == null) return null;
    final wide = network(url);
    if (TripPlaces.find(name, iso) case final p?) {
      _square[wide] = '${_storage}square_trip_places%2F${p.file}.jpg?alt=media';
      return wide;
    }
    final file = cityPhotoFileOf(name, iso);
    _square[wide] = '${_storage}square_ranked_cities%2F$file.jpg.jpg?alt=media&cut=2';
    return wide;
  }

  /// Where the square cut of a wide painting is, made around its sight.
  /// `cut=2` keeps phones from showing an older cut they saved.
  static final _square = Expando<String>();

  /// [images] for a box about as tall as it is wide: square cuts first.
  static List<ImageProvider> squared(List<ImageProvider> images) => [
    for (final i in images) ...[if (_square[i] case final url?) network(url), i],
  ];

  /// Cut out along its edge. The last part of the address keeps phones from
  /// showing an older copy that was drawn on white.
  static String sticker(String name) => '${_storage}top_cities%2F${legacySnake(name)}.png?alt=media&cut=1';

  /// The cities with a sticker of their own: the names of the files on the
  /// server, from `assets/trips/stickers.txt`. Empty until [loadStickers].
  @visibleForTesting
  static Set<String> stickers = const {};

  static Future<void>? _stickers;

  static Future<void> loadStickers() {
    if (stickers.isNotEmpty) return Future.value();
    return _stickers ??= () async {
      try {
        final text = await rootBundle.loadString('assets/trips/stickers.txt', cache: false);
        if (stickers.isEmpty) {
          stickers = text.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toSet();
        }
      } catch (e) {
        debugPrint('stickers.txt: $e');
      } finally {
        _stickers = null;
      }
    }();
  }

  static bool hasSticker(String name) => stickers.isEmpty || stickers.contains(legacySnake(name));

  /// The sticker of [name], cut out of its painting where it has none of its own.
  static ImageProvider stickerImage(String name, {String? iso}) {
    if (stickers.isEmpty) unawaited(loadStickers());
    final place = TripPlaces.find(name, iso);
    if (place == null && hasSticker(name)) return network(sticker(name));
    // Without a country, a place such as Petra wins over an unknown town.
    final land = iso ?? TripPlaces.named(name)?.countryIsoA2;
    final wide = painting(name, iso: land, thumb: true);
    return wide == null ? network(sticker(name)) : PaintedSticker(squared([wide]));
  }

  static ImageProvider? photo(String path) {
    final file = photoFile(path);
    return file.existsSync() ? FileImage(file) : null;
  }

  /// Whether the traveller's own photo comes first. The paintings are wide, so
  /// they are never shown taller than a square; photos may be.
  static bool isPhoto(List<ImageProvider> images) => images.firstOrNull is FileImage;

  /// The picture the traveller chose for a city.
  static ImageProvider? chosen(TripStopNote? note) => switch (note?.cover) {
    final path? => photo(path),
    null => null,
  };

  /// Sights of a city, for when it has no painting.
  static List<ImageProvider> sights(TripStop stop) => [
    if (stop.point case final p?)
      for (final l in TripLandmarks.near(p, iso3: PlaceIndex.iso3(stop.iso)))
        for (final u in landmarkImageUrlCandidates(l)) network(u),
  ];

  /// What to show for [stop], best first.
  static List<ImageProvider> stop(TripStop stop, {TripStopNote? note, bool thumb = false}) => [
    ?chosen(note),
    if (note != null)
      for (final p in note.photos.take(1)) ?photo(p),
    ?painting(stop.name, iso: stop.iso, thumb: thumb),
  ];

  /// What the pin of a city shows.
  static List<ImageProvider> pin(TripStop stop, [TripStopNote? note]) => [
    ?chosen(note),
    ?painting(stop.name, iso: stop.iso, thumb: true),
    if (note != null)
      for (final p in note.photos.take(1)) ?photo(p),
  ];

  /// The pictures of the whole trip, each with its fallbacks; no city twice.
  static List<TripPic> trip(TripLogEntry entry, TripFacts facts) {
    final photos = [
      for (final p in entry.photos) ?photo(p),
      for (final n in entry.stops.values)
        for (final p in n.photos) ?photo(p),
    ];
    // The longest stay stands for the trip.
    final stops = [...facts.stops]..sort((a, b) => (b.nights ?? 0).compareTo(a.nights ?? 0));
    return [
      for (final p in photos) (images: [p], flag: null),
      for (final name in {for (final s in stops) s.name})
        if (stops.firstWhere((s) => s.name == name) case final s)
          if ((images: [?chosen(entry.stops[name]), ...stop(s), ...sights(s)], flag: s.iso ?? facts.flags.firstOrNull) case final art
              when art.images.isNotEmpty || art.flag != null)
            art,
    ];
  }

  static Map<String, List<ImageProvider>> pins(TripLogEntry entry, TripFacts facts) => {
    for (final s in facts.stops) s.name: [...pin(s, entry.stops[s.name]), ...sights(s)],
  };
}

/// A picture with its fallbacks, and the flag to show when none loads.
typedef TripPic = ({List<ImageProvider> images, String? flag});

/// Shows the first of [sources] that loads, else [flag], else [fallback].
class ArtImage extends StatelessWidget {
  const ArtImage(this.sources, {super.key, this.width, this.height, this.decode, this.flag, this.fallback, this.alignment = Alignment.center, this.square = false});

  final List<ImageProvider> sources;
  final double? width, height;

  /// Decoded width in pixels.
  final int? decode;
  /// Two-letter code of a country.
  final String? flag;
  final Widget? fallback;
  final Alignment alignment;

  /// Whether the box is about square, for the square cuts of the paintings.
  final bool square;

  @override
  Widget build(BuildContext context) => _try(0, square ? TripArt.squared(sources) : sources);

  Widget _try(int i, List<ImageProvider> sources) {
    if (i >= sources.length) return _flag() ?? fallback ?? _blank();
    return Image(
      key: ValueKey(sources[i]),
      image: ResizeImage.resizeIfNeeded(decode, null, sources[i]),
      width: width,
      height: height,
      fit: BoxFit.cover,
      alignment: alignment,
      gaplessPlayback: true,
      frameBuilder: (_, child, frame, sync) => sync
          ? child
          : Stack(
              fit: StackFit.passthrough,
              children: [
                // The best picture failed: no grey while the others are tried.
                if (frame == null) (i > 0 ? _flag() : null) ?? _blank(),
                AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 260),
                  child: child,
                ),
              ],
            ),
      errorBuilder: (_, _, _) => _try(i + 1, sources),
    );
  }

  Widget? _flag() => flag?.length == 2 ? SizedBox(width: width, height: height, child: TripFlagCover(flag!)) : null;

  Widget _blank() => SizedBox(
    width: width,
    height: height,
    child: const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFDCE6F2), Color(0xFFC3D2E4)],
        ),
      ),
    ),
  );
}

/// A wide picture shown as a square, going on above and below in the colours of
/// its edges, darker where words stand on it.
class SquareArt extends StatelessWidget {
  const SquareArt(this.picture, {super.key, this.top = 0, this.words = 200});

  final Widget picture;

  /// Where the picture starts, and the least height kept under it for words.
  final double top, words;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final side = math.max(math.min(w, h - top - words), 1.0), end = top + side;
      Widget at(double top, double height, Widget child) => Positioned(top: top, left: 0, width: w, height: height, child: child);
      // The outer [part] of the picture, upside down and stretched over [height].
      Widget edge(double from, double height, double part, Alignment seam) => at(from, height, ClipRect(
        child: OverflowBox(
          minHeight: side,
          maxHeight: side,
          alignment: seam,
          child: Transform(
            alignment: seam,
            transform: Matrix4.diagonal3Values(1, height / (side * part), 1),
            child: Transform.flip(flipY: true, child: picture),
          ),
        ),
      ));
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.mirror),
              child: Stack(
                children: [
                  if (top > 0) edge(0, top, .12, Alignment.bottomCenter),
                  at(top, side, picture),
                  if (h > end) edge(end, h - end, .16, Alignment.topCenter),
                ],
              ),
            ),
          ),
          at(top, side, ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [top > 0 ? const Color(0x00FFFFFF) : Colors.white, Colors.white, Colors.white, const Color(0x00FFFFFF)],
              stops: const [0, .16, .78, 1],
            ).createShader(rect),
            child: picture,
          )),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const [Color(0x80081220), Color(0x00081220), Color(0x00081220), Color(0x80081220), Color(0xCC081220)],
                stops: [0, .17, ((top + side * .72) / h).clamp(.18, .9), (end * 1.04 / h).clamp(.2, .95), 1],
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// A flag that fills its box. Where the box is too tall or too wide for one,
/// the flag lies whole on a blur of itself.
class TripFlagCover extends StatelessWidget {
  const TripFlagCover(this.iso, {super.key});

  final String iso;

  static Widget _fill(String iso) => ClipRect(
    child: FittedBox(
      fit: BoxFit.cover,
      child: CountryFlag.fromCountryCode(iso, theme: const ImageTheme(width: 160, height: 120)),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, shape = w / box.maxHeight;
      if (!shape.isFinite || shape > .7 && shape < 1.7) {
        return DecoratedBox(
          // White flags need an edge on a white page.
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(border: Border.all(color: const Color(0x1A000000))),
          child: SizedBox.expand(child: _fill(iso)),
        );
      }
      final width = math.min(w * .62, box.maxHeight * .62 * 4 / 3);
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 26, sigmaY: 26, tileMode: TileMode.mirror), child: _fill(iso))),
          const ColoredBox(color: Color(0x4D0B1A2C)),
          Center(
            child: Container(
              width: width,
              height: width * .75,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(width * .06),
                boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 24, offset: Offset(0, 10))],
              ),
              child: _fill(iso),
            ),
          ),
        ],
      );
    },
  );
}

/// Round flag; looks the same on every phone, unlike flag emoji.
class TripFlag extends StatelessWidget {
  const TripFlag(this.iso, {super.key, this.size = 20, this.ring = Colors.white});

  final String iso;
  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * .07),
    decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
    child: DecoratedBox(
      // Flags that end in white still need an edge.
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0x1F000000)),
      ),
      child: iso.length == 2
          ? CountryFlag.fromCountryCode(
              iso,
              theme: ImageTheme(width: size, height: size, shape: const Circle()),
            )
          : null,
    ),
  );
}

/// Flags overlapping like coins; the rest as "+3".
class TripFlags extends StatelessWidget {
  const TripFlags(this.flags, {super.key, this.size = 22, this.max = 5, this.ring = Colors.white, this.restColor});

  final List<String> flags;
  final double size;
  final int max;
  final Color ring;
  final Color? restColor;

  @override
  Widget build(BuildContext context) {
    final shown = flags.take(max).toList();
    final rest = flags.length - shown.length;
    final step = size * .74;
    if (shown.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size + step * (shown.length - 1),
          height: size,
          child: Stack(
            children: [
              for (final (i, f) in shown.indexed)
                PositionedDirectional(start: i * step, child: TripFlag(f, size: size, ring: ring)),
            ],
          ),
        ),
        if (rest > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Text('+${tripNumber(rest)}', style: TripText.meta.copyWith(color: restColor)),
          ),
      ],
    );
  }
}

/// The cover of a trip: its pictures with the route beside them.
class TripCollage extends StatelessWidget {
  const TripCollage({super.key, required this.entry, required this.facts, this.gap = 3});

  final TripLogEntry entry;
  final TripFacts facts;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final images = TripArt.trip(entry, facts);
    // One city: its picture says it all, and a map would show a single dot.
    final alone = images.isNotEmpty && {for (final s in facts.stops) s.name}.length == 1;
    final mapped = facts.mapped;
    final map = alone || mapped.isEmpty
        ? null
        : IgnorePointer(
            child: TripMap(stops: mapped, dots: true, labels: false, credit: false, padding: const EdgeInsets.all(20)),
          );
    final side = alone ? const <Widget>[] : <Widget>[
      // Alone in this narrow column a painting would lose most of itself.
      if (images.length > 2 || images.length > 1 && (map != null || TripArt.isPhoto(images[1].images)))
        ArtImage(images[1].images, square: map != null, flag: images[1].flag, decode: 500),
      ?map,
      if (map == null && images.length > 2) ArtImage(images[2].images, flag: images[2].flag, decode: 500),
    ];
    final main = images.isEmpty
        ? map ?? const TripBlankCover()
        : ArtImage(images.first.images, square: side.isNotEmpty, flag: images.first.flag, decode: 1000, fallback: const TripBlankCover());
    if (images.isEmpty || side.isEmpty) return SizedBox.expand(child: main);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 21, child: main),
        SizedBox(width: gap),
        Expanded(
          flex: 10,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, w) in side.indexed) ...[
                if (i > 0) SizedBox(height: gap),
                Expanded(child: w),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class TripBlankCover extends StatelessWidget {
  const TripBlankCover({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE9EEF5), Color(0xFFD5DFEB)],
      ),
    ),
    child: Center(child: Icon(Icons.auto_stories_outlined, color: Color(0xFF9AAABD), size: 40)),
  );
}

/// The rounded picture of a stop with its number on the corner.
class TripThumb extends StatelessWidget {
  const TripThumb({super.key, required this.stop, this.note, this.size = 56, this.selected = false});

  final TripStop stop;
  final TripStopNote? note;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(size * .28),
          child: ArtImage(
            [...TripArt.stop(stop, note: note, thumb: true), ...TripArt.sights(stop)],
            square: true,
            decode: 200,
            fallback: ColoredBox(
              color: tripPaper,
              child: Center(
                child: stop.iso == null
                    ? const Icon(Icons.place_outlined, color: tripMuted)
                    : TripFlag(stop.iso!, size: size * .5),
              ),
            ),
          ),
        ),
        // The stop that is open on the map.
        IgnorePointer(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * .28),
              border: Border.all(color: selected ? tripAccent : const Color(0x00FF5A36), width: 3),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Photos in one block: the more there are, the smaller the later ones.
class TripMosaic extends StatelessWidget {
  const TripMosaic({super.key, required this.photos, this.radius = 18, this.gap = 4});

  /// Paths of photos on this phone.
  final List<String> photos;
  final double radius, gap;

  @override
  Widget build(BuildContext context) {
    final files = [for (final p in photos) ?TripArt.photo(p)];
    if (files.isEmpty) return const SizedBox.shrink();
    Widget cell(int i) => Semantics(
      button: true,
      label: '${tr('Photo')} ${tripNumber(i + 1)}',
      child: GestureDetector(
      onTap: () => _open(context, files, i),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ArtImage([files[i]], decode: files.length == 1 ? 1080 : 700),
          if (i == 3 && files.length > 4)
            ColoredBox(
              color: const Color(0x73000000),
              child: Center(
                child: Text('+${tripNumber(files.length - 4)}',
                    style: TripText.section.copyWith(color: Colors.white)),
              ),
            ),
        ],
      ),
      ),
    );
    Widget row(List<Widget> c) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, w) in c.indexed) ...[if (i > 0) SizedBox(width: gap), Expanded(child: w)],
      ],
    );
    Widget column(List<Widget> c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, w) in c.indexed) ...[if (i > 0) SizedBox(height: gap), Expanded(child: w)],
      ],
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: files.length == 1 ? 1.6 : 1.75,
        child: switch (files.length) {
          1 => cell(0),
          2 => row([cell(0), cell(1)]),
          3 => row([cell(0), column([cell(1), cell(2)])]),
          _ => row([cell(0), column([cell(1), row([cell(2), cell(3)])])]),
        },
      ),
    );
  }

  static void _open(BuildContext context, List<ImageProvider> images, int first) => Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (context, _, _) => _MosaicViewer(images: images, initialPage: first),
    ),
  );
}

class _MosaicViewer extends StatefulWidget {
  const _MosaicViewer({required this.images, required this.initialPage});

  final List<ImageProvider> images;
  final int initialPage;

  @override
  State<_MosaicViewer> createState() => _MosaicViewerState();
}

class _MosaicViewerState extends State<_MosaicViewer> {
  late final PageController _controller = PageController(initialPage: widget.initialPage);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      children: [
        PageView(
          controller: _controller,
          children: [
            for (final i in widget.images)
              InteractiveViewer(maxScale: 5, child: Center(child: Image(image: i, fit: BoxFit.contain))),
          ],
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              style: IconButton.styleFrom(backgroundColor: const Color(0x80000000)),
              tooltip: tr('Close'),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A small rounded picture, or [icon] when there is none.
class TripPicture extends StatelessWidget {
  const TripPicture({super.key, required this.icon, this.urls = const [], this.size = 52});

  final IconData icon;
  final List<String> urls;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .28),
    child: SizedBox.square(
      dimension: size,
      child: ArtImage(
        [for (final u in urls) TripArt.network(u)],
        decode: 200,
        fallback: ColoredBox(color: tripPaper, child: Icon(icon, size: size * .44, color: tripInk)),
      ),
    ),
  );
}
