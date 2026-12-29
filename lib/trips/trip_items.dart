import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/trip_facts.dart';

enum TripFieldType { text, place, airport, airline, sight, date, time, length, toggle }

/// One line of the editor: the key it has in the saved trip, and its label.
class TripField {
  const TripField(this.key, this.label, this.type);

  final String key, label;
  final TripFieldType type;
}

const _from = TripField('origin', 'From', TripFieldType.place), _to = TripField('destination', 'To', TripFieldType.place);
const _ride = [
  _from,
  _to,
  TripField('date', 'Date', TripFieldType.date),
  TripField('departureTime', 'Departure', TripFieldType.time),
  TripField('arrivalTime', 'Arrival', TripFieldType.time),
  TripField('duration', 'Duration', TripFieldType.length),
];

/// What a trip holds besides notes and photos.
/// The name of [field]; a ride goes from one place to another.
String tripFieldName(TripField field) =>
    field.label == 'From' || field.label == 'To' ? trAs(field.label, 'place') : tr(field.label);

enum TripItemKind {
  city('cities', 'Cities', 'City', Icons.location_city_rounded, [
    TripField('arrivalDate', 'Arrival', TripFieldType.date),
    TripField('arrivalTime', 'Arrival time', TripFieldType.time),
    TripField('departureDate', 'Departure', TripFieldType.date),
    TripField('departureTime', 'Departure time', TripFieldType.time),
  ]),
  flight('flights', 'Flights', 'Flight', Icons.flight_rounded, [
    TripField('origin', 'From', TripFieldType.airport),
    TripField('destination', 'To', TripFieldType.airport),
    TripField('airlineName', 'Airline', TripFieldType.airline),
    TripField('flightNumber', 'Flight number', TripFieldType.text),
    TripField('flightDate', 'Date', TripFieldType.date),
    TripField('departureTime', 'Departure', TripFieldType.time),
    TripField('arrivalTime', 'Arrival', TripFieldType.time),
    TripField('duration', 'Duration', TripFieldType.length),
  ]),
  train('trains', 'Trains', 'Train', Icons.train_rounded, [
    TripField('trainCompany', 'Company', TripFieldType.text),
    TripField('trainNumber', 'Number', TripFieldType.text),
    ..._ride,
  ]),
  bus('buses', 'Buses', 'Bus', Icons.directions_bus_rounded,
      [TripField('busCompany', 'Company', TripFieldType.text), ..._ride]),
  ferry('ferries', 'Ferries', 'Ferry', Icons.directions_boat_rounded,
      [TripField('ferryName', 'Name', TripFieldType.text), ..._ride]),
  car('cars', 'Cars', 'Car', Icons.directions_car_rounded,
      [TripField('carType', 'Type', TripFieldType.text), ..._ride]),
  airport('airports', 'Airports', 'Airport', Icons.connecting_airports_rounded, [
    TripField('iataCode', 'Airport', TripFieldType.airport),
    TripField('visitDate', 'Date', TripFieldType.date),
    TripField('isTransit', 'Transit', TripFieldType.toggle),
  ]),
  sight('landmarks', 'Landmarks', 'Landmark', Icons.account_balance_rounded, [
    TripField('name', 'Name', TripFieldType.sight),
    TripField('visitDate', 'Date', TripFieldType.date),
  ]);

  const TripItemKind(this.key, this.plural, this.single, this.icon, this.fields);

  final String key, plural, single;
  final IconData icon;
  final List<TripField> fields;

  /// The date a list of them is ordered by.
  String get dateKey => switch (this) {
    city => 'arrivalDate',
    flight => 'flightDate',
    airport || sight => 'visitDate',
    _ => 'date',
  };
}

/// Something with a value: the AI writes the word "Unknown" for what it missed.
String? known(Object? v) {
  final t = v?.toString().trim() ?? '';
  return t.isEmpty || t == 'N/A' || t == 'null' || t.toLowerCase().startsWith('unknown') ? null : t;
}

/// One flight, train, sight, … as the saved trip holds it. Whatever the editor
/// does not know stays as it is.
class TripItem {
  const TripItem(this.kind, this.data);

  final TripItemKind kind;
  final Map<String, dynamic> data;

  String? operator [](String key) => known(data[key]);
  DateTime? get date => DateTime.tryParse(this[kind.dateKey] ?? '');
}

/// The parts of [summary] of one kind, in the order they are saved.
List<TripItem> tripItems(AiSummary summary, TripItemKind kind) {
  final rows = (summary.toMap()[kind.key] as List).cast<Map<String, dynamic>>();
  return switch (kind) {
    TripItemKind.flight => [
      for (final a in rows)
        for (final f in a['flights'] as List) TripItem(kind, {...f as Map<String, dynamic>, 'airlineName': a['airlineName']}),
    ],
    TripItemKind.city => [
      for (final g in rows)
        for (final c in g['cities'] as List) TripItem(kind, {...c as Map<String, dynamic>, 'countryName': g['countryName']}),
    ],
    _ => [for (final r in rows) TripItem(kind, r)],
  };
}

