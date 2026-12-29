import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_plan.dart';
import 'package:jidoapp/trips/trip_search.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/utils/airline_merge.dart';
import 'package:jidoapp/utils/app_date_picker.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart' show landmarkImageUrlCandidates;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/utils/trip_places.dart';

/// The ways to travel, in the order they are offered.
const tripRideKinds = [TripItemKind.flight, TripItemKind.train, TripItemKind.bus, TripItemKind.ferry, TripItemKind.car];

/// Opens the sheet for [item]. Returns the changed one, or one without data
/// when it is to be deleted.
///
/// With [rides] the kind of ride can be changed: the returned item has its own.
/// [home] tells which airport the traveller uses there. [imports] are flights
/// of the traveller's own log to take over with [onImport], which tells
/// whether that worked.
Future<TripItem?> editTripItem(
  BuildContext context,
  TripItem item, {
  bool isNew = false,
  List<TripStop> stops = const [],
  bool rides = false,
  TripHome? home,
  List<FlightLog> imports = const [],
  Future<bool> Function(FlightLog)? onImport,
}) async {
  if (rides || item.kind == TripItemKind.flight) await TripAirports.load();
  if (!context.mounted) return null;
  return showModalBottomSheet<TripItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _Editor(
      item: item, isNew: isNew, stops: stops, rides: rides, home: home, imports: imports, onImport: onImport,
    ),
  );
}

/// The city search, on the names in the app's data. With [custom] any place
/// can be typed.
Future<String?> pickTripPlace(BuildContext context, {List<TripStop> stops = const [], String initial = ''}) {
  final places = context.tripPlaces;
  CityIndex? index;
  TripChoice<String> choice(String name, TripStop stop) => TripChoice(
    name,
    placeName(name),
    subtitle: tr(places.country(stop.iso)?.name ?? ''),
    leading: TripThumb(stop: stop, size: 46),
  );
  return showTripSearch<String>(
    context,
    hint: tr('City, station or address'),
    initial: initial,
    custom: (t) => t,
    find: (q) => q.isEmpty
        ? [for (final s in {for (final s in stops) s.name: s}.values) choice(s.name, s)]
        : [
            for (final c in (index ??= CityIndex(context.read<CityProvider>().allCities, tr, spots: places.spots)).search(q, limit: 25))
              choice(c.name, PlanStop.city(c, c.countryIsoA2.toUpperCase()).asStop),
          ],
  );
}

/// With [spots], places that are no cities, such as Petra, can be chosen too.
Future<City?> pickTripCity(BuildContext context, {bool spots = true}) {
  final places = context.tripPlaces, all = context.read<CityProvider>().allCities;
  CityIndex? index;
  final big = [...all]..sort((a, b) => b.annualVisitors.compareTo(a.annualVisitors));
  return showTripSearch<City>(
    context,
    hint: tr('Search cities'),
    find: (q) => [
      for (final c in q.isEmpty ? big.take(12) : (index ??= CityIndex(all, tr, spots: spots ? places.spots : const [])).search(q, limit: 30))
        TripChoice(
          c,
          placeName(c.name),
          subtitle: tr(places.country(c.countryIsoA2)?.name ?? c.country),
          leading: TripThumb(stop: PlanStop.city(c, c.countryIsoA2.toUpperCase()).asStop, size: 46),
        ),
    ],
  );
}

class _Editor extends StatefulWidget {
  const _Editor({
    required this.item,
    required this.isNew,
    required this.stops,
    required this.rides,
    required this.home,
    required this.imports,
    required this.onImport,
  });

  final TripItem item;
  final bool isNew, rides;
  final List<TripStop> stops;
  final TripHome? home;
  final List<FlightLog> imports;
  final Future<bool> Function(FlightLog)? onImport;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late var _item = TripItem(widget.item.kind, {...widget.item.data});
  final _texts = <String, TextEditingController>{};

  late var _airports = TripAirports.of(context);

  /// The place an end of the ride is in, whatever the kind: a city for its
  /// airport, and back.
  final _place = <String, String>{};

  /// The airport last chosen for an end, with its place.
  final _port = <String, (String, String)>{};
  final _taken = <String>{};

  /// The airline read from the flight number, which a new number may change.
  String? _read;
  late bool _more = _times.any((k) => _item[k] != null);

  static const _ends = ['origin', 'destination'];
  static const _times = ['departureTime', 'arrivalTime', 'duration'];

  TripItemKind get _kind => _item.kind;
  bool get _flight => _kind == TripItemKind.flight;
  bool get _ride => tripRideKinds.contains(_kind);

  @override
  void initState() {
    super.initState();
    if (!_ride) return;
    for (final end in _ends) {
      final value = _item[end];
      if (value == null) continue;
      final airport = _airports.written(value);
      _place[end] = airport == null ? value : _cityOf(airport);
      if (airport != null) _port[end] = (_place[end]!, airport.iataCode);
      if (_flight && airport == null) {
        // A city was asked for; one saved as it is stays until it is changed.
        final sure = _airports.sure(_spot(value), home: widget.home);
        if (sure != null || widget.isNew) _item.data[end] = sure?.iataCode;
      } else if (!_flight && widget.isNew) {
        _item.data[end] = _place[end];
      }
    }
  }

