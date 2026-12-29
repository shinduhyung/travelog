// lib/screens/ai_summary_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/screens/ai_itinerary_view.dart';
import 'package:jidoapp/screens/trip_map_screen.dart';
import 'package:jidoapp/screens/trip_visits_screen.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_item_editor.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_visits.dart' show tidyFlight;
import 'package:jidoapp/widgets/landmark_detail_sheet.dart' show landmarkImageUrlCandidates;
import 'package:provider/provider.dart';

/// All that is known about a trip, to look at and to change. Each change is
/// saved at once and can be undone.
class AiSummaryScreen extends StatefulWidget {
  const AiSummaryScreen({super.key, required this.entry});

  final TripLogEntry entry;

  @override
  State<AiSummaryScreen> createState() => _AiSummaryScreenState();
}

class _AiSummaryScreenState extends State<AiSummaryScreen> {
  late final PlaceMatcher<Landmark> _sights = PlaceMatcher<Landmark>(
    context.read<LandmarksProvider>().allLandmarks,
    name: (l) => l.name,
    countries: (l) => l.countriesIsoA3,
    rank: (l) => l.global_rank,
  );
  late final Map<String, Airport> _airports = {
    for (final a in context.read<AirportProvider>().allAirports) a.iataCode.toUpperCase(): a,
  };
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _snackBar;
  ScaffoldMessengerState? _messenger;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void dispose() {
    _snackBar?.close();
    _messenger?.hideCurrentSnackBar();
    super.dispose();
  }

  Future<void> _save(TripLogEntry entry, AiSummary next, String message, {(String, String)? renamed}) async {
    final logs = context.read<TripLogProvider>(), messenger = ScaffoldMessenger.of(context);
    final before = entry.summary ?? AiSummary();
    final after = followCities(before, next, context.tripPlaces);
    try {
      await logs.updateEntrySummary(
        entry.id,
        after,
        renamed: renamed,
        flags: followFlags(entry.flags, before, after, context.tripPlaces),
      );
    } catch (e) {
      debugPrint('Trip details not saved: $e');
      _snackBar = messenger.showSnackBar(
        SnackBar(content: Text(tr('Your changes could not be saved. Please try again.'))),
      );
      return;
    }
    messenger.hideCurrentSnackBar();
    _snackBar = messenger.showSnackBar(SnackBar(
      content: Text(tr(message)),
      action: SnackBarAction(
        label: tr('Undo'),
        onPressed: () => logs.updateEntrySummary(
          entry.id,
          before,
          renamed: renamed == null ? null : (renamed.$2, renamed.$1),
          flags: entry.flags,
        ),
      ),
    ));
  }

  Future<void> _edit(TripLogEntry entry, TripFacts facts, TripItemKind kind, [int? index]) async {
    final summary = entry.summary ?? AiSummary();
    final items = tripItems(summary, kind);
    var item = index == null ? newTripItem(kind) : items[index];
    if (index == null && kind == TripItemKind.city) {
      final city = await pickTripCity(context);
      if (city == null || !mounted) return;
      final country = context.tripPlaces.country(city.countryIsoA2);
      item = TripItem(kind, {
        ...item.data,
        'name': city.name,
        'countryName': '${country?.name ?? city.country}(${city.countryIsoA2.toUpperCase()})',
      });
    }
    final changed = await editTripItem(context, item, isNew: index == null, stops: facts.stops);
    if (changed == null || !mounted) return;
    if (changed.data.isEmpty) {
      return _save(entry, withTripItems(summary, kind, [...items]..removeAt(index!)), 'Deleted');
    }
    final places = context.tripPlaces;
    String name(TripItem i) => places.stay(i['countryName'] ?? '', i['name'] ?? '').$1;
    await _save(
      entry,
      withTripItems(summary, kind, putTripItem(items, changed, index)),
      index == null ? 'Added' : 'Saved',
      renamed: index != null && kind == TripItemKind.city ? (name(item), name(changed)) : null,
    );
  }

