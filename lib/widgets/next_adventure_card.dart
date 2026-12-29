import 'dart:convert';
import 'package:jidoapp/widgets/city_report_screen.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/storage_name.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/christmas_campaign.dart';
import 'package:jidoapp/services/new_year_theme.dart';
import 'package:jidoapp/widgets/christmas/christmas_header.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/country_detail_screen.dart';
import 'package:jidoapp/services/admin_region_repository.dart';
import 'package:jidoapp/utils/point_in_polygon.dart';
import 'package:jidoapp/widgets/city_travel_modal.dart';
import 'package:latlong2/latlong.dart';
import 'package:jidoapp/widgets/landmark_info_card.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

const _cyan = Color(0xFF00C2E8);
const _ink = Color(0xFF111827);
const _pink = Color(0xFFEC4899);

String _flag(String iso2) {
  if (iso2.length != 2) return '';
  final a = iso2.toUpperCase().codeUnitAt(0) - 0x41 + 0x1F1E6;
  final b = iso2.toUpperCase().codeUnitAt(1) - 0x41 + 0x1F1E6;
  return String.fromCharCodes([a, b]);
}

String _snake(String name) => foldedSnake(name);

/// 도시 상세 화면(city_detail_modal)의 대표 사진과 같은 사진을 쓴다.
/// thumb: 검색 목록용 160px 사본(thumb_ranked_cities/, 같은 파일명)
String _photoUrl(String name, {bool thumb = false}) {
  final file = name == 'San José' ? 'san_jose_cr' : _snake(name);
  return 'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/${thumb ? 'thumb_' : ''}ranked_cities%2F$file.jpg.jpg?alt=media';
}

/// 국가/도시 화면과 같은 랜드마크 사진: new_countrydex/{iso3}_{이름}.webp, 없으면 m_{이름}.webp
/// thumb: 160px 사본(thumb_new_countrydex/)을 먼저 시도하고, 없으면 원본
List<String> _landmarkUrls(Landmark l, {bool thumb = false}) {
  final snake = _snake(l.name);
  if (snake.isEmpty) return const [];
  if (thumb) {
    final full = _landmarkUrls(l);
    return [...full.map((u) => u.replaceFirst('/o/new_countrydex', '/o/thumb_new_countrydex')), ...full];
  }
  const base = 'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/new_countrydex%2F';
  final suffix = l.attributes.any((a) => a == 'Painting' || a == 'Artwork') ? '.webp?alt=media&v=painting-square-20261023' : '.webp?alt=media';
  final legacy = legacySnake(l.name);
  final iso = l.countriesIsoA3.isEmpty ? null : l.countriesIsoA3.first.toLowerCase();
  return [
    if (iso != null) '$base${iso}_$snake$suffix',
    '$base' 'm_$snake$suffix',
    // 예전 방식(악센트 글자를 지움)으로 올라간 파일
    if (legacy != snake && iso != null) '$base${iso}_$legacy$suffix',
    if (legacy != snake) '$base' 'm_$legacy$suffix',
  ];
}

/// 후보 주소를 차례로 시도하는 이미지
Widget _fallbackImage(List<String> urls, int i, {double? width, double? height, required Widget fallback}) {
  if (i >= urls.length) return fallback;
  return CachedNetworkImage(
    imageUrl: urls[i],
    width: width,
    height: height,
    fit: BoxFit.cover,
    placeholder: (_, __) => Container(width: width, height: height, color: const Color(0xFFF1F5F9)),
    errorWidget: (_, __, ___) => _fallbackImage(urls, i + 1, width: width, height: height, fallback: fallback),
  );
}

/// 새로 만든 도시 여행 가이드 페이지 (assets/city_trip_pages.json: 도시 이름 -> 주소)
class _GuideUrls {
  static Map<String, String>? _cache;

  static Future<Map<String, String>> load() async {
    if (_cache != null) return _cache!;
    try {
      final raw = json.decode(await rootBundle.loadString('assets/city_trip_pages.json')) as Map;
      _cache = {for (final e in raw.entries) '${e.key}': '${e.value}'};
    } catch (_) {
      _cache = {};
    }
    return _cache!;
  }
}