  @override
  void dispose() {
    for (final t in _texts.values) {
      t.dispose();
    }
    super.dispose();
  }

  String _cityOf(Airport a) => _airports.cityOf(a, context.tripPlaces)?.name ?? known(a.city) ?? a.name;

  /// What the app knows of a place of this trip.
  TripStop _spot(String name) {
    final stop = widget.stops.where((s) => s.name.toLowerCase() == name.toLowerCase()).firstOrNull;
    if (stop?.point != null) return stop!;
    final city = context.tripPlaces.city(name, stop?.iso);
    return city == null ? stop ?? TripStop(name: name) : PlanStop.city(city, city.countryIsoA2.toUpperCase()).asStop;
  }

  void _set(Map<String, dynamic> values) => setState(() {
    _item = TripItem(_kind, {..._item.data, ...values});
    for (final MapEntry(:key, :value) in values.entries) {
      _write(key, known(value) ?? '');
      if (key == 'duration') {
        final minutes = readLength(known(value));
        _write('hours', minutes == null || minutes < 60 ? '' : '${minutes ~/ 60}');
        _write('minutes', minutes == null || minutes % 60 == 0 ? '' : '${minutes % 60}');
      }
      if (_ends.contains(key) && value is String) {
        final airport = _flight ? _airports.written(value) : null;
        _place[key] = airport == null ? value : _cityOf(airport);
        if (airport != null) _port[key] = (_place[key]!, airport.iataCode);
      }
    }
  });

  void _write(String field, String text) {
    if (_texts[field] case final c? when c.text.trim() != text) c.text = text;
  }

  void _become(TripItemKind kind) {
    if (kind == _kind) return;
    final data = newTripItem(kind).data;
    for (final k in _times) {
      data[k] = _item[k];
    }
    data[kind.dateKey] = _item[_kind.dateKey];
    for (final end in _ends) {
      final place = _place[end];
      if (place == null) continue;
      data[end] = kind != TripItemKind.flight
          ? place
          : _port[end]?.$1 == place
          ? _port[end]!.$2
          : _airports.sure(_spot(place), home: widget.home)?.iataCode;
    }
    // Back to what it was: nothing about it is lost.
    if (kind == widget.item.kind) {
      for (final f in kind.fields) {
        if (!_ends.contains(f.key)) data[f.key] ??= widget.item.data[f.key];
      }
      if (widget.item.data.containsKey('sequence')) data['sequence'] = widget.item.data['sequence'];
    }
    for (final f in _kind.fields) {
      if (!_times.contains(f.key)) _texts.remove(f.key)?.dispose();
    }
    _read = null;
    setState(() => _item = TripItem(kind, data));
  }

  void _numbered(String text) => setState(() {
    _item.data['flightNumber'] = text.trim();
    final now = _item['airlineName'];
    if (now != null && now != _read) return;
    _read = airlineOfFlight(_airports.airlines, text)?.name;
    _item.data['airlineName'] = _read;
  });

  void _keep() {
    var item = _item;
    if (_flight && item['flightNumber'] != known(widget.item.data['flightNumber'])) {
      item = TripItem(_kind, {
        ...item.data,
        'flightNumber': _airports.tidyNumber(item['flightNumber'], item['airlineName'], item.date),
      });
    }
    Navigator.of(context).pop(item);
  }

  /// What the log knows of [log]; the day, when there is one, stays unless it
  /// is this very flight.
  void _fillFrom(FlightLog log, {bool whole = false}) {
    _set({
      for (final MapEntry(:key, :value) in flightItem(log).data.entries)
        if (key != 'sequence' && value != null && (whole || key != 'flightDate' || _item[key] == null)) key: value,
    });
    _read = _item['airlineName'];
    _more = _more || _times.any((k) => _item[k] != null);
  }

  /// Any flight of the log, whenever it was.
  Future<void> _fromLog() async {
    final log = await showTripSearch<FlightLog>(
      context,
      hint: tr('City, airport or flight number'),
      find: (q) => tripFew([
        for (final l in _airports.find(q))
          TripChoice(
            l,
            '${l.departureIata} → ${l.arrivalIata}',
            subtitle: [
              if (DateTime.tryParse(l.date) case final day?) tripDates(day, null),
              ?known(l.flightNumber),
              ?known(l.airlineName),
            ].join(' · '),
            leading: const TripPicture(icon: Icons.flight_rounded, urls: [], size: 46),
          ),
      ]),
    );
    if (log != null && mounted) _fillFrom(log, whole: true);
  }

