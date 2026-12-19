// lib/screens/airports_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/widgets/region_filter_bar.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/screens/airport_stats_screen.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/screens/login_prompt_screen.dart';
import 'package:jidoapp/utils/premium_access_manager.dart';
import 'package:jidoapp/widgets/flight_design/airport_globe.dart';
import 'package:provider/provider.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'dart:math';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:collection/collection.dart';

// Map color mode enum
enum AirportColorMode { singleColor, byUseCount, byRating }

// Sorting options enum
enum AirportSortOption {
  alphabetical,
  byCounts,
  lastVisitDate,
  byRatings,
  myHubs,
  favorites,
}

// --- Data Model Classes ---
class UseCountRange {
  int from;
  Color color;
  TextEditingController controller;

  UseCountRange({required this.from, required this.color})
      : controller = TextEditingController(text: from.toString());

  UseCountRange copyWith({int? from, Color? color}) {
    return UseCountRange(
      from: from ?? this.from,
      color: color ?? this.color,
    );
  }
}

class RatingCategory {
  double rating;
  Color color;

  RatingCategory({required this.rating, required this.color});

  RatingCategory copyWith({double? rating, Color? color}) {
    return RatingCategory(
      rating: rating ?? this.rating,
      color: color ?? this.color,
    );
  }
}

class AirportsScreen extends StatefulWidget {
  final String? initialAirportIata;

  const AirportsScreen({super.key, this.initialAirportIata});

  @override
  State<AirportsScreen> createState() => _AirportsScreenState();
}