const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a',
  'ç': 'c', 'ć': 'c', 'č': 'c', 'ď': 'd', 'đ': 'd',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ě': 'e', 'ę': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'ı': 'i',
  'ł': 'l', 'ń': 'n', 'ñ': 'n', 'ň': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'ő': 'o',
  'ř': 'r', 'ś': 's', 'š': 's', 'ş': 's', 'ș': 's', 'ß': 'ss',
  'ť': 't', 'ţ': 't', 'ț': 't',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u',
  'ý': 'y', 'ÿ': 'y', 'ź': 'z', 'ż': 'z', 'ž': 'z',
  // 베트남어 성조, 튀르키예어, 아랍어·한국어 로마자 표기
  'ḁ': 'a', 'ạ': 'a', 'ả': 'a', 'ấ': 'a', 'ầ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a', 'ắ': 'a', 'ằ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
  'ḃ': 'b', 'ḅ': 'b', 'ḇ': 'b',
  'ĉ': 'c', 'ċ': 'c', 'ḉ': 'c',
  'ḋ': 'd', 'ḍ': 'd', 'ḏ': 'd', 'ḑ': 'd', 'ḓ': 'd',
  'ĕ': 'e', 'ė': 'e', 'ḕ': 'e', 'ḗ': 'e', 'ḙ': 'e', 'ḛ': 'e', 'ḝ': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ế': 'e', 'ề': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
  'ḟ': 'f',
  'ĝ': 'g', 'ğ': 'g', 'ġ': 'g', 'ģ': 'g', 'ḡ': 'g',
  'ĥ': 'h', 'ḣ': 'h', 'ḥ': 'h', 'ḧ': 'h', 'ḩ': 'h', 'ḫ': 'h', 'ẖ': 'h',
  'ĩ': 'i', 'ĭ': 'i', 'į': 'i', 'ḭ': 'i', 'ḯ': 'i', 'ỉ': 'i', 'ị': 'i',
  'ĵ': 'j',
  'ķ': 'k', 'ḱ': 'k', 'ḳ': 'k', 'ḵ': 'k',
  'ĺ': 'l', 'ļ': 'l', 'ľ': 'l', 'ḷ': 'l', 'ḹ': 'l', 'ḻ': 'l', 'ḽ': 'l',
  'ḿ': 'm', 'ṁ': 'm', 'ṃ': 'm',
  'ņ': 'n', 'ṅ': 'n', 'ṇ': 'n', 'ṉ': 'n', 'ṋ': 'n',
  'ŏ': 'o', 'ơ': 'o', 'ṍ': 'o', 'ṏ': 'o', 'ṑ': 'o', 'ṓ': 'o', 'ọ': 'o', 'ỏ': 'o', 'ố': 'o', 'ồ': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o', 'ớ': 'o', 'ờ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
  'ṕ': 'p', 'ṗ': 'p',
  'ŕ': 'r', 'ŗ': 'r', 'ṙ': 'r', 'ṛ': 'r', 'ṝ': 'r', 'ṟ': 'r',
  'ŝ': 's', 'ṡ': 's', 'ṣ': 's', 'ṥ': 's', 'ṧ': 's', 'ṩ': 's',
  'ṫ': 't', 'ṭ': 't', 'ṯ': 't', 'ṱ': 't', 'ẗ': 't',
  'ũ': 'u', 'ŭ': 'u', 'ų': 'u', 'ư': 'u', 'ṳ': 'u', 'ṵ': 'u', 'ṷ': 'u', 'ṹ': 'u', 'ṻ': 'u', 'ụ': 'u', 'ủ': 'u', 'ứ': 'u', 'ừ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
  'ṽ': 'v', 'ṿ': 'v',
  'ŵ': 'w', 'ẁ': 'w', 'ẃ': 'w', 'ẅ': 'w', 'ẇ': 'w', 'ẉ': 'w', 'ẘ': 'w',
  'ẋ': 'x', 'ẍ': 'x',
  'ŷ': 'y', 'ẏ': 'y', 'ẙ': 'y', 'ỳ': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
  'ẑ': 'z', 'ẓ': 'z', 'ẕ': 'z',
  'æ': 'ae', 'ð': 'd', 'þ': 'th', 'œ': 'oe', 'ħ': 'h', '’': '\'', '‘': '\'', 'ʻ': '\'', '–': '-',
};

/// 소문자 + 악센트 제거 (Zürich == zurich)
String _norm(String s) {
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final r in lower.runes) {
    if (r >= 0x300 && r <= 0x36f) continue; // 결합 기호
    final ch = String.fromCharCode(r);
    b.write(_accents[ch] ?? ch);
  }
  return b.toString().trim();
}

@visibleForTesting
String normalizeCitySearch(String s) => _norm(s);