  /// The app's own form for a flight. What is saved there comes back here.
  Future<void> _newInLog() async {
    final airlines = context.read<AirlineProvider>();
    final before = {for (final l in airlines.allFlightLogs) l.id};
    String? code(String end) => _airports.written(_item[end])?.iataCode;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AddFlightLogScreen(
        initialFrom: code('origin'),
        initialTo: code('destination'),
        initialDate: _item.date,
        initialFlightNumber: _item['flightNumber'],
        initialAirlineName: _item['airlineName'],
      ),
    ));
    if (!mounted) return;
    _airports = TripAirports.of(context);
    final added = _airports.logs.where((l) => !before.contains(l.id)).firstOrNull;
    if (added != null) _fillFrom(added, whole: true);
  }

  Widget _logButtons() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (icon, label, open) in [
        if (_airports.logs.isNotEmpty) (Icons.history_rounded, 'Choose from my flights', _fromLog),
        (Icons.add_rounded, 'Add Flight', _newInLog),
      ])
        ActionChip(
          onPressed: open,
          backgroundColor: Colors.white,
          side: const BorderSide(color: tripLine, width: 1.5),
          shape: const StadiumBorder(),
          avatar: Icon(icon, size: 18, color: tripAccent),
          label: Text(tr(label), style: TripText.button.copyWith(fontSize: 14, color: tripInk)),
        ),
    ],
  );

  /// An airport that is not one of those of the city. The ride still leaves
  /// from there, unless the airport is far away.
  Future<void> _otherAirport(TripField f) async {
    final code = await pickTripAirport(context, _airports);
    if (code == null || !mounted) return;
    final place = _place[f.key];
    _set({f.key: code});
    final airport = _airports[code], point = place == null ? null : _spot(place).point;
    if (place == null || (airport != null && (point == null || TripAirports._km(point, airport.latitude, airport.longitude) > 300))) return;
    setState(() {
      _place[f.key] = place;
      _port[f.key] = (place, code);
    });
  }

  Future<void> _import(FlightLog log) async {
    if (!_taken.add(log.id)) return;
    setState(() {});
    final done = await widget.onImport!(log);
    if (!done && mounted) setState(() => _taken.remove(log.id));
  }

  Future<void> _pick(TripField f) async {
    final now = _item[f.key];
    switch (f.type) {
      case TripFieldType.place:
        final place = await pickTripPlace(context, stops: widget.stops);
        if (!mounted) return;
        if (place != null) _set({f.key: place});
      case TripFieldType.airport:
        final code = await pickTripAirport(context, _airports, initial: now == null ? placeName(_place[f.key] ?? '') : '');
        if (code == null || !mounted) return;
        _set({f.key: code, if (_kind == TripItemKind.airport) 'name': _airports[code]?.name ?? code});
      case TripFieldType.airline:
        final airlines = context.read<AirlineProvider>().airlines;
        final name = await showTripSearch<String>(
          context,
          hint: tr('Search airlines'),
          custom: (t) => t,
          find: (q) => tripFew([
            for (final a in airlines)
              if (q.isNotEmpty && (a.code.toLowerCase() == q.toLowerCase() || plainName(a.name).contains(plainName(q))))
                TripChoice(a.name, a.name, subtitle: a.code),
          ]),
        );
        if (name != null) _set({f.key: name});
      case TripFieldType.sight:
        final name = await _sight();
        if (name != null) _set({f.key: name});
      case TripFieldType.date:
        final near = widget.stops.map((s) => s.arrival).nonNulls.firstOrNull;
        final first = f.key == 'departureDate' ? DateTime.tryParse(_item['arrivalDate'] ?? '') : null;
        var day = DateTime.tryParse(now ?? '') ?? first ?? near ?? DateTime.now();
        final from = first ?? DateTime(math.min(1920, day.year));
        final last = DateTime(math.max(DateTime.now().year + 10, math.max(from.year + 5, day.year + 5)), 12, 31);
        if (day.isBefore(from)) day = from;
        if (day.isAfter(last)) day = last;
        final picked = await showAppDatePicker(context: context, initialDate: day, firstDate: from, lastDate: last);
        if (picked == null) return;
        final left = f.key == 'arrivalDate' ? DateTime.tryParse(_item['departureDate'] ?? '') : null;
        _set({
          f.key: picked.toIso8601String().substring(0, 10),
          // Leaving before arriving cannot be.
          if (left != null && left.isBefore(picked)) 'departureDate': picked.toIso8601String().substring(0, 10),
        });
      case TripFieldType.time:
        final parts = now?.split(':');
        final hour = int.tryParse(parts?.first ?? ''), minute = int.tryParse(parts?.elementAtOrNull(1) ?? '');
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: (hour ?? 12).clamp(0, 23), minute: (minute ?? 0).clamp(0, 59)),
        );
        if (picked != null) {
          _set({f.key: '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}'});
        }
      case TripFieldType.text || TripFieldType.length || TripFieldType.toggle:
        break;
    }
  }

  Future<String?> _sight() {
    final rows = <(Landmark, String, String)>[];
    int rank(Landmark l) => l.global_rank == 0 ? 1 << 30 : l.global_rank;
    return showTripSearch<String>(
      context,
      hint: tr('Search landmarks'),
      custom: (t) => t,
      initial: _item['name'] ?? '',
      find: (q) {
        if (q.isEmpty) return const [];
        if (rows.isEmpty) {
          for (final l in context.read<LandmarksProvider>().allLandmarks) {
            rows.add((l, plainName(l.name), plainName(tr(l.name))));
          }
        }
        final p = plainName(q);
        final found = [for (final r in rows) if (r.$2.contains(p) || r.$3.contains(p)) r.$1]
          ..sort((a, b) => rank(a).compareTo(rank(b)));
        return tripFew([
          for (final l in found)
            TripChoice(
              l.name,
              l.name,
              subtitle: placeName(l.city),
              leading: TripPicture(icon: TripItemKind.sight.icon, urls: landmarkImageUrlCandidates(l), size: 46),
            ),
        ]);
      },
    );
  }

  Future<void> _changeCity() async {
    final city = await pickTripCity(context);
    if (city == null || !mounted) return;
    final country = context.tripPlaces.country(city.countryIsoA2);
    _set({'name': city.name, 'countryName': '${country?.name ?? city.country}(${city.countryIsoA2.toUpperCase()})'});
  }

  @override
  Widget build(BuildContext context) {
    final fields = [..._kind.fields];
    final ends = fields.where((f) => f.key == 'origin' || f.key == 'destination').toList();
    fields.removeWhere(ends.contains);
    final hours = [if (_ride) for (final f in fields) if (_times.contains(f.key)) f];
    fields.removeWhere(hours.contains);
    // The day first, and what an airline and its number tell after it.
    if (_ride && !_flight) fields.sort((a, b) => (a.key == 'date' ? 0 : 1) - (b.key == 'date' ? 0 : 1));
    if (_flight) fields.sort((a, b) => _flightOrder.indexOf(a.key).compareTo(_flightOrder.indexOf(b.key)));
    final past = _flight ? _airports.past(_item) : const <FlightLog>[];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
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
                  Icon(_kind.icon, color: tripAccent, size: 24),
                  const SizedBox(width: 10),
                  Expanded(child: Text(tr(widget.rides && widget.isNew ? 'Add a ride' : _kind.single), style: TripText.section)),
                  if (!widget.isNew)
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(TripItem(_kind, const {})),
                      tooltip: tr('Delete'),
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (widget.rides) ...[_kinds(), const SizedBox(height: 14)],
              if (_flight && widget.imports.isNotEmpty) ...[_imports(), const SizedBox(height: 12)],
              if (_flight) ...[_logButtons(), const SizedBox(height: 14)],
              if (_kind == TripItemKind.city) _cityTile(),
              if (ends.length == 2) ...[
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _end(ends.first)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(Icons.arrow_forward_rounded, color: tripMuted, size: 20, semanticLabel: tr('To')),
                      ),
                      Expanded(child: _end(ends.last)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _card([for (final f in fields) _row(f)]),
              for (final log in past)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TripFlightTile(
                    log: log,
                    title: tr('Fill in from your flight'),
                    icon: Icons.north_west_rounded,
                    onTap: () => _fillFrom(log),
                  ),
                ),
              if (hours.isNotEmpty) ...[
                const SizedBox(height: 10),
                if (_more)
                  _card([for (final f in hours) _row(f)])
                else
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _more = true),
                      style: TextButton.styleFrom(foregroundColor: tripInk),
                      icon: const Icon(Icons.schedule_rounded, size: 18),
                      label: TripLabel(tr('Add times'), size: 14.5),
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: canKeep(_item) ? _keep : null,
                style: tripPrimary(height: 54),
                child: TripLabel(tr(widget.isNew ? 'Add' : 'Save'), size: 16.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _flightOrder = ['flightDate', 'flightNumber', 'airlineName'];

  Widget _card(List<Widget> rows) => DecoratedBox(
    decoration: BoxDecoration(color: tripPaper, borderRadius: BorderRadius.circular(20)),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) const Divider(height: 1, color: tripLine, indent: 16, endIndent: 16),
            r,
          ],
        ],
      ),
    ),
  );

  Widget _kinds() => Row(
    children: [
      for (final k in tripRideKinds)
        Expanded(
          child: Semantics(
            selected: k == _kind,
            button: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Material(
                color: k == _kind ? tripInk : tripPaper,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _become(k),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                    child: Column(
                      children: [
                        Icon(k.icon, size: 22, color: k == _kind ? Colors.white : tripInk),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tr(k.single),
                            maxLines: 1,
                            style: TripText.label.copyWith(color: k == _kind ? Colors.white : tripInk),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _imports() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(tr('Your flights on these dates'), style: TripText.meta),
      for (final log in widget.imports)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TripFlightTile(
            log: log,
            icon: _taken.contains(log.id) ? Icons.check_rounded : Icons.add_rounded,
            label: tr(_taken.contains(log.id) ? 'Added' : 'Add'),
            onTap: _taken.contains(log.id) ? null : () => _import(log),
          ),
        ),
    ],
  );

  Widget _cityTile() {
    final name = _item['name'];
    final (plain, iso, city) = context.tripPlaces.stay(_item['countryName'] ?? '', name ?? '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: _changeCity,
        borderRadius: BorderRadius.circular(18),
        child: Row(
          children: [
            TripThumb(stop: city == null ? TripStop(name: plain, iso: iso) : PlanStop.city(city, iso ?? '').asStop, size: 60),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name == null ? tr('Choose a city') : placeName(plain), style: TripText.title),
                  if (context.tripPlaces.country(iso) case final c?) Text(tr(c.name), style: TripText.meta),
                ],
              ),
            ),
            const Icon(Icons.search_rounded, color: tripMuted),
          ],
        ),
      ),
    );
  }

  Widget _end(TripField f) {
    final value = _item[f.key];
    final airport = f.type == TripFieldType.airport ? _airports.written(value) : null;
    final place = _place[f.key];
    // Airports of the place, unless the only one is already chosen.
    var options = _flight && place != null ? _airports.near(_spot(place)) : const <Airport>[];
    if (options.length == 1 && options.single == airport) options = const [];
    if (options.isNotEmpty && airport != null && !options.contains(airport)) options = [airport, ...options];
    return Material(
      color: tripPaper,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _pick(f),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tripFieldName(f), style: TripText.label),
              const SizedBox(height: 6),
              Text(
                value == null
                    ? (place == null ? tr('Choose') : placeName(place))
                    : airport == null
                    ? placeName(value)
                    : airport.iataCode,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: airport == null
                    ? TripText.title.copyWith(color: value == null && place == null ? tripAccent : tripInk)
                    : TripText.display.copyWith(fontSize: 28),
              ),
              if (airport != null)
                Text(known(airport.city) ?? airport.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TripText.label)
              else if (_flight && place != null && !RegExp(r'^[A-Z]{3}$').hasMatch(value ?? ''))
                Text(tr('Choose an airport'), style: TripText.label.copyWith(color: tripAccent)),
              if (_flight)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: AirportChips(
                    options: options,
                    chosen: airport?.iataCode,
                    // One of this place: it stays the place.
                    onChosen: (a) {
                      _set({f.key: a.iataCode});
                      if (place != null) setState(() => _place[f.key] = place);
                    },
                    onOther: () => _otherAirport(f),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(TripField f) {
    final value = _item[f.key];
    if (f.type == TripFieldType.toggle) {
      return SwitchListTile(
        value: _item.data[f.key] == true,
        onChanged: (on) => _set({f.key: on}),
        activeTrackColor: tripInk,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        title: Text(tripFieldName(f), style: TripText.meta.copyWith(fontSize: 15)),
      );
    }
    // Long names and large letters wrap, so that the value keeps its room.
    final label = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .42),
      child: Text(tripFieldName(f), style: TripText.meta.copyWith(fontSize: 15)),
    );
    if (f.type == TripFieldType.text) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            label,
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: _texts[f.key] ??= TextEditingController(text: value),
                onChanged: f.key == 'flightNumber' ? _numbered : (t) => _item.data[f.key] = t.trim(),
                textAlign: TextAlign.end,
                textCapitalization: f.key == 'flightNumber' ? TextCapitalization.characters : TextCapitalization.words,
                autocorrect: f.key != 'flightNumber',
                style: TripText.title.copyWith(fontSize: 16),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  hintText: tr('Add'),
                  hintStyle: TripText.meta.copyWith(fontSize: 15, color: tripAccent),
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (f.type == TripFieldType.length) {
      final minutes = readLength(value);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(child: label),
            _number('hours', minutes == null ? null : minutes ~/ 60, f.key, tr('h')),
            const SizedBox(width: 8),
            _number('minutes', minutes == null ? null : minutes % 60, f.key, tr('min')),
          ],
        ),
      );
    }
    final day = f.type == TripFieldType.date ? DateTime.tryParse(value ?? '') : null;
    return InkWell(
      onTap: () => _pick(f),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: 16, end: value == null || !_clears(f) ? 16 : 4),
          child: Row(
            children: [
              label,
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  value == null
                      ? tr('Add')
                      : f.type == TripFieldType.airport
                      ? [value, ?known(_item['name'] == value ? null : _item['name'])].join(' · ')
                      : day != null
                      ? tripDates(day, null)
                      : f.type == TripFieldType.place || f.type == TripFieldType.sight
                      ? value
                      : tr(value),
                  textAlign: TextAlign.end,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: value == null
                      ? TripText.meta.copyWith(fontSize: 15, color: tripAccent)
                      : TripText.title.copyWith(fontSize: 16),
                ),
              ),
              if (value != null && _clears(f))
                IconButton(
                  onPressed: () => _set({f.key: null}),
                  tooltip: tr('Clear'),
                  icon: const Icon(Icons.close_rounded, size: 18, color: tripMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _clears(TripField f) => f.type == TripFieldType.date || f.type == TripFieldType.time;

  Widget _number(String id, int? value, String key, String unit) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: 40,
        child: TextField(
          controller: _texts[id] ??= TextEditingController(text: value == null || value == 0 ? '' : '$value'),
          onChanged: (_) => _item.data[key] = writeLength(
            int.tryParse(_texts['hours']?.text ?? '') ?? 0,
            int.tryParse(_texts['minutes']?.text ?? '') ?? 0,
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
          textAlign: TextAlign.end,
          style: TripText.title.copyWith(fontSize: 16),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: '0',
            hintStyle: TripText.meta.copyWith(fontSize: 16),
          ),
        ),
      ),
      const SizedBox(width: 4),
      Text(unit, style: TripText.meta),
    ],
  );
}

