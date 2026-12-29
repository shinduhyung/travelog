// lib/screens/trip_log_list_screen.dart

import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/edit_trip_log_screen.dart';
import 'package:jidoapp/screens/trip_builder_screen.dart';
import 'package:jidoapp/screens/trip_log_detail_screen.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/trips/trip_add_gate.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_flags_dialog.dart';
import 'package:jidoapp/trips/trip_look.dart';
import 'package:jidoapp/trips/trip_look_header.dart';
import 'package:jidoapp/trips/trip_companions.dart';
import 'package:jidoapp/trips/trip_passport.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_suggestions.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TripLogListScreen extends StatefulWidget {
  const TripLogListScreen({super.key});

  @override
  State<TripLogListScreen> createState() => _TripLogListScreenState();
}

class _TripLogListScreenState extends State<TripLogListScreen> with TripAdArea {
  /// Counts pulls to refresh, so the invites are asked for again.
  var _invitesRound = 0;

  static const _hiddenKey = 'trip_suggestions_hidden';

  final _searchController = TextEditingController();
  bool _isSearching = false;
  int? _year;
  Set<String> _hidden = {};

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    TripArt.loadStickers();
    TripLook.load();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _hidden = {...?prefs.getStringList(_hiddenKey)});
    });
    // Changes made on another phone.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TripLogProvider>().sync(force: false);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matches(TripLogEntry entry, TripFacts facts) {
    final term = _searchController.text.trim().toLowerCase();
    if (term.isEmpty) return true;
    final places = context.tripPlaces;
    final summary = entry.summary;
    return [
      entry.title,
      entry.plainText,
      if (facts.start case final d?) tripDates(d, facts.end),
      for (final f in facts.flags) ...[
        ?places.country(f)?.name,
        ?tr(places.country(f)?.name),
      ],
      for (final s in facts.stops) s.name,
      for (final n in entry.stops.values) n.note,
      if (summary != null) ...[
        for (final l in summary.landmarks) l.name,
        for (final a in summary.airports) '${a.iataCode} ${a.name}',
        for (final a in summary.flights) ...[
          a.airlineName,
          for (final f in a.flights) f.flightNumber,
        ],
      ],
    ].any((s) => s.toLowerCase().contains(term));
  }

  List<TripSuggestion> _suggestions(List<TripFacts> taken) {
    final countries = context.watch<CountryProvider>();
    final cities = context.watch<CityProvider>();
    final places = PlaceIndex.of(cities.allCities, countries.allCountries);
    return suggestTrips(
      collectVisits(
        countries: countries.visitDetails,
        cities: cities.visitDetails,
        isoOf: (name) => places.countryNamed(name)?.isoA2,
        cityIso: (name) {
          final city = cities.getCityDetail(name);
          return city == null
              ? null
              : (places.country(city.countryIsoA2) ?? places.countryNamed(city.country))?.isoA2;
        },
        homeIso: places.country(countries.homeCountryIsoA3)?.isoA2.toUpperCase(),
      ),
      today: DateTime.now(),
      taken: taken,
      hidden: _hidden,
    );
  }

  TripLogEntry _entryFor(TripSuggestion trip) {
    final places = context.tripPlaces;
    final named = trip.visits.map((v) => v.title).where((t) => t.isNotEmpty).toSet();
    return tripFromVisits(
      trip,
      title: named.length == 1
          ? named.first
          : tripTitle(
              [for (final c in trip.countries) places.country(c)?.name ?? c],
              {for (final v in trip.cities) placeName(v.city!)}.toList(),
            ),
      places: places,
      flights: context.read<AirlineProvider>().allFlightLogs,
    );
  }

  bool _adding = false;

  Future<void> _add(List<TripSuggestion> trips) async {
    if (_adding) return;
    _adding = true;
    final provider = context.read<TripLogProvider>();
    final entries = [for (final t in trips) _entryFor(t)];
    try {
      if (!await mayAddTrips(context, adding: entries.length)) return;
      await provider.addEntries(entries);
    } finally {
      _adding = false;
    }
    if (mounted && entries.length == 1) _open(entries.first.id);
  }

  Future<void> _hide(TripSuggestion trip) async {
    setState(() => _hidden = {..._hidden, trip.key});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_hiddenKey, _hidden.toList());
  }

  void _open(String id) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => TripLogDetailScreen(entryId: id)),
  );

  /// Two ways to begin: tap the cities together, or write freely.
  Future<void> _write() async {
    final navigator = Navigator.of(context);
    final screen = await showModalBottomSheet<Widget>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) => const _AddSheet(),
    );
    if (screen != null) navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<TripLogProvider>();
    final all = [for (final e in provider.entries) (e, context.tripFacts(e))];
    final shown = _isSearching ? [for (final t in all) if (_matches(t.$1, t.$2)) t] : all;
    DateTime when((TripLogEntry, TripFacts) t) => t.$2.start ?? t.$1.date;
    bool activeInYear((TripLogEntry, TripFacts) t, int y) {
      final s = t.$2.start;
      if (s == null) return t.$1.date.year == y;
      final e = t.$2.end ?? s;
      return s.year <= y && e.year >= y;
    }

    final trips = [...shown]..sort((a, b) => when(b).compareTo(when(a)));
    final years = groupBy(trips, (t) => when(t).year);
    final allYears = <int>{
      for (final t in trips)
        for (var y = when(t).year; y <= (t.$2.end ?? when(t)).year; y++) y,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    final year = allYears.contains(_year) ? _year : null;
    final suggestions = provider.isLoading || _isSearching || year != null
        ? const <TripSuggestion>[]
        : _suggestions([for (final t in all) t.$2]);
    final memory = _isSearching || year != null ? null : _yearsAgo(trips);

    return Scaffold(
      backgroundColor: Colors.white,
      floatingActionButton: _isSearching
          ? null
          : FloatingActionButton(
              onPressed: _write,
              tooltip: tr('Add trip'),
              backgroundColor: tripInk,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, size: 28),
            ),
      body: RefreshIndicator(
        color: tripInk,
        onRefresh: () {
          setState(() => _invitesRound++);
          return provider.sync();
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _isSearching
                  ? _searchBar()
                  : TripLookHeader(
                      data: TripLookData(
                        trips: all,
                        countries: context.read<CountryProvider>().allCountries,
                        places: context.tripPlaces,
                        onOpen: _open,
                      ),
                      onSearch: () => setState(() => _isSearching = true),
                    ),
            ),
            if (!_isSearching)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TripInvitesCard(key: ValueKey(_invitesRound), ask: true),
                ),
              ),
            if (provider.isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(color: tripInk)),
              ),
            if (!_isSearching && allYears.length > 1)
              SliverToBoxAdapter(
                child: _YearChips(
                  years: allYears,
                  selected: year,
                  onSelect: (y) => setState(() => _year = y),
                ),
              ),
            if (memory != null)
              SliverToBoxAdapter(
                child: _Memory(trip: memory.$1, years: memory.$2, onTap: () => _open(memory.$1.$1.id)),
              ),
            if (suggestions.isNotEmpty)
              SliverToBoxAdapter(
                child: _Suggestions(
                  trips: suggestions,
                  title: (t) => _entryFor(t).title,
                  onAdd: _add,
                  onHide: _hide,
                ),
              ),
            if (!provider.isLoading && trips.isEmpty)
              SliverToBoxAdapter(child: _Empty(searching: _isSearching, onWrite: _write)),
            for (final y in (year == null ? years.keys : <int>[year]))
              () {
                final cards = year == null
                    ? (years[y] ?? const <TripWithFacts>[])
                    : [for (final t in trips) if (activeInYear(t, y)) t];
                final bannerTrips = [for (final t in trips) if (activeInYear(t, y)) t];
                final today = DateTime.now();
                final todayOnly = DateTime(today.year, today.month, today.day);
                final pastBannerTrips = [
                  for (final t in bannerTrips)
                    if (t.$2.start == null || !t.$2.start!.isAfter(todayOnly)) t,
                ];
                return SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 30, 20, 14),
                        child: Text('$y', style: TripText.section),
                      ),
                    ),
                    if (!_isSearching && pastBannerTrips.any((t) => t.$2.stops.isNotEmpty))
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
                          child: TripPassportBanner(year: y, trips: pastBannerTrips),
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.separated(
                        itemCount: cards.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 30),
                        itemBuilder: (context, i) {
                          final (entry, facts) = cards[i];
                          return TripCard(
                            key: ValueKey(entry.id),
                            entry: entry,
                            facts: facts,
                            onTap: () => _open(entry.id),
                            onRetry: () => provider.analyzeEntry(entry.id),
                            onEdit: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => EditTripLogScreen(entry: entry)),
                            ),
                            onFlags: () => showTripFlagsDialog(context, entry, facts.flags),
                            onDelete: () => confirmDeleteTrip(context, entry.id),
                          );
                        },
                      ),
                    ),
                  ],
                );
              }(),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }

  /// A trip that was under way on this date in an earlier year, and how many
  /// years ago that matching day was.
  static (TripWithFacts, int)? _yearsAgo(List<TripWithFacts> trips) {
    final now = DateTime.now();
    for (final t in trips) {
      final rawStart = t.$2.start, rawEnd = t.$2.end ?? rawStart;
      if (rawStart == null || rawEnd == null) continue;
      final start = DateTime(rawStart.year, rawStart.month, rawStart.day);
      final end = DateTime(rawEnd.year, rawEnd.month, rawEnd.day);
      for (var y = now.year - 1; y >= start.year; y--) {
        final day = DateTime(y, now.month, now.day);
        // 29 February does not exist in most years.
        if (day.month != now.month) continue;
        if (!day.isBefore(start) && !day.isAfter(end)) return (t, now.year - y);
      }
    }
    return null;
  }

  Widget _searchBar() => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: tr('Back'),
            icon: const Icon(Icons.arrow_back_rounded, color: tripInk),
            onPressed: () => setState(() {
              _isSearching = false;
              _searchController.clear();
            }),
          ),
          Expanded(
            child: TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: tr('Search logs...'),
                hintStyle: TripText.body.copyWith(color: tripMuted),
                prefixIcon: const Icon(Icons.search_rounded, color: tripMuted),
                filled: true,
                fillColor: tripPaper,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirmDeleteTrip(BuildContext context, String id) async {
  final provider = context.read<TripLogProvider>();
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Delete Log')),
      content: Text(tr('Are you sure you want to delete this trip log?')),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancel'))),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(tr('Delete'), style: const TextStyle(color: Colors.red)),
        ),
      ],
    ),
  );
  if (yes == true) await provider.deleteEntry(id);
  return yes == true;
}

