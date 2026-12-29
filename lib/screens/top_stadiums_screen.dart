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

const _night = Color(0xFF0E1330);
const _board = Color(0xFF05070F);
const _steel = Color(0xFF39426E);
const _amber = Color(0xFFFFC94D);
const _warm = Color(0xFFFFE7B0);
const _dim = Color(0xFF7A83AE);
const _sub = Color(0xFFAAB3DA);

/// An unvisited stadium is the same model with every light switched off.
const _lightsOff = ColorFilter.matrix([
  .181, .608, .061, 0, 0, //
  .181, .608, .061, 0, 0,
  .181, .608, .061, 0, 0,
  0, 0, 0, .7, 0,
]);

class _Stadium {
  const _Stadium(this.landmark, this.name, this.city, this.country, this.art);

  final String landmark, name, city, country, art;

  String get landmarkName => canonicalLandmarkName(landmark);
}

const _stadiums = [
  _Stadium('Wembley Stadium', 'Wembley', 'London', 'GB', 'wembley'),
  _Stadium('Camp Nou', 'Camp Nou', 'Barcelona', 'ES', 'camp_nou'),
  _Stadium('Maracanã', 'Maracanã', 'Rio de Janeiro', 'BR', 'maracana'),
  _Stadium('Santiago Bernabeu', 'Bernabéu', 'Madrid', 'ES', 'bernabeu'),
  _Stadium('Old Trafford', 'Old Trafford', 'Manchester', 'GB', 'old_trafford'),
  _Stadium('San Siro', 'San Siro', 'Milan', 'IT', 'san_siro'),
  _Stadium('Anfield', 'Anfield', 'Liverpool', 'GB', 'anfield'),
  _Stadium('Estadio Azteca', 'Azteca', 'Mexico City', 'MX', 'azteca'),
  _Stadium('Allianz Arena', 'Allianz Arena', 'Munich', 'DE', 'allianz'),
  _Stadium('La Bombonera', 'La Bombonera', 'Buenos Aires', 'AR', 'bombonera'),
];

/// Ten great football grounds: the ones you have been to are floodlit.
class TopStadiumsScreen extends StatefulWidget {
  const TopStadiumsScreen({super.key});

  static final landmarkNames = List<String>.unmodifiable(
    _stadiums.map((stadium) => stadium.landmarkName),
  );

  @override
  State<TopStadiumsScreen> createState() => _TopStadiumsScreenState();
}

class _TopStadiumsScreenState extends State<TopStadiumsScreen> {
  final _adding = <String>{};

  void _open(_Stadium stadium, Landmark? landmark) {
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, const Color(0xFF3D4A8C));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('${stadium.name} details not found in database', entities: [stadium.name])),
      ),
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
    final names = TopStadiumsScreen.landmarkNames;
    final landmarks = {
      for (final landmark in provider.allLandmarks)
        if (names.contains(landmark.name)) landmark.name: landmark,
    };
    final visits = provider.visitedLandmarks;

    Widget list(BuildContext context, {bool picture = false}) => LayoutBuilder(
      builder: (context, constraints) {
        const padding = 10.0;
        const gap = 8.0;
        final width = constraints.maxWidth;
        final columns = width >= 880
            ? 4
            : width >= 590
            ? 3
            : 2;
        final cardWidth = (width - padding * 2 - gap * (columns - 1)) / columns;
        final artHeight = cardWidth * .66 + 12;
        final labelHeight =
            MediaQuery.textScalerOf(context).scale(23) * 1.3 + 6;
        return CustomScrollView(
          shrinkWrap: picture,
          primary: !picture,
          slivers: [
            SliverToBoxAdapter(
              child: _Scoreboard(
                title: tr('Football Stadiums'),
                visited: names.where(visits.contains).length,
                total: _stadiums.length,
                onShare: () => TopPickShare.share(
                  context,
                  name: 'stadiums',
                  title: tr('Football Stadiums'),
                  background: _night,
                  builder: (context) => Column(
                    children: [
                      list(context, picture: true),
                      const TopPickSignature(color: _sub),
                    ],
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                padding,
                4,
                padding,
                picture ? 0 : 16,
              ),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: gap,
                  mainAxisSpacing: 6,
                  mainAxisExtent: artHeight + labelHeight,
                ),
                itemCount: _stadiums.length,
                itemBuilder: (context, index) {
                  final stadium = _stadiums[index];
                  final landmark = landmarks[stadium.landmarkName];
                  final visited = visits.contains(stadium.landmarkName);
                  void open() => _open(stadium, landmark);
                  return _StadiumTile(
                    stadium: stadium,
                    artHeight: artHeight,
                    visited: visited,
                    onOpen: open,
                    onVisit:
                        landmark == null ||
                            _adding.contains(stadium.landmarkName)
                        ? null
                        : visited
                        ? open
                        : () => _addVisit(landmark),
                  );
                },
              ),
            ),
          ],
        );
      },
    );

    return Scaffold(
      backgroundColor: _night,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: Builder(builder: list),
          ),
        ),
      ),
    );
  }
}

