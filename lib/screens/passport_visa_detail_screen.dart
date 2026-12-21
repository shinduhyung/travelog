// lib/screens/passport_visa_detail_screen.dart

import 'dart:math' as math;

import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/providers/passport_provider.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/visa_data_model.dart';
import 'package:jidoapp/widgets/bordered_polygon_layer.dart';
import 'package:jidoapp/widgets/visa_destination.dart';
import 'package:latlong2/latlong.dart';

/// Map colors, chosen to stay apart for color-blind readers as well.
const Map<VisaStatus, Color> visaStatusColors = {
  VisaStatus.home: Color(0xFF7A5AF8),
  VisaStatus.visaFree: Color(0xFF12805C),
  VisaStatus.onArrival: Color(0xFF7CC576),
  VisaStatus.eta: Color(0xFF3B8BEB),
  VisaStatus.eVisa: Color(0xFFF2B134),
  VisaStatus.required: Color(0xFFDB5A42),
  VisaStatus.restricted: Color(0xFF3A3A44),
  VisaStatus.unknown: Color(0xFFC9CDD3),
};

const List<VisaStatus> _filterStatuses = [
  VisaStatus.visaFree,
  VisaStatus.onArrival,
  VisaStatus.eta,
  VisaStatus.eVisa,
  VisaStatus.required,
  VisaStatus.restricted,
];

class PassportVisaDetailScreen extends StatefulWidget {
  final String passportName;
  final List<Country> allCountries;
  final Map<String, DestinationVisaInfo> visaInfoMap;
  final String selectedPassportIso;

  const PassportVisaDetailScreen({
    super.key,
    required this.passportName,
    required this.allCountries,
    required this.visaInfoMap,
    required this.selectedPassportIso,
  });

  @override
  State<PassportVisaDetailScreen> createState() =>
      _PassportVisaDetailScreenState();
}

class _PassportVisaDetailScreenState extends State<PassportVisaDetailScreen> {
  static const double _maxZoom = 8;

  /// Territories whose residents share this passport and can come and go freely.
  static const Map<String, Set<String>> _homeTerritories = {
    'USA': {'GUM', 'MNP', 'PRI', 'VIR', 'ASM'},
    'FRA': {'BLM', 'MAF', 'NCL', 'PYF', 'SPM', 'WLF'},
    'DNK': {'FRO', 'GRL'},
    'AUS': {'NFK'},
    'FIN': {'ALA'},
    'GBR': {'GGY', 'IMN', 'JEY'},
    'MAR': {'ESH'},
  };

  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  late final List<VisaDestination> _destinations = _buildDestinations();
  late final Map<VisaStatus, int> _counts = {
    for (final status in _filterStatuses)
      status: _destinations.where((d) => d.status == status).length,
  };

  final Set<VisaStatus> _filters = {};
  bool _showList = false;
  String _query = '';
  VisaDestination? _selected;
  VisaNotes? _notes;
  List<Polygon>? _polygons;

  /// Built once: flutter_map re-applies changed options on every rebuild, which
  /// can fail its camera-bounds check.
  MapOptions? _mapOptions;

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    try {
      final notes = await VisaNotes.load();
      if (mounted) setState(() => _notes = notes);
    } catch (e) {
      debugPrint('Visa notes unavailable: $e');
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<VisaDestination> _buildDestinations() {
    final home = widget.selectedPassportIso;
    final territories = _homeTerritories[home] ?? const <String>{};
    return [
      for (final country in widget.allCountries)
        VisaDestination(
          country,
          widget.visaInfoMap[country.isoA3.toUpperCase()],
          isHome: country.isoA3 == home || territories.contains(country.isoA3),
        ),
    ];
  }

  bool _passesFilter(VisaDestination destination) =>
      _filters.isEmpty || _filters.contains(destination.status);

  List<VisaDestination> get _matches {
    final query = _query.trim().toLowerCase();
    return [
      for (final destination in _destinations)
        if (destination.matches(query)) destination,
    ]..sort((a, b) => a.displayName.compareTo(b.displayName));
  }

  void _toggleFilter(VisaStatus status) {
    setState(() {
      if (!_filters.remove(status)) _filters.add(status);
      if (_selected != null && !_passesFilter(_selected!)) _selected = null;
      _polygons = null;
    });
  }

  void _select(VisaDestination? destination) {
    if (_selected == destination) return;
    setState(() {
      _selected = destination;
      _polygons = null;
    });
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _openFromSearch(VisaDestination destination) {
    _searchFocus.unfocus();
    _clearSearch();
    if (!_passesFilter(destination)) _filters.clear();
    _select(destination);
    final box = destination.mainBounds;
    if (box == null) return;
    final span = math.max(box.east - box.west, (box.north - box.south) * 1.4);
    final zoom =
        (math.log(360 / math.max(span, 0.5)) / math.ln2 - 0.3).clamp(2.0, 6.0);
    // Leave room for the card at the bottom.
    _mapController.move(box.center, zoom, offset: const Offset(0, -90));
  }

  void _handleMapTap(LatLng point) {
    _searchFocus.unfocus();
    final degreesPerPixel =
        360 / (256 * math.pow(2, _mapController.camera.zoom));
    _select(visaDestinationAt(_destinations, point, 18 * degreesPerPixel));
  }

  void _zoomBy(double delta) {
    final camera = _mapController.camera;
    _mapController.move(
        camera.center,
        (camera.zoom + delta)
            .clamp(_mapOptions!.minZoom ?? 0, _maxZoom)
            .toDouble());
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildSearch(),
            _buildFilters(),
            Expanded(
              child: IndexedStack(
                index: _showList ? 1 : 0,
                children: [_buildMap(), _buildList()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Header, search and filters ---

  Widget _buildHeader() {
    final updated = _notes?.updated;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      child: Row(
        children: [
          BackButton(onPressed: () => Navigator.maybePop(context)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocale.instance.countryName(widget.passportName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                if (updated != null)
                  Text(
                    tr('Rules checked: ${updated.toIso8601String().substring(0, 10)}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.map_outlined, size: 20),
                tooltip: tr('Map View'),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.list_alt_rounded, size: 20),
                tooltip: tr('List View'),
              ),
            ],
            selected: {_showList},
            onSelectionChanged: (value) =>
                setState(() => _showList = value.single),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        textInputAction: TextInputAction.search,
        onChanged: (value) => setState(() => _query = value),
        onSubmitted: (_) {
          final matches = _matches;
          if (!_showList && _query.trim().isNotEmpty && matches.isNotEmpty) {
            _openFromSearch(matches.first);
          }
        },
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFF3F4F6),
          hintText: tr('Search countries...'),
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: _clearSearch,
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  /// Doubles as the legend: every color, its meaning and the country count.
  Widget _buildFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 720 ? 6 : 3;
          final width = (constraints.maxWidth - 6 * (columns - 1)) / columns;
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final status in _filterStatuses)
                SizedBox(width: width, child: _filterChip(status)),
            ],
          );
        },
      ),
    );
  }

  Widget _filterChip(VisaStatus status) {
    final active = _filters.contains(status);
    final dimmed = _filters.isNotEmpty && !active;
    final color = visaStatusColors[status]!;
    return Semantics(
      button: true,
      selected: active,
      child: InkWell(
        key: ValueKey('visa-filter-${status.code}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => _toggleFilter(status),
        child: Opacity(
          opacity: dimmed ? 0.5 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: active ? color.withOpacity(0.14) : Colors.white,
              border: Border.all(
                color: active ? color : const Color(0xFFE5E7EB),
                width: active ? 1.5 : 1,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                _dot(color),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_counts[status]}',
                        style: const TextStyle(
                            fontSize: 14,
                            height: 1.15,
                            fontWeight: FontWeight.w800),
                      ),
                      Text(
                        tr(_shortLabel(status)),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11, height: 1.2, color: Colors.grey[800]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _shortLabel(VisaStatus status) =>
      status == VisaStatus.eta ? 'eTA' : status.label;

  // --- Map ---

  Widget _buildMap() {
    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) => _buildMapCanvas(constraints),
          ),
        ),
        Positioned(
          right: 10,
          top: 10,
          child: Column(
            children: [
              _mapButton(Icons.add, 'Zoom in', () => _zoomBy(1)),
              const SizedBox(height: 8),
              _mapButton(Icons.remove, 'Zoom out', () => _zoomBy(-1)),
            ],
          ),
        ),
        if (_selected == null)
          Positioned(left: 0, right: 0, bottom: 12, child: _tapHint())
        else
          Positioned(left: 10, right: 10, bottom: 10, child: _mapCard()),
        if (_query.trim().isNotEmpty)
          Positioned(
            left: 12,
            right: 12,
            top: 0,
            child: Material(
              color: Colors.white,
              elevation: 6,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: _searchResults(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _tapHint() {
    return Center(
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.92),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            tr('Tap a country for entry rules'),
            style: TextStyle(fontSize: 12, color: Colors.grey[800]),
          ),
        ),
      ),
    );
  }

  Widget _mapCard() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 260),
        child: Material(
          key: const ValueKey('visa-map-card'),
          color: Colors.white,
          elevation: 6,
          shadowColor: Colors.black38,
          borderRadius: BorderRadius.circular(16),
          child: _details(_selected!, onClose: () => _select(null)),
        ),
      ),
    );
  }