class _AddSheet extends StatelessWidget {
  const _AddSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TripHandle(),
          Text(tr('Add a trip'), style: TripText.section),
          const SizedBox(height: 16),
          _way(context, Icons.route_rounded, 'Pick cities', 'Choose the cities and nights. Done in a few taps.',
              const TripBuilderScreen()),
          const SizedBox(height: 12),
          _way(context, Icons.edit_note_rounded, 'Write about it', 'Tell it in your own words. The route is drawn from your text.',
              const EditTripLogScreen()),
        ],
      ),
    ),
  );

  Widget _way(BuildContext context, IconData icon, String title, String text, Widget screen) => Material(
    color: tripPaper,
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => Navigator.of(context).pop(screen),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: tripAccent, size: 27),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(title), style: TripText.title),
                  const SizedBox(height: 3),
                  Text(tr(text), style: TripText.meta),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _YearChips extends StatelessWidget {
  const _YearChips({required this.years, required this.selected, required this.onSelect});

  final List<int> years;
  final int? selected;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
    child: Row(
      children: [
        for (final y in [null, ...years])
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Material(
              color: y == selected ? tripInk : tripPaper,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelect(y),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Text(y == null ? tr('All') : '$y',
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: y == selected ? Colors.white : tripInk)),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// "3 years ago today".
class _Memory extends StatelessWidget {
  const _Memory({required this.trip, required this.years, required this.onTap});

  final TripWithFacts trip;
  final int years;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (entry, facts) = trip;
    final images = TripArt.trip(entry, facts);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Material(
        color: tripPaper,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Row(
            children: [
              SizedBox(
                width: 92,
                height: 84,
                child: images.isEmpty ? const TripBlankCover() : ArtImage(images.first.images, square: true, flag: images.first.flag, decode: 360),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tripCount(years, '1 year ago today', '{0} years ago today'),
                        style: TripText.label.copyWith(color: const Color(0xFFC93A18), fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.title),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: tripMuted),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.trips, required this.title, required this.onAdd, required this.onHide});

  final List<TripSuggestion> trips;
  final String Function(TripSuggestion) title;
  final void Function(List<TripSuggestion>) onAdd;
  final void Function(TripSuggestion) onHide;

  /// Cards in the row; "Add all" also takes the ones after them.
  static const _shown = 20;

  List<TripStop> _stops(BuildContext context, TripSuggestion t) {
    final places = context.tripPlaces;
    final cities = [
      for (final v in t.cities)
        if (places.city(v.city!, v.iso) case final c?)
          TripStop(name: v.city!, iso: v.iso, point: LatLng(c.latitude, c.longitude)),
    ];
    if (cities.isNotEmpty) return cities;
    return [
      for (final iso in t.countries)
        if (places.centre(iso) case final p?) TripStop(name: iso, iso: iso, point: p),
    ];
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 12, 0),
        child: Row(
          children: [
            Expanded(child: Text(tr('Trips found in your visits'), style: TripText.section)),
            if (trips.length > 1)
              TextButton(
                onPressed: () => onAdd(trips),
                style: TextButton.styleFrom(foregroundColor: tripInk),
                child: Text(trips.length > _shown ? '${tr('Add all')} (${tripNumber(trips.length)})' : tr('Add all'),
                    style: TripText.button.copyWith(fontSize: 14.5, decoration: TextDecoration.underline)),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
        child: Text(tr('Made from the dates you saved. One tap, no typing.'), style: TripText.meta),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, t) in trips.take(_shown).indexed)
              Padding(
                padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 14),
                child: _card(context, t),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _card(BuildContext context, TripSuggestion t) {
    final stops = _stops(context, t);
    return SizedBox(
      key: ValueKey(t.key),
      width: 172,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 172,
              width: 172,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (stops.isEmpty)
                    const TripBlankCover()
                  else
                    ArtImage([for (final p in t.photos.take(3)) ?TripArt.photo(p), ...TripArt.stop(stops.first), ...TripArt.sights(stops.first)], square: true, flag: stops.first.iso, decode: 700, fallback: const TripBlankCover()),
                  PositionedDirectional(
                    top: 4,
                    end: 4,
                    child: IconButton(
                      onPressed: () => onHide(t),
                      tooltip: tr('Hide'),
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(backgroundColor: const Color(0x66000000)),
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 16),
                    ),
                  ),
                  PositionedDirectional(
                    start: 10,
                    end: 10,
                    bottom: 10,
                    child: FilledButton(
                      onPressed: () => onAdd([t]),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: tripInk,
                        minimumSize: const Size.fromHeight(38),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: const StadiumBorder(),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(tr('Add trip'), maxLines: 1, style: TripText.button.copyWith(fontSize: 14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(title(t), maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.title.copyWith(fontSize: 16)),
          const SizedBox(height: 2),
          Text(tripDates(t.start, t.end), maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.label.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.searching, required this.onWrite});

  final bool searching;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 44, 32, 20),
    child: Column(
      children: [
        Icon(searching ? Icons.search_off_rounded : Icons.route_rounded, size: 44, color: tripAccent),
        const SizedBox(height: 14),
        Text(tr(searching ? 'No results found' : 'Put your first trip on the map'),
            textAlign: TextAlign.center,
            style: TripText.section),
        if (!searching) ...[
          const SizedBox(height: 8),
          Text(
            tr('Write a few lines like “3 days in Paris, then the train to Milan”. The route, dates and flags appear by themselves.'),
            textAlign: TextAlign.center,
            style: TripText.body.copyWith(color: tripMuted),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: onWrite, style: tripPrimary(), child: TripLabel(tr('Add trip'))),
        ],
      ],
    ),
  );
}

enum _CardAction { edit, flags, delete }

/// One trip: its pictures and route, the words underneath.
class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.entry,
    required this.facts,
    required this.onTap,
    required this.onRetry,
    required this.onEdit,
    required this.onFlags,
    required this.onDelete,
  });

  final TripLogEntry entry;
  final TripFacts facts;
  final VoidCallback onTap, onRetry, onEdit, onFlags, onDelete;

  /// "In 12 days" before a trip, "Now" during it.
  String? get _soon {
    final start = facts.start;
    if (start == null) return null;
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final left = daysBetween(today, start);
    if (left > 0) return tripCount(left, 'Tomorrow', 'In {0} days');
    return today.isAfter(facts.end ?? start) ? null : trAs('Now', 'under way');
  }

  @override
  Widget build(BuildContext context) {
    final days = facts.days;
    final names = [for (final s in facts.stops) placeName(s.name)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 230,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TripCollage(entry: entry, facts: facts),
                Semantics(
                  button: true,
                  label: entry.title,
                  child: Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
                ),
                PositionedDirectional(top: 12, start: 12, child: TripAnalysisChip(entry: entry, onRetry: onRetry)),
                if (_soon case final text?)
                  PositionedDirectional(
                    top: 12,
                    end: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: const ShapeDecoration(color: Colors.white, shape: StadiumBorder()),
                      child: Text(text, style: TripText.label.copyWith(color: tripInk, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.title.copyWith(fontSize: 19)),
                    if (names.length > 1) ...[
                      const SizedBox(height: 4),
                      Text(names.join(' → '),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.meta.copyWith(color: tripInk)),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      [
                        tripDates(facts.start, facts.end),
                        if (days != null && days > 1) tripCount(days, '1 day', '{0} days'),
                      ].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TripText.meta,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              TripFlags(facts.flags, size: 24, max: 3),
              SizedBox(width: 34, height: 28, child: _menu()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _menu() => PopupMenuButton<_CardAction>(
    padding: EdgeInsets.zero,
    icon: const Icon(Icons.more_vert_rounded, color: tripMuted, size: 21),
    color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    onSelected: (a) => switch (a) {
      _CardAction.edit => onEdit(),
      _CardAction.flags => onFlags(),
      _CardAction.delete => onDelete(),
    },
    itemBuilder: (_) => [
      _item(_CardAction.edit, Icons.edit_outlined, 'Edit', tripInk),
      _item(_CardAction.flags, Icons.outlined_flag_rounded, 'Change Flags', tripInk),
      _item(_CardAction.delete, Icons.delete_outline_rounded, 'Delete', Colors.red),
    ],
  );

  PopupMenuItem<_CardAction> _item(_CardAction a, IconData icon, String label, Color color) => PopupMenuItem(
    value: a,
    child: Row(
      children: [
        Icon(icon, size: 21, color: color),
        const SizedBox(width: 12),
        Flexible(child: Text(tr(label), style: TextStyle(color: color))),
      ],
    ),
  );
}

/// Tells how the AI's reading went; a failed one can be tried again.
class TripAnalysisChip extends StatelessWidget {
  const TripAnalysisChip({super.key, required this.entry, required this.onRetry});

  final TripLogEntry entry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final (icon, text, retry) = switch (entry.analysis) {
      TripAnalysis.pending => (null, tr('Finding your places...'), false),
      TripAnalysis.failed when entry.plainText.isNotEmpty => (Icons.refresh_rounded, tr('Places not read. Try again'), true),
      TripAnalysis.empty => (Icons.refresh_rounded, tr('No places found. Try again'), true),
      _ => (null, '', false),
    };
    if (text.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: retry ? const Color(0xCCB4460A) : const Color(0x80000000),
          child: InkWell(
            onTap: retry ? onRetry : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null)
                    Icon(icon, size: 16, color: Colors.white)
                  else
                    const SizedBox.square(
                      dimension: 12,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    ),
                  const SizedBox(width: 7),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .55),
                    child: Text(text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