/// 같은 이름의 도시를 구분하려고 데이터에 붙인 번호 ("Dublin(1)")
final _duplicateNumber = RegExp(r'\(\d+\)$');

/// 검색 결과 하나를 눌렀을 때 호출 쪽으로 돌려주는 값
class _Pick {
  const _Pick.city(City this.city, {this.guideUrl})
      : landmark = null,
        country = null;
  const _Pick.landmark(Landmark this.landmark)
      : city = null,
        guideUrl = null,
        country = null;
  const _Pick.country(Country this.country)
      : city = null,
        guideUrl = null,
        landmark = null;

  final City? city;
  final String? guideUrl;
  final Landmark? landmark;
  final Country? country;
}

/// 여행 가이드 이름 -> 앱 도시. 표기가 다르거나(Seville/Sevilla) 다른 나라에 같은 이름의
/// 도시가 있어도(George Town, St. Petersburg) 가이드가 다루는 도시를 찾는다.
@visibleForTesting
Map<String, City> citiesByGuideName(Iterable<City> cities) {
  final out = <String, City>{};
  for (final c in cities) {
    final name = cityContentName(c);
    if (name == null) continue;
    final cur = out[name];
    if (cur == null || c.population > cur.population) out[name] = c;
  }
  return out;
}

/// 새로 만든 도시 리포트가 있으면 앱 안 화면으로, 없으면 기존 도시 화면
Future<void> _openCity(BuildContext context, City city) async {
  final guide = cityContentName(city);
  if (guide != null && await CityReports.has(guide)) {
    if (context.mounted) openCityReport(context, guide);
  } else if (context.mounted) {
    showCityTravelModal(context, city);
  }
}

/// My Trips의 "Next Adventure" 한 줄 검색창.
/// 검색창을 누르면 검색 모달이 열리고, 결과에 맞는 화면(도시 여행 가이드, 랜드마크, 나라)으로 이어진다.
class NextAdventureCard extends StatelessWidget {
  const NextAdventureCard({super.key});

  Future<void> _openSearch(BuildContext context) async {
    final pick = await showModalBottomSheet<_Pick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider<CityProvider>.value(value: context.read<CityProvider>()),
          ChangeNotifierProvider<CountryProvider>.value(value: context.read<CountryProvider>()),
          ChangeNotifierProvider<LandmarksProvider>.value(value: context.read<LandmarksProvider>()),
        ],
        child: const _SearchSheet(),
      ),
    );
    if (pick == null || !context.mounted) return;
    if (pick.city != null) {
      await _openCity(context, pick.city!);
    } else if (pick.country != null) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CountryDetailScreen(country: pick.country!)));
    } else if (pick.landmark != null) {
      _showLandmarkSheet(context, pick.landmark!);
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openSearch(context),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        decoration: BoxDecoration(color: const Color(0xFFF4F5FA), borderRadius: BorderRadius.circular(28)),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Icon(Icons.search_rounded, size: 22, color: Colors.grey.shade600),
              const SizedBox(width: 10),
              // 긴 번역은 검색창 폭의 절반 남짓에서 줄어든다
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.55),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr('Next Adventure'), maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _ink)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Paris',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 15, fontWeight: FontWeight.w500)),
              ),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: ChristmasCampaign.themeActive ? ChristmasColors.red : _cyan,
                    gradient: NewYearTheme.active
                        ? const LinearGradient(colors: [NewYearTheme.coral, NewYearTheme.teal])
                        : null,
                    shape: BoxShape.circle),
                child: const Icon(Icons.arrow_right_alt_rounded, color: Colors.white, size: 24),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 랜드마크 모달: 소개와 하이라이트, 그 도시의 여행 가이드로 가는 버튼.