class _AirportsScreenState extends State<AirportsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  RegionFilter _region = const RegionFilter();

  RegionPlace _placeOf(Airport airport, CountryProvider countries) => (
        countries: [?countries.countriesByIso[airport.country.toUpperCase()]],
        city: '',
      );

  AirportColorMode _colorMode = AirportColorMode.byUseCount;
  AirportSortOption _currentSortOption = AirportSortOption.byCounts;

  // --- Default Values ---
  Color _getDefaultSingleUseColor() => Colors.brown.shade400;
  Color _getDefaultHubColor() => Colors.black;
  bool _isHubColorEnabled = true;
  final Color _wineColor = Colors.red.shade800;

  List<UseCountRange> _getDefaultUseCountRanges() => [
    UseCountRange(from: 1, color: Colors.blue.shade200),
    UseCountRange(from: 2, color: Colors.blue.shade400),
    UseCountRange(from: 3, color: Colors.blue.shade600),
    UseCountRange(from: 4, color: Colors.blue.shade800),
    UseCountRange(from: 5, color: Colors.indigo.shade900),
  ];

  List<RatingCategory> _getDefaultRatingCategories() => [
    RatingCategory(rating: 1.0, color: Colors.red.shade300),
    RatingCategory(rating: 2.0, color: Colors.orange.shade400),
    RatingCategory(rating: 3.0, color: Colors.yellow.shade600),
    RatingCategory(rating: 4.5, color: Colors.green.shade700),
  ];

  late Color _singleUseColor;
  late List<UseCountRange> _useCountRanges;
  late List<RatingCategory> _ratingCategories;
  late Color _hubColor;

  bool _initialModalShown = false;
  static const _hubAccent = Color(0xFFFFB300);

  @override
  void initState() {
    super.initState();
    _singleUseColor = _getDefaultSingleUseColor();
    _useCountRanges = _getDefaultUseCountRanges();
    _ratingCategories = _getDefaultRatingCategories();
    _hubColor = _getDefaultHubColor();

    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text;
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.initialAirportIata != null && !_initialModalShown) {
      final provider = Provider.of<AirportProvider>(context, listen: false);
      if (!provider.isLoading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final airport = provider.allAirports.firstWhereOrNull(
                    (a) => a.iataCode == widget.initialAirportIata
            );
            if (airport != null) {
              _showAirportDetailsModal(airport);
              setState(() {
                _initialModalShown = true;
              });
            }
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    for (var range in _useCountRanges) {
      range.controller.dispose();
    }
    super.dispose();
  }

  String _getFlagEmoji(String countryCode) {
    if (countryCode.length != 2) return '🏳️';
    final int firstLetter = countryCode.toUpperCase().codeUnitAt(0) - 0x41 + 0x1F1E6;
    final int secondLetter = countryCode.toUpperCase().codeUnitAt(1) - 0x41 + 0x1F1E6;
    return String.fromCharCode(firstLetter) + String.fromCharCode(secondLetter);
  }

  /// Dot colour by how often the airport was used; hubs keep their own.
  Color _getAirportColor(Airport airport, AirportProvider provider) {
    if (provider.isHub(airport.iataCode) && _isHubColorEnabled) {
      return _hubColor;
    }
    return _useColor(provider.getVisitCount(airport.iataCode));
  }

  Color _useColor(int uses) =>
      _useCountRanges.lastWhereOrNull((r) => uses >= r.from)?.color ??
      _useCountRanges.first.color;

  Widget _buildMap(
    AirportProvider airportProvider,
    CountryProvider countryProvider,
  ) {
    final used = airportProvider.allAirports
        .where((a) => airportProvider.isVisited(a.iataCode))
        .toList();
    final hub = airportProvider.currentHubIata;
    final home = airportProvider.allAirports.firstWhereOrNull(
      (a) => a.iataCode == hub,
    );
    final visits = used.fold<int>(
      0,
      (sum, a) => sum + airportProvider.getVisitCount(a.iataCode),
    );

    return Column(
      children: [
        const SizedBox(height: 8),
        AirportGlobe(
          key: const ValueKey('airport-globe'),
          countries: countryProvider.allCountries,
          centre: home == null ? null : (home.latitude, home.longitude),
          size: min(MediaQuery.sizeOf(context).width - 40, 340),
          dots: [
            for (final a in used)
              (
                lat: a.latitude,
                lon: a.longitude,
                color: _getAirportColor(a, airportProvider),
                hub: airportProvider.isHub(a.iataCode),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              for (final range in _useCountRanges)
                _legend(
                  range.color,
                  range == _useCountRanges.last
                      ? '${range.from}+'
                      : '${range.from}',
                ),
              _legend(_hubColor, tr('My Hub'), ring: true),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              _total(used.length, tr('Airports')),
              _total(used.map((a) => a.country).toSet().length, tr('Countries')),
              _total(visits, tr('Visits')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _legend(Color color, String label, {bool ring = false}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: ring ? Border.all(color: _hubAccent, width: 2.5) : null,
        ),
      ),
      const SizedBox(width: 4),
      Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.grey.shade700,
        ),
      ),
    ],
  );

  Widget _total(int value, String label) => Expanded(
    child: Column(
      children: [
        Text(
          '$value',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    ),
  );

  void _showMemoAndPhotoDialog(BuildContext context, String iataCode, {int? useIndex, bool isForLounge = false}) {
    final provider = Provider.of<AirportProvider>(context, listen: false);

    final isPerUseMemo = useIndex != null;
    String initialMemo = '';
    List<String> initialPhotos = [];
    AirportVisitEntry? visitEntry;

    if (isForLounge && isPerUseMemo) {
      visitEntry = provider.getVisitEntries(iataCode)[useIndex - 1];
      initialMemo = visitEntry.loungeMemo ?? '';
      initialPhotos = visitEntry.loungePhotos;
    } else if (isPerUseMemo) {
      initialMemo = '';
      initialPhotos = [];
    } else {
      initialMemo = provider.getMemo(iataCode);
      initialPhotos = provider.getPhotos(iataCode);
    }

    final TextEditingController memoController = TextEditingController(text: initialMemo);
    List<String> currentPhotos = List.from(initialPhotos);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            void _pickImage(ImageSource source) async {
              final picker = ImagePicker();
              final pickedFile = await picker.pickImage(source: source);

              if (pickedFile != null) {
                setStateDialog(() {
                  currentPhotos.add(pickedFile.path);
                });
              }
            }

            Widget _buildPhotoPreview(String photoPath, int index) {
              final file = File(photoPath);
              bool fileExists = file.existsSync();

              return Stack(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade400)
                    ),
                    child: fileExists
                        ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        file,
                        fit: BoxFit.cover,
                      ),
                    )
                        : const Center(
                      child: Icon(Icons.broken_image, color: Colors.red),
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

            return AlertDialog(
              title: Text(isForLounge && isPerUseMemo ? 'Lounge Memo & Photos for Visit #${useIndex}' : (isPerUseMemo ? 'Memo & Photos for Use #$useIndex' : 'Memo & Photos for $iataCode')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                     Text(tr('Memo:'), style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: memoController,
                      maxLines: 5,
                      minLines: 3,
                      decoration:  InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: tr('Write your thoughts here...'),
                      ),
                    ),
                    const SizedBox(height: 20),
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
                              builder: (BuildContext modalContext) {
                                return SafeArea(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      ListTile(
                                        leading: const Icon(Icons.photo_library),
                                        title:  Text(tr('Photo Library')),
                                        onTap: () {
                                          Navigator.pop(modalContext);
                                          _pickImage(ImageSource.gallery);
                                        },
                                      ),
                                      ListTile(
                                        leading: const Icon(Icons.photo_camera),
                                        title:  Text(tr('Camera')),
                                        onTap: () {
                                          Navigator.pop(modalContext);
                                          _pickImage(ImageSource.camera);
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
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
                            child:  Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo, color: Colors.blue),
                                  Text(tr('Add Photo'), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 10)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        ...currentPhotos.asMap().entries.map((entry) {
                          return _buildPhotoPreview(entry.value, entry.key);
                        }).toList(),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child:  Text(tr('Cancel')),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                ),
                ElevatedButton(
                  child:  Text(tr('Save')),
                  onPressed: () {
                    if (isForLounge && isPerUseMemo) {
                      provider.updateVisitEntry(
                        iataCode,
                        useIndex - 1,
                        loungeMemo: memoController.text,
                        loungePhotos: currentPhotos,
                      );
                    } else if (!isPerUseMemo) {
                      provider.updateMemoAndPhotos(
                          iataCode,
                          memoController.text,
                          currentPhotos
                      );
                    }
                    Navigator.of(dialogContext).pop();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDropdown<T>(
      String hint, T? value, List<T?> items, ValueChanged<T?> onChanged) {
    return DropdownButtonFormField<T>(
      isExpanded: true,
      value: value,
      isDense: true,
      decoration: InputDecoration(
          labelText: tr(hint),
          border: const OutlineInputBorder(),
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 10, vertical: 12)),
      items: items
          .map((item) => DropdownMenuItem<T>(
        value: item as T?,
        child: Text(
          tr(item?.toString() ?? 'Unknown'),
          style: TextStyle(
            fontSize: (item == null) ? 11.0 : 15.0,
            color: (item == null) ? Colors.grey.shade600 : null,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ))
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildDateSection(BuildContext context, AirportVisitEntry use, int index, AirportProvider provider) {
    int? year = use.year;
    int? month = use.month;
    int? day = use.day;

    final years = [
      null,
      ...List.generate(80, (i) => DateTime.now().year - i)
    ];
    final months = [null, ...List.generate(12, (i) => i + 1)];
    final days = [null, ...List.generate(31, (i) => i + 1)];

    final iataCode = provider.allAirports.firstWhere((a) => provider.getVisitEntries(a.iataCode).contains(use)).iataCode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
             Flexible(child: Text(tr('Visit Date'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.bold))),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.clear, size: 20),
              onPressed: () {
                provider.updateVisitEntry(
                    iataCode,
                    index,
                    year: null,
                    month: null,
                    day: null
                );
              },
              tooltip: tr('Clear Date'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
                child: _buildDropdown<int>(
                    'Year',
                    year,
                    years.cast<int?>(),
                        (val) {
                      provider.updateVisitEntry(
                        iataCode,
                        index,
                        year: val,
                      );
                    }
                )
            ),
            const SizedBox(width: 8),
            Expanded(
                child: _buildDropdown<int>(
                    'Month',
                    month,
                    months.cast<int?>(),
                        (val) {
                      provider.updateVisitEntry(
                        iataCode,
                        index,
                        month: val,
                      );
                    }
                )
            ),
            const SizedBox(width: 8),
            Expanded(
                child: _buildDropdown<int>(
                    'Day',
                    day,
                    days.cast<int?>(),
                        (val) {
                      provider.updateVisitEntry(
                        iataCode,
                        index,
                        day: val,
                      );
                    }
                )
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUseDetails(BuildContext context, Airport airport, AirportProvider provider) {
    final uses = provider.getVisitEntries(airport.iataCode);
    final currentRating = provider.getRating(airport.iataCode);
    final isHub = provider.isHub(airport.iataCode);
    final isFavorite = provider.isFavorite(airport.iataCode);
    final loungeVisitCount = provider.getLoungeVisitCount(airport.iataCode);
    final averageLoungeRating = provider.getAverageLoungeRating(airport.iataCode);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.star, color: Colors.amber),
                  const SizedBox(width: 8),
                   Flexible(child: Text(tr('My Hub'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Checkbox(
                    value: isHub,
                    onChanged: (bool? value) async {
                      final wantsToEnable = value ?? false;

                      if (wantsToEnable) {
                        // 이미 다른 공항이 Hub로 지정되어 있는 경우 확인
                        final currentHubIata = provider.currentHubIata;

                        if (currentHubIata != null && currentHubIata != airport.iataCode) {
                          String currentHubName = currentHubIata;
                          try {
                            currentHubName = provider.allAirports
                                .firstWhere((a) => a.iataCode == currentHubIata)
                                .name;
                          } catch (_) {}

                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) {
                              return AlertDialog(
                                title:  Text(tr('Change Hub Airport')),
                                content: Text(
                                  tr('Currently "$currentHubName" is set as your Hub. Do you want to change it to "${airport.name}"?'),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(dialogContext).pop(false),
                                    child:  Text(tr('No')),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.of(dialogContext).pop(true),
                                    child:  Text(tr('Yes')),
                                  ),
                                ],
                              );
                            },
                          );

                          if (confirmed != true) return;
                        }
                      }

                      provider.updateHubStatus(airport.iataCode, wantsToEnable);
                    },
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.favorite, color: Colors.red),
                  const SizedBox(width: 8),
                   Flexible(child: Text(tr('Favorite'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Checkbox(
                    value: isFavorite,
                    onChanged: (bool? value) {
                      provider.updateFavoriteStatus(airport.iataCode, value ?? false);
                    },
                  ),
                ],
              ),
              const Divider(height: 10),
              Row(
                children: [
                  Icon(Icons.wine_bar, color: _wineColor),
                  const SizedBox(width: 8),
                  Flexible(child: Text(tr('Business Lounge: $loungeVisitCount Visits'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
              ),
              if (loungeVisitCount > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 4.0, bottom: 8.0),
                  child: Row(
                    children: [
                      Flexible(child: Text(tr('Average Rating: '), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
                      Icon(Icons.wine_bar, color: _wineColor, size: 20),
                      Text(
                        tr(' (${averageLoungeRating.toStringAsFixed(1)})'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20),
            ],
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(tr('My Rating'), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall)),
              IconButton(
                icon: const Icon(Icons.note_alt_outlined, color: Colors.grey),
                onPressed: () => _showMemoAndPhotoDialog(context, airport.iataCode),
                tooltip: tr('Add Memo and Photos'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RatingBar.builder(
            initialRating: currentRating,
            minRating: 0,
            direction: Axis.horizontal,
            allowHalfRating: true,
            itemCount: 5,
            itemSize: 28.0,
            itemPadding: const EdgeInsets.symmetric(horizontal: 4.0),
            itemBuilder: (context, _) => const Icon(
              Icons.airplanemode_active,
              color: Colors.blue,
            ),
            onRatingUpdate: (rating) {
              provider.updateRating(airport.iataCode, rating);
            },
          ),
          const Divider(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  tr('History (${uses.length} uses)'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label:  Text(tr('Add Use')),
                onPressed: () {
                  provider.addVisitEntry(airport.iataCode);
                },
              ),
            ],
          ),

          const SizedBox(height: 8),

          if (uses.isNotEmpty)
            ...uses.asMap().entries.map((entry) {
              final index = entry.key;
              final use = entry.value;

              final isYearUnknown = use.year == null;
              final isMonthUnknown = use.month == null;
              final isDayUnknown = use.day == null;

              final dateText = (isYearUnknown ? '????' : use.year.toString()) +
                  '/' +
                  (isMonthUnknown ? '??' : use.month!.toString().padLeft(2, '0')) +
                  '/' +
                  (isDayUnknown ? '??' : use.day!.toString().padLeft(2, '0'));

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4.0),
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDateSection(context, use, index, provider),
                      const SizedBox(height: 8),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Text(
                                  tr('#${index + 1}: '),
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Flexible(
                                  child: Text(
                                    tr(dateText),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: Colors.black
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.note_alt_outlined, color: Colors.grey),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => _showMemoAndPhotoDialog(context, airport.iataCode, useIndex: index + 1),
                                tooltip: tr('Add Memo for this Use'),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_forever, color: Colors.red),
                                tooltip: tr('Remove this use'),
                                onPressed: () {
                                  provider.removeVisitEntry(airport.iataCode, index);
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                      const Divider(),

                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 30,
                                  child: Transform.scale(
                                    scale: 0.8,
                                    alignment: Alignment.centerLeft,
                                    child: CheckboxListTile(
                                      title:  Text(tr('Transfer'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11)),
                                      controlAffinity: ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      value: use.isTransfer,
                                      onChanged: (bool? value) {
                                        provider.updateVisitEntry(airport.iataCode, index, isTransfer: value);
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 30,
                                  child: Transform.scale(
                                    scale: 0.8,
                                    alignment: Alignment.centerLeft,
                                    child: CheckboxListTile(
                                      title:  Text(tr('Layover'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11)),
                                      controlAffinity: ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      value: use.isLayover,
                                      onChanged: (bool? value) {
                                        provider.updateVisitEntry(airport.iataCode, index, isLayover: value);
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 30,
                                  child: Transform.scale(
                                    scale: 0.8,
                                    alignment: Alignment.centerLeft,
                                    child: CheckboxListTile(
                                      title:  Text(tr('Stopover'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11)),
                                      controlAffinity: ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      value: use.isStopover,
                                      onChanged: (bool? value) {
                                        provider.updateVisitEntry(airport.iataCode, index, isStopover: value);
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const VerticalDivider(),
                          Expanded(
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 30,
                                  child: Transform.scale(
                                    scale: 0.9,
                                    alignment: Alignment.centerLeft,
                                    child: CheckboxListTile(
                                      title:  Text(tr('Lounge Use'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                      secondary: Icon(Icons.wine_bar, color: _wineColor, size: 16),
                                      controlAffinity: ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      value: use.isLoungeUsed,
                                      onChanged: (bool? value) {
                                        provider.updateVisitEntry(airport.iataCode, index, isLoungeUsed: value);
                                      },
                                    ),
                                  ),
                                ),
                                if (use.isLoungeUsed)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              child: RatingBar.builder(
                                                initialRating: use.loungeRating ?? 0.0,
                                                minRating: 0,
                                                direction: Axis.horizontal,
                                                allowHalfRating: true,
                                                itemCount: 5,
                                                itemSize: 20.0,
                                                itemPadding: const EdgeInsets.symmetric(horizontal: 1.0),
                                                itemBuilder: (context, _) => Icon(Icons.wine_bar, color: _wineColor),
                                                onRatingUpdate: (rating) {
                                                  provider.updateVisitEntry(airport.iataCode, index, loungeRating: rating);
                                                },
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.note_alt_outlined, color: Colors.grey, size: 20),
                                              padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                              constraints: const BoxConstraints(),
                                              onPressed: () => _showMemoAndPhotoDialog(
                                                context,
                                                airport.iataCode,
                                                useIndex: index + 1,
                                                isForLounge: true,
                                              ),
                                              tooltip: tr('Add Lounge Memo & Photos for this visit'),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Builder(
                                            builder: (context) {
                                              final totalMinutes = use.loungeDurationInMinutes ?? 0;
                                              final hours = totalMinutes ~/ 60;
                                              final minutes = totalMinutes % 60;

                                              final hourController = TextEditingController(text: hours == 0 ? '' : hours.toString());
                                              final minuteController = TextEditingController(text: minutes == 0 ? '' : minutes.toString());

                                              hourController.selection = TextSelection.fromPosition(TextPosition(offset: hourController.text.length));
                                              minuteController.selection = TextSelection.fromPosition(TextPosition(offset: minuteController.text.length));

                                              void updateDuration() {
                                                final h = int.tryParse(hourController.text) ?? 0;
                                                final m = int.tryParse(minuteController.text) ?? 0;
                                                final newTotalMinutes = (h * 60) + m;

                                                if (use.loungeDurationInMinutes != newTotalMinutes) {
                                                  provider.updateVisitEntry(
                                                    airport.iataCode,
                                                    index,
                                                    loungeDurationInMinutes: newTotalMinutes > 0 ? newTotalMinutes : null,
                                                  );
                                                }
                                              }

                                              return Row(
                                                children: [
                                                  Expanded(
                                                    child: TextFormField(
                                                      controller: hourController,
                                                      textAlign: TextAlign.center,
                                                      keyboardType: TextInputType.number,
                                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                                      decoration:  InputDecoration(labelText: tr('H'), isDense: true, border: OutlineInputBorder()),
                                                      onChanged: (_) => updateDuration(),
                                                    ),
                                                  ),
                                                   Padding(
                                                    padding: EdgeInsets.symmetric(horizontal: 4.0),
                                                    child: Text(tr(':'), style: TextStyle(fontWeight: FontWeight.bold)),
                                                  ),
                                                  Expanded(
                                                    child: TextFormField(
                                                      controller: minuteController,
                                                      textAlign: TextAlign.center,
                                                      keyboardType: TextInputType.number,
                                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                                      decoration:  InputDecoration(labelText: tr('M'), isDense: true, border: OutlineInputBorder()),
                                                      onChanged: (_) => updateDuration(),
                                                    ),
                                                  ),
                                                ],
                                              );
                                            }
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),

          if (uses.isEmpty)
             Padding(
              padding: EdgeInsets.only(top: 8.0),
              child: Center(child: Text(tr('No uses recorded yet. Press "Add Use" to start.'))),
            ),
        ],
      ),
    );
  }

  void _showAirportDetailsModal(Airport airport) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (BuildContext sheetContext) {
        return Consumer2<AirportProvider, CountryProvider>(
          builder: (context, airportProvider, countryProvider, child) {
            final useCount = airportProvider.getVisitCount(airport.iataCode);

            String countryName = airport.country;
            try {
              final matchedCountry = countryProvider.allCountries.firstWhere(
                      (c) => c.isoA2.toUpperCase() == airport.country.toUpperCase()
              );
              countryName = matchedCountry.name;
            } catch (_) {}

            return FractionallySizedBox(
              heightFactor: 0.8,
              child: Column(
                children: [
                  Container(
                    color: Colors.blue.shade800,
                    padding: const EdgeInsets.only(
                      top: 12,
                      left: 20,
                      right: 20,
                      bottom: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: TextButton(
                                onPressed: () {
                                  Navigator.pop(sheetContext);
                                },
                                child:  Text(tr('Cancel'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            Flexible(
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(sheetContext);
                                },
                                child:  Text(tr('Done'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.blue.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          tr('${airport.name} (${flagIata(airport.iataCode)})'),
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontSize: 24,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                tr(countryName),
                                style: const TextStyle(
                                    fontSize: 18,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w500
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: Colors.white.withOpacity(0.3),
                                    width: 1
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    tr('$useCount'),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.amberAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    tr('uses'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.white.withOpacity(0.9),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                      child: _buildUseDetails(context, airport, airportProvider),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAirportTile(
    BuildContext context,
    Airport airport,
    AirportProvider provider,
  ) {
    final uses = provider.getVisitCount(airport.iataCode);
    final isUsed = uses > 0;
    final rating = provider.getRating(airport.iataCode);
    final isHub = provider.isHub(airport.iataCode);
    final isFavorite = provider.isFavorite(airport.iataCode);
    final ink = isHub
        ? Colors.white
        : isUsed
        ? Colors.grey.shade900
        : Colors.grey.shade600;
    final soft = isHub ? Colors.white70 : Colors.grey.shade600;

    return Container(
      key: ValueKey('${isHub ? 'hub' : 'airport'}-${airport.iataCode}'),
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: isHub ? 6 : 4),
      decoration: BoxDecoration(
        color: isHub ? null : Colors.white,
        gradient: isHub
            ? const LinearGradient(
                colors: [Color(0xFF1E2A6B), Color(0xFF3B2A8C)],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: isHub ? Border.all(color: _hubAccent, width: 2.5) : null,
        boxShadow: [
          BoxShadow(
            color: isHub
                ? _hubAccent.withValues(alpha: .35)
                : Colors.black.withValues(alpha: .03),
            blurRadius: isHub ? 12 : 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showAirportDetailsModal(airport),
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: isHub ? 14 : 10,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 54,
                  child: Column(
                    children: [
                      Text(
                        _getFlagEmoji(airport.country),
                        style: const TextStyle(fontSize: 22),
                      ),
                      Text(
                        airport.iataCode,
                        style: TextStyle(
                          fontSize: isHub ? 19 : 17,
                          fontWeight: FontWeight.w900,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isHub) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _hubAccent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.home_rounded,
                                size: 13,
                                color: Color(0xFF3A2600),
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  tr('My Hub'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF3A2600),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        airport.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (!isUsed)
                            Flexible(
                              child: Text(
                                tr('Not visited'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: soft),
                              ),
                            ),
                          if (rating > 0) ...[
                            Icon(
                              Icons.star,
                              size: 13,
                              color: Colors.amber.shade600,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              rating.toStringAsFixed(1),
                              style: TextStyle(fontSize: 12, color: soft),
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (isFavorite)
                            Icon(
                              Icons.favorite,
                              size: 13,
                              color: Colors.red.shade300,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isUsed) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 80),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tr('$uses ${uses == 1 ? 'use' : 'uses'}'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                ] else
                  Icon(Icons.arrow_forward_ios, size: 14, color: soft),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _sortList(List<Airport> list, AirportSortOption option, AirportProvider provider) {
    switch (option) {
      case AirportSortOption.alphabetical:
        list.sort((a, b) => a.name.compareTo(b.name));
        break;
      case AirportSortOption.byCounts:
        list.sort((a, b) {
          final countA = provider.getVisitCount(a.iataCode);
          final countB = provider.getVisitCount(b.iataCode);
          return countB.compareTo(countA);
        });
        break;
      case AirportSortOption.lastVisitDate:
        list.sort((a, b) {
          final entriesA = provider.getVisitEntries(a.iataCode);
          final entriesB = provider.getVisitEntries(b.iataCode);

          if (entriesA.isEmpty && entriesB.isEmpty) return 0;
          if (entriesA.isEmpty) return 1;
          if (entriesB.isEmpty) return -1;

          final dateA = entriesA.map((e) => e.date ?? DateTime(1900)).reduce((d1, d2) => d1.isAfter(d2) ? d1 : d2);
          final dateB = entriesB.map((e) => e.date ?? DateTime(1900)).reduce((d1, d2) => d1.isAfter(d2) ? d1 : d2);

          return dateB.compareTo(dateA);
        });
        break;
      case AirportSortOption.byRatings:
        list.sort((a, b) {
          final ratingA = provider.getRating(a.iataCode);
          final ratingB = provider.getRating(b.iataCode);
          return ratingB.compareTo(ratingA);
        });
        break;
      case AirportSortOption.myHubs:
        list.sort((a, b) {
          final isHubA = provider.isHub(a.iataCode);
          final isHubB = provider.isHub(b.iataCode);

          if (isHubA && !isHubB) return -1;
          if (!isHubA && isHubB) return 1;
          return a.name.compareTo(b.name);
        });
        break;
      case AirportSortOption.favorites:
        list.sort((a, b) {
          final isFavA = provider.isFavorite(a.iataCode);
          final isFavB = provider.isFavorite(b.iataCode);

          if (isFavA && !isFavB) return -1;
          if (!isFavA && isFavB) return 1;
          return a.name.compareTo(b.name);
        });
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Consumer2<AirportProvider, CountryProvider>(
        builder: (context, airportProvider, countryProvider, child) {
          if (airportProvider.isLoading || countryProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (airportProvider.error != null) {
            return Center(child: Text(tr('Error: ${airportProvider.error}')));
          }

          List<Airport> filteredList = airportProvider.allAirports.where((airport) {
            if (!_region.isEmpty && !_region.matches(_placeOf(airport, countryProvider))) {
              return false;
            }
            final query = _searchQuery.toLowerCase();
            final matchesSearchQuery = query.isEmpty ||
                airport.name.toLowerCase().contains(query) ||
                airport.iataCode.toLowerCase().contains(query);

            final isMyHubMode = _currentSortOption == AirportSortOption.myHubs;
            final matchesMyHub = !isMyHubMode || airportProvider.isHub(airport.iataCode);

            final isFavoriteMode = _currentSortOption == AirportSortOption.favorites;
            final matchesFavorite = !isFavoriteMode || airportProvider.isFavorite(airport.iataCode);

            return matchesSearchQuery && matchesMyHub && matchesFavorite;
          }).toList();

          _sortList(filteredList, _currentSortOption, airportProvider);

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                elevation: 0,
                scrolledUnderElevation: 0,
                backgroundColor: Colors.grey[50],
                foregroundColor: Colors.black87,
                title: Text(
                  tr('Airports'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: FilledButton.icon(
                      key: const ValueKey('airport-statistics'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _openStatistics(context),
                      icon: const Icon(Icons.analytics, size: 18),
                      label: Text(tr('Statistics')),
                    ),
                  ),
                ],
              ),
              SliverToBoxAdapter(
                child: _buildMap(airportProvider, countryProvider),
              ),
              SliverAppBar(
                pinned: true,
                primary: false,
                automaticallyImplyLeading: false,
                backgroundColor: Colors.grey[50],
                scrolledUnderElevation: 0,
                elevation: 0,
                toolbarHeight: 112,
                titleSpacing: 0,
                title: _buildSearchAndSort(),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildAirportTile(
                    context,
                    filteredList[index],
                    airportProvider,
                  ),
                  childCount: filteredList.length,
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom)),
            ],
          );
        },
      ),
    );
  }

  void _openStatistics(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (auth.user == null) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const LoginPromptScreen(),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AirportStatsScreen()),
    );
  }

  Widget _buildSearchAndSort() {
    const options = [
      (AirportSortOption.alphabetical, 'A-Z'),
      (AirportSortOption.byCounts, 'Most Uses'),
      (AirportSortOption.lastVisitDate, 'Recent Visit'),
      (AirportSortOption.byRatings, 'Top Rated'),
      (AirportSortOption.myHubs, 'My Hubs Only'),
      (AirportSortOption.favorites, 'Favorites Only'),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
        Expanded(child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: TextField(
            controller: _searchController,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: tr('Search airports'),
              hintStyle: TextStyle(color: Colors.grey[400], fontSize: 15),
              prefixIcon: Icon(Icons.search, color: Colors.grey[500], size: 22),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.close, color: Colors.grey[500]),
                      onPressed: () => _searchController.clear(),
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        )),
            const SizedBox(width: 8),
            RegionFilterButton(
              filter: _region,
              accent: Colors.blue.shade700,
              showCity: false,
              places: () {
                final countries = context.read<CountryProvider>();
                return context
                    .read<AirportProvider>()
                    .allAirports
                    .map((a) => _placeOf(a, countries));
              },
              onChanged: (value) => setState(() => _region = value),
            ),
          ]),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final (option, label) in options)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: ValueKey('sort-${option.name}'),
                    showCheckmark: false,
                    selected: _currentSortOption == option,
                    selectedColor: Colors.blue.shade700,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _currentSortOption == option
                          ? Colors.white
                          : Colors.grey.shade800,
                    ),
                    label: Text(tr(label)),
                    onSelected: (_) =>
                        setState(() => _currentSortOption = option),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }}