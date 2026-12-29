import 'dart:async';
import 'dart:math' as math;
// lib/screens/trip_builder_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/trip_log_detail_screen.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/trips/trip_add_gate.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_globe.dart';
import 'package:jidoapp/trips/trip_home_sheet.dart';
import 'package:jidoapp/trips/trip_map.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_transit.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:provider/provider.dart';

/// A trip in a few taps: pick the cities, set the nights. No writing, no AI.
class TripBuilderScreen extends StatefulWidget {
  const TripBuilderScreen({super.key, this.entry, this.start});

  /// The trip to change; null makes a new one.
  final TripLogEntry? entry;

  /// First day of a new trip.
  final DateTime? start;

  @override
  State<TripBuilderScreen> createState() => _TripBuilderScreenState();
}

class _TripBuilderScreenState extends State<TripBuilderScreen> with TripAdArea {
  late final _title = TextEditingController(text: widget.entry?.title);
  List<PlanStop> _stops = [];
  DateTime? _start;
  bool _changed = false, _saving = false;
  String _before = '';

  /// Where the traveller lives: not one of the stops, and without nights.
  TripHome? _home;
  bool _homeChanged = false;

  /// Stays at home that were among the stops; back when home is switched off.
  PlanStop? _leftOut, _leftOutLast;

  /// What the traveller can change here besides the title.
  String get _route => '$_start ${[for (final s in _stops) '${s.name}|${s.iso}|${s.nights}|${s.transit}']}';

  @override
  void initState() {
    super.initState();
    _home = widget.entry?.home;
    _start = widget.start;
    _read();
    if (widget.entry == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) prepareTripVideo(context.read<TripLogProvider>());
      });
    }
  }

  /// The stops as they are saved, seen with [_home].
  void _read() {
    final entry = widget.entry;
    if (entry != null) {
      final facts = context.tripFacts(entry.copyWith(home: () => _home));
      _stops = (entry.summary?.cities ?? const []).isEmpty ? [] : planStops(facts);
      _start = facts.route.firstOrNull?.arrival ?? facts.start;
      _leftOut = _leftOutLast = null;
      if (_home case final home? when _stops.isNotEmpty) {
        final all = planStops(context.tripFacts(entry.copyWith(home: () => null)));
        var hidden = all.length - _stops.length;
        if (hidden > 0 && _isHome(all.first, home.from)) {
          _leftOut = all.first;
          hidden--;
        }
        if (hidden > 0 && _isHome(all.last, home.to)) _leftOutLast = all.last;
      }
    }
    _before = _route;
  }

  static bool _isHome(PlanStop s, TripHome? home) =>
      home != null && s.name.toLowerCase() == home.city.toLowerCase() && (home.iso == null || s.iso == null || s.iso == home.iso!.toUpperCase());

  void _setHome(TripHome? home) => setState(() {
    _changed = _homeChanged = true;
    final untouched = widget.entry != null && _route == _before;
    _home = home;
    // Nothing else was changed: the saved dates tell best.
    if (untouched) return _read();
    if (_leftOut case final s?) {
      _stops.insert(0, s);
      if (_start case final day?) _start = _after(day, -s.nights);
    }
    if (_leftOutLast case final s?) _stops.add(s);
    _leftOut = _leftOutLast = null;
    if (home == null) return;
    if (_stops.length > 1 && _isHome(_stops.first, home.from)) {
      final s = _leftOut = _stops.removeAt(0);
      if (_start case final day?) _start = _after(day, s.nights);
    }
    if (_stops.length > 1 && _isHome(_stops.last, home.to)) _leftOutLast = _stops.removeLast();
  });

  Future<void> _editHome() async {
    final picked = await editTripHome(context, _home, except: widget.entry?.id);
    if (picked != null && mounted) _setHome(picked.home);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _change(VoidCallback action) => setState(() {
    action();
    _changed = true;
  });

  String get _suggested {
    final places = context.tripPlaces;
    final there = _stops.any((s) => s.transit != true) ? [for (final s in _stops) if (s.transit != true) s] : _stops;
    return tripTitle(
      [for (final iso in {for (final s in there) ?s.iso}) places.country(iso)?.name ?? iso],
      {for (final s in there) placeName(s.name)}.toList(),
    );
  }

  /// Nights a new stop had before it became one on the way.
  final _nights = Expando<int>();

  void _switchTransit(PlanStop s) {
    s.transit = s.transit != true;
    // The dates of a saved trip stay as they are.
    if (widget.entry != null) return;
    if (s.transit!) {
      _nights[s] = s.nights;
      s.nights = 0;
    } else if (s.nights == 0) {
      s.nights = _nights[s] ?? 0;
    }
  }

  Future<void> _addCity() async {
    final city = await showModalBottomSheet<City>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _CitySearch(near: _stops.lastOrNull?.iso),
    );
    if (city == null || !mounted) return;
    final places = context.tripPlaces;
    final iso = (places.country(city.countryIsoA2) ?? places.countryNamed(city.country))?.isoA2.toUpperCase();
    _change(() => _stops.add(PlanStop.city(city, iso ?? city.countryIsoA2.toUpperCase())));
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final initial = _start ?? now;
    final first = DateTime(math.min(1920, initial.year));
    final last = DateTime(math.max(now.year + 10, initial.year + 5), 12, 31);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) _change(() => _start = DateTime(picked.year, picked.month, picked.day));
  }

  Future<void> _save() async {
    if (_stops.isEmpty || _saving) return;
    setState(() => _saving = true);
    if (widget.entry == null) {
      final may = await mayAddTrips(context);
      if (!mounted) return;
      if (!may) return setState(() => _saving = false);
    }
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<TripLogProvider>();
    // The latest one: the AI or another phone may have added to it meanwhile.
    final entry = widget.entry;
    final saved = entry == null ? null : provider.entryById(entry.id) ?? entry;
    // With the new home already: it tells which days came before the first stop.
    final base = _homeChanged ? saved?.copyWith(home: () => _home) : saved;
    final title = _title.text.trim().isEmpty ? _suggested : _title.text.trim();
    final built = base != null && _route == _before ? base.copyWith(title: title) : planTrip(
      base: base,
      title: title,
      start: _start,
      stops: _stops,
      places: context.tripPlaces,
    );
    final trip = base == null ? built.copyWith(home: () => _home) : built;
    try {
      await provider.addEntries([trip]);
      _changed = false;
      if (!mounted) return;
      setState(() {});
      if (widget.entry == null) {
        navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => TripLogDetailScreen(entryId: trip.id)));
      } else {
        navigator.pop();
      }
    } catch (e) {
      debugPrint('Trip not saved: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(tr('The trip could not be saved. Please try again.'))));
    }
  }

  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Leave without saving?')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancel'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Discard'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      setState(() => _changed = false);
      WidgetsBinding.instance.addPostFrameCallback((_) => navigator.pop());
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final dated = planDates(_start, _stops);
    final mapped = [for (final s in dated) if (s.point != null && (s.transit != true || dated.every((d) => d.transit == true))) s];
    final top = MediaQuery.paddingOf(context).top;
    final nights = _stops.fold(0, (n, s) => n + s.nights);
    final mapHeight = (MediaQuery.sizeOf(context).height * .34).clamp(180.0, 340.0);
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            SizedBox(
              height: mapHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (mapped.isEmpty)
                    Container(
                      decoration: const BoxDecoration(color: tripNavy),
                      clipBehavior: Clip.hardEdge,
                      child: OverflowBox(
                        alignment: const Alignment(0, -.35),
                        maxWidth: double.infinity,
                        maxHeight: double.infinity,
                        child: TripGlobe(
                          routes: const [],
                          size: mapHeight * 1.45,
                          spin: !MediaQuery.disableAnimationsOf(context),
                        ),
                      ),
                    )
                  else
                    TripMap(
                      stops: mapped,
                      images: {for (final s in mapped) s.name: [...TripArt.stop(s, thumb: true), ...TripArt.sights(s)]},
                      pin: 38,
                      buttons: top + 8,
                      padding: EdgeInsets.fromLTRB(60, top + 56, 60, 78),
                      credit: false,
                    ),
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.center,
                          colors: [Color(0x80000000), Color(0x00000000)],
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: top + 8,
                    start: 16,
                    child: IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: tripMapButton,
                      tooltip: tr('Back'),
                      icon: const Icon(Icons.arrow_back_rounded, size: 22),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: 24,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ReorderableListView(
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                proxyDecorator: (child, _, _) => Material(
                  color: Colors.white,
                  elevation: 8,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(20),
                  child: child,
                ),
                header: _head(nights),
                footer: _foot(),
                onReorderItem: (from, to) => _change(() => _stops.insert(to, _stops.removeAt(from))),
                children: [
                  for (final (i, s) in _stops.indexed)
                    _StopRow(
                      key: ObjectKey(s),
                      index: i,
                      stop: s,
                      dated: dated[i],
                      onNights: (n) => _change(() => s.nights = n.clamp(0, 365)),
                      onRemove: () => _change(() => _stops.removeAt(i)),
                      onTransit: () => _change(() => _switchTransit(s)),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: FilledButton(
                  onPressed: _stops.isEmpty || _saving ? null : _save,
                  style: tripPrimary(height: 54).copyWith(
                    minimumSize: const WidgetStatePropertyAll(Size.fromHeight(54)),
                  ),
                  child: TripLabel(tr(widget.entry == null ? 'Add trip' : 'Save')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _head(int nights) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        controller: _title,
        onChanged: (_) => _change(() {}),
        textCapitalization: TextCapitalization.sentences,
        style: TripText.display.copyWith(fontSize: 27),
        decoration: InputDecoration(
          hintText: _stops.isEmpty ? tr('Name your trip') : _suggested,
          hintMaxLines: _stops.isEmpty ? 2 : 1,
          hintStyle: TripText.display.copyWith(fontSize: 27, color: const Color(0xFFA9B3C0)),
          border: InputBorder.none,
          isCollapsed: true,
          contentPadding: const EdgeInsets.only(bottom: 14),
        ),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilledButton.icon(
            onPressed: _pickStart,
            style: tripSecondary(height: 42),
            icon: const Icon(Icons.calendar_today_rounded, size: 16),
            label: TripLabel(
              _start == null ? tr('Start date') : tripDates(_start, _after(_start!, nights)),
              size: 14.5,
            ),
          ),
          if (_start != null)
            IconButton(
              onPressed: () => _change(() => _start = null),
              tooltip: tr("I don't remember"),
              icon: const Icon(Icons.close_rounded, size: 20, color: tripMuted),
            )
          else if (_stops.isNotEmpty)
            Text(tr('You can leave the date out.'), style: TripText.label),
        ],
      ),
      const SizedBox(height: 14),
      _homeRow(),
      const SizedBox(height: 14),
    ],
  );

  static DateTime _after(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

  Widget _homeRow() => Material(
    color: tripPaper,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: _editHome,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 12, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  _homeLine(Icons.trip_origin_rounded, 'Start', _home?.from),
                  _homeLine(Icons.flag_rounded, 'End', _home?.to),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, color: tripMuted),
          ],
        ),
      ),
    ),
  );

  Widget _homeLine(IconData icon, String label, TripHome? place) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(icon, size: 18, color: place == null ? tripMuted : tripInk),
        const SizedBox(width: 12),
        Text(tr(label), style: TripText.label.copyWith(fontSize: 14)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            place == null ? tr('Not set') : [placeName(place.city), ?place.airport].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: place == null ? TripText.label.copyWith(fontSize: 14) : TripText.title.copyWith(fontSize: 15.5),
          ),
        ),
      ],
    ),
  );

  Widget _foot() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: tripLine, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _addCity,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: const Color(0xFFFFEFEA), borderRadius: BorderRadius.circular(15)),
                  child: const Icon(Icons.add_rounded, color: tripAccent, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(tr(_stops.isEmpty ? 'Where did you go first?' : 'And then?'),
                      style: TripText.title.copyWith(fontSize: 17)),
                ),
              ],
            ),
          ),
        ),
      ),
      if (_stops.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
          child: Text(tr('Pick your cities in order and set the nights. The map, dates and distances follow.'),
              style: TripText.meta),
        ),
    ],
  );
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    super.key,
    required this.index,
    required this.stop,
    required this.dated,
    required this.onNights,
    required this.onRemove,
    required this.onTransit,
  });

  final int index;
  final PlanStop stop;
  final TripStop dated;
  final ValueChanged<int> onNights;
  final VoidCallback onRemove, onTransit;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Dismissible(
      key: ObjectKey(stop),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(color: const Color(0xFFFFE4E0), borderRadius: BorderRadius.circular(20)),
        child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFC4320A)),
      ),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 4, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tripLine, width: 1.5),
        ),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: TripThumb(stop: dated, size: 54),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // One long word shrinks; it has no place to break.
                  if (placeName(stop.name).contains(' '))
                    Text(placeName(stop.name), maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.title.copyWith(fontSize: 17))
                  else
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(placeName(stop.name), maxLines: 1, style: TripText.title.copyWith(fontSize: 17)),
                    ),
                  if (dated.arrival != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tripSpan(dated.arrival!, dated.departure), maxLines: 1, style: TripText.label.copyWith(fontSize: 13)),
                    ),
                  const SizedBox(height: 6),
                  _kind(),
                ],
              ),
            ),
            stop.nights > 0
                ? _step(Icons.remove_rounded, () => onNights(stop.nights - 1), tr('Fewer nights'))
                : _step(Icons.delete_outline_rounded, onRemove, tr('Remove')),
            SizedBox(
              width: 46,
              child: Column(
                children: [
                  Text(tripNumber(stop.nights),
                      style: TripText.title.copyWith(fontSize: 17, fontFeatures: const [FontFeature.tabularFigures()])),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tr(stop.nights == 1 ? 'night' : 'nights'), style: TripText.label.copyWith(fontSize: 12)),
                  ),
                ],
              ),
            ),
            _step(Icons.add_rounded, () => onNights(stop.nights + 1), tr('More nights')),
          ],
        ),
      ),
    ),
  );

  /// Visited or only on the way: a tap changes it.
  Widget _kind() {
    final transit = stop.transit == true;
    return Semantics(
      button: true,
      child: Material(
        color: transit ? tripInk : tripPaper,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTransit,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 10, 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(transit ? transitIcon : Icons.place_rounded, size: 15, color: transit ? Colors.white : tripInk),
                  const SizedBox(width: 5),
                  Text(tr(transit ? 'Transit' : 'Visited'),
                      style: TripText.button.copyWith(fontSize: 12.5, color: transit ? Colors.white : tripInk)),
                  const SizedBox(width: 4),
                  Icon(Icons.swap_horiz_rounded, size: 14, color: transit ? Colors.white70 : tripMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(IconData icon, VoidCallback onTap, String tip) => IconButton(
    onPressed: onTap,
    tooltip: tip,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: 21, color: tripInk),
  );
}

class _CitySearch extends StatefulWidget {
  const _CitySearch({this.near});

  final String? near;

  @override
  State<_CitySearch> createState() => _CitySearchState();
}

class _CitySearchState extends State<_CitySearch> {
  final _query = TextEditingController();
  late final _cities = context.read<CityProvider>().allCities;
  late final List<City> _hints = () {
    final big = [...(widget.near == null ? _cities : _cities.where((c) => c.countryIsoA2.toUpperCase() == widget.near))]
      ..sort((a, b) => b.annualVisitors != a.annualVisitors
          ? b.annualVisitors.compareTo(a.annualVisitors)
          : b.population.compareTo(a.population));
    return big.take(12).toList();
  }();

  CityIndex? _index;
  Timer? _wait;
  late List<City> _found = _hints;

  void _typed(String text) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 140), () {
      if (!mounted) return;
      final typed = text.trim();
      setState(() => _found = typed.isEmpty
          ? _hints
          : (_index ??= CityIndex(_cities, tr, spots: context.tripPlaces.spots)).search(typed, limit: 30));
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    final places = context.tripPlaces;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .86,
      child: Column(
        children: [
          const TripHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              controller: _query,
              autofocus: true,
              onChanged: _typed,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: tr('Search cities'),
                hintStyle: TripText.body.copyWith(color: tripMuted),
                prefixIcon: const Icon(Icons.search_rounded, color: tripMuted),
                filled: true,
                fillColor: tripPaper,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: found.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(tr('No results found'), style: TripText.meta),
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(12, 4, 12, 20 + MediaQuery.viewInsetsOf(context).bottom),
                    itemCount: found.length,
                    itemBuilder: (context, i) {
                      final c = found[i];
                      final country = places.country(c.countryIsoA2);
                      return ListTile(
                        onTap: () => Navigator.of(context).pop(c),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        leading: TripThumb(
                          stop: PlanStop.city(c, c.countryIsoA2.toUpperCase()).asStop,
                          size: 48,
                        ),
                        title: Text(placeName(c.name), style: TripText.title.copyWith(fontSize: 16.5)),
                        subtitle: Text(tr(country?.name ?? c.country), style: TripText.label.copyWith(fontSize: 13)),
                        trailing: TripFlag(country?.isoA2 ?? c.countryIsoA2, size: 24),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
