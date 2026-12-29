import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/utils/landmark_aliases.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:provider/provider.dart';

const _sky = Color(0xFF060A22);
const _midSky = Color(0xFF0F1540);
const _horizon = Color(0xFF1D1A45);
const _street = Color(0xFF6E63B4);
const _gold = Color(0xFFFFD27A);
const _lamp = Color(0xFFFFB75A);
const _dim = Color(0xFF8D97C4);
const _ink = Color(0xFFEEF0FF);

class _View {
  const _View(
    this.landmark,
    this.name,
    this.city,
    this.country,
    this.art,
    this.aspect, [
    this.waterline = 1,
  ]);

  final String landmark, name, city, country, art;

  /// Width / height of the cut-out, and how far down it the street runs
  /// (below that is the reflection in the water).
  final double aspect, waterline;

  String get landmarkName => canonicalLandmarkName(landmark);
}

const _views = [
  _View(
    'Victoria Peak',
    'Victoria Peak',
    'Hong Kong',
    'HK',
    'victoria_peak',
    560 / 325,
  ),
  _View('Eiffel Tower', 'Eiffel Tower', 'Paris', 'FR', 'eiffel_tower', 306 / 560),
  _View(
    'Empire State Building',
    'Empire State',
    'New York',
    'US',
    'empire_state',
    246 / 560,
  ),
  _View('The Bund', 'The Bund', 'Shanghai', 'CN', 'the_bund', 560 / 447, .746),
  _View(
    'Burj Khalifa',
    'Burj Khalifa',
    'Dubai',
    'AE',
    'burj_khalifa',
    282 / 560,
  ),
  _View('Marina Bay', 'Marina Bay', 'Singapore', 'SG', 'marina_bay', 560 / 374),
  _View(
    'Sydney Harbour',
    'Sydney Harbour',
    'Sydney',
    'AU',
    'sydney_harbour',
    560 / 388,
    .723,
  ),
  _View('Tokyo Tower', 'Tokyo Tower', 'Tokyo', 'JP', 'tokyo_tower', 325 / 560),
  _View(
    "Fisherman's Bastion",
    "Fisherman's Bastion",
    'Budapest',
    'HU',
    'fishermans_bastion',
    560 / 451,
  ),
  _View(
    'Sugarloaf Mountain',
    'Sugarloaf',
    'Rio de Janeiro',
    'BR',
    'sugarloaf',
    560 / 429,
    .889,
  ),
];

/// How many places stand on each stretch of the zigzag street.
const _rows = [3, 3, 2, 2];

/// Ten great night views along one winding street: visit one to light it up.
class TopNightViewsScreen extends StatefulWidget {
  const TopNightViewsScreen({super.key});

  static final landmarkNames = List<String>.unmodifiable(
    _views.map((view) => view.landmarkName),
  );

  @override
  State<TopNightViewsScreen> createState() => _TopNightViewsScreenState();
}

class _TopNightViewsScreenState extends State<TopNightViewsScreen> {
  final _adding = <String>{};