class _Code extends StatelessWidget {
  const _Code(this.code);

  final String code;

  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: tripPaper, borderRadius: BorderRadius.circular(12)),
    child: Text(code, textScaler: TextScaler.noScaling, style: TripText.title.copyWith(fontSize: 15)),
  );
}

/// The first choices of a long list.
List<TripChoice<T>> tripFew<T>(List<TripChoice<T>> all) => all.take(30).toList();

/// The search for an airport by its city, name or code. Any code can be typed.
Future<String?> pickTripAirport(BuildContext context, TripAirports airports, {String initial = ''}) => showTripSearch<String>(
  context,
  hint: tr('City or airport code'),
  initial: initial,
  custom: (t) => t.toUpperCase(),
  find: (q) => tripFew([
    for (final a in airports.search(q))
      TripChoice(
        a.iataCode,
        a.name,
        subtitle: [?known(a.city), tr(context.tripPlaces.country(a.country)?.name ?? a.country)].join(', '),
        leading: _Code(a.iataCode),
      ),
  ]),
);

/// Airports to choose from, by their codes.
class AirportChips extends StatelessWidget {
  const AirportChips({super.key, required this.options, required this.chosen, required this.onChosen, this.onOther});

  final List<Airport> options;
  final String? chosen;
  final ValueChanged<Airport> onChosen;

