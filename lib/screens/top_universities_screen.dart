import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jidoapp/widgets/top_masthead.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:country_flags/country_flags.dart';

import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/top_pick_share.dart';
import 'package:jidoapp/widgets/visit_check.dart';
import 'package:jidoapp/data/university_stickers.dart';

class TopUniversitiesScreen extends StatelessWidget {
  const TopUniversitiesScreen({super.key});

  static const Map<String, String> _isoA3ToA2 = {
    'KOR': 'KR', 'SWE': 'SE', 'JPN': 'JP', 'JAP': 'JP',
    'USA': 'US', 'GBR': 'GB', 'UK': 'GB', 'ENG': 'GB',
    'CHN': 'CN', 'CAN': 'CA', 'AUS': 'AU', 'CHE': 'CH',
    'SUI': 'CH', 'IRL': 'IE', 'IRE': 'IE', 'DEU': 'DE',
    'GER': 'DE', 'FRA': 'FR', 'NLD': 'NL', 'NED': 'NL',
    'ITA': 'IT', 'ESP': 'ES', 'SPA': 'ES', 'SGP': 'SG',
    'SIN': 'SG', 'HKG': 'HK', 'HK': 'HK',
  };

  String _getShortenedName(String name) {
    final Map<String, String> shortNameMap = {
      'Massachusetts Institute of Technology (MIT)': 'MIT',
      'Imperial College London': 'Imperial College',
      'Stanford University': 'Stanford',
      'University of Oxford': 'Oxford',
      'Harvard University': 'Harvard',
      'University of Cambridge': 'Cambridge',
      'ETH Zurich': 'ETH Zurich',
      'National University of Singapore (NUS)': 'NUS',
      'University College London (UCL)': 'UCL',
      'California Institute of Technology (Caltech)': 'Caltech',
      'University of Hong Kong (HKU)': 'HKU',
      'Nanyang Technological University (NTU)': 'NTU',
      'University of Chicago': 'Chicago',
      'Peking University': 'Peking',
      'University of Pennsylvania': 'UPenn',
      'Cornell University': 'Cornell',
      'University of California, Berkeley (UC Berkeley)': 'UC Berkeley',
      'Tsinghua University': 'Tsinghua',
      'University of Melbourne': 'Melbourne',
      'University of New South Wales (UNSW Sydney)': 'UNSW Sydney',
      'Yale University': 'Yale',
      'EPFL (École Polytechnique Fédérale de Lausanne)': 'EPFL',
      'Technical University of Munich (TUM)': 'TUM',
      'Johns Hopkins University': 'Johns Hopkins',
      'Princeton University': 'Princeton',
      'University of Sydney': 'Sydney',
      'McGill University': 'McGill',
      'Paris Sciences et Lettres (PSL University)': 'PSL',
      'University of Toronto': 'Toronto',
      'Fudan University': 'Fudan',
      'King\'s College London': 'KCL',
      'Chinese University of Hong Kong (CUHK)': 'CUHK',
      'Australian National University (ANU)': 'ANU',
      'University of Edinburgh': 'Edinburgh',
      'University of Manchester': 'Manchester',
      'Monash University': 'Monash',
      'University of Tokyo': 'Tokyo',
      'Columbia University': 'Columbia',
      'Seoul National University': 'SNU',
      'University of British Columbia (UBC)': 'UBC',
      'École Polytechnique': 'École Polytechnique',
      'Northwestern University': 'Northwestern',
      'University of Queensland': 'Queensland',
      'Hong Kong University of Science and Technology (HKUST)': 'HKUST',
      'University of Michigan': 'Michigan',
      'UCLA (University of California, Los Angeles)': 'UCLA',
      'Delft University of Technology': 'TU Delft',
      'Shanghai Jiao Tong University': 'SJTU',
      'Zhejiang University': 'Zhejiang',
      'Yonsei University': 'Yonsei',
      'University of Bristol': 'Bristol',
      'Carnegie Mellon University': 'CMU',
      'University of Amsterdam': 'Amsterdam',
      'Hong Kong Polytechnic University': 'PolyU',
      'New York University': 'NYU',
      'London School of Economics': 'LSE',
      'Kyoto University': 'Kyoto',
      'Ludwig Maximilian University of Munich': 'LMU Munich',
      'Universiti Malaya': 'Malaya',
      'KU Leuven': 'KU Leuven',
      'Korea University': 'Korea',
      'Duke University': 'Duke',
      'City University of Hong Kong': 'CityU HK',
      'National Taiwan University': 'NTU Taiwan',
      'University of Auckland': 'Auckland',
      'University of California, San Diego (UCSD)': 'UCSD',
      'King Fahd University of Petroleum & Minerals (KFUPM)': 'KFUPM',
      'University of Texas at Austin': 'UT Austin',
      'Brown University': 'Brown',
      'University of Illinois Urbana-Champaign': 'UIUC',
      'Paris-Saclay University': 'Paris-Saclay',
      'Lund University': 'Lund',
      'Sorbonne University': 'Sorbonne',
      'University of Warwick': 'Warwick',
      'Trinity College Dublin': 'Trinity College',
      'University of Birmingham': 'Birmingham',
      'University of Western Australia': 'UWA',
      'KTH Royal Institute of Technology': 'KTH',
      'University of Glasgow': 'Glasgow',
      'Heidelberg University': 'Heidelberg',
      'University of Washington': 'Washington',
      'University of Adelaide': 'Adelaide',
      'Pennsylvania State University': 'Penn State',
      'University of Buenos Aires': 'UBA',
      'Tokyo Institute of Technology': 'Tokyo Tech',
      'University of Leeds': 'Leeds',
      'University of Southampton': 'Southampton',
      'Boston University': 'Boston',
      'Free University of Berlin': 'FU Berlin',
      'Purdue University': 'Purdue',
      'Osaka University': 'Osaka',
      'University of Sheffield': 'Sheffield',
      'Uppsala University': 'Uppsala',
      'Durham University': 'Durham',
      'University of Alberta': 'Alberta',
      'University of Technology Sydney (UTS)': 'UTS',
      'University of Nottingham': 'Nottingham',
      'Karlsruhe Institute of Technology (KIT)': 'KIT',
      'Politecnico di Milano': 'Polimi',
      'University of Zurich': 'Zurich',
    };

    if (shortNameMap.containsKey(name)) {
      return shortNameMap[name]!;
    }

    return name
        .replaceAll('University of ', 'U. of ')
        .replaceAll('University', 'Univ.')
        .replaceAll('Institute of Technology', 'Tech')
        .replaceAll('and', '&');
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final landmarksProvider = context.watch<LandmarksProvider>();
    final allLandmarks = landmarksProvider.allLandmarks;

    final List<Landmark> universityList = allLandmarks.where((l) {
      final bool isUniversity = l.attributes.contains('University');
      final int rank = l.attribute_rank;
      return isUniversity && rank >= 1 && rank <= 100;
    }).toList();

    universityList.sort((a, b) => a.attribute_rank.compareTo(b.attribute_rank));

    Widget grid({bool picture = false}) =>
        LayoutBuilder(builder: (context, constraints) {
                const side = 10.0;
                final columns =
                    math.max(3, (constraints.maxWidth / 140).floor());
                final cell =
                    (constraints.maxWidth - side * 2) / columns;
                final scale = MediaQuery.textScalerOf(context).scale(11) / 11;
                return GridView.builder(
                  shrinkWrap: picture,
                  primary: !picture,
                  padding: EdgeInsets.fromLTRB(side, 4, side, picture ? 0 : 24),
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent: cell * .9 + 36 * scale,
                  ),
                  itemCount: universityList.length,
                  itemBuilder: (context, index) {
                    final university = universityList[index];
                    final isoA3 = university.countriesIsoA3.isNotEmpty
                        ? university.countriesIsoA3[0].trim().toUpperCase()
                        : '';
                    final flagIso = _isoA3ToA2[isoA3] ??
                        (isoA3.length >= 2 ? isoA3.substring(0, 2) : '');
                    return _UniversitySticker(
                      rank: university.attribute_rank,
                      name: university.name,
                      label: tr(_getShortenedName(university.name)),
                      flagIso: flagIso,
                      visited: landmarksProvider.visitedLandmarks
                          .contains(university.name),
                      onOpen: () => showLandmarkDetailSheet(
                          context, university, const Color(0xFF7B9CAE)),
                    );
                  },
                );
              });

