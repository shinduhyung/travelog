// Iconic Cities 화면의 여권 도장 모양. 도시의 7곳을 모두 채우면 도시 도장이 찍힌다.
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

const Color kPassportBackground = Color(0xFFF2EEE3);
const Color kPassportPaper = Color(0xFFFCFBF7);
const Color kStampInk = Color(0xFF1D2127);
const Color _kFaded = Color(0xFF6B6458);
const Color _kDashed = Color(0xFFC9C0AD);
const List<String> _kSerif = ['serif'];

/// 직접 그린 도시 도장. 목록에 없는 도시가 생기면 이름이 들어간 기본 도장을 쓴다.
const Map<String, String> kCityStampAssets = {
  'London': 'assets/city_stamps/london.png',
  'Paris': 'assets/city_stamps/paris.png',
  'Tokyo': 'assets/city_stamps/tokyo.png',
  'New York City': 'assets/city_stamps/new_york_city.png',
  'Berlin': 'assets/city_stamps/berlin.png',
  'Moscow': 'assets/city_stamps/moscow.png',
  'Beijing': 'assets/city_stamps/beijing.png',
  'Singapore': 'assets/city_stamps/singapore.png',
  'Istanbul': 'assets/city_stamps/istanbul.png',
  'Kyoto': 'assets/city_stamps/kyoto.png',
  'Mexico City': 'assets/city_stamps/mexico_city.png',
  'Seoul': 'assets/city_stamps/seoul.png',
  'Hong Kong': 'assets/city_stamps/hong_kong.png',
  'Buenos Aires': 'assets/city_stamps/buenos_aires.png',
  'Rio de Janeiro': 'assets/city_stamps/rio_de_janeiro.png',
  'Vienna': 'assets/city_stamps/vienna.png',
  'Dublin': 'assets/city_stamps/dublin.png',
  'Saint Petersburg': 'assets/city_stamps/saint_petersburg.png',
  'Cape Town': 'assets/city_stamps/cape_town.png',
  'Rome': 'assets/city_stamps/rome.png',
  'Bangkok': 'assets/city_stamps/bangkok.png',
  'Barcelona': 'assets/city_stamps/barcelona.png',
  'Dubai': 'assets/city_stamps/dubai.png',
  'Sydney': 'assets/city_stamps/sydney.png',
  'Los Angeles': 'assets/city_stamps/los_angeles.png',
  'Shanghai': 'assets/city_stamps/shanghai.png',
  'Cairo': 'assets/city_stamps/cairo.png',
  'Amsterdam': 'assets/city_stamps/amsterdam.png',
  'Prague': 'assets/city_stamps/prague.png',
  'Madrid': 'assets/city_stamps/madrid.png',
  'Taipei': 'assets/city_stamps/taipei.png',
  'Budapest': 'assets/city_stamps/budapest.png',
  'Lisbon': 'assets/city_stamps/lisbon.png',
  'Athens': 'assets/city_stamps/athens.png',
  'Munich': 'assets/city_stamps/munich.png',
  'Toronto': 'assets/city_stamps/toronto.png',
  'Kuala Lumpur': 'assets/city_stamps/kuala_lumpur.png',
  'Copenhagen': 'assets/city_stamps/copenhagen.png',
  'Stockholm': 'assets/city_stamps/stockholm.png',
  'Chicago': 'assets/city_stamps/chicago.png',
};

class PassportLandmark {
  const PassportLandmark(this.name, this.imageUrl, this.visited);

  final String name;
  final String imageUrl;
  final bool visited;
}

class CityStamp extends StatelessWidget {
  const CityStamp({super.key, required this.city, required this.size, this.angle = 0});

  final String city;
  final double size;

  /// 도 단위 기울기
  final double angle;

  @override
  Widget build(BuildContext context) {
    final display = cityLabel(city);
    final asset = kCityStampAssets[city] ?? kCityStampAssets[display];
    return Semantics(
      label: display,
      image: true,
      child: Transform.rotate(
        angle: angle * math.pi / 180,
        child: SizedBox(
          width: size,
          height: size,
          child: asset != null
              ? Image.asset(asset, filterQuality: FilterQuality.medium, excludeFromSemantics: true)
              : _NameStamp(name: display, size: size),
        ),
      ),
    );
  }
}

