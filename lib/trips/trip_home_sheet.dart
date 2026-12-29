import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_item_editor.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:provider/provider.dart';

/// Sets where the trip starts and ends without counting as visited. Saves by
/// itself.
Future<void> showTripHomeSheet(BuildContext context, String entryId) async {
  final logs = context.read<TripLogProvider>(), messenger = ScaffoldMessenger.maybeOf(context);
  final entry = logs.entryById(entryId);
  if (entry == null) return;
  final picked = await editTripHome(context, entry.home, except: entryId);
  if (picked == null) return;
  try {
    await logs.setHome(entryId, picked.home);
  } catch (e) {
    debugPrint('Home not saved: $e');
    messenger?.showSnackBar(SnackBar(content: Text(tr('Your changes could not be saved. Please try again.'))));
  }
}

/// The sheet for [now], or for a new home. Returns null when it was closed,
/// and one without a home when the trip is to have none.
Future<({TripHome? home})?> editTripHome(BuildContext context, TripHome? now, {String? except}) async {
  await TripAirports.load();
  if (!context.mounted) return null;
  final ideas = context.tripHomeIdeas(except: except);
  return showModalBottomSheet<({TripHome? home})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _HomeSheet(now: now, ideas: ideas),
  );
}

extension TripHomeContext on BuildContext {
  /// Where the traveller may live; nothing is set by it.
  List<TripHome> tripHomeIdeas({String? except}) => homeIdeas(
    [for (final e in read<TripLogProvider>().entries) if (e.id != except) e],
    read<CountryProvider>().homeCountryIsoA3,
    TripAirports.of(this),
    tripPlaces,
  );
}

/// The homes of earlier trips, the latest first; then the cities of the
/// airports in the home country the traveller has used most.
List<TripHome> homeIdeas(List<TripLogEntry> entries, String? homeIso3, TripAirports airports, PlaceIndex places) {
  DateTime day(TripLogEntry e) => e.startDate ?? e.date;
  final trips = [for (final e in entries) if (e.home != null) e]..sort((a, b) => day(b).compareTo(day(a)));
  final cities = <String>{};
  final all = [for (final e in trips) if (cities.add(e.home!.city.toLowerCase())) e.home!];

  final iso = places.country(homeIso3)?.isoA2.toUpperCase();
  final used = [
    for (final code in airports.used.keys)
      if (airports[code] case final a? when iso != null && a.country.toUpperCase() == iso) a,
  ]..sort((a, b) => airports.used[b.iataCode]!.compareTo(airports.used[a.iataCode]!));
  for (final a in used) {
    final city = airports.cityOf(a, places);
    if (city != null && cities.add(city.name.toLowerCase())) {
      all.add(TripHome(city: city.name, iso: iso, airport: a.iataCode));
    }
  }
  return [for (final h in all.take(4)) TripHome(city: h.city, iso: h.iso, airport: h.airport)];
}

class _HomeSheet extends StatefulWidget {
  const _HomeSheet({required this.now, required this.ideas});

  final TripHome? now;
  final List<TripHome> ideas;

  @override
  State<_HomeSheet> createState() => _HomeSheetState();
}

/// Where the trip ends, next to where it starts.
enum _End {
  same('Same place'),
  other('Another place'),
  none('Not set');

  const _End(this.label);

  final String label;
}

class _HomeSheetState extends State<_HomeSheet> {
  late final _airports = TripAirports.of(context);
  late TripHome? _from = widget.now == null ? widget.ideas.firstOrNull : _plain(widget.now!.from);
  late _End _end = switch (widget.now) {
    null => _from == null ? _End.none : _End.same,
    final h when h.to == null => _End.none,
    final h => h.start && h.back == null ? _End.same : _End.other,
  };
  late TripHome? _to = _end == _End.other ? _plain(widget.now?.to) : null;

  /// The place alone.
  static TripHome? _plain(TripHome? h) => h == null ? null : TripHome(city: h.city, iso: h.iso, airport: h.airport);

  TripStop _stop(TripHome h) {
    final city = context.tripPlaces.city(h.city, h.iso);
    return city == null ? TripStop(name: h.city, iso: h.iso) : PlanStop.city(city, h.iso ?? city.countryIsoA2.toUpperCase()).asStop;
  }

  Future<TripHome?> _pickCity() async {
    final city = await pickTripCity(context, spots: false);
    if (city == null || !mounted) return null;
    final iso = context.tripPlaces.country(city.countryIsoA2)?.isoA2.toUpperCase() ?? city.countryIsoA2.toUpperCase();
    return TripHome(city: city.name, iso: iso, airport: _airports.sure(PlanStop.city(city, iso).asStop)?.iataCode);
  }

  Future<void> _pickFrom() async {
    final picked = await _pickCity();
    if (picked == null || !mounted) return;
    _setFrom(picked);
  }