    final visitedCount = universityList
        .where((u) => landmarksProvider.visitedLandmarks.contains(u.name))
        .length;
    Widget masthead({Future<void> Function()? onShare}) => TopMasthead(
          style: MastheadStyle.universities,
          title: tr('Top Universities'),
          visited: visitedCount,
          total: universityList.length,
          onShare: onShare,
        );

    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Builder(
              builder: (context) => masthead(
                onShare: universityList.isEmpty
                    ? null
                    : () => TopPickShare.share(
                          context,
                          name: 'universities',
                          title: tr('Top Universities'),
                          background: _paper,
                          width: 900,
                          builder: (context) => Column(
                            children: [
                              masthead(),
                              grid(picture: true),
                              const TopPickSignature(
                                color: _brown,
                                font: 'serif',
                                rules: true,
                                scale: 1.6,
                              ),
                            ],
                          ),
                        ),
              ),
            ),

            // ── 리스트 ────────────────────────────────────────────────
            Expanded(
              child: landmarksProvider.isLoading
                  ? const Center(
                  child: CircularProgressIndicator(
                      color: Color(0xFF7B9CAE)))
                  : universityList.isEmpty
                  ?  Center(
                  child: Text(tr('No university data found.')))
                  : grid(),
            ),
          ],
        ),
      ),
    );
  }
}