  /// Looks for one that is not among them.
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final a in options)
        Tooltip(
          message: a.name,
          child: Semantics(
            button: true,
            selected: a.iataCode == chosen,
            child: Material(
              color: a.iataCode == chosen ? tripInk : Colors.white,
              shape: StadiumBorder(side: BorderSide(color: a.iataCode == chosen ? tripInk : tripLine)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChosen(a),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    a.iataCode,
                    style: TripText.title.copyWith(fontSize: 14, color: a.iataCode == chosen ? Colors.white : tripInk),
                  ),
                ),
              ),
            ),
          ),
        ),
      if (onOther != null)
        Semantics(
          button: true,
          child: Material(
            color: Colors.white,
            shape: const StadiumBorder(side: BorderSide(color: tripLine)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOther,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text(tr('Other'), style: TripText.title.copyWith(fontSize: 14, color: tripAccent)),
              ),
            ),
          ),
        ),
    ],
  );
}

/// A flight of the traveller's own log.
class TripFlightTile extends StatelessWidget {
  const TripFlightTile({super.key, required this.log, required this.icon, required this.onTap, this.title, this.label});

  final FlightLog log;
  final IconData icon;
  final String? title, label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final day = DateTime.tryParse(log.date);
    final leaves = known(log.scheduledDepartureTime), lands = known(log.scheduledArrivalTime);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: tripLine, width: 1.5)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null) Text(title!, style: TripText.label.copyWith(color: tripAccent)),
                    Text(
                      [?known(log.flightNumber), '${log.departureIata} → ${log.arrivalIata}'].join('  '),
                      style: TripText.title.copyWith(fontSize: 16),
                    ),
                    Text(
                      [
                        if (day != null) tripDates(day, null),
                        if (leaves != null) lands == null ? leaves : '$leaves – $lands',
                        ?known(log.airlineName),
                      ].join(' · '),
                      style: TripText.label.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (label != null) ...[Text(label!, style: TripText.button.copyWith(fontSize: 14)), const SizedBox(width: 4)],
              Icon(icon, size: 20, color: onTap == null ? tripMuted : tripInk),
            ],
          ),
        ),
      ),
    );
  }
}

