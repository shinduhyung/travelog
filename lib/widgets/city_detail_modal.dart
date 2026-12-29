import 'package:jidoapp/widgets/city_tour_navigation.dart';
// lib/widgets/city_detail_modal.dart

import 'dart:convert';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_guide_locations.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:collection/collection.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart' show landmarkImageUrlCandidates;
import 'package:jidoapp/widgets/landmark_photo.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/country_info_provider.dart';
import 'package:jidoapp/providers/city_info_provider.dart';
import 'package:jidoapp/widgets/my_match_badge.dart';
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:jidoapp/utils/visit_years.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/widgets/city_landmark_sheet.dart';
import 'package:jidoapp/widgets/state_dex/city_districts.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Attribute category sets
// ─────────────────────────────────────────────────────────────────────────────
const Set<String> _naturalAttributes = {
  'Mountain','Volcano','Desert','River','Lake','Sea','Beach',
  'Waterfall','Falls','Cave','Island','Unique Landscape','Glacier',
  'Canyon','Geothermal','Jungle',
};
const Set<String> _activityAttributes = {
  'Painting','Artwork','Library','Bookstore','Filming Location',
  'Theater','Performing Art','Food','Restaurant','Brewery','Winery',
  'Cafe','Fast Food','Festival','Event','Amusement Park',
  'Football Stadium','Zoo','Aquarium','Cruise Tour','Cable Car',
};
String _categoryOf(Landmark l) {
  final first = l.attributes.isNotEmpty ? l.attributes.first : '';
  if (_naturalAttributes.contains(first)) return 'Natural';
  if (_activityAttributes.contains(first)) return 'Activities';
  return 'Cultural';
}

// ─────────────────────────────────────────────────────────────────────────────
// Entry points
// ─────────────────────────────────────────────────────────────────────────────
// City keys are the unmodified app names. Guard against same-name cities abroad.
const _guideCountries = <String, String>{
  'aachen': 'DE',
  'agra': 'IN',
  'amiens': 'FR',
  'amritsar': 'IN',
  'anaheim': 'US',
  'andong': 'KR',
  'ankara': 'TR',
  'annecy': 'FR',
  'antalya': 'TR',
  'aomori': 'JP',
  'arles': 'FR',
  'asheville': 'US',
  'avignon': 'FR',
  'basel': 'CH',
  'bellinzona': 'CH',
  'bern': 'CH',
  'bordeaux': 'FR',
  'brasília': 'BR',
  'bursa': 'TR',
  'busan': 'KR',
  'buyeo': 'KR',
  'canberra': 'AU',
  'cannes': 'FR',
  'carcassonne': 'FR',
  'charlottesville': 'US',
  'chartres': 'FR',
  'chiang mai': 'TH',
  'chiang rai': 'TH',
  'colmar': 'FR',
  'curitiba': 'BR',
  'daegu': 'KR',
  'dresden': 'DE',
  'edirne': 'TR',
  'eisenach': 'DE',
  'essen': 'DE',
  'gangneung': 'KR',
  'gongju': 'KR',
  'graz': 'AT',
  'gwalior': 'IN',
  'gyeongju': 'KR',
  'hakodate': 'JP',
  'himeji': 'JP',
  'hirosaki': 'JP',
  'hiroshima': 'JP',
  'honolulu': 'US',
  'hua hin': 'TH',
  'indianapolis': 'US',
  'innsbruck': 'AT',
  'ipoh': 'MY',
  'ise': 'JP',
  'jaipur': 'IN',
  'jaisalmer': 'IN',
  'jeonju': 'KR',
  'kamakura': 'JP',
  'kanazawa': 'JP',
  'kobe': 'JP',
  'konya': 'TR',
  'kotor': 'ME',
  'kuching': 'MY',
  'kumamoto': 'JP',
  'lausanne': 'CH',
  'leipzig': 'DE',
  'lucknow': 'IN',
  'lübeck': 'DE',
  'madurai': 'IN',
  'malacca': 'MY',
  'manaus': 'BR',
  'matsumoto': 'JP',
  'memphis': 'US',
  'miami beach': 'US',
  'mostar': 'BA',
  'nagano': 'JP',
  'nagasaki': 'JP',
  'nagoya': 'JP',
  'naha': 'JP',
  'nancy': 'FR',
  'nantes': 'FR',
  'narita': 'JP',
  'nassau': 'BS',
  'new orleans': 'US',
  'nice': 'FR',
  'ohrid': 'MK',
  'okayama': 'JP',
  'otaru': 'JP',
  'pattaya': 'TH',
  'plovdiv': 'BG',
  'potsdam': 'DE',
  'putrajaya': 'MY',
  'reims': 'FR',
  'rouen': 'FR',
  'salvador': 'BR',
  'salzburg': 'AT',
  'sarajevo': 'BA',
  'savannah': 'US',
  'seogwipo': 'KR',
  'shiraz': 'IR',
  'sibiu': 'RO',
  'skopje': 'MK',
  'strasbourg': 'FR',
  'suwon': 'KR',
  'takamatsu': 'JP',
  'takayama': 'JP',
  'trier': 'DE',
  'ulm': 'DE',
  'valletta': 'MT',
  'varanasi': 'IN',
  'versailles': 'FR',
  'winnipeg': 'CA',
  'yangsan': 'KR',
  'yokohama': 'JP',
};

// JSON keys use Unicode full lowercase (U+0130 becomes i + combining dot).
String _cityGuideKey(String name) =>
    name.replaceAll('İ', 'i\u0307').trim().toLowerCase();

bool hasCityGuide(City city) {
  final key = _cityGuideKey(city.name);
  final iso = city.countryIsoA2.toUpperCase();
  final loc = cityGuideLocations[key];
  if (loc == null) return _guideCountries[key] == iso;
  if (loc.$1 != iso) return false;
  return cityDistanceKm(city.latitude, city.longitude, loc.$2, loc.$3) < 25;
}