  void _setFrom(TripHome? place) => setState(() {
    // The way back goes along, until it is set by itself.
    if (_from == null && _end == _End.none && widget.now == null) _end = _End.same;
    // Without a start the way back keeps its place.
    if (place == null && _end == _End.same) {
      _to = _from;
      _end = _End.other;
    }
    _from = place;
  });

  Future<void> _pickTo() async {
    final picked = await _pickCity();
    if (picked == null || !mounted) return;
    setState(() {
      _to = picked;
      _end = _End.other;
    });
  }

  void _setEnd(_End end) => end == _End.other && _to == null ? _pickTo() : setState(() => _end = end);

  void _save() {
    final from = _from, to = _end == _End.other ? _to : null;
    final same = to != null && from != null && to.city == from.city && to.iso == from.iso && to.airport == from.airport;
    Navigator.of(context).pop((
      home: from != null
          ? TripHome(city: from.city, iso: from.iso, airport: from.airport, end: _end != _End.none, back: same ? null : to)
          : to == null
          ? null
          : TripHome(city: to.city, iso: to.iso, airport: to.airport, start: false),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final from = _from, to = _to;
    final others = [
      for (final i in widget.ideas) if (i.city.toLowerCase() != from?.city.toLowerCase()) i,
    ];
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TripHandle(),
            Row(
              children: [
                Expanded(child: Text(tr('Start and end'), style: TripText.section)),
                if (widget.now != null)
                  IconButton(
                    onPressed: () => Navigator.of(context).pop((home: null)),
                    tooltip: tr('Remove'),
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                  ),
              ],
            ),
            Text(tr('Not counted as visited'), style: TripText.meta),
            const SizedBox(height: 14),
            _part('Start', [
              _city(from, _pickFrom, onClear: from == null ? null : () => _setFrom(null)),
              if (from != null) ...[
                const SizedBox(height: 10),
                _airportRow(from, (code) => setState(() => _from = TripHome(city: from.city, iso: from.iso, airport: code))),
              ],
              if (others.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in others)
                      ActionChip(
                        onPressed: () => _setFrom(i),
                        backgroundColor: Colors.white,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        label: Text(placeName(i.city), style: TripText.button.copyWith(fontSize: 14, color: tripInk)),
                      ),
                  ],
                ),
              ],
            ]),
            const SizedBox(height: 10),
            _part('End', [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final e in _End.values)
                    if (e != _End.same || from != null) _choice(e),
                ],
              ),
              if (_end == _End.other && to != null) ...[
                const SizedBox(height: 12),
                _city(to, _pickTo),
                const SizedBox(height: 10),
                _airportRow(to, (code) => setState(() => _to = TripHome(city: to.city, iso: to.iso, airport: code))),
              ],
            ]),
            const SizedBox(height: 16),
            FilledButton(
              // Neither start nor end is a trip without a home.
              onPressed: from == null && _end == _End.none && widget.now == null ? null : _save,
              style: tripPrimary(height: 54),
              child: TripLabel(tr('Save'), size: 16.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _part(String title, List<Widget> children) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: tripPaper, borderRadius: BorderRadius.circular(22)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr(title), style: TripText.title.copyWith(fontSize: 15.5)),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );

  Widget _choice(_End end) {
    final on = end == _end;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? tripInk : Colors.white,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _setEnd(end),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(tr(end.label), style: TripText.button.copyWith(fontSize: 14, color: on ? Colors.white : tripInk)),
          ),
        ),
      ),
    );
  }

  Widget _city(TripHome? home, VoidCallback onTap, {VoidCallback? onClear}) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Row(
      children: [
        if (home == null)
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
            child: const Icon(Icons.add_rounded, color: tripAccent),
          )
        else
          TripThumb(stop: _stop(home), size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(home == null ? tr('Choose a city') : placeName(home.city), style: TripText.title),
              if (context.tripPlaces.country(home?.iso) case final c?) Text(tr(c.name), style: TripText.meta),
            ],
          ),
        ),
        if (onClear != null)
          IconButton(onPressed: onClear, tooltip: tr('Not set'), icon: const Icon(Icons.close_rounded, size: 20, color: tripMuted))
        else
          const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.search_rounded, size: 20, color: tripMuted)),
      ],
    ),
  );

  Widget _airportRow(TripHome home, ValueChanged<String?> change) {
    void set(String code) => change(code == home.airport ? null : code);
    final near = _airports.near(_stop(home));
    final own = _airports[home.airport];
    final options = <Airport>[if (own != null && !near.contains(own)) own, ...near];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AirportChips(options: options, chosen: home.airport, onChosen: (a) => set(a.iataCode)),
        TextButton.icon(
          onPressed: () async {
            final code = await pickTripAirport(context, _airports);
            if (code != null && mounted) change(code);
          },
          style: TextButton.styleFrom(foregroundColor: tripInk, visualDensity: VisualDensity.compact),
          icon: const Icon(Icons.search_rounded, size: 18),
          label: TripLabel(tr('Other airport'), size: 14),
        ),
      ],
    );
  }

}