/// A flight number without its spaces, for comparing.
String flightCode(String? number) => (known(number) ?? '').replaceAll(RegExp(r'\s'), '').toUpperCase();

final _carrier = RegExp(r'^([A-Z]{3}|[A-Z][A-Z0-9]|[0-9][A-Z])(?=\d{1,4}[A-Z]?$)');

/// The airline a flight number such as "KE901" or "KAL901" starts with.
Airline? airlineOfFlight(Iterable<Airline> airlines, String number) {
  final code = _carrier.firstMatch(flightCode(number))?.group(1);
  if (code == null) return null;
  return code.length == 3 ? airlines.where((a) => a.code3 == code).firstOrNull : airlineWithCode(airlines, code);
}

/// A flight of the log as the trip saves it. Only what the log holds.
TripItem flightItem(FlightLog log) => TripItem(TripItemKind.flight, {
  ...newTripItem(TripItemKind.flight).data,
  'origin': known(log.departureIata),
  'destination': known(log.arrivalIata),
  'airlineName': known(log.airlineName),
  'flightNumber': known(log.flightNumber),
  'flightDate': known(log.date),
  'departureTime': known(log.scheduledDepartureTime),
  'arrivalTime': known(log.scheduledArrivalTime),
  'duration': known(log.duration),
});

/// The airports and the traveller's own flights, for filling in a flight
/// without asking any service.
class TripAirports {
  TripAirports(Iterable<Airport> airports, this.airlines, Iterable<FlightLog> logs, [this.cities = const []])
    : _all = {for (final a in airports) if (a.iataCode.length == 3) a.iataCode.toUpperCase(): a},
      logs = [
        for (final l in logs)
          if (!l.isCanceled && known(l.departureIata) != null && known(l.arrivalIata) != null) l,
      ] {
    for (final l in this.logs) {
      for (final code in [l.departureIata!.toUpperCase(), l.arrivalIata!.toUpperCase()]) {
        used[code] = (used[code] ?? 0) + 1;
      }
    }
  }

  factory TripAirports.of(BuildContext context) {
    final airlines = context.read<AirlineProvider>();
    return TripAirports(
      context.read<AirportProvider>().allAirports,
      airlines.airlines,
      airlines.allFlightLogs,
      context.read<CityProvider>().allCities,
    );
  }

  final Map<String, Airport> _all;
  final List<Airline> airlines;
  final List<City> cities;

  /// Flights that were flown, the latest first.
  final List<FlightLog> logs;

  /// How often the traveller left from or came to an airport.
  final used = <String, int>{};

  /// The main airports of a country, and those of a city, the biggest first.
  static Map<String, int> _hubs = {};
  static Map<String, List<String>> _named = {};