const _paper = Color(0xFFFFF7E8);
const _brown = Color(0xFF4A3B2A);

/// A school as a sticker: stuck on once visited, an empty slot until then.
class _UniversitySticker extends StatelessWidget {
  const _UniversitySticker({
    required this.rank,
    required this.name,
    required this.label,
    required this.flagIso,
    required this.visited,
    required this.onOpen,
  });

  final int rank;
  final String name, label, flagIso;
  final bool visited;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final file = universityStickers[name];
    final Widget picture = file == null
        ? Center(
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, color: _brown)),
              ),
            ),
          )
        : Image.asset('assets/university_stickers/$file.webp',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true);
    return Semantics(
      button: true,
      label: name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: Column(children: [
          Expanded(
            child: Stack(children: [
              Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: visited
                      ? Transform.rotate(
                          angle: ((rank * 37) % 17 - 8) / 70,
                          child: picture,
                        )
                      : CustomPaint(
                          painter: const _EmptySlot(),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Opacity(opacity: .2, child: picture),
                          ),
                        ),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: VisitCheck(
                  name: name,
                  visited: visited,
                  onOpen: onOpen,
                  size: 19,
                  padding: const EdgeInsets.all(5),
                  color: const Color(0xFF2E7D32),
                  ring: const Color(0xFFCDBB99),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(3, 2, 3, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (flagIso.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: SizedBox(
                        width: 16,
                        height: 11,
                        child: CountryFlag.fromCountryCode(flagIso)),
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    '$rank $label',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: _brown),
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _EmptySlot extends CustomPainter {
  const _EmptySlot();

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(size.width * .09),
          Radius.circular(size.width * .22)));
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFFD3C2A5);
    for (final metric in outline.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 4), dash);
      }
    }
  }

  @override
  bool shouldRepaint(_EmptySlot old) => false;
}