String? cityGuideContentKey(City city) {
  final key = _cityGuideKey(city.name);
  if (hasCityGuide(city)) {
    // The original George Town guide belongs to Penang.
    return key == 'george town' ? 'george town|ky' : key;
  }
  final name = cityContentName(city);
  final content = name == null ? null : _cityGuideKey(name);
  if (_guideCountries.containsKey(content) ||
      (cityGuideLocations.containsKey(content) && content != 'george town')) {
    return null;
  }
  return name;
}

Future<void> showCityDetailModal(BuildContext context, City city, {String? description}) {
  final countryProvider = context.read<CountryProvider>();
  final country = countryProvider.allCountries
      .firstWhereOrNull((c) => c.isoA2.toUpperCase() == city.countryIsoA2.toUpperCase());
  final themeColor = country?.themeColor ?? const Color(0xFF1ABFBC);
  return showModalBottomSheet(
    context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.88, minChildSize: 0.5, maxChildSize: 0.95, expand: false,
      builder: (_, sc) => _CityDetailSheet(
          city: city, themeColor: themeColor,
          countryIsoA3: country?.isoA3, scrollController: sc, description: description),
    ),
  );
}
void showExternalCityDetailsModal(BuildContext context, City city, {String? description}) =>
    showCityDetailModal(context, city, description: description);

/// The note and photos of a city as a whole, apart from its visits.
void _showCityNote(BuildContext context, String cityName, String initialMemo, List<String> initialPhotos, Function(String, List<String>) onSave) {
  final TextEditingController memoController = TextEditingController(text: initialMemo);
  List<String> currentPhotos = List.from(initialPhotos);

  void pickImage(ImageSource source, StateSetter setStateDialog) async {
    final picker = ImagePicker();
    final pickedFile = await keepPhoto(await picker.pickImage(source: source));
    if (pickedFile != null) {
      setStateDialog(() {
        currentPhotos.add(pickedFile.path);
      });
    }
  }

  Widget buildPhotoPreview(String photoPath, int index, StateSetter setStateDialog) {
    final file = photoFile(photoPath);
    bool fileExists = file.existsSync();
    return Stack(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: fileExists
              ? ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(file, fit: BoxFit.cover),
          )
              : const Center(
            child: Icon(Icons.error_outline, color: Colors.red),
          ),
        ),
        Positioned(
          top: -8,
          right: -8,
          child: IconButton(
            icon: const Icon(Icons.remove_circle, color: Colors.red, size: 20),
            onPressed: () {
              setStateDialog(() {
                currentPhotos.removeAt(index);
              });
            },
          ),
        ),
      ],
    );
  }

  showDialog(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: Text(tr('Memo & Photos for ${cityLabel(cityName)}', entities: [cityLabel(cityName)])),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: memoController,
                    maxLines: 3,
                    decoration:  InputDecoration(
                      labelText: tr('Memo'),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                   Text(tr('Photos:'), style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      GestureDetector(
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            builder: (modalContext) => SafeArea(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    leading: const Icon(Icons.photo_library),
                                    title:  Text(tr('Photo Library')),
                                    onTap: () {
                                      Navigator.pop(modalContext);
                                      pickImage(ImageSource.gallery, setStateDialog);
                                    },
                                  ),
                                  ListTile(
                                    leading: const Icon(Icons.photo_camera),
                                    title:  Text(tr('Camera')),
                                    onTap: () {
                                      Navigator.pop(modalContext);
                                      pickImage(ImageSource.camera, setStateDialog);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            border: Border.all(color: Colors.grey.shade400),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Center(child: Icon(Icons.add_a_photo, color: Colors.blue)),
                        ),
                      ),
                      ...currentPhotos.asMap().entries.map((entry) {
                        return buildPhotoPreview(entry.value, entry.key, setStateDialog);
                      }).toList(),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child:  Text(tr('Cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  onSave(memoController.text, currentPhotos);
                  Navigator.pop(dialogContext);
                },
                child:  Text(tr('Save')),
              ),
            ],
          );
        },
      );
    },
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Sheet
// ─────────────────────────────────────────────────────────────────────────────
class _CityDetailSheet extends StatefulWidget {
  final City city;
  final Color themeColor;
  final String? countryIsoA3;
  final ScrollController scrollController;
  final String? description;
  const _CityDetailSheet({required this.city, required this.themeColor,
    required this.countryIsoA3, required this.scrollController, this.description});
  @override
  State<_CityDetailSheet> createState() => _CityDetailSheetState();
}

class _CityDetailSheetState extends State<_CityDetailSheet> {
  City get city => widget.city;
  Color get themeColor => widget.themeColor;
  String? get countryIsoA3 => widget.countryIsoA3;
  ScrollController get scrollController => widget.scrollController;

  // city_rank.json 캐시 (static → 앱 전체 공유, 한 번만 로딩)
  static Map<String, List<String>>? _cityRankCache;
  List<String>? _cityRankedNames;

  @override
  void initState() {
    super.initState();
    if (!hasCityGuide(city)) _loadCityRank();
  }

  Future<void> _loadCityRank() async {
    if (_cityRankCache == null) {
      try {
        final raw = await rootBundle.loadString('assets/city_rank.json');
        final decoded = json.decode(raw) as Map<String, dynamic>;
        _cityRankCache = decoded.map((k, v) => MapEntry(k, List<String>.from(v as List)));
      } catch (_) {
        _cityRankCache = {};
      }
    }
    if (mounted) {
      setState(() {
        _cityRankedNames = _cityRankCache![cityContentName(city)];
      });
    }
  }