  void _push(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final entry = context.watch<TripLogProvider>().entryById(widget.entry.id) ?? widget.entry;
    final summary = entry.summary ?? AiSummary();
    final facts = context.tripFacts(entry);
    final lists = {for (final k in TripItemKind.values) k: tripItems(summary, k)};
    final empty = [for (final k in TripItemKind.values) if (lists[k]!.isEmpty) k];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, foregroundColor: tripInk),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 40 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(tr('All details'), style: TripText.display),
          const SizedBox(height: 6),
          Text(entry.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.meta.copyWith(fontSize: 15)),
          const SizedBox(height: 18),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                _action(
                  Icons.map_outlined,
                  'Map',
                  () => _push(
                    TripMapScreen(
                      entryId: entry.id,
                      entries: [entry],
                      summary: summary,
                      matchedCitiesWithDetails: _forMap(summary),
                      notes: entry.stops,
                    ),
                  ),
                ),
                _action(Icons.event_note_outlined, 'Itinerary', () => _push(AiItineraryView(
                  title: entry.title,
                  entryId: entry.id,
                  sourceType: ItinerarySourceType.tripLog,
                ))),
                if (!entry.fromVisits || entry.summaryEdited)
                  _action(Icons.playlist_add_check_rounded, 'Add to my visits', () => _push(TripVisitsScreen(entry: entry))),
              ],
            ),
          ),
          for (final kind in TripItemKind.values)
            if (lists[kind]! case final items when items.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 30, bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: tr(kind.plural),
                          children: [
                            TextSpan(text: '  ${tripNumber(items.length)}', style: const TextStyle(color: tripMuted, fontWeight: FontWeight.w500)),
                          ],
                        ),
                        style: TripText.section,
                      ),
                    ),
                    IconButton(
                      onPressed: () => _edit(entry, facts, kind),
                      tooltip: '${tr('Add')}: ${tr(kind.single)}',
                      style: IconButton.styleFrom(backgroundColor: tripPaper, foregroundColor: tripInk),
                      icon: const Icon(Icons.add_rounded, size: 22),
                    ),
                  ],
                ),
              ),
              for (final i in _byDate(items)) _item(entry, facts, items[i], i),
            ],
          if (empty.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 34, bottom: 12),
              child: Text(tr('Add more'), style: TripText.section),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final kind in empty)
                  FilledButton.icon(
                    onPressed: () => _edit(entry, facts, kind),
                    style: tripSecondary(height: 46),
                    icon: Icon(kind.icon, size: 19),
                    label: Text(tr(kind.single), style: TripText.button.copyWith(fontSize: 14.5)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: FilledButton.icon(
      onPressed: onTap,
      style: tripSecondary(height: 46),
      icon: Icon(icon, size: 19),
      label: Text(tr(label), style: TripText.button.copyWith(fontSize: 14.5)),
    ),
  );

  /// The places of [items] in the order of their dates; undated ones last.
  static List<int> _byDate(List<TripItem> items) => [for (var i = 0; i < items.length; i++) i]
    ..sort((a, b) {
      final x = items[a].date, y = items[b].date;
      if (x == null || y == null) return x == y ? a - b : x == null ? 1 : -1;
      final by = x.compareTo(y);
      return by == 0 ? a - b : by;
    });

  Widget _item(TripLogEntry entry, TripFacts facts, TripItem item, int index) {
    void edit() => _edit(entry, facts, item.kind, index);
    switch (item.kind) {
      case TripItemKind.city:
        final (name, iso, city) = context.tripPlaces.stay(item['countryName'] ?? '', item['name'] ?? '');
        final from = item.date, to = DateTime.tryParse(item['departureDate'] ?? '');
        final nights = from == null || to == null ? 0 : daysBetween(from, to);
        return _Line(
          onTap: edit,
          leading: TripThumb(
            stop: city == null ? TripStop(name: name, iso: iso) : PlanStop.city(city, iso ?? '').asStop,
            note: entry.stops[name],
            size: 56,
          ),
          title: placeName(name),
          subtitle: [
            if (from != null) tripSpan(from, to),
            if (nights > 0) tripCount(nights, '1 night', '{0} nights'),
            if (item['arrivalTime'] case final t?) '${tr('Arrival')} $t',
            if (item['departureTime'] case final t?) '${tr('Departure')} $t',
          ].join(' · '),
          trailing: iso == null ? null : TripFlag(iso, size: 24),
        );
      case TripItemKind.airport:
        final airport = _airports[item['iataCode']?.toUpperCase()];
        return _Line(
          onTap: edit,
          leading: TripPicture(icon: item.kind.icon, size: 56),
          title: airport?.name ?? item['name'] ?? item['iataCode'] ?? '',
          subtitle: [
            ?item['iataCode'],
            if (item.date case final d?) tripDay(d),
            if (item.data['isTransit'] == true) tr('Transit'),
          ].join(' · '),
        );
      case TripItemKind.sight:
        final written = item['name'] ?? '';
        final countries = {for (final f in facts.flags) ?context.tripPlaces.country(f)?.isoA3};
        final sight = _sights.find(written.replaceAll(RegExp(r'\s*\(.*\)\s*$'), ''), countries);
        return _Line(
          onTap: edit,
          leading: TripPicture(
            icon: item.kind.icon,
            size: 56,
            urls: [if (sight != null) ...landmarkImageUrlCandidates(sight)],
          ),
          title: sight?.name ?? written,
          subtitle: [
            if (item.date case final d?) tripDay(d),
            if (sight != null && sight.city.isNotEmpty) placeName(sight.city),
          ].join(' · '),
        );
      default:
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _Ticket(item: item, airports: _airports, details: _details(item), onTap: edit),
        );
    }
  }

  /// Company and number of a ride.
  List<String> _details(TripItem item) {
    if (item.kind == TripItemKind.flight) {
      final (airline, number) = tidyFlight(context.read<AirlineProvider>().airlines, item['airlineName'] ?? '', item['flightNumber'] ?? '');
      return [?known(airline), ?known(number)];
    }
    return [for (final f in item.kind.fields) if (f.type == TripFieldType.text) ?item[f.key]];
  }

  /// What the full map wants to know about the cities, every stay on its own.
  List<Map<String, dynamic>> _forMap(AiSummary summary) {
    final customByCity = <String, Map<String, dynamic>>{
      for (final m in summary.mapMarkers)
        if (m['markerChar'] == null && m['name'] is String && m['lat'] is num && m['lng'] is num)
          (m['name'] as String).toLowerCase(): m,
    };
    return [
      for (final g in summary.cities)
        for (final c in g.cities)
          () {
            final (name, iso, found) = context.tripPlaces.stay(g.countryName, c.name);
            City? city = found;
            if (city == null) {
              final custom = customByCity[name.toLowerCase()] ?? customByCity[c.name.toLowerCase()];
              if (custom != null) {
                city = City(
                  name: name,
                  country: g.countryName,
                  countryIsoA2: iso ?? (custom['countryIsoA2'] as String? ?? ''),
                  continent: '',
                  population: 0,
                  latitude: (custom['lat'] as num).toDouble(),
                  longitude: (custom['lng'] as num).toDouble(),
                );
              }
            }
            if (city == null) return null;
            return <String, dynamic>{
              'city': city,
              'duration': c.duration,
              'aiProvidedName': name,
              'arrivalDate': c.arrivalDate,
              'departureDate': c.departureDate,
            };
          }(),
    ].nonNulls.toList();
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.onTap, required this.leading, required this.title, required this.subtitle, this.trailing});

  final VoidCallback onTap;
  final Widget leading;
  final String title, subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.title.copyWith(fontSize: 16.5)),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(subtitle, style: TripText.label.copyWith(fontSize: 13.5)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          ?trailing,
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFB3BCC8)),
        ],
      ),
    ),
  );
}