  static Future<void> load() async {
    if (_hubs.isNotEmpty) return;
    try {
      final hubs = jsonDecode(await rootBundle.loadString('assets/hub_airport.json')) as Map;
      final named = jsonDecode(await rootBundle.loadString('assets/top_city_hub_airport.json')) as List;
      _named = {for (final c in named) plainName(c['name'] as String): List<String>.from(c['iata'] as List)};
      _hubs = {for (final codes in hubs.values) for (final (i, c) in (codes as List).indexed) c as String: i};
    } catch (e) {
      debugPrint('Main airports not loaded: $e');
    }
  }

  /// City, its translation and the airport's name, ready to compare.
  late final _words = {
    for (final MapEntry(key: code, value: a) in _all.entries)
      code: (plainName(a.city ?? ''), plainName(tr(a.city ?? '')), plainName(a.name)),
  };

  Airport? operator [](String? code) => _all[code?.trim().toUpperCase()];

  /// The airport [text] is the code of. "Hue" is a city, HUE an airport.
  Airport? written(String? text) => RegExp(r'^[A-Z]{3}$').hasMatch(text?.trim() ?? '') ? this[text] : null;

  static double _km(LatLng p, double lat, double lon) =>
      const Distance(calculator: Haversine()).as(LengthUnit.Kilometer, p, LatLng(lat, lon));

  final _near = <String, List<Airport>>{};

  /// The airports people use for a city: those the traveller has used first,
  /// then the biggest.
  List<Airport> near(TripStop place) => _near.putIfAbsent('${place.name}|${place.iso}|${place.point}', () {
    final point = place.point;
    final named = _namedOf(place);
    final found = <(int, double, Airport)>[];
    for (final MapEntry(key: code, value: a) in _all.entries) {
      final double km;
      if (point == null) {
        if (!{plainName(place.name), plainName(placeName(place.name))}.contains(_words[code]!.$1)) continue;
        if (place.iso != null && a.country.toUpperCase() != place.iso) continue;
        km = 0;
      } else {
        if ((a.latitude - point.latitude).abs() > 1.2) continue;
        km = _km(point, a.latitude, a.longitude);
        if (km > 120 && !named.contains(code)) continue;
      }
      final rank = named.contains(code)
          ? named.indexOf(code)
          : _hubs.containsKey(code)
          ? 100 + _hubs[code]!
          : a.name.contains('International')
          ? 200
          : 300;
      if (rank == 300 && _small.hasMatch(a.name) && !used.containsKey(code)) continue;
      found.add((rank, km, a));
    }
    // Next to a main airport the small fields around it are of no use.
    if (found.any((f) => f.$1 < 200)) found.removeWhere((f) => f.$1 >= 200 && !used.containsKey(f.$3.iataCode));
    int times(Airport a) => used[a.iataCode] ?? 0;
    found.sort((a, b) {
      var by = times(b.$3).compareTo(times(a.$3));
      if (by == 0) by = a.$1.compareTo(b.$1);
      return by != 0 ? by : a.$2.compareTo(b.$2);
    });
    return [for (final f in found.take(5)) f.$3];
  });

  static final _small = RegExp(r'Air Base|Airbase|RAF |Heliport|Seaplane|Aerodrome|Airfield|Airstrip|Army|Naval|AFB', caseSensitive: false);

  /// The list goes by name alone: Paris in Texas is not meant.
  List<String> _namedOf(TripStop place) {
    final codes = _named[plainName(place.name)] ?? const <String>[];
    final first = this[codes.firstOrNull];
    if (first == null) return const [];
    final there = place.point == null
        ? place.iso == null || place.iso == first.country.toUpperCase()
        : _km(place.point!, first.latitude, first.longitude) < 150;
    return there ? codes : const [];
  }

  /// The airport when there is no doubt: the one of [home], the only one, or
  /// the one the traveller uses.
  Airport? sure(TripStop place, {TripHome? home}) {
    for (final h in [?home, ?home?.back]) {
      if (place.name.toLowerCase() != h.city.toLowerCase()) continue;
      if (this[h.airport] case final a?) return a;
    }
    final all = near(place);
    if (all.isEmpty) return null;
    if (all.length == 1 || used.containsKey(all.first.iataCode)) return all.first;
    final named = _namedOf(place);
    return named.length == 1 ? this[named.single] : null;
  }

  /// The app's city an airport belongs to.
  City? cityOf(Airport airport, PlaceIndex places) {
    if (places.city(airport.city ?? '', airport.country.toUpperCase()) case final city? when city is! TripPlace) return city;
    final at = LatLng(airport.latitude, airport.longitude);
    City? best;
    var least = 60.0;
    for (final c in cities) {
      if ((c.latitude - at.latitude).abs() > .6 || c.countryIsoA2.toUpperCase() != airport.country.toUpperCase()) continue;
      final km = _km(at, c.latitude, c.longitude);
      if (km < least) (best, least) = (c, km);
    }
    return best;
  }