void _showLandmarkSheet(BuildContext context, Landmark lm) {
  final cities = context.read<CityProvider>().allCities;
  final countries = context.read<CountryProvider>().allCountries;
  final iso3 = lm.countriesIsoA3.isEmpty ? null : lm.countriesIsoA3.first;
  Country? country;
  for (final c in countries) {
    if (c.isoA3 == iso3) country = c;
  }
  City? city;
  for (final c in cities) {
    // 나라를 알면 앱에서 이름이 다르거나 번호가 붙은 도시(Sevilla, George Town(1))도 찾는다.
    final sameCountry = country != null && c.countryIsoA2.toUpperCase() == country.isoA2.toUpperCase();
    if (sameCountry
        ? plainCityName(c.name) == lm.city || cityContentName(c) == lm.city
        : country == null && c.name == lm.city) {
      if (city == null || c.population > city.population) city = c;
    }
  }
  final color = country?.themeColor ?? const Color(0xFF1ABFBC);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: ListView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(20, 12, 20, 32 + MediaQuery.of(context).viewPadding.bottom),
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: _fallbackImage(
                  _landmarkUrls(lm),
                  0,
                  fallback: Container(color: color.withOpacity(0.12), child: Icon(Icons.account_balance_rounded, size: 48, color: color)),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(lm.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _ink)),
            const SizedBox(height: 4),
            Text('${country == null ? '' : '${_flag(country.isoA2)} '}${lm.city}${country == null ? '' : ', ${tr(country.name)}'}',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => showLandmarkDetailSheet(context, lm, color),
              icon: const Icon(Icons.edit_calendar),
              label: Text(tr('Add date'), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(height: 16),
            LandmarkInfoCard(overview: lm.overview, historySignificance: lm.history_significance, highlights: lm.highlights, themeColor: color),
            if (city != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _cyan, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    await _openCity(context, city!);
                  },
                  icon: const Icon(Icons.travel_explore_rounded),
                  label: Text('${plainCityName(cityLabel(city.name))} ${tr('Plans')}', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// 도시 여행 가이드(city prep)가 있는 도시의 검색 키워드: 도시명, 나라, 주변 도시, 랜드마크.
class _GuideEntry {
  _GuideEntry(this.name, Map raw)
      : cityTerms = [for (final t in (raw['city'] as List? ?? const [])) _norm('$t')],
        countryTerms = [for (final t in (raw['country'] as List? ?? const [])) _norm('$t')],
        nearbyTerms = [for (final t in (raw['nearby_towns'] as List? ?? const [])) _norm('$t')],
        landmarks = {
          for (final e in ((raw['landmarks'] as Map?) ?? const {}).entries) '${e.key}': [for (final t in (e.value as List)) _norm('$t')],
        };

  final String name;
  final List<String> cityTerms;
  final List<String> countryTerms;
  final List<String> nearbyTerms;
  final Map<String, List<String>> landmarks;
}

class _GuideHit {
  const _GuideHit(this.city, this.score, this.note);

  final City city;
  final int score;
  final String? note;
}

class _SearchSheet extends StatefulWidget {
  const _SearchSheet();

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  final _controller = TextEditingController();
  List<_GuideEntry> _guides = const [];
  Map<String, String> _guideUrls = const {};
  Set<String> _withPhoto = const {};
  String _query = '';
  Map<String, City> _byName = const {};
  Map<String, List<AdminRegion>>? _regions;
  bool _loadingRegions = false;

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  /// 이름이 같은 도시가 여럿일 때만 주/지역 이름을 돌려준다.
  String _regionLabel(City c) {
    if (!CityListV2.isShared(c.name) &&
        !_duplicateNumber.hasMatch(c.name) &&
        !_byName.containsKey('${c.name}(1)')) return '';
    final regions = _regions;
    if (regions == null) {
      if (!_loadingRegions) {
        _loadingRegions = true;
        AdminRegionRepository.loadAll().then((r) {
          if (mounted) setState(() => _regions = r);
        });
      }
      return '';
    }
    final point = LatLng(c.latitude, c.longitude);
    for (final region in regions[c.countryIsoA2.toUpperCase()] ?? const <AdminRegion>[]) {
      if (!region.isWholeArea && isPointInRegion(point, region.polygonsData)) return '${region.name}, ';
    }
    return '';
  }

  Future<Map> _readJson(String path) async {
    try {
      return json.decode(await rootBundle.loadString(path)) as Map;
    } catch (_) {
      return const {};
    }
  }

  /// 파일 하나가 없어도 나머지는 동작하도록 따로 읽는다.
  Future<void> _loadAssets() async {
    final kw = await _readJson('assets/city_search_keywords.json');
    final pages = await _readJson('assets/city_trip_pages.json');
    final ranked = await _readJson('assets/city_rank.json');
    final urls = await _GuideUrls.load();
    final entries = <_GuideEntry>[
      for (final name in pages.keys)
        _GuideEntry('$name', kw['$name'] is Map ? kw['$name'] as Map : const {}),
    ];
    if (!mounted) return;
    setState(() {
      _guides = entries;
      _guideUrls = urls;
      _withPhoto = ranked.keys.map((e) => e.toString()).toSet();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_GuideHit> _guideHits(String q, Map<String, City> byName) {
    final out = <_GuideHit>[];
    for (final g in _guides) {
      final city = byName[g.name];
      if (city == null) continue;
      var score = 0;
      String? note;
      void best(int s, [String? n]) {
        if (s > score) {
          score = s;
          note = n;
        }
      }

      final name = _norm(g.name);
      if (name == q) {
        best(100);
      } else if (name.startsWith(q)) {
        best(90);
      } else if (g.cityTerms.any((t) => t == q)) {
        best(85);
      } else if (q.length >= 3 && g.cityTerms.any((t) => t.startsWith(q))) {
        best(80);
      }
      if (q.length >= 2 && g.countryTerms.any((t) => t == q || (q.length >= 3 && t.startsWith(q)))) best(70);
      for (final e in g.landmarks.entries) {
        final ln = _norm(e.key);
        if (ln == q || e.value.any((t) => t == q)) {
          best(66, e.key);
        } else if (q.length >= 3 && (ln.startsWith(q) || e.value.any((t) => t.startsWith(q)))) {
          best(62, e.key);
        } else if (q.length >= 4 && ln.contains(q)) {
          best(55, e.key);
        }
      }
      if (q.length >= 3 && g.nearbyTerms.any((t) => t == q || t.startsWith(q))) best(50, 'nearby');
      if (q.length >= 3 && name.contains(q)) best(45);
      if (score > 0) out.add(_GuideHit(city, score, note));
    }
    out.sort((a, b) {
      if (a.score != b.score) return b.score.compareTo(a.score);
      return b.city.population.compareTo(a.city.population);
    });
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cities = context.watch<CityProvider>().allCities;
    final countries = context.watch<CountryProvider>().allCountries;
    final landmarks = context.watch<LandmarksProvider>().allLandmarks;
    final q = _norm(_query);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    final byName = <String, City>{};
    for (final c in cities) {
      final cur = byName[c.name];
      if (cur == null || c.population > cur.population) byName[c.name] = c;
    }

    _byName = byName;

    final sections = <Widget>[];
    if (q.isEmpty) {
      // 검색 전에는 주요 도시 몇 개만 예시로 보여준다
      const examples = ['Paris', 'London', 'Tokyo', 'New York City', 'Rome'];
      sections.addAll(_section('Popular', [
        for (final n in examples)
          if (byName[n] != null) _cityRow(byName[n]!, guide: _guideUrls.containsKey(n)),
      ]));
    } else {
      final guideHits = _guideHits(q, citiesByGuideName(cities));
      final guideNames = {for (final h in guideHits) h.city.name};
      sections.addAll(_section('City guides', [for (final h in guideHits.take(12)) _cityRow(h.city, guide: true, note: h.note)]));

      // 검색어와 맞는 나라 (이름이 검색어로 시작/포함)
      final matchedCountries = [
        for (final c in countries)
          if (_norm(c.name).startsWith(q) || (q.length >= 3 && _norm(c.name).contains(q))) c,
      ]..sort((a, b) {
          final sa = _norm(a.name).startsWith(q) ? 0 : 1;
          final sb = _norm(b.name).startsWith(q) ? 0 : 1;
          return sa != sb ? sa.compareTo(sb) : b.populationEst.compareTo(a.populationEst);
        });
      final countryIso2 = {for (final c in matchedCountries.take(3)) c.isoA2.toUpperCase()};
      final countryIso3 = {for (final c in matchedCountries.take(3)) c.isoA3};

      // 그 밖의 도시: 이름이 맞거나, 맞는 나라의 도시
      final otherCities = <(City, int)>[];
      if (q.length >= 2) {
        for (final c in cities) {
          if (guideNames.contains(c.name)) continue;
          final n = _norm(cityLabel(c.name).replaceFirst(_duplicateNumber, ''));
          final also = cityAliases(c.name).map(_norm);
          var s = 0;
          if (n == q || also.contains(q)) {
            s = 3;
          } else if (n.startsWith(q) || also.any((a) => a.startsWith(q))) {
            s = 2;
          } else if (q.length >= 3 && n.contains(q)) {
            s = 1;
          } else if (countryIso2.contains(c.countryIsoA2.toUpperCase())) {
            s = 0;
          } else {
            continue;
          }
          otherCities.add((c, s));
        }
        otherCities.sort((a, b) {
          if (a.$2 != b.$2) return b.$2.compareTo(a.$2);
          return b.$1.population.compareTo(a.$1.population);
        });
      }
      sections.addAll(_section('Cities', [for (final e in otherCities.take(8)) _cityRow(e.$1)]));

      // 랜드마크: 이름이 맞거나, 맞는 나라의 랜드마크
      final lms = <(Landmark, int)>[];
      if (q.length >= 2) {
        for (final l in landmarks) {
          final n = _norm(l.name);
          var s = 0;
          if (n.startsWith(q)) {
            s = 3;
          } else if (q.length >= 3 && n.contains(q)) {
            s = 2;
          } else if (l.countriesIsoA3.any(countryIso3.contains)) {
            s = 1;
          } else {
            continue;
          }
          lms.add((l, s));
        }
        lms.sort((a, b) {
          if (a.$2 != b.$2) return b.$2.compareTo(a.$2);
          return b.$1.popularity.compareTo(a.$1.popularity);
        });
      }
      sections.addAll(_section('Landmarks', [for (final e in lms.take(8)) _landmarkRow(e.$1, countries)]));

      sections.addAll(_section('Countries', [for (final c in matchedCountries.take(3)) _countryRow(c)]));
    }

    return Container(
      margin: const EdgeInsets.only(top: 40),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: const Color(0xFFF3F4F8), borderRadius: BorderRadius.circular(26)),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, color: Colors.grey.shade600, size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onChanged: (v) => setState(() => _query = v),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: tr('Search a country or city'),
                          hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 15),
                        ),
                      ),
                    ),
                    if (_query.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                        child: Icon(Icons.cancel_rounded, color: Colors.grey.shade400, size: 20),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: sections.isEmpty
                  ? Center(child: Text(tr('No matching city'), style: TextStyle(color: Colors.grey.shade600, fontSize: 14)))
                  : ListView(
                      padding: EdgeInsets.fromLTRB(8, 4, 8, 24 + MediaQuery.of(context).viewPadding.bottom),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      children: sections,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _section(String title, List<Widget> rows) {
    if (rows.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
        child: Row(
          children: [
            Flexible(
              child: Text(tr(title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF6B7280), letterSpacing: 0.3)),
            ),
            const SizedBox(width: 6),
            Text('${rows.length}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey.shade400)),
          ],
        ),
      ),
      ...rows,
    ];
  }

  Widget _thumb({List<String>? urls, required Widget fallback}) {
    final box = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(14)),
      child: fallback,
    );
    if (urls == null) return box;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: _fallbackImage(urls, 0, width: 52, height: 52, fallback: box),
    );
  }

  Widget _row({required Widget thumb, required String title, required String sub, required VoidCallback onTap, bool guide = false}) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            thumb,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                ],
              ),
            ),
            if (guide) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.auto_awesome, size: 15, color: _pink)),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }

  Widget _cityRow(City c, {bool guide = false, String? note}) {
    final flag = _flag(c.countryIsoA2);
    final photo = cityContentName(c);
    final extra = note == null ? '' : (note == 'nearby' ? ' · ${tr('nearby')}' : ' · $note');
    return _row(
      thumb: _thumb(
        urls: _withPhoto.contains(photo) ? [_photoUrl(photo!, thumb: true), _photoUrl(photo)] : null,
        fallback: Text(flag, style: const TextStyle(fontSize: 24)),
      ),
      title: cityLabel(c.name).replaceFirst(_duplicateNumber, ''),
      sub: '$flag ${_regionLabel(c)}${tr(c.country)}$extra',
      guide: guide,
      onTap: () => Navigator.pop(context, _Pick.city(c)),
    );
  }

  Widget _landmarkRow(Landmark l, List<Country> countries) {
    final iso3 = l.countriesIsoA3.isEmpty ? null : l.countriesIsoA3.first;
    Country? country;
    for (final c in countries) {
      if (c.isoA3 == iso3) country = c;
    }
    return _row(
      thumb: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: _fallbackImage(
          _landmarkUrls(l, thumb: true),
          0,
          width: 52,
          height: 52,
          fallback: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.account_balance_rounded, color: Color(0xFF94A3B8)),
          ),
        ),
      ),
      title: l.name,
      sub: '${country == null ? '' : '${_flag(country.isoA2)} '}${l.city}${country == null ? '' : ', ${tr(country.name)}'}',
      onTap: () => Navigator.pop(context, _Pick.landmark(l)),
    );
  }

  Widget _countryRow(Country c) {
    return _row(
      thumb: _thumb(fallback: Text(_flag(c.isoA2), style: const TextStyle(fontSize: 26))),
      title: tr(c.name),
      sub: tr(c.continent ?? ''),
      onTap: () => Navigator.pop(context, _Pick.country(c)),
    );
  }
}