/// [summary] with [items] in place of all it had of that kind.
AiSummary withTripItems(AiSummary summary, TripItemKind kind, List<TripItem> items) {
  final map = summary.toMap();
  List<Map<String, dynamic>> grouped(String name, String list) {
    final groups = <Map<String, dynamic>>[];
    for (final i in items) {
      final row = {...i.data}, group = row.remove(name) ?? '';
      if (groups.isEmpty || groups.last[name] != group) groups.add({name: group, list: <Map<String, dynamic>>[]});
      (groups.last[list] as List).add(row);
    }
    return groups;
  }

  map[kind.key] = switch (kind) {
    TripItemKind.flight => grouped('airlineName', 'flights'),
    TripItemKind.city => grouped('countryName', 'cities'),
    _ => [for (final i in items) i.data],
  };
  return AiSummary.fromMap(map);
}

/// [after] with its countries brought in line with a change of cities: those no
/// city is left in go, new ones come. Countries the notes name alone stay.
AiSummary followCities(AiSummary before, AiSummary after, PlaceIndex places) {
  Set<String> isos(AiSummary s) => {
    for (final g in s.cities) for (final c in g.cities) ?places.stay(g.countryName, c.name).$2,
  };
  final had = isos(before), now = isos(after);
  final listed = {for (final c in after.countries) ?places.iso(c.name)};
  final map = after.toMap();
  map['countries'] = [
    for (final c in after.countries)
      if (places.iso(c.name) case final iso when iso == null || now.contains(iso) || !had.contains(iso)) c.toMap(),
    for (final iso in now)
      if (!listed.contains(iso))
        if (places.country(iso) case final c?)
          CountryLog(name: '${c.name}(${c.isoA3})', arrivalDate: 'Unknown', duration: 'Unknown').toMap(),
  ];
  return AiSummary.fromMap(map);
}

/// Flags picked by hand stay, but follow the cities as in [followCities]. Null
/// when there are none.
List<String>? followFlags(List<String>? flags, AiSummary before, AiSummary after, PlaceIndex places) {
  if (flags == null) return null;
  Set<String> isos(AiSummary s) => {
    for (final g in s.cities) for (final c in g.cities) ?places.stay(g.countryName, c.name).$2,
  };
  final had = isos(before), now = isos(after);
  return {
    for (final f in flags) if (now.contains(f.toUpperCase()) || !had.contains(f.toUpperCase())) f,
    ...now.difference(had),
  }.toList();
}

/// [items] with [item] at [index], or added at the end.
List<TripItem> putTripItem(List<TripItem> items, TripItem item, [int? index]) {
  final data = {...item.data};
  if (item.kind == TripItemKind.city) {
    final from = DateTime.tryParse(known(data['arrivalDate']) ?? ''), to = DateTime.tryParse(known(data['departureDate']) ?? '');
    data['arrivalDate'] ??= 'Unknown';
    data['departureDate'] ??= 'Unknown';
    data['duration'] = from == null || to == null || to.isBefore(from) ? 'Unknown' : '${daysBetween(from, to) * 24} hours';
  }
  if (index == null && data.containsKey('sequence')) {
    data['sequence'] = items.fold(0, (n, i) => (i.data['sequence'] as int? ?? 0) > n ? i.data['sequence'] as int : n) + 1;
  }
  final next = [...items];
  index == null ? next.add(TripItem(item.kind, data)) : next[index] = TripItem(item.kind, data);
  return next;
}

/// An empty one, ready for the editor.
TripItem newTripItem(TripItemKind kind) => TripItem(kind, {
  for (final f in kind.fields) f.key: f.type == TripFieldType.toggle ? false : null,
  if (kind != TripItemKind.city && kind != TripItemKind.airport && kind != TripItemKind.sight) 'sequence': 0,
});

/// Whether there is enough to keep: a ride needs both ends, the rest a name.
bool canKeep(TripItem i) => switch (i.kind) {
  TripItemKind.city => i['name'] != null,
  TripItemKind.airport => i['iataCode'] != null,
  TripItemKind.sight => i['name'] != null,
  _ => i['origin'] != null && i['destination'] != null,
};

/// Minutes in "2 hours 5 min", "2h 5m" or "90 min".
int? readLength(String? text) {
  if (text == null) return null;
  int part(String unit) => int.parse(RegExp('(\\d+)\\s*$unit', caseSensitive: false).firstMatch(text)?.group(1) ?? '0');
  final minutes = part('d(?:ays?)?\\b') * 1440 + part('h') * 60 + part('m');
  return minutes == 0 ? null : minutes;
}

String? writeLength(int hours, int minutes) => [
  if (hours > 0) '$hours hours',
  if (minutes > 0) '$minutes min',
].join(' ').nullIfEmpty;

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