  void _open(_View view, Landmark? landmark) {
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, const Color(0xFF3D4A8C));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('${view.name} details not found in database', entities: [view.name]))),
    );
  }

  Future<void> _addVisit(Landmark landmark) async {
    final provider = context.read<LandmarksProvider>();
    if (provider.visitedLandmarks.contains(landmark.name) ||
        !_adding.add(landmark.name)) {
      return;
    }
    setState(() {});
    try {
      await provider.addVisitDate(landmark.name);
    } finally {
      _adding.remove(landmark.name);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<LandmarksProvider>();
    final names = TopNightViewsScreen.landmarkNames;
    final landmarks = {
      for (final landmark in provider.allLandmarks)
        if (names.contains(landmark.name)) landmark.name: landmark,
    };
    final visits = provider.visitedLandmarks;

    return Scaffold(
      backgroundColor: _sky,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_sky, _midSky, _horizon],
            stops: [0, .6, 1],
          ),
        ),
        child: CustomPaint(
          painter: const _Stars(),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Header(
                          visited: names.where(visits.contains).length,
                          total: _views.length,
                          onShare: () => TopPickShare.share(
                            context,
                            name: 'night_views',
                            title: tr('World Night Views'),
                            background: _sky,
                            builder: (context) => DecoratedBox(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [_sky, _midSky, _horizon],
                                  stops: [0, .6, 1],
                                ),
                              ),
                              child: CustomPaint(
                                painter: const _Stars(),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _Header(
                                      visited: names
                                          .where(visits.contains)
                                          .length,
                                      total: _views.length,
                                    ),
                                    _buildStreet(
                                      context,
                                      420,
                                      landmarks,
                                      visits,
                                    ),
                                    const TopPickSignature(color: _dim),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        _buildStreet(
                          context,
                          constraints.maxWidth,
                          landmarks,
                          visits,
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStreet(
    BuildContext context,
    double width,
    Map<String, Landmark> landmarks,
    Set<String> visits,
  ) {
    const side = 10.0;
    final scaler = MediaQuery.textScalerOf(context);
    // Name, city and the visit button.
    final labelHeight = scaler.scale(12.5) * 1.3 + scaler.scale(10) * 1.3 + 36;
    final children = <Widget>[];
    final streets = <double>[];
    var top = 0.0;
    var index = 0;

    for (var row = 0; row < _rows.length; row++) {
      final count = _rows[row];
      final slot = (width - side * 2) / count;
      final artHeight = count == 3 ? slot * 1.3 : slot * .84;
      final street = top + artHeight + 8;
      final views = _views.sublist(index, index + count);
      index += count;

      Size sizeOf(_View view) {
        final maxWidth = slot - 8;
        final w = math.min(maxWidth, artHeight * view.aspect);
        return Size(w, w / view.aspect);
      }

      final below = views.fold<double>(
        0,
        (most, view) =>
            math.max(most, sizeOf(view).height * (1 - view.waterline)),
      );
      final labelTop = street + below + 5;
      streets.add(street);

      for (var i = 0; i < count; i++) {
        final view = views[i];
        // The street turns back on itself, so every other row runs leftwards.
        final column = row.isOdd ? count - 1 - i : i;
        final left = side + column * slot;
        final size = sizeOf(view);
        final landmark = landmarks[view.landmarkName];
        final visited = visits.contains(view.landmarkName);
        void open() => _open(view, landmark);

        children.add(
          Positioned(
            left: left + (slot - size.width) / 2,
            top: street - size.height * view.waterline,
            width: size.width,
            height: size.height,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: open,
              child: _NightArt(
                key: ValueKey(view.art),
                view: view,
                lit: visited,
              ),
            ),
          ),
        );
        children.add(
          Positioned(
            left: left,
            top: labelTop,
            width: slot,
            height: labelHeight,
            child: _Label(
              view: view,
              visited: visited,
              onOpen: open,
              onVisit: landmark == null || _adding.contains(view.landmarkName)
                  ? null
                  : visited
                  ? open
                  : () => _addVisit(landmark),
            ),
          ),
        );
      }
      top = labelTop + labelHeight + 6;
    }

    return SizedBox(
      height: top,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _StreetPainter(streets)),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.visited, required this.total, this.onShare});

  final int visited, total;
  final Future<void> Function()? onShare;

  @override
  Widget build(BuildContext context) {
    final canPop = !TopPickCapture.of(context) && Navigator.canPop(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        canPop ? 2 : 18,
        8,
        onShare == null ? 16 : 4,
        20,
      ),
      child: Row(
        children: [
          if (canPop) const BackButton(color: _ink),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tr('World Night Views'),
                      style: const TextStyle(
                        color: _ink,
                        fontFamily: 'Georgia',
                        fontFamilyFallback: ['serif'],
                        fontSize: 22,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  tr('One street, ten views. Light it up.'),
                  style: const TextStyle(color: _dim, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            label: '$visited / $total ${tr('Visited')}',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$visited',
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 22,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: _lamp, blurRadius: 12)],
                  ),
                ),
                Text(
                  tr('of $total lit'),
                  style: const TextStyle(color: _dim, fontSize: 11),
                ),
              ],
            ),
          ),
          if (onShare != null)
            TopPickShareButton(color: _ink, onShare: onShare!),
        ],
      ),
    );
  }
}

/// A landmark in the dark; switching it on flickers like a lamp warming up.
class _NightArt extends StatefulWidget {
  const _NightArt({super.key, required this.view, required this.lit});

  final _View view;
  final bool lit;

  @override
  State<_NightArt> createState() => _NightArtState();
}

