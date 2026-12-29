// lib/screens/top_public_squares_screen.dart

import 'package:collection/collection.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_masthead.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:jidoapp/widgets/visit_check.dart';
import 'package:provider/provider.dart';

const Color _kTheme = Color(0xFF6C63C7);
const Color _kVisitedGreen = Color(0xFF2E7D32);

/// Turns an unvisited diorama into a pale grey model.
const ColorFilter _kPale = ColorFilter.matrix([
  .135, .265, .050, 0, 128, //
  .135, .265, .050, 0, 128, //
  .135, .265, .050, 0, 134, //
  0, 0, 0, 1, 0,
]);

/// The great public squares, each as a small isometric diorama.
class TopPublicSquaresScreen extends StatelessWidget {
  const TopPublicSquaresScreen({super.key});

  static const List<(String, String, String)> _squares = [
    ('Times Square', 'New York', 'US'),
    ('Red Square', 'Moscow', 'RU'),
    ('Tiananmen Square', 'Beijing', 'CN'),
    ("St. Mark's Square", 'Venice', 'IT'),
    ('Place de la Concorde', 'Paris', 'FR'),
    ('Plaza Mayor', 'Madrid', 'ES'),
    ('Piazza del Duomo', 'Milan', 'IT'),
    ("St. Peter's Square", 'Vatican', 'VA'),
    ('Trafalgar Square', 'London', 'GB'),
    ('Grand Place', 'Brussels', 'BE'),
  ];

  void _open(BuildContext context, String name) {
    final landmark = context
        .read<LandmarksProvider>()
        .allLandmarks
        .firstWhereOrNull((l) => l.name == name);
    if (landmark != null) {
      showLandmarkDetailSheet(context, landmark, _kTheme);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('$name details not found in database', entities: [name]))));
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final visited = context.watch<LandmarksProvider>().visitedLandmarks;
    final count = _squares.where((s) => visited.contains(s.$1)).length;

    const background = Color(0xFFEDF0FF);
    Widget list(BuildContext context, {bool picture = false}) =>
        CustomScrollView(
          shrinkWrap: picture,
          primary: !picture,
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: TopMasthead(
                style: MastheadStyle.squares,
                title: tr('Public Squares'),
                visited: count,
                total: _squares.length,
                onShare: () => TopPickShare.share(
                  context,
                  name: 'public_squares',
                  title: tr('Public Squares'),
                  background: background,
                  width: 480,
                  builder: (context) => Column(children: [
                    list(context, picture: true),
                    const TopPickSignature(
                        color: Color(0xFF6B7194), rules: true),
                  ]),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
              sliver: SliverGrid.builder(
                gridDelegate:
                    const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 230,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 8,
                        childAspectRatio: .84),
                itemCount: _squares.length,
                itemBuilder: (context, i) =>
                    _tile(context, i, visited.contains(_squares[i].$1)),
              ),
            ),
          ],
        );

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(child: Builder(builder: list)),
    );
  }

  Widget _tile(BuildContext context, int index, bool visited) {
    final (name, city, iso) = _squares[index];
    final art = SvgPicture.asset(
      'assets/square_dioramas/${(index + 1).toString().padLeft(2, '0')}.svg',
      fit: BoxFit.contain,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _open(context, name),
      child: Column(children: [
        Expanded(
          child: visited ? art : ColorFiltered(colorFilter: _kPale, child: art),
        ),
        Container(
          padding: const EdgeInsets.only(left: 9),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: visited ? _kVisitedGreen : const Color(0xFFE3E6F0)),
          ),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                  width: 18,
                  height: 13,
                  child: CountryFlag.fromCountryCode(iso)),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: SizedBox(
                height: 36,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF232850))),
                      Text('${city} · #${index + 1}',
                          style: const TextStyle(
                              fontSize: 9.5, color: Color(0xFF6B7194))),
                    ],
                  ),
                ),
              ),
            ),
            VisitCheck(
              name: name,
              visited: visited,
              onOpen: () => _open(context, name),
              size: 20,
              color: _kVisitedGreen,
              ring: const Color(0xFFB9BED6),
            ),
          ]),
        ),
      ]),
    );
  }
}