  CityPlaceMatcher? _places;
  int _placesCount = -1;
  CityPlaceMatcher _placesFor(List<City> allCities) {
    if (_places == null || _placesCount != allCities.length) {
      _places = CityPlaceMatcher(city, allCities);
      _placesCount = allCities.length;
    }
    return _places!;
  }

  String get _heroUrl {
    final filename = cityPhotoFile(city);
    return 'https://firebasestorage.googleapis.com/v0/b/proboscis-2025.firebasestorage.app/o/ranked_cities%2F$filename.jpg.jpg?alt=media';
  }

  String _flag(String iso) {
    if (iso.length != 2) return '';
    final a = iso.toUpperCase().codeUnitAt(0) - 0x41 + 0x1F1E6;
    final b = iso.toUpperCase().codeUnitAt(1) - 0x41 + 0x1F1E6;
    return String.fromCharCode(a) + String.fromCharCode(b);
  }

  // ── badges ─────────────────────────────────────────────────────────────────
  Widget _safetyBadge(int level) {
    const labels = ['','Very Safe','Generally Safe','Use Caution','High Risk','Avoid'];
    const bg = [Colors.transparent,Color(0xFFE1F5EE),Color(0xFFFFF9C4),
      Color(0xFFFFF3CD),Color(0xFFFFE0CC),Color(0xFFFFDDDD)];
    const fg = [Colors.transparent,Color(0xFF0F6E56),Color(0xFF7B6100),
      Color(0xFF7B4500),Color(0xFF8B2500),Color(0xFF8B0000)];
    const icons = [Icons.shield,Icons.shield_outlined,Icons.shield_outlined,
      Icons.warning_amber_outlined,Icons.dangerous_outlined,Icons.dangerous_outlined];
    final i = level.clamp(0,5);
    return _pill(icon: icons[i], label: labels[i], bg: bg[i], fg: fg[i]);
  }

  Widget _costBadge(int level) {
    const labels = ['','\$ Very Cheap','\$\$ Affordable','\$\$\$ Moderate','\$\$\$\$ Expensive','\$\$\$\$\$ Very Expensive'];
    const bg = [Colors.transparent,Color(0xFFE1F5EE),Color(0xFFE6F1FB),
      Color(0xFFFFF9C4),Color(0xFFFFE0CC),Color(0xFFFFDDDD)];
    const fg = [Colors.transparent,Color(0xFF0F6E56),Color(0xFF185FA5),
      Color(0xFF7B6100),Color(0xFF8B2500),Color(0xFF8B0000)];
    final i = level.clamp(0,5);
    return _pill(icon: null, label: labels[i], bg: bg[i], fg: fg[i]);
  }