/// A ride drawn as a ticket: both ends large, the rest under them.
class _Ticket extends StatelessWidget {
  const _Ticket({required this.item, required this.airports, required this.details, required this.onTap});

  final TripItem item;
  final Map<String, Airport> airports;
  final List<String> details;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final minutes = readLength(item['duration']);
    return Material(
      color: tripPaper,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _end(item['origin'], item['departureTime'], CrossAxisAlignment.start)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Column(
                      children: [
                        const SizedBox(height: 5),
                        // Planes and trains point the way the text runs.
                        Transform.rotate(
                          angle: item.kind == TripItemKind.flight
                              ? (Directionality.of(context) == TextDirection.rtl ? -1.5708 : 1.5708)
                              : 0,
                          child: Icon(item.kind.icon, color: tripAccent, size: 24),
                        ),
                        if (minutes != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              [if (minutes >= 60) '${minutes ~/ 60}${tr('h')}', if (minutes % 60 > 0) '${minutes % 60}${tr('min')}'].join(' '),
                              style: TripText.label,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(child: _end(item['destination'], item['arrivalTime'], CrossAxisAlignment.end)),
                ],
              ),
              if (details.isNotEmpty || item.date != null) ...[
                const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1, color: Color(0xFFDDE2E9))),
                Text([if (item.date case final d?) tripDay(d), ...details].join(' · '), style: TripText.meta),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _end(String? place, String? time, CrossAxisAlignment side) {
    final airport = item.kind == TripItemKind.flight ? airports[place?.toUpperCase()] : null;
    final code = airport != null || (item.kind == TripItemKind.flight && place?.length == 3);
    final align = side == CrossAxisAlignment.start ? TextAlign.start : TextAlign.end;
    final name = place == null ? '–' : code ? place.toUpperCase() : placeName(place);
    final title = Text(
      name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: code ? TripText.display.copyWith(fontSize: 28) : TripText.title,
    );
    final under = [if (airport != null) placeName(known(airport.city) ?? airport.name), ?time].join(' · ');
    return Column(
      crossAxisAlignment: side,
      children: [
        // One word shrinks to fit; it is never cut in two.
        name.contains(' ') ? title : FittedBox(fit: BoxFit.scaleDown, child: title),
        if (under.isNotEmpty) Text(under, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: align, style: TripText.label.copyWith(fontSize: 13)),
      ],
    );
  }
}