  Widget _searchResults() {
    final matches = _matches;
    if (matches.isEmpty) return _emptyMessage();
    return ListView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      itemCount: matches.length,
      itemBuilder: (context, index) =>
          _row(matches[index], () => _openFromSearch(matches[index])),
    );
  }

  Widget _buildMapCanvas(BoxConstraints constraints) {
    return FlutterMap(
      mapController: _mapController,
      options: _mapOptions ??= _buildMapOptions(constraints),
      children: [
        BorderedPolygonLayer(polygons: _polygons ??= _buildPolygons()),
      ],
    );
  }

  MapOptions _buildMapOptions(BoxConstraints constraints) {
    // The world just fills the view, starting at the passport's own country and
    // stopping at the edge of the map.
    final longest = math.max(constraints.maxWidth, constraints.maxHeight);
    final fillZoom =
        (math.log(longest / 256) / math.ln2).clamp(0.0, 4.0) + 0.02;
    final zoom = fillZoom + 0.15;
    final maxLongitude = math.max(0.0,
        180 - constraints.maxWidth / 2 * 360 / (256 * math.pow(2, zoom)));
    final home = _destinations
        .where((d) => d.country.isoA3 == widget.selectedPassportIso)
        .firstOrNull
        ?.mainBounds
        ?.center;
    return MapOptions(
      initialCenter: LatLng(
          15, (home?.longitude ?? 10).clamp(-maxLongitude, maxLongitude)),
      initialZoom: zoom,
      minZoom: fillZoom,
      maxZoom: _maxZoom,
      backgroundColor: const Color(0xFFEAF1F7),
      cameraConstraint: CameraConstraint.contain(
        bounds: LatLngBounds(const LatLng(-85, -180), const LatLng(85, 180)),
      ),
      interactionOptions: const InteractionOptions(
        flags: InteractiveFlag.pinchZoom |
            InteractiveFlag.drag |
            InteractiveFlag.doubleTapZoom |
            InteractiveFlag.flingAnimation |
            InteractiveFlag.scrollWheelZoom,
      ),
      onTap: (_, point) => _handleMapTap(point),
    );
  }

  List<Polygon> _buildPolygons() {
    final polygons = <Polygon>[];
    final selected = <Polygon>[];
    for (final destination in _destinations) {
      final isSelected = destination == _selected;
      final visible =
          destination.status == VisaStatus.home || _passesFilter(destination);
      final color = visible
          ? visaStatusColors[destination.status]!
          : const Color(0xFFDDE1E6);
      for (final rings in destination.country.polygonsData) {
        if (rings.isEmpty || rings.first.isEmpty) continue;
        (isSelected ? selected : polygons).add(Polygon(
          points: rings.first,
          holePointsList: rings.length > 1 ? rings.sublist(1) : null,
          color: color,
          borderColor: isSelected ? Colors.black : Colors.white,
          borderStrokeWidth: isSelected ? 2 : 0.6,
          isFilled: true,
        ));
      }
    }
    // Drawn last so the outline is not covered by the neighbors.
    return [...polygons, ...selected];
  }

  Widget _mapButton(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shape: const CircleBorder(),
      child: IconButton(
        icon: Icon(icon, size: 22),
        tooltip: tr(label),
        onPressed: onTap,
      ),
    );
  }

  // --- List ---

  Widget _buildList() {
    final groups = <String, List<VisaDestination>>{};
    for (final destination in _matches) {
      if (destination.country.isoA3 == widget.selectedPassportIso) continue;
      if (!_passesFilter(destination)) continue;
      groups
          .putIfAbsent(destination.country.continent ?? 'Others', () => [])
          .add(destination);
    }
    if (groups.isEmpty) return _emptyMessage();
    final rows = <Object>[
      for (final continent in groups.keys.toList()..sort()) ...[
        (continent, groups[continent]!.length),
        ...groups[continent]!,
      ],
    ];
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        if (row is VisaDestination) return _row(row, () => _showSheet(row));
        final (continent, count) = row as (String, int);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            '${tr(continent)} · $count',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.grey[700]),
          ),
        );
      },
    );
  }

  Widget _row(VisaDestination destination, VoidCallback onTap) {
    final duration = destination.durationText;
    return ListTile(
      dense: true,
      onTap: onTap,
      leading: _flag(destination, 30),
      title: Text(
        destination.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
      subtitle: duration.isEmpty ? null : Text(tr(duration)),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 170),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dot(visaStatusColors[destination.status]!),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                tr(_shortLabel(destination.status)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSheet(VisaDestination destination) {
    _searchFocus.unfocus();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: _details(destination, onClose: () => Navigator.pop(context)),
      ),
    );
  }

  // --- Shared pieces ---

  Widget _details(VisaDestination destination,
      {required VoidCallback onClose}) {
    final status = destination.status;
    final duration = destination.durationText;
    final notes = _notes?.forTrip(
            destination.country.isoA3,
            PassportProvider.issuerOf(widget.selectedPassportIso),
            status) ??
        const <String>[];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _flag(destination, 34),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  destination.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: tr('Close'),
                onPressed: onClose,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _dot(visaStatusColors[status]!),
              Text(
                tr(status.label),
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              if (duration.isNotEmpty)
                Text(
                  tr(duration),
                  style: TextStyle(fontSize: 15, color: Colors.grey[700]),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(status.explanation),
                  style: const TextStyle(fontSize: 13.5, height: 1.4),
                ),
                for (final note in notes) _noteLine(note),
                if (status != VisaStatus.home)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      tr('For short tourist trips on an ordinary passport. Confirm with the embassy before booking.'),
                      style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: Colors.grey[600]),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _noteLine(String note) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline, size: 16, color: Colors.grey[700]),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              tr(note),
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _flag(VisaDestination destination, double width) {
    return SizedBox(
      width: width,
      height: width * 0.7,
      child: CountryFlag.fromCountryCode(
        destination.country.isoA2,
        theme: const ImageTheme(shape: RoundedRectangle(4)),
      ),
    );
  }

  Widget _dot(Color color) => Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );

  Widget _emptyMessage() => Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          heightFactor: 1,
          child: Text(tr('No results found'),
              style: TextStyle(color: Colors.grey[600])),
        ),
      );
}