class _NameStamp extends StatelessWidget {
  const _NameStamp({required this.name, required this.size});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        padding: EdgeInsets.all(size * 0.05),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: kStampInk, width: size * 0.03),
        ),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: size * 0.08),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: kStampInk, width: size * 0.01),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${name.toUpperCase().replaceAll(' ', '\n')}\n7/7',
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: _kSerif,
                fontSize: size * 0.14,
                height: 1.15,
                fontWeight: FontWeight.w900,
                color: kStampInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 빈칸을 알리는 점선 테두리
class _DashedBorder extends CustomPainter {
  const _DashedBorder({this.radius});

  /// null이면 원
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1);
    final path = Path();
    if (radius == null) {
      path.addOval(rect);
    } else {
      path.addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius!)));
    }
    final paint = Paint()
      ..color = _kDashed
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 8) {
        canvas.drawPath(metric.extractPath(at, at + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.radius != radius;
}

/// 제목, 완성한 도시 수, 모은 도장. 도장이 늘면 줄이 늘어난다.
class CityPassportHeader extends StatelessWidget {
  const CityPassportHeader({super.key, required this.completed, required this.total, required this.onBack});

  final List<String> completed;
  final int total;
  final VoidCallback onBack;

  static const int _perRow = 6;
  static const double _gap = 5;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final empty = completed.isEmpty ? _perRow : (_perRow - completed.length % _perRow) % _perRow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: IconButton(
            onPressed: onBack,
            tooltip: tr('Back'),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: kStampInk),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      tr('Iconic Cities'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Georgia',
                        fontFamilyFallback: _kSerif,
                        fontSize: 32,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        color: kStampInk,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: '${completed.length}',
                            children: [
                              TextSpan(
                                text: '/$total',
                                style: const TextStyle(fontSize: 17, color: Color(0xFF9A917F)),
                              ),
                            ],
                          ),
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            fontFamily: 'Georgia',
                            fontFamilyFallback: _kSerif,
                            fontSize: 44,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            color: kStampInk,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tr('Completed').toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w800,
                              color: _kFaded,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 5,
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: kStampInk, width: 2.5),
                    bottom: BorderSide(color: kStampInk),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: LayoutBuilder(
            builder: (context, box) {
              final size = math.min(60.0, ((box.maxWidth - _gap * (_perRow - 1)) / _perRow).floorToDouble());
              return Center(
                child: SizedBox(
                  width: size * _perRow + _gap * (_perRow - 1),
                  child: Wrap(
                    spacing: _gap,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < completed.length; i++)
                        CityStamp(city: completed[i], size: size, angle: const <double>[-6, 4, -2, 6, -4, 2, 4][i % 7]),
                      for (var i = 0; i < empty; i++)
                        Padding(
                          padding: const EdgeInsets.all(2),
                          child: CustomPaint(size: Size.square(size - 4), painter: const _DashedBorder()),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 도시 한 곳의 여권 페이지: 랜드마크 7칸과 도시 도장 1칸.
class CityPassportPage extends StatelessWidget {
  const CityPassportPage({
    super.key,
    required this.city,
    required this.iso,
    required this.color,
    required this.landmarks,
    required this.cityVisited,
    required this.onToggleCity,
    required this.onToggleLandmark,
    required this.onLandmarkDetails,
    this.onOpenCity,
    this.imageBuilder,
  });

  final String city;
  final String iso;
  final Color color;
  final List<PassportLandmark> landmarks;
  final bool cityVisited;
  final VoidCallback onToggleCity;
  final ValueChanged<String> onToggleLandmark;
  final ValueChanged<String> onLandmarkDetails;
  final VoidCallback? onOpenCity;

  /// 테스트에서 네트워크 그림을 바꿔 끼운다
  final Widget Function(String url)? imageBuilder;

  static const int _columns = 4;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final visited = landmarks.where((l) => l.visited).length;
    final complete = landmarks.isNotEmpty && visited == landmarks.length;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(6), right: Radius.circular(18)),
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(6), right: Radius.circular(18)),
        child: Material(
          color: kPassportPaper,
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: color, width: 8)),
            ),
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
            child: LayoutBuilder(
              builder: (context, box) {
                final cell = box.maxWidth / _columns;
                return Column(
                  children: [
                    _title(visited),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Divider(height: 1, color: Color(0xFFD8D2C4)),
                    ),
                    Wrap(
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < landmarks.length; i++) SizedBox(width: cell, child: _slot(i, cell)),
                        SizedBox(width: cell, child: _stampSlot(cell, complete)),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(int visited) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onOpenCity,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  const SizedBox(width: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(width: 30, height: 21, child: CountryFlag.fromCountryCode(iso)),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      cityLabel(city).toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        letterSpacing: 2.5,
                        fontWeight: FontWeight.w900,
                        color: kStampInk,
                      ),
                    ),
                  ),
                  if (onOpenCity != null) const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF9A917F)),
                ],
              ),
            ),
          ),
        ),
        Text(
          '$visited/${landmarks.length}',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color),
        ),
        // 도시 자체의 방문 체크
        IconButton(
          key: ValueKey('city-visited-$city'),
          visualDensity: VisualDensity.compact,
          tooltip: tr(cityVisited ? 'Visited' : 'Mark as visited'),
          onPressed: onToggleCity,
          icon: Icon(
            cityVisited ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
            color: cityVisited ? color : const Color(0xFFCBC5B5),
          ),
        ),
      ],
    );
  }

  Widget _slot(int index, double cell) {
    final landmark = landmarks[index];
    final size = math.min(76.0, cell - 8);
    return Column(
      children: [
        GestureDetector(
          key: ValueKey('landmark-${landmark.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onToggleLandmark(landmark.name),
          onLongPress: () => onLandmarkDetails(landmark.name),
          child: Semantics(
            button: true,
            checked: landmark.visited,
            label: landmark.name,
            child: SizedBox(
              width: size,
              height: size,
              child: landmark.visited ? _visitedSeal(index, landmark, size) : _emptySlot(),
            ),
          ),
        ),
        // 이름을 누르면 상세
        GestureDetector(
          key: ValueKey('details-${landmark.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onLandmarkDetails(landmark.name),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 5, 2, 0),
            child: Text(
              landmark.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, height: 1.2, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _visitedSeal(int index, PassportLandmark landmark, double size) {
    return Transform.rotate(
      angle: const [-9.0, 6, -3, 9, -6, 3, 6][index % 7] * math.pi / 180,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 3),
        ),
        child: ClipOval(
          child: ColoredBox(
            color: Color.alphaBlend(color.withValues(alpha: 0.2), Colors.white),
            child: ColorFiltered(
              // 흰 바탕의 펜화가 도시 색 종이에 찍힌 것처럼 보인다
              colorFilter: ColorFilter.mode(
                Color.alphaBlend(color.withValues(alpha: 0.2), Colors.white),
                BlendMode.multiply,
              ),
              child:
                  imageBuilder?.call(landmark.imageUrl) ??
                  CachedNetworkImage(
                    imageUrl: landmark.imageUrl,
                    fit: BoxFit.cover,
                    width: size,
                    height: size,
                    errorWidget: (_, __, ___) => Icon(Icons.check_rounded, color: color),
                  ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptySlot() {
    return const CustomPaint(
      painter: _DashedBorder(),
      child: Center(child: Icon(Icons.add_rounded, color: _kDashed, size: 24)),
    );
  }

  Widget _stampSlot(double cell, bool complete) {
    final size = math.min(76.0, cell - 8);
    return SizedBox(
      height: size,
      child: Center(
        child: complete
            // 칸보다 조금 크게, 손으로 찍은 것처럼 삐져나온다
            ? OverflowBox(
                maxWidth: size * 1.16,
                maxHeight: size * 1.16,
                child: CityStamp(city: city, size: size * 1.16, angle: city.length.isEven ? -9 : 7),
              )
            : CustomPaint(
                painter: const _DashedBorder(radius: 14),
                child: SizedBox(
                  width: size,
                  height: size,
                  child: const Center(child: Icon(Icons.approval_rounded, color: _kDashed, size: 26)),
                ),
              ),
      ),
    );
  }
}