  Widget _pill({required IconData? icon, required String label, required Color bg, required Color fg}) =>
      Container(
        constraints: const BoxConstraints(minHeight: placeDetailBadgeMinHeight),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 3)],
          Text(tr(label), maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
        ]),
      );

  // ── section header ─────────────────────────────────────────────────────────
  Widget _secHead(String title, IconData icon) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: themeColor.withOpacity(0.06), borderRadius: BorderRadius.circular(12)),
    child: Row(children: [
      Icon(icon, size: 18, color: themeColor), const SizedBox(width: 8),
      Flexible(child: Text(tr(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: themeColor))),
    ]),
  );

  Widget _bullets(List<String> items, String Function(String) tr) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(children: items.map((t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(margin: const EdgeInsets.only(top: 7), width: 5, height: 5,
            decoration: BoxDecoration(color: themeColor, shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(child: Text(tr(t), style: const TextStyle(fontSize: 14, height: 1.5, color: Colors.black87))),
      ]),
    )).toList());
  }

  Widget _statBox(String label, String value) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
            child: Text(tr(label), maxLines: 1, softWrap: false,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600))),
        const SizedBox(height: 3),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
            child: Text(value, maxLines: 1, softWrap: false,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87))),
      ]),
    ),
  );

  Widget _cityNote(BuildContext context, CityProvider cp) {
    final detail = cp.getCityVisitDetail(city.name);
    final memo = detail?.memo?.trim() ?? '';
    final photos = detail?.photos ?? const <String>[];
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showCityNote(context, city.name, detail?.memo ?? '', photos,
          (memo, photos) => cp.updateCityMemoAndPhotos(city.name, memo, photos)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.sticky_note_2_outlined, size: 18, color: themeColor),
            const SizedBox(width: 8),
            Expanded(child: Text(memo.isEmpty ? tr('Add Memo and Photos') : memo,
                maxLines: memo.isEmpty ? 1 : 4, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, height: 1.4,
                    color: memo.isEmpty ? Colors.grey.shade600 : Colors.black87))),
          ]),
          if (photos.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(height: 64, child: ListView.separated(
              scrollDirection: Axis.horizontal, itemCount: photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ClipRRect(borderRadius: BorderRadius.circular(8),
                child: Image.file(photoFile(photos[i]), width: 64, height: 64, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(width: 64, color: Colors.grey.shade200))),
            )),
          ),
        ]),
      ),
    );
  }

  Widget _actionBtn({required IconData icon, required IconData iconActive,
    required String label, required bool isActive, required Color activeColor, required VoidCallback onTap}) =>
      InkWell(
        onTap: onTap, borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(isActive ? iconActive : icon, size: 24,
                color: isActive ? activeColor : Colors.grey.shade400),
            const SizedBox(height: 3),
            Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10,
                color: isActive ? activeColor : Colors.grey.shade600,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal)),
          ]),
        ),
      );

  // ── highlight photo card ───────────────────────────────────────────────────
  Widget _hlCard(BuildContext context, Landmark lm, LandmarksProvider lp) {
    final isVisited = lp.visitedLandmarks.contains(lm.name);
    return GestureDetector(
      onTap: () => showCityLandmarkSheet(context, lm, themeColor),
      child: Container(
        width: 130, margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 10, offset: const Offset(0,4))]),
        child: Column(children: [
          Expanded(child: Stack(children: [
            ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: LandmarkPhoto(urls: landmarkImageUrlCandidates(lm),
                    width: double.infinity, height: double.infinity,
                    placeholder: Container(color: themeColor.withOpacity(0.12)),
                    fallback: Container(color: themeColor.withOpacity(0.12),
                        child: Icon(Icons.landscape_outlined, color: themeColor.withOpacity(0.4), size: 32)))),
            if (isVisited) Positioned(top: 6, right: 6,
                child: Container(padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 4)]),
                    child: Icon(Icons.check_circle, color: themeColor, size: 16))),
          ])),
          Container(height: 48, width: double.infinity,
            decoration: BoxDecoration(
                color: isVisited ? themeColor : themeColor.withOpacity(0.85),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14))),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Align(alignment: Alignment.centerLeft,
                child: Text(lm.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, height: 1.25,
                        color: themeColor.computeLuminance() > 0.35 ? Colors.black87 : Colors.white))),
          ),
        ]),
      ),
    );
  }

  // ── grouped landmark row — highlights: bold + themed ──────────────────────
  Widget _groupedRow(BuildContext context, Landmark lm, LandmarksProvider lp, {required bool isHighlight}) {
    final isVisited = lp.visitedLandmarks.contains(lm.name);
    final noPhoto = Container(color: themeColor.withOpacity(0.08),
        child: Icon(Icons.landscape_outlined, size: 20, color: themeColor.withOpacity(0.4)));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade100))),
      child: Row(children: [
        GestureDetector(
          onTap: () => showCityLandmarkSheet(context, lm, themeColor),
          child: ClipRRect(borderRadius: BorderRadius.circular(10),
              child: SizedBox(width: 44, height: 44,
                  child: LandmarkPhoto(urls: landmarkImageUrlCandidates(lm),
                      width: 44, height: 44, placeholder: noPhoto, fallback: noPhoto))),
        ),
        const SizedBox(width: 12),
        // 이름이 한 줄이든 두 줄이든 줄 높이는 같다.
        Expanded(child: SizedBox(height: 40,
            child: Align(alignment: AlignmentDirectional.centerStart,
                child: Text(lm.name,
                    style: TextStyle(fontSize: 14, height: 1.25,
                        fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
                        color: isHighlight ? themeColor : Colors.black87),
                    maxLines: 2, overflow: TextOverflow.ellipsis)))),
        const SizedBox(width: 8),
        GestureDetector(
            onTap: () => showCityLandmarkSheet(context, lm, themeColor),
            child: Container(width: 32, height: 32, margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.menu_book_outlined, size: 17, color: Colors.grey.shade600))),
        GestureDetector(
            onTap: isVisited ? null : () { HapticFeedback.lightImpact(); lp.addVisitDate(lm.name); },
            child: Container(width: 32, height: 32,
                decoration: BoxDecoration(
                    color: isVisited ? themeColor.withOpacity(0.12) : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8)),
                child: Icon(isVisited ? Icons.check_rounded : Icons.add_rounded,
                    size: 17, color: isVisited ? themeColor : Colors.grey.shade500))),
      ]),
    );
  }

  // ── build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final cp = context.watch<CityProvider>();
    final countryProvider = context.watch<CountryProvider>();
    final lp = context.watch<LandmarksProvider>();
    final cip = context.watch<CountryInfoProvider>();
    final cityInfoProvider = context.watch<CityInfoProvider>();

    // 안내 자료(city_info)는 "Saint Petersburg"처럼 앱 이름을 쓰는 곳도 있어 두 이름으로 찾는다.
    final contentName = cityGuideContentKey(city);
    final cityInfo = contentName == null
        ? null
        : cityInfoProvider.getByName(contentName) ?? cityInfoProvider.getByName(city.name);
    final facts = trTogether([...?cityInfo?.geography, ...?cityInfo?.history, ...?cityInfo?.transportation, ...?cityInfo?.tips]);
    final hlNames = (cityInfo?.highlights ?? []).toSet();

    final detail = cp.getCityVisitDetail(city.name);
    final visitCount = detail?.visitCount ?? 0;
    final totalDays = detail?.totalDurationInDays() ?? 0;
    final isHomeCity = cp.homeCityName == city.name;
    final hasLived = detail?.hasLived ?? false;
    final isWishlisted = detail?.isWishlisted ?? false;
    // 예전 티어 화면은 별점을 10점 만점으로 저장했다.
    final savedRating = detail?.rating ?? 0.0;
    final rating = savedRating > 5 ? savedRating / 2 : savedRating;

    final safetyLevel = countryIsoA3 != null
        ? (cip.countryInfoMap[countryIsoA3]?.safetyLevel ?? 0) : 0;

    final country = countryProvider.allCountries.firstWhereOrNull(
            (c) => c.isoA2.toUpperCase() == city.countryIsoA2.toUpperCase());

    final places = _placesFor(cp.allCities);
    final allLm = lp.allLandmarks
        .where((l) => places.matches(l.city, l.latitude, l.longitude)).toList()
      ..sort((a, b) {
        final ra = a.local_rank > 0 ? a.local_rank : 9999;
        final rb = b.local_rank > 0 ? b.local_rank : 9999;
        return ra.compareTo(rb);
      });

    List<Landmark> hlCards;
    if (hasCityGuide(city)) {
      // Only StateDex selections that still match this city, in the curated order.
      hlCards = hlNames
          .map((name) => allLm.firstWhereOrNull((item) => item.name == name))
          .whereType<Landmark>()
          .toList();
    } else if (_cityRankedNames != null && _cityRankedNames!.isNotEmpty) {
      // city_rank.json 순서 유지하며 매칭
      // 뉴델리의 Red Fort처럼 이웃 도시 소속으로 적힌 대표 랜드마크도 찾는다.
      hlCards = _cityRankedNames!
          .map((n) => allLm.firstWhereOrNull((l) => l.name == n) ??
              lp.allLandmarks.firstWhereOrNull((l) => l.name == n && places.isNear(l.latitude, l.longitude)))
          .whereType<Landmark>().toList();
      if (hlCards.isEmpty) hlCards = allLm.take(5).toList();
    } else if (hlNames.isNotEmpty) {
      hlCards = (cityInfo!.highlights)
          .map((n) => allLm.firstWhereOrNull((l) => l.name == n))
          .whereType<Landmark>().toList();
      if (hlCards.isEmpty) hlCards = allLm.take(5).toList();
    } else {
      hlCards = allLm.take(5).toList();
    }

    final Map<String, List<Landmark>> byCategory = {};
    for (final l in allLm) byCategory.putIfAbsent(_categoryOf(l), () => []).add(l);

    Map<String, List<Landmark>> attrGroups(List<Landmark> items) {
      final Map<String, List<Landmark>> g = {};
      for (final l in items) {
        g.putIfAbsent(l.attributes.isNotEmpty ? l.attributes.first : 'Other', () => []).add(l);
      }
      return g;
    }
    const catOrder = ['Cultural','Natural','Activities'];

    return Container(
      decoration: const BoxDecoration(color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      child: SingleChildScrollView(
        controller: scrollController,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CityTourButton(city: city.name, countryCode: city.countryIsoA2, latitude: city.latitude, longitude: city.longitude),

          Center(child: Container(width: 36, height: 4,
              margin: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),

          // ── hero 200px ────────────────────────────────────────────────────
          const SizedBox(height: 10),
          AspectRatio(
              aspectRatio: 16 / 9,
              child: CachedNetworkImage(imageUrl: _heroUrl, fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: themeColor.withOpacity(0.08)),
                  errorWidget: (_, __, ___) => Container(color: themeColor.withOpacity(0.08),
                      child: Icon(Icons.location_city_rounded, size: 48, color: themeColor.withOpacity(0.3))))),

          Padding(
            padding: const EdgeInsets.fromLTRB(20,16,20,0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

              // title
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(_flag(city.countryIsoA2)), style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(child: Text(cityLabel(city.name),
                    style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.black87))),
                if (city.gawcTier.isNotEmpty && city.gawcTier != 'N/A')
                  Container(margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFFFAEEDA), borderRadius: BorderRadius.circular(20)),
                      child: Text(tr(city.gawcTier), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF854F0B)))),
              ]),
              const SizedBox(height: 3),
              Text([tr(city.country), if (country?.continent != null) tr(country!.continent!)].join(' · '),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),

              if (widget.description != null && widget.description!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(trTogether([widget.description])(widget.description!),
                    style: TextStyle(fontSize: 14, height: 1.5, color: Colors.grey.shade800)),
              ],

              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                  if (safetyLevel > 0) _safetyBadge(safetyLevel),
                  if (cityInfo != null && cityInfo.costLevel > 0) _costBadge(cityInfo.costLevel),
                  if (cityInfo?.isCapital ?? (city.capitalStatus == CapitalStatus.capital))
                    _pill(icon: Icons.star_rounded, label: 'Capital',
                        bg: const Color(0xFFF3E8FF), fg: const Color(0xFF7E22CE)),
                  if (cityInfo?.isLargestCity ?? cp.largestCities.any((c) =>
                      c.name == city.name && c.countryIsoA2 == city.countryIsoA2))
                    _pill(icon: Icons.emoji_events_rounded, label: 'Largest city',
                        bg: const Color(0xFFFEE2E2), fg: const Color(0xFFB91C1C)),
                  MyMatchBadge.city(city: city),
                ]),
              ),

              const SizedBox(height: 14),
              Row(children: [
                _statBox('Population', cityInfo?.population ??
                    (city.population > 0 ? NumberFormat.decimalPattern('en_US').format(city.population) : 'N/A')),
                const SizedBox(width: 8),
                _statBox('Area', cityInfo?.areaKm2 == null ? 'N/A'
                    : '${NumberFormat('#,##0.##', 'en_US').format(cityInfo!.areaKm2)} km²'),
                const SizedBox(width: 8),
                _statBox('Timezone', cityInfo?.timezone ?? 'N/A'),
              ]),

              const SizedBox(height: 16),
              Divider(color: Colors.grey.shade100),
              const SizedBox(height: 4),

              // How often is said above the visits themselves.
              if (visitCount == 0) ...[
                Text(tr('Not visited yet'),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                const SizedBox(height: 10),
              ],

              // action + rating
              Row(children: [
                Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Row(children: [
                  _actionBtn(icon: Icons.home_outlined, iconActive: Icons.home_rounded,
                      label: 'Home', isActive: isHomeCity, activeColor: themeColor,
                      onTap: () => cp.setCityHomeStatus(city.name, !isHomeCity)),
                  _actionBtn(icon: Icons.apartment_outlined, iconActive: Icons.apartment_rounded,
                      label: 'Lived', isActive: hasLived, activeColor: themeColor,
                      onTap: () => cp.toggleCityLivedStatus(city.name)),
                  _actionBtn(icon: Icons.favorite_border, iconActive: Icons.favorite,
                      label: 'Favorite', isActive: isWishlisted, activeColor: Colors.red,
                      onTap: () => cp.toggleCityWishlistStatus(city.name)),
                ]))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade200)),
                  child: Column(children: [
                    RatingBar.builder(initialRating: rating, minRating: 0, allowHalfRating: true,
                        itemCount: 5, itemSize: 20.0,
                        itemBuilder: (_, __) => const Icon(Icons.star, color: Colors.amber),
                        onRatingUpdate: (r) => cp.setCityRating(city.name, r)),
                    const SizedBox(height: 4),
                    Text(tr(rating > 0 ? rating.toStringAsFixed(1) : 'Rate'),
                        style: TextStyle(fontSize: 11, color: Colors.amber.shade800, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ]),

              CityDistricts(
                key: ValueKey('districts_${city.name}'),
                city: city,
                selected: [for (final r in detail?.visitDateRanges ?? const <DateRange>[]) ...r.districts],
                onToggle: (d, v) => cp.setDistrictVisited(city.name, d, v),
              ),

              const SizedBox(height: 10),
              _cityNote(context, cp),

              // ── Add Visit → addCityDateRange (즉시 생성, unknown) ─────────
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Flexible(child: Text(tr('History ($visitCount visits, $totalDays days)'),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall)),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add),
                  label:  Text(tr('Add Visit')),
                  onPressed: () {
                    cp.addCityDateRange(city.name);
                    HapticFeedback.mediumImpact();
                  },
                  style: OutlinedButton.styleFrom(
                      foregroundColor: themeColor, side: BorderSide(color: themeColor)),
                ),
              ]),
              const SizedBox(height: 8),

              // visit record tiles
              if (detail != null && detail.visitDateRanges.isNotEmpty)
                ...detail.visitDateRanges.asMap().entries.map((entry) {
                  final index = entry.key;
                  final dateRange = entry.value;
                  return _CityVisitDetailEditorSheet(
                    key: ValueKey('${city.name}_visit_${index}_$cityDateRangeRemovals'),
                    city: city,
                    range: dateRange,
                    onSave: (updatedRange) => cp.updateCityDateRange(city.name, index, updatedRange),
                    onDelete: () => cp.removeCityDateRange(city.name, index),
                  );
                }).toList()
              else
                Padding(padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(tr('No visits recorded.'),
                        style: TextStyle(color: Colors.grey.shade500))),

              Divider(color: Colors.grey.shade100, height: 36),

              // info sections
              if (cityInfo != null && cityInfo.geography.isNotEmpty) ...[
                _secHead('Geography', Icons.terrain_outlined), const SizedBox(height: 8),
                _bullets(cityInfo.geography, facts), const SizedBox(height: 16),
              ],
              if (cityInfo != null && cityInfo.history.isNotEmpty) ...[
                _secHead('City History', Icons.account_balance_outlined), const SizedBox(height: 8),
                _bullets(cityInfo.history, facts), const SizedBox(height: 16),
              ],
              if (cityInfo != null && cityInfo.transportation.isNotEmpty) ...[
                _secHead('Transportation', Icons.directions_transit_outlined), const SizedBox(height: 8),
                _bullets(cityInfo.transportation, facts), const SizedBox(height: 16),
              ],
              if (cityInfo != null && cityInfo.tips.isNotEmpty) ...[
                _secHead('Travel Tips', Icons.lightbulb_outline), const SizedBox(height: 8),
                _bullets(cityInfo.tips, facts), const SizedBox(height: 16),
              ],
              if (cityInfo != null && cityInfo.tags.isNotEmpty) ...[
                _secHead('Tags', Icons.label_outline), const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8,
                    children: cityInfo.tags.map((t) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.grey.shade200)),
                        child: Text(tr(t), style: TextStyle(fontSize: 12, color: Colors.grey.shade700)))).toList()),
                const SizedBox(height: 16),
              ],

              // landmarks
              if (hlCards.isNotEmpty) ...[
                _secHead('Highlights in ${cityLabel(city.name)}', Icons.emoji_events_outlined),
                const SizedBox(height: 12),
                SizedBox(height: 180,
                    child: ListView.builder(scrollDirection: Axis.horizontal, padding: EdgeInsets.zero,
                        itemCount: hlCards.length,
                        itemBuilder: (_, i) => _hlCard(context, hlCards[i], lp))),
                const SizedBox(height: 16),
              ],
              if (allLm.isNotEmpty) ...[
                ...catOrder.where((cat) => byCategory.containsKey(cat)).expand((cat) {
                  final groups = attrGroups(byCategory[cat]!);
                  return [
                    Padding(padding: const EdgeInsets.only(top: 4, bottom: 8),
                        child: Text(tr(cat), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                            color: Colors.grey.shade700, letterSpacing: 0.3))),
                    Container(
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                          children: groups.entries.expand((entry) => [
                            if (groups.length > 1)
                              Padding(padding: const EdgeInsets.only(top: 10, bottom: 2),
                                  child: Text(tr(entry.key), style: TextStyle(fontSize: 11,
                                      fontWeight: FontWeight.w600, color: themeColor, letterSpacing: 0.2))),
                            ...entry.value.map((l) => _groupedRow(context, l, lp, isHighlight: hlNames.contains(l.name))),
                          ]).toList()),
                    ),
                    const SizedBox(height: 10),
                  ];
                }),
              ],

              const SizedBox(height: 32),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _CityVisitDetailEditorSheet — cities_screen.dart의 것과 동일