class _NightArtState extends State<_NightArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _switch;

  static final _flicker = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: .7), weight: 12),
    TweenSequenceItem(tween: Tween(begin: .7, end: .12), weight: 10),
    TweenSequenceItem(tween: Tween(begin: .12, end: .9), weight: 14),
    TweenSequenceItem(tween: Tween(begin: .9, end: .45), weight: 10),
    TweenSequenceItem(
      tween: Tween(begin: .45, end: 1.0).chain(
        CurveTween(curve: Curves.easeOut),
      ),
      weight: 54,
    ),
  ]);

  @override
  void initState() {
    super.initState();
    _switch = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
      value: widget.lit ? 1 : 0,
    );
  }

  @override
  void didUpdateWidget(_NightArt old) {
    super.didUpdateWidget(old);
    if (widget.lit == old.lit) return;
    if (widget.lit && !MediaQuery.disableAnimationsOf(context)) {
      _switch.forward(from: 0);
    } else {
      _switch.value = widget.lit ? 1 : 0;
    }
  }

  @override
  void dispose() {
    _switch.dispose();
    super.dispose();
  }

  Widget _image(String state) => Image.asset(
    'assets/top_night_views/${widget.view.art}_$state.webp',
    fit: BoxFit.fill,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );

  @override
  Widget build(BuildContext context) {
    final off = _image('off');
    if (!widget.lit) return off;
    final on = _image('lit');
    final halo = RepaintBoundary(
      child: ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: 7,
          sigmaY: 7,
          tileMode: TileMode.decal,
        ),
        child: on,
      ),
    );
    return AnimatedBuilder(
      animation: _switch,
      builder: (context, _) {
        final power = _flicker.transform(_switch.value);
        // The halo flares as the lamps catch, then settles.
        final flare = math.sin(_switch.value * math.pi);
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              left: -14,
              right: -14,
              top: -10,
              bottom: -6,
              child: Opacity(
                opacity: power,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: .5,
                      colors: [Color(0x40FFC464), Color(0x00FFC464)],
                    ),
                  ),
                ),
              ),
            ),
            if (power < 1) off,
            Opacity(
              opacity: (power * .65 + flare * .35).clamp(0, 1),
              child: halo,
            ),
            Opacity(opacity: power, child: on),
          ],
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({
    required this.view,
    required this.visited,
    required this.onOpen,
    required this.onVisit,
  });

  final _View view;
  final bool visited;
  final VoidCallback onOpen;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) {
    final name = view.name;
    return Column(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Opacity(
                        opacity: visited ? 1 : .7,
                        child: Semantics(
                          label: view.country,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(1.5),
                            child: SizedBox(
                              width: 14,
                              height: 9.5,
                              child: CountryFlag.fromCountryCode(view.country),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        name,
                        style: TextStyle(
                          color: visited ? _gold : _dim,
                          fontSize: 12.5,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  view.city,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: (visited ? _gold : _dim).withValues(alpha: .7),
                    fontSize: 10,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (TopPickCapture.of(context))
          SizedBox(
            height: 32,
            child: visited
                ? const Icon(
                    Icons.check_circle_rounded,
                    size: 20,
                    color: _gold,
                  )
                : null,
          )
        else
          IconButton(
          onPressed: onVisit,
          tooltip: '${tr(visited ? 'Visited' : 'Add Visit')} · $name',
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 32),
            fixedSize: const Size(48, 32),
            padding: EdgeInsets.zero,
            foregroundColor: visited ? _gold : _dim,
            disabledForegroundColor: _street,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(
            visited
                ? Icons.check_circle_rounded
                : Icons.add_circle_outline_rounded,
            size: 20,
          ),
        ),
      ],
    );
  }
}

/// The one unbroken street, turning at alternate edges of the screen.
class _StreetPainter extends CustomPainter {
  const _StreetPainter(this.streets);

  final List<double> streets;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 4.0, turn = Radius.circular(12);
    final path = Path()..moveTo(0, streets.first);
    for (var i = 0; i < streets.length; i++) {
      final y = streets[i];
      final rightwards = i.isEven;
      if (i == streets.length - 1) {
        path.lineTo(rightwards ? size.width : 0, y);
        break;
      }
      final next = streets[i + 1];
      final edge = rightwards ? size.width - inset : inset;
      final back = rightwards ? -12.0 : 12.0;
      path
        ..lineTo(edge + back, y)
        ..arcToPoint(
          Offset(edge, y + 12),
          radius: turn,
          clockwise: rightwards,
        )
        ..lineTo(edge, next - 12)
        ..arcToPoint(
          Offset(edge + back, next),
          radius: turn,
          clockwise: rightwards,
        );
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = _street.withValues(alpha: .7);
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(_StreetPainter old) => true;
}

class _Stars extends CustomPainter {
  const _Stars();

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 46; i++) {
      canvas.drawCircle(
        Offset(
          (i * 97 + 31) % 386 / 386 * size.width,
          30 + (i * i * 53 + 51) % 800 / 844 * size.height,
        ),
        i % 7 == 0 ? 1.1 : .6,
        Paint()..color = Colors.white.withValues(alpha: .15 + (i % 5) * .09),
      );
    }
  }

  @override
  bool shouldRepaint(_Stars old) => false;
}