class _StadiumTile extends StatelessWidget {
  const _StadiumTile({
    required this.stadium,
    required this.artHeight,
    required this.visited,
    required this.onOpen,
    required this.onVisit,
  });

  final _Stadium stadium;
  final double artHeight;
  final bool visited;
  final VoidCallback onOpen;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) {
    final name = stadium.name;
    final art = Image.asset(
      'assets/top_stadiums/${stadium.art}.webp',
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: artHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (visited)
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              radius: .5,
                              colors: [Color(0x66FFD078), Color(0x00FFD078)],
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(2, 12, 2, 2),
                        child: visited
                            ? art
                            : ColorFiltered(
                                colorFilter: _lightsOff,
                                child: art,
                              ),
                      ),
                    ],
                  ),
                ),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: visited ? _warm : _dim,
                    fontSize: 13,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Opacity(
                      opacity: visited ? 1 : .65,
                      child: Semantics(
                        label: stadium.country,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(1.5),
                          child: SizedBox(
                            width: 15,
                            height: 10,
                            child: CountryFlag.fromCountryCode(stadium.country),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        stadium.city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: visited ? _warm : _dim,
                          fontSize: 10,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (!TopPickCapture.of(context) || visited)
              Positioned(
                right: 0,
                top: 0,
                child: IconButton(
                  onPressed: onVisit,
                  tooltip: '${tr(visited ? 'Visited' : 'Add Visit')} · $name',
                  style: IconButton.styleFrom(
                    minimumSize: const Size(36, 36),
                    padding: EdgeInsets.zero,
                    foregroundColor: visited ? _amber : _dim,
                    disabledForegroundColor: _steel,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    visited
                        ? Icons.check_circle_rounded
                        : Icons.add_circle_outline_rounded,
                    size: 19,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The title as a matchday scoreboard between two floodlight masts.
class _Scoreboard extends StatelessWidget {
  const _Scoreboard({
    required this.title,
    required this.visited,
    required this.total,
    this.onShare,
  });

  final String title;
  final int visited, total;
  final Future<void> Function()? onShare;

  @override
  Widget build(BuildContext context) {
    final word = title.toUpperCase();
    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _Floodlights())),
        Padding(
          padding: const EdgeInsets.fromLTRB(46, 14, 46, 10),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 320),
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 9),
                decoration: BoxDecoration(
                  color: _board,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _steel, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33FFC94D), blurRadius: 22),
                  ],
                ),
                child: Column(
                  children: [
                    Semantics(
                      header: true,
                      label: title,
                      excludeSemantics: true,
                      child: Column(
                        children: [
                          // A long name takes one board line per word.
                          for (final line
                              in _Lamps.supports(word)
                                  ? word.split(' ')
                                  : [word])
                            SizedBox(
                              height: line == word ? 34 : 30,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _Lamps.supports(line)
                                    ? _Lamps(
                                        line,
                                        pitch: line == word ? 5 : 3.8,
                                        color: _amber,
                                      )
                                    // Scripts the lamp font lacks stay readable.
                                    : Text(
                                        line,
                                        style: const TextStyle(
                                          color: _amber,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 3,
                                          shadows: [
                                            Shadow(
                                              color: _amber,
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 7),
                      child: Divider(height: 1, color: _steel),
                    ),
                    Semantics(
                      label: '$visited / $total ${tr('Visited')}',
                      excludeSemantics: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              tr('Visited').toUpperCase(),
                              style: const TextStyle(
                                color: _sub,
                                fontSize: 10,
                                letterSpacing: 2.4,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 10),
                            _Lamps(
                              '$visited'.padLeft(2, '0'),
                              pitch: 2.6,
                              color: const Color(0xFF6CFF9A),
                            ),
                            const SizedBox(width: 5),
                            _Lamps('/$total', pitch: 2.6, color: _sub),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tr('FLOODLIT WHEN YOU HAVE BEEN'),
                  style: const TextStyle(
                    color: _sub,
                    fontSize: 9.5,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!TopPickCapture.of(context)) ...[
          if (Navigator.canPop(context))
            const Positioned(
              left: 0,
              top: 0,
              child: BackButton(color: Colors.white),
            ),
          if (onShare != null)
            Positioned(
              right: 0,
              top: 0,
              child: TopPickShareButton(color: Colors.white, onShare: onShare!),
            ),
        ],
      ],
    );
  }
}

/// Lettering made of stadium lamps: a 5 x 7 bulb matrix per character.
class _Lamps extends StatelessWidget {
  const _Lamps(this.text, {required this.pitch, required this.color});

  final String text;
  final double pitch;
  final Color color;

  // Each row is five bulbs, written as a base-32 digit.
  static const _glyphs = {
    'A': 'ehhvhhh', 'B': 'uhhuhhu', 'C': 'ehggghe', 'D': 'uhhhhhu',
    'E': 'vgguggv', 'F': 'vgguggg', 'G': 'ehgnhhf', 'H': 'hhhvhhh',
    'I': 'e44444e', 'J': '72222ic', 'K': 'hikokih', 'L': 'ggggggv',
    'M': 'hrllhhh', 'N': 'hhpljhh', 'O': 'ehhhhhe', 'P': 'uhhuggg',
    'Q': 'ehhhlid', 'R': 'uhhukih', 'S': 'fgge11u', 'T': 'v444444',
    'U': 'hhhhhhe', 'V': 'hhhhha4', 'W': 'hhhllla', 'X': 'hha4ahh',
    'Y': 'hha4444', 'Z': 'v1248gv', '0': 'ehjlphe', '1': '4c4444e',
    '2': 'eh1248v', '3': 'v2421he', '4': '26aiv22', '5': 'vgu11he',
    '6': '68guhhe', '7': 'v124888', '8': 'ehhehhe', '9': 'ehhf12c',
    '/': '01248g0', ' ': '0000000', //
  };

  static bool supports(String text) =>
      text.split('').every(_glyphs.containsKey);

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(pitch * (text.length * 6 - 1), pitch * 7),
    painter: _LampPainter(text, pitch, color),
  );
}

class _LampPainter extends CustomPainter {
  const _LampPainter(this.text, this.pitch, this.color);

  final String text;
  final double pitch;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final lit = Paint()..color = color;
    final off = Paint()..color = color.withValues(alpha: .11);
    final glow = Paint()
      ..color = color.withValues(alpha: .55)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, pitch * .6);
    for (var i = 0; i < text.length; i++) {
      final rows = _Lamps._glyphs[text[i]]!;
      for (var y = 0; y < 7; y++) {
        final bits = int.parse(rows[y], radix: 32);
        for (var x = 0; x < 5; x++) {
          final at = Offset((i * 6 + x + .5) * pitch, (y + .5) * pitch);
          if (bits & (16 >> x) != 0) {
            canvas.drawCircle(at, pitch * .55, glow);
            canvas.drawCircle(at, pitch * .43, lit);
          } else {
            canvas.drawCircle(at, pitch * .33, off);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_LampPainter old) =>
      text != old.text || pitch != old.pitch || color != old.color;
}

/// A mast at each edge, lamps on, throwing light across the board.
class _Floodlights extends CustomPainter {
  const _Floodlights();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final left in const [true, false]) {
      final x = left ? 23.0 : size.width - 23;
      final head = Offset(x, 56);
      final to = Offset(size.width * (left ? .62 : .38), size.height + 10);
      canvas.drawPath(
        Path()
          ..moveTo(head.dx, head.dy - 6)
          ..lineTo(to.dx + 60, to.dy)
          ..lineTo(to.dx - 60, to.dy)
          ..lineTo(head.dx, head.dy + 6)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(head, to, const [
            Color(0x4DFFF1C9),
            Color(0x00FFF1C9),
          ])
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );

      // The lattice mast.
      final steel = Paint()
        ..color = _steel
        ..strokeWidth = 1.2;
      final top = head.dy + 11, foot = size.height - 4;
      double half(double y) => 3 + 5 * (y - top) / (foot - top);
      canvas.drawLine(Offset(x - 3, top), Offset(x - 8, foot), steel);
      canvas.drawLine(Offset(x + 3, top), Offset(x + 8, foot), steel);
      var flip = false;
      for (var y = top; y + 12 <= foot; y += 12) {
        final a = flip ? 1.0 : -1.0;
        canvas.drawLine(
          Offset(x + a * half(y), y),
          Offset(x - a * half(y + 12), y + 12),
          steel,
        );
        flip = !flip;
      }

      // The lamp bank.
      final bank = Rect.fromCenter(center: head, width: 28, height: 22);
      canvas.drawCircle(
        head,
        19,
        Paint()
          ..color = const Color(0x59FFF1C9)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bank, const Radius.circular(3)),
        Paint()..color = _steel,
      );
      for (var column = -1; column <= 1; column++) {
        for (final row in const [-.5, .5]) {
          canvas.drawCircle(
            head + Offset(column * 8.5, row * 9),
            3.2,
            Paint()..color = const Color(0xFFFFF7DC),
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Floodlights old) => false;
}