// ─────────────────────────────────────────────────────────────────────────────
class _CityVisitDetailEditorSheet extends StatefulWidget {
  final City city;
  final DateRange range;
  final ValueChanged<DateRange> onSave;
  final VoidCallback onDelete;
  const _CityVisitDetailEditorSheet({super.key, required this.city, required this.range, required this.onSave, required this.onDelete});
  @override
  State<_CityVisitDetailEditorSheet> createState() => _CityVisitDetailEditorSheetState();
}

class _CityVisitDetailEditorSheetState extends State<_CityVisitDetailEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _memoController;
  late final TextEditingController _durationController;
  late bool _isLayover;
  late bool _isTransfer;
  int? _arrivalYear, _arrivalMonth, _arrivalDay;
  int? _departureYear, _departureMonth, _departureDay;
  List<String> _currentPhotos = [];
  int? _userDuration;
  DateTime? _savedArrival, _savedDeparture;
  final ExpansionTileController _expansionTileController = ExpansionTileController();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.range.title);
    _memoController = TextEditingController(text: widget.range.memo);
    _isLayover = widget.range.isLayover;
    _isTransfer = widget.range.isTransfer;
    _currentPhotos = List.from(widget.range.photos);
    _userDuration = widget.range.userDefinedDuration;
    _savedArrival = widget.range.arrival;
    _savedDeparture = widget.range.departure;
    _arrivalYear = widget.range.arrival?.year;
    _arrivalMonth = widget.range.arrival?.month;
    _arrivalDay = widget.range.arrival?.day;
    _departureYear = widget.range.departure?.year;
    _departureMonth = widget.range.departure?.month;
    _departureDay = widget.range.departure?.day;
    if (widget.range.userDefinedDuration != null) {
      _durationController = TextEditingController(text: widget.range.userDefinedDuration.toString());
    } else {
      final calc = _calculateDuration();
      _durationController = TextEditingController(
          text: calc?.toString() ?? (widget.range.isDurationUnknown ? 'Unknown' : ''));
    }
  }

  @override
  void dispose() {
    _titleController.dispose(); _memoController.dispose(); _durationController.dispose(); super.dispose();
  }

  int? _calculateDuration() {
    if (_arrivalYear == null || _arrivalMonth == null || _arrivalDay == null ||
        _departureYear == null || _departureMonth == null || _departureDay == null) return null;
    final arr = DateTime(_arrivalYear!, _arrivalMonth!, _arrivalDay!);
    final dep = DateTime(_departureYear!, _departureMonth!, _departureDay!);
    if (dep.isBefore(arr)) return null;
    return calendarDaysBetween(arr, dep) + 1;
  }

  DateTime? _dateOf(int? y, int? m, int? d) {
    if (y == null || m == null || d == null) return null;
    return d > DateUtils.getDaysInMonth(y, m) ? null : DateTime(y, m, d);
  }

  /// 화면에 입력된 값 전체를 바로 저장한다. copyWith는 null을 "그대로"로 보므로 비운 날짜·기간은 직접 넣는다.
  /// 출발이 도착보다 빠르면 고치는 중으로 보고 날짜만 마지막으로 저장된 값을 유지한다.
  void _autoSave() {
    var arrival = _dateOf(_arrivalYear, _arrivalMonth, _arrivalDay);
    var departure = _dateOf(_departureYear, _departureMonth, _departureDay);
    if (arrival != null && departure != null && departure.isBefore(arrival)) {
      arrival = _savedArrival;
      departure = _savedDeparture;
    }
    _savedArrival = arrival;
    _savedDeparture = departure;
    widget.onSave(widget.range.copyWith(
      title: _titleController.text,
      memo: _memoController.text,
      isLayover: _isLayover,
      isTransfer: _isTransfer,
      photos: List.of(_currentPhotos),
    )
      ..arrival = arrival
      ..departure = departure
      ..userDefinedDuration = _userDuration);
  }

  void _handleSave() {
    final userDuration = int.tryParse(_durationController.text);
    if (_arrivalYear != null && _arrivalMonth != null && _arrivalDay != null &&
        _departureYear != null && _departureMonth != null && _departureDay != null) {
      final arr = DateTime(_arrivalYear!, _arrivalMonth!, _arrivalDay!);
      final dep = DateTime(_departureYear!, _departureMonth!, _departureDay!);
      if (dep.isBefore(arr)) {
        ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text(tr('Departure date cannot be before arrival date.'))));
        return;
      }
    }
    final isAllKnown = _arrivalYear != null && _arrivalMonth != null && _arrivalDay != null &&
        _departureYear != null && _departureMonth != null && _departureDay != null;
    final calc = isAllKnown ? _calculateDuration() : null;
    final finalDuration = userDuration ?? calc;
    _userDuration = finalDuration;
    _savedArrival = _dateOf(_arrivalYear, _arrivalMonth, _arrivalDay);
    _savedDeparture = _dateOf(_departureYear, _departureMonth, _departureDay);
    final updated = widget.range.copyWith(
      title: _titleController.text, memo: _memoController.text,
      isLayover: _isLayover, isTransfer: _isTransfer,
      isDurationUnknown: finalDuration == null || finalDuration <= 0,
      photos: List.of(_currentPhotos),
    )
      ..userDefinedDuration = finalDuration
      ..arrival = _savedArrival
      ..departure = _savedDeparture;
    widget.onSave(updated);
    _expansionTileController.collapse();
  }

  void _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final f = await keepPhoto(await picker.pickImage(source: source));
    if (f == null || !mounted) return;
    setState(() => _currentPhotos.add(f.path));
    _autoSave();
  }

  Widget _buildPhotoPreview(String photoPath, int index) {
    final file = photoFile(photoPath);
    return Stack(children: [
      Container(width: 80, height: 80,
          decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade400)),
          child: file.existsSync()
              ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(file, fit: BoxFit.cover))
              : const Center(child: Icon(Icons.error_outline, color: Colors.red))),
      Positioned(top: -8, right: -8,
          child: IconButton(icon: const Icon(Icons.remove_circle, color: Colors.red, size: 20),
              onPressed: () {
                setState(() => _currentPhotos.removeAt(index));
                _autoSave();
              })),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final int? calc = _calculateDuration();
    final int? finalDuration = _userDuration ?? calc;
    final String durationText = finalDuration?.toString() ?? (widget.range.isDurationUnknown ? 'Unknown' : '');

    if (_userDuration == null) {
      if (finalDuration != null && _durationController.text != finalDuration.toString()) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _durationController.text = finalDuration.toString();
        });
      } else if (finalDuration == null && _durationController.text.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _durationController.text = '';
        });
      }
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4.0),
      elevation: 1,
      child: ExpansionTile(
        controller: _expansionTileController,
        title: Text(tr(widget.range.title.isNotEmpty ? widget.range.title : 'Visit Record')),
        subtitle: Text(
          widget.range.arrival == null && widget.range.departure == null && durationText.isEmpty ? tr('Unknown') :
          tr('${widget.range.arrival != null ? DateFormat('yyyy-MM-dd').format(widget.range.arrival!) : 'Unknown'}'
              ' - ${widget.range.departure != null ? DateFormat('yyyy-MM-dd').format(widget.range.departure!) : 'Unknown'}'
              ' (Duration: $durationText days)'),
          style: const TextStyle(fontSize: 11),
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: widget.onDelete),
        ]),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: _titleController,
                  decoration:  InputDecoration(labelText: tr('Title'), border: OutlineInputBorder()),
                  onChanged: (_) => _autoSave()),
              const SizedBox(height: 12),
              TextField(controller: _memoController,
                  decoration:  InputDecoration(labelText: tr('Memo'), border: OutlineInputBorder()),
                  maxLines: 3,
                  onChanged: (_) => _autoSave()),
              CityDistricts(
                city: widget.city,
                selected: widget.range.districts,
                onToggle: (d, v) => widget.onSave(widget.range.copyWith(districts: [
                  for (final n in widget.range.districts)
                    if (n != d) n,
                  if (v) d,
                ])),
              ),
              const SizedBox(height: 16),
               Text(tr('Photos:'), style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(spacing: 10, runSpacing: 10, children: [
                GestureDetector(
                  onTap: () => showModalBottomSheet(context: context,
                      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
                        ListTile(leading: const Icon(Icons.photo_library), title:  Text(tr('Photo Library')),
                            onTap: () { Navigator.pop(ctx); _pickImage(ImageSource.gallery); }),
                        ListTile(leading: const Icon(Icons.photo_camera), title:  Text(tr('Camera')),
                            onTap: () { Navigator.pop(ctx); _pickImage(ImageSource.camera); }),
                      ]))),
                  child: Container(width: 80, height: 80,
                      decoration: BoxDecoration(color: Colors.grey.shade100, border: Border.all(color: Colors.grey.shade400), borderRadius: BorderRadius.circular(8)),
                      child: const Center(child: Icon(Icons.add_a_photo, color: Colors.blue))),
                ),
                ..._currentPhotos.asMap().entries.map((e) => _buildPhotoPreview(e.value, e.key)),
              ]),
              const Divider(height: 24),
              _buildDateSection('Arrival', _arrivalYear, _arrivalMonth, _arrivalDay, (y, m, d) {
                setState(() {
                  _arrivalYear = y; _arrivalMonth = m; _arrivalDay = d;
                  _userDuration = null;
                });
                _autoSave();
              }),
              const SizedBox(height: 12),
              _buildDateSection('Departure', _departureYear, _departureMonth, _departureDay, (y, m, d) {
                setState(() {
                  _departureYear = y; _departureMonth = m; _departureDay = d;
                  _userDuration = null;
                });
                _autoSave();
              }),
              const SizedBox(height: 12),
              TextField(controller: _durationController,
                  decoration:  InputDecoration(labelText: tr('Duration (days)'), border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (val) {
                    _userDuration = int.tryParse(val);
                    _autoSave();
                  }),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                   Flexible(child: Text(tr('Transfer'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Checkbox(value: _isTransfer, onChanged: (val) {
                    setState(() => _isTransfer = val ?? false);
                    _autoSave();
                  }),
                ])),
                Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                   Flexible(child: Text(tr('Layover'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Checkbox(value: _isLayover, onChanged: (val) {
                    setState(() => _isLayover = val ?? false);
                    _autoSave();
                  }),
                ])),
              ]),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: widget.onDelete,
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                    child:  Text(tr('Delete'), style: TextStyle(color: Colors.red)))),
                const SizedBox(width: 8),
                Expanded(child: ElevatedButton(onPressed: _handleSave,
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                    child:  Text(tr('Save')))),
              ]),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSection(String label, int? year, int? month, int? day,
      Function(int?, int?, int?) onChanged) {
    final years = visitYears(year);
    final months = [null, ...List.generate(12, (i) => i + 1)];
    int daysInMonth = 31;
    if (year != null && month != null) {
      try { daysInMonth = DateUtils.getDaysInMonth(year, month); } catch (_) {}
    }
    final days = [null, ...List.generate(daysInMonth, (i) => i + 1)];
    final currentDay = (day != null && day <= daysInMonth) ? day : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr(label), style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _buildDropdown('Year', year, years, (val) => onChanged(val, month, currentDay))),
        const SizedBox(width: 8),
        Expanded(child: _buildDropdown('Month', month, months, (val) => onChanged(year, val, currentDay))),
        const SizedBox(width: 8),
        Expanded(child: _buildDropdown('Day', currentDay, days, (val) => onChanged(year, month, val))),
      ]),
    ]);
  }

  Widget _buildDropdown<T>(String hint, T? value, List<T> items, ValueChanged<T?> onChanged) =>
      DropdownButtonFormField<T>(
        borderRadius: BorderRadius.circular(16),
        isExpanded: true,
        value: value, isDense: true,
        decoration: InputDecoration(labelText: tr(hint), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12)),
        items: items.map((item) => DropdownMenuItem<T>(value: item,
            child: Text(tr(item?.toString() ?? 'Unknown'),
                style: TextStyle(fontSize: item == null ? 11.0 : 15.0,
                    color: item == null ? Colors.grey.shade600 : null),
                maxLines: 1, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: onChanged,
      );
}