  /// The flights of the log by number, airport, city or airline, the latest first.
  List<FlightLog> find(String query) {
    final p = plainName(query), number = flightCode(query);
    return [
      for (final l in logs)
        if (p.isEmpty ||
            (number.isNotEmpty && flightCode(l.flightNumber).contains(number)) ||
            plainName(l.airlineName ?? '').contains(p) ||
            [l.departureIata!.toUpperCase(), l.arrivalIata!.toUpperCase()].any((c) =>
                c == number || _words[c] != null && (_words[c]!.$1.startsWith(p) || _words[c]!.$2.startsWith(p) || _words[c]!.$3.contains(p))))
          l,
    ];
  }

  List<Airport> search(String query) {
    if (query.isEmpty) {
      final own = used.keys.toList()..sort((a, b) => used[b]!.compareTo(used[a]!));
      return [for (final code in own.take(12)) ?this[code]];
    }
    final p = plainName(query), code = query.toUpperCase();
    final named = _named[p] ?? const [];
    final found = <(int, Airport)>[
      for (final MapEntry(key: c, value: a) in _all.entries)
        if (c == code)
          (0, a)
        else if (named.contains(c))
          (1, a)
        else if (p.isNotEmpty && (_words[c]!.$1.startsWith(p) || _words[c]!.$2.startsWith(p)))
          (2, a)
        else if (p.isNotEmpty && _words[c]!.$3.contains(p))
          (3, a),
    ];
    int size(Airport a) => _hubs[a.iataCode] ?? (a.name.contains('International') ? 20 : 30);
    found.sort((a, b) {
      final by = a.$1.compareTo(b.$1);
      return by != 0 ? by : size(a.$2).compareTo(size(b.$2));
    });
    return [for (final f in found) f.$2];
  }

  static bool _sameRoute(FlightLog l, TripItem i) =>
      l.departureIata!.toUpperCase() == i['origin']?.toUpperCase() && l.arrivalIata!.toUpperCase() == i['destination']?.toUpperCase();

  /// Flights like [item] from the traveller's log: with its number, or without
  /// one on its route. What it already says in full is left out.
  List<FlightLog> past(TripItem item) {
    final number = flightCode(item['flightNumber']), date = item['flightDate'];
    final whole = item['origin'] != null && item['destination'] != null;
    final numbered = _carrier.hasMatch(number);
    if (!numbered && (number.isNotEmpty || !whole)) return const [];
    final found = [
      for (final l in logs)
        if ((!numbered || flightCode(l.flightNumber) == number) && (!whole || _sameRoute(l, item)))
          if (flightItem(l).data.entries.any((e) => e.key != 'sequence' && e.key != 'flightDate' && known(e.value) != null && item[e.key] == null)) l,
    ];
    // The very flight comes first, then the latest.
    final sorted = [...found.where((l) => l.date == date), ...found.where((l) => l.date != date)];
    final seen = <String>{};
    return [
      for (final l in sorted)
        if (seen.add('${flightCode(l.flightNumber)} ${l.departureIata} ${l.arrivalIata}')) l,
    ].take(3).toList();
  }

  /// Flights of the log on the days of the trip that it does not have yet. One
  /// day more on both sides: people fly out the evening before.
  List<FlightLog> onTrip(AiSummary summary, DateTime? start, DateTime? end, {String? from, String? to, DateTime? date}) {
    final first = start ?? date, last = end ?? start ?? date;
    if (first == null || last == null) return const [];
    final there = tripItems(summary, TripItemKind.flight);
    bool taken(FlightLog l) => there.any((i) {
      final day = i.date;
      if (day != null && daysBetween(day, DateTime.parse(l.date)) != 0) return false;
      final a = flightCode(i['flightNumber']), b = flightCode(l.flightNumber);
      return a.isNotEmpty && a == b || _sameRoute(l, i);
    });
    final seen = <String>{};
    final found = [
      for (final l in logs)
        if (DateTime.tryParse(l.date) case final day?)
          if (daysBetween(first, day) >= -1 && daysBetween(day, last) >= -1)
            if (!taken(l) && seen.add('${l.date} ${l.departureIata} ${l.arrivalIata}')) l,
    ];
    // Those of the place it was asked for come first.
    int fit(FlightLog l) =>
        (date != null && daysBetween(DateTime.parse(l.date), date) == 0 ? 0 : 2) +
        (l.departureIata == from || l.arrivalIata == to ? 0 : 1);
    int clock(FlightLog l) => int.tryParse((known(l.scheduledDepartureTime) ?? '').replaceAll(':', '')) ?? 0;
    return found..sort((a, b) {
      var by = fit(a).compareTo(fit(b));
      if (by == 0) by = a.date.compareTo(b.date);
      return by != 0 ? by : clock(a).compareTo(clock(b));
    });
  }

  /// "ke 901" is KE901, and 901 with Korean Air too. The same flight in the
  /// log keeps the spelling it has there, so the app knows it again.
  String? tidyNumber(String? number, String? airline, DateTime? date) {
    var code = flightCode(number);
    if (code.isEmpty) return null;
    if (RegExp(r'^\d{1,4}$').hasMatch(code)) {
      final by = airlines.where((a) => a.name == airline && a.code.length == 2).firstOrNull;
      if (by != null) code = '${by.code}$code';
    }
    if (!_carrier.hasMatch(code)) return known(number);
    final own = logs.where((l) =>
        flightCode(l.flightNumber) == code && date != null && DateTime.tryParse(l.date) == date).firstOrNull;
    return own?.flightNumber ?? code;
  }
}
