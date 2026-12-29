// lib/models/trip_log_entry.dart

import 'dart:convert';
import 'dart:developer' as developer;
import 'package:jidoapp/models/city_visit_detail_model.dart';

class AiLandmarkLog {
  final String name;
  final String? visitDate;

  /// The stop or day trip it belongs to, by city name; null when unknown.
  final String? city;

  /// The traveller's own words and photo files about this sight.
  final String note;
  final List<String> photos;

  AiLandmarkLog({required this.name, this.visitDate, this.city, this.note = '', this.photos = const []});

  factory AiLandmarkLog.fromMap(Map<String, dynamic> map) {
    return AiLandmarkLog(
      name: map['name'] ?? '',
      visitDate: map['visitDate'] as String?,
      city: map['city'] as String?,
      note: map['note'] as String? ?? '',
      photos: List<String>.from(map['photos'] as List? ?? const []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'visitDate': visitDate,
      'city': ?city,
      if (note.isNotEmpty) 'note': note,
      if (photos.isNotEmpty) 'photos': photos,
    };
  }

  // Added toJson to support jsonEncode safely
  Map<String, dynamic> toJson() => toMap();

  // Overriding toString to ensure the name is returned instead of "Instance of..."
  @override
  String toString() => name;

  AiLandmarkLog copyWith({
    String? name,
    String? Function()? visitDate,
    String? Function()? city,
    String? note,
    List<String>? photos,
  }) {
    return AiLandmarkLog(
      name: name ?? this.name,
      visitDate: visitDate == null ? this.visitDate : visitDate(),
      city: city == null ? this.city : city(),
      note: note ?? this.note,
      photos: photos ?? this.photos,
    );
  }
}

/// A day out to another city, sleeping where the traveller already was.
class DayTripLog {
  final String city;

  /// Two-letter code of the city's country.
  final String? iso;

  /// "2026-10-05".
  final String? date;

  /// The stop it started from, by city name; null follows the date.
  final String? base;
  final String note;
  final List<String> photos;

  const DayTripLog({required this.city, this.iso, this.date, this.base, this.note = '', this.photos = const []});

  DayTripLog copyWith({
    String? city,
    String? Function()? iso,
    String? Function()? date,
    String? Function()? base,
    String? note,
    List<String>? photos,
  }) => DayTripLog(
    city: city ?? this.city,
    iso: iso == null ? this.iso : iso(),
    date: date == null ? this.date : date(),
    base: base == null ? this.base : base(),
    note: note ?? this.note,
    photos: photos ?? this.photos,
  );

  factory DayTripLog.fromMap(Map<String, dynamic> map) => DayTripLog(
    city: map['city'] as String? ?? '',
    iso: map['iso'] as String?,
    date: map['date'] as String?,
    base: map['base'] as String?,
    note: map['note'] as String? ?? '',
    photos: List<String>.from(map['photos'] as List? ?? const []),
  );

  Map<String, dynamic> toMap() => {
    'city': city,
    'iso': ?iso,
    'date': date,
    'base': ?base,
    if (note.isNotEmpty) 'note': note,
    if (photos.isNotEmpty) 'photos': photos,
  };
}

/// What was written about one day of the trip.
class TripDayNote {
  /// "2026-10-05".
  final String date;
  final String note;
  final List<String> photos;

  const TripDayNote({required this.date, this.note = '', this.photos = const []});

  bool get isEmpty => note.isEmpty && photos.isEmpty;

  factory TripDayNote.fromMap(Map<String, dynamic> map) => TripDayNote(
    date: map['date'] as String? ?? '',
    note: map['note'] as String? ?? '',
    photos: List<String>.from(map['photos'] as List? ?? const []),
  );

  Map<String, dynamic> toMap() => {'date': date, 'note': note, if (photos.isNotEmpty) 'photos': photos};
}

/// Where the traveller lives. The trip starts or ends there without counting
/// it as a place visited.
class TripHome {
  final String city;

  /// Two-letter code of the country.
  final String? iso;

  /// Airport the trip leaves from and comes back to, such as "ICN".
  final String? airport;

  /// Whether the trip starts and ends at home.
  final bool start, end;

  /// Where the trip ends, when that is another place than this one.
  final TripHome? back;

  const TripHome({required this.city, this.iso, this.airport, this.start = true, this.end = true, this.back});

  /// The places the trip starts from and comes back to, when there are any.
  TripHome? get from => start ? this : null;
  TripHome? get to => end ? back ?? this : null;

  factory TripHome.fromMap(Map<String, dynamic> map) => TripHome(
    city: map['city'] as String? ?? '',
    iso: map['iso'] as String?,
    airport: map['airport'] as String?,
    start: map['start'] != false,
    end: map['end'] != false,
    back: map['back'] is Map ? TripHome.fromMap(Map<String, dynamic>.from(map['back'] as Map)) : null,
  );

  Map<String, dynamic> toMap() => {'city': city, 'iso': ?iso, 'airport': ?airport, 'start': start, 'end': end, 'back': ?back?.toMap()};
}

class AirportLog {
  final String iataCode;
  final String name;
  final String? visitDate;
  final bool isTransit;

  AirportLog({
    required this.iataCode,
    required this.name,
    this.visitDate,
    this.isTransit = false,
  });

  factory AirportLog.fromMap(Map<String, dynamic> map) {
    return AirportLog(
      iataCode: map['iataCode'] ?? '',
      name: map['name'] ?? '',
      visitDate: map['visitDate'] as String?,
      isTransit: map['isTransit'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'iataCode': iataCode,
      'name': name,
      'visitDate': visitDate,
      'isTransit': isTransit,
    };
  }

  AirportLog copyWith({
    String? iataCode,
    String? name,
    String? visitDate,
    bool? isTransit,
  }) {
    return AirportLog(
      iataCode: iataCode ?? this.iataCode,
      name: name ?? this.name,
      visitDate: visitDate ?? this.visitDate,
      isTransit: isTransit ?? this.isTransit,
    );
  }
}

class FlightDetail {
  final String flightNumber;
  final String origin;
  final String destination;
  final String? flightDate;
  final String? departureTime;
  final String? arrivalTime;
  final String? duration;
  final int sequence;

  FlightDetail({
    this.flightNumber = '',
    this.origin = '',
    this.destination = '',
    this.flightDate,
    this.departureTime,
    this.arrivalTime,
    this.duration,
    this.sequence = 0,
  });

  factory FlightDetail.fromMap(Map<String, dynamic> map) {
    return FlightDetail(
      flightNumber: map['flightNumber'] ?? '',
      origin: map['origin'] ?? '',
      destination: map['destination'] ?? '',
      flightDate: map['flightDate'],
      duration: map['duration'],
      departureTime: map['departureTime'],
      arrivalTime: map['arrivalTime'],
      sequence: map['sequence'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'flightNumber': flightNumber,
      'origin': origin,
      'destination': destination,
      'flightDate': flightDate,
      'departureTime': departureTime,
      'arrivalTime': arrivalTime,
      'duration': duration,
      'sequence': sequence,
    };
  }
}

class AirlineLog {
  final String airlineName;
  final List<FlightDetail> flights;

  AirlineLog({
    this.airlineName = '',
    this.flights = const [],
  });

  factory AirlineLog.fromMap(Map<String, dynamic> map) {
    return AirlineLog(
      airlineName: map['airlineName'] ?? '',
      flights: (map['flights'] as List<dynamic>?)
          ?.where((x) => x is Map<String, dynamic>)
          .map((x) => FlightDetail.fromMap(x as Map<String, dynamic>))
          .toList() ??
          [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'airlineName': airlineName,
      'flights': flights.map((x) => x.toMap()).toList(),
    };
  }
}

class CountryLog {
  final String name;
  final String arrivalDate;
  final String duration;

  CountryLog({
    this.name = '',
    this.arrivalDate = '',
    this.duration = '',
  });

  factory CountryLog.fromMap(Map<String, dynamic> map) {
    return CountryLog(
      name: map['name'] ?? '',
      arrivalDate: map['arrivalDate'] ?? '',
      duration: map['duration'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'arrivalDate': arrivalDate,
      'duration': duration,
    };
  }
}

class CitiesInCountry {
  final String countryName;
  final List<CityVisitDetail> cities;

  CitiesInCountry({
    this.countryName = '',
    this.cities = const [],
  });

  factory CitiesInCountry.fromMap(Map<String, dynamic> map) {
    final List<dynamic>? citiesRaw = map['cities'];
    List<CityVisitDetail> parsedCities = [];

    if (citiesRaw != null) {
      for (var item in citiesRaw) {
        if (item is Map<String, dynamic>) {
          parsedCities.add(CityVisitDetail.fromJson(item));
        } else if (item is String) {
          final cityMatch = RegExp(r'([^()]+)\s*\(([A-Z]{2})\)\(Arrival:\s*([^\s,]+),\s*Duration:\s*([^)]+)\)').firstMatch(item.trim());
          if (cityMatch != null) {
            String departureDate = 'Unknown';
            final arrivalDateStr = cityMatch.group(3)!.trim();
            final durationStr = cityMatch.group(4)!.trim();
            try {
              final arrival = DateTime.parse(arrivalDateStr);
              final durationMatch = RegExp(r'(\d+)').firstMatch(durationStr);
              if (durationMatch != null) {
                final days = int.parse(durationMatch.group(1)!);
                final departure = DateTime.utc(arrival.year, arrival.month, arrival.day + days - 1);
                departureDate = departure.toIso8601String().split('T')[0];
              }
            } catch (e) {
              departureDate = 'Unknown';
            }
            parsedCities.add(CityVisitDetail(
              name: cityMatch.group(1)!.trim(),
              arrivalDate: arrivalDateStr,
              departureDate: departureDate,
              duration: durationStr,
            ));
          } else {
            final simpleNameMatch = RegExp(r'([^()]+)\(Arrival:\s*([^\s,]+),\s*Duration:\s*([^)]+)\)').firstMatch(item.trim());
            if (simpleNameMatch != null) {
              parsedCities.add(CityVisitDetail(
                name: simpleNameMatch.group(1)!.trim(),
                arrivalDate: simpleNameMatch.group(2)!.trim(),
                duration: simpleNameMatch.group(3)!.trim(),
              ));
            } else {
              final bareCityName = item.trim().replaceAll(RegExp(r'\([^)]*\)'), '').trim();
              if (bareCityName.isNotEmpty) {
                parsedCities.add(CityVisitDetail(name: bareCityName));
              }
            }
          }
        }
      }
    }

    return CitiesInCountry(
      countryName: map['countryName'] ?? '',
      cities: parsedCities,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'countryName': countryName,
      'cities': cities.map((x) => x.toJson()).toList(),
    };
  }
}

class TrainLog {
  final String? trainCompany;
  final String? trainNumber;
  final String? origin;
  final String? destination;
  final String? date;
  final String? departureTime;
  final String? arrivalTime;
  final String? duration;
  final int sequence;

  TrainLog({
    this.trainCompany,
    this.trainNumber,
    this.origin,
    this.destination,
    this.date,
    this.departureTime,
    this.arrivalTime,
    this.duration,
    this.sequence = 0,
  });

  factory TrainLog.fromMap(Map<String, dynamic> map) {
    return TrainLog(
      trainCompany: map['trainCompany'],
      trainNumber: map['trainNumber'],
      origin: map['origin'],
      destination: map['destination'],
      date: map['date'],
      departureTime: map['departureTime'],
      arrivalTime: map['arrivalTime'],
      duration: map['duration'],
      sequence: map['sequence'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'trainCompany': trainCompany,
      'trainNumber': trainNumber,
      'origin': origin,
      'destination': destination,
      'date': date,
      'departureTime': departureTime,
      'arrivalTime': arrivalTime,
      'duration': duration,
      'sequence': sequence,
    };
  }
}

class BusLog {
  final String? busCompany;
  final String? origin;
  final String? destination;
  final String? date;
  final String? departureTime;
  final String? arrivalTime;
  final String? duration;
  final int sequence;

  BusLog({
    this.busCompany,
    this.origin,
    this.destination,
    this.date,
    this.departureTime,
    this.arrivalTime,
    this.duration,
    this.sequence = 0,
  });

  factory BusLog.fromMap(Map<String, dynamic> map) {
    return BusLog(
      busCompany: map['busCompany'],
      origin: map['origin'],
      destination: map['destination'],
      date: map['date'],
      departureTime: map['departureTime'],
      arrivalTime: map['arrivalTime'],
      duration: map['duration'],
      sequence: map['sequence'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'busCompany': busCompany,
      'origin': origin,
      'destination': destination,
      'date': date,
      'departureTime': departureTime,
      'arrivalTime': arrivalTime,
      'duration': duration,
      'sequence': sequence,
    };
  }
}

class FerryLog {
  final String? ferryName;
  final String? origin;
  final String? destination;
  final String? date;
  final String? departureTime;
  final String? arrivalTime;
  final String? duration;
  final int sequence;

  FerryLog({
    this.ferryName,
    this.origin,
    this.destination,
    this.date,
    this.departureTime,
    this.arrivalTime,
    this.duration,
    this.sequence = 0,
  });

  factory FerryLog.fromMap(Map<String, dynamic> map) {
    return FerryLog(
      ferryName: map['ferryName'],
      origin: map['origin'],
      destination: map['destination'],
      date: map['date'],
      departureTime: map['departureTime'],
      arrivalTime: map['arrivalTime'],
      duration: map['duration'],
      sequence: map['sequence'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ferryName': ferryName,
      'origin': origin,
      'destination': destination,
      'date': date,
      'departureTime': departureTime,
      'arrivalTime': arrivalTime,
      'duration': duration,
      'sequence': sequence,
    };
  }
}

class CarLog {
  final String? carType;
  final String? origin;
  final String? destination;
  final String? date;
  final String? departureTime;
  final String? arrivalTime;
  final String? duration;
  final int sequence;

  CarLog({
    this.carType,
    this.origin,
    this.destination,
    this.date,
    this.departureTime,
    this.arrivalTime,
    this.duration,
    this.sequence = 0,
  });

  factory CarLog.fromMap(Map<String, dynamic> map) {
    return CarLog(
      carType: map['carType'],
      origin: map['origin'],
      destination: map['destination'],
      date: map['date'],
      departureTime: map['departureTime'],
      arrivalTime: map['arrivalTime'],
      duration: map['duration'],
      sequence: map['sequence'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'carType': carType,
      'origin': origin,
      'destination': destination,
      'date': date,
      'departureTime': departureTime,
      'arrivalTime': arrivalTime,
      'duration': duration,
      'sequence': sequence,
    };
  }
}

class AiSummary {
  final List<CountryLog> countries;
  final List<CitiesInCountry> cities;
  final List<AirportLog> airports;
  final List<AirlineLog> flights;
  final List<TrainLog> trains;
  final List<BusLog> buses;
  final List<FerryLog> ferries;
  final List<CarLog> cars;
  final List<AiLandmarkLog> landmarks;
  final List<DayTripLog> dayTrips;
  final List<TripDayNote> dayNotes;
  final List<String> transitAirports;
  final String? startLocation;
  final String? endLocation;
  final List<Map<String, dynamic>> mapMarkers;
  final List<Map<String, dynamic>> mapRoutes;

  AiSummary({
    this.countries = const [],
    this.cities = const [],
    this.airports = const [],
    this.flights = const [],
    this.trains = const [],
    this.buses = const [],
    this.ferries = const [],
    this.cars = const [],
    this.landmarks = const [],
    this.dayTrips = const [],
    this.dayNotes = const [],
    this.transitAirports = const [],
    this.startLocation,
    this.endLocation,
    this.mapMarkers = const [],
    this.mapRoutes = const [],
  });

  factory AiSummary.fromMap(Map<String, dynamic> map) {
    List<T> parseList<T>(String key, T Function(Map<String, dynamic>) fromMap) {
      final list = map[key];
      if (list is List) {
        return list.map((item) {
          if (item is Map<String, dynamic>) {
            return fromMap(item);
          } else if (item is Map) {
            return fromMap(Map<String, dynamic>.from(item));
          } else {
            developer.log('[ERROR] Invalid item type in $key: ${item.runtimeType}, Value: $item');
            throw FormatException('Invalid item type in $key. Expected Map but got ${item.runtimeType}');
          }
        }).toList();
      }
      return [];
    }

    return AiSummary(
      countries: parseList('countries', CountryLog.fromMap),
      cities: parseList('cities', CitiesInCountry.fromMap),
      airports: parseList('airports', AirportLog.fromMap),
      flights: parseList('flights', AirlineLog.fromMap),
      trains: parseList('trains', TrainLog.fromMap),
      buses: parseList('buses', BusLog.fromMap),
      ferries: parseList('ferries', FerryLog.fromMap),
      cars: parseList('cars', CarLog.fromMap),
      landmarks: parseList('landmarks', AiLandmarkLog.fromMap),
      dayTrips: parseList('dayTrips', DayTripLog.fromMap),
      dayNotes: parseList('dayNotes', TripDayNote.fromMap),
      transitAirports: List<String>.from(map['transitAirports'] ?? []),
      startLocation: map['startLocation'] as String?,
      endLocation: map['endLocation'] as String?,
      mapMarkers: parseList('mapMarkers', (m) => Map<String, dynamic>.from(m)),
      mapRoutes: parseList('mapRoutes', (m) => Map<String, dynamic>.from(m)),
    );
  }

  /// This, read again from the text, with what the traveller had added by hand
  /// to [old]: day trips, notes of days, and notes and photos of sights.
  AiSummary keepingNotesOf(AiSummary? old) {
    if (old == null) return this;
    final noted = {
      for (final l in old.landmarks)
        if (l.note.isNotEmpty || l.photos.isNotEmpty) l.name: l,
    };
    final oldDayTrips = [...old.dayTrips];
    final mergedDayTrips = <DayTripLog>[];
    for (final d in dayTrips) {
      final cityLower = d.city.toLowerCase();
      var matchIdx = oldDayTrips.indexWhere(
        (o) => o.city.toLowerCase() == cityLower && o.date == d.date,
      );
      if (matchIdx < 0) {
        matchIdx = oldDayTrips.indexWhere(
          (o) => o.city.toLowerCase() == cityLower && (o.date == null || d.date == null),
        );
      }
      if (matchIdx >= 0) {
        final prev = oldDayTrips.removeAt(matchIdx);
        mergedDayTrips.add(DayTripLog(
          city: d.city,
          iso: prev.iso ?? d.iso,
          date: d.date ?? prev.date,
          base: prev.base ?? d.base,
          note: d.note.isNotEmpty ? d.note : prev.note,
          photos: d.photos.isNotEmpty ? d.photos : prev.photos,
        ));
      } else {
        mergedDayTrips.add(d);
      }
    }
    final seenTrips = {
      for (final d in mergedDayTrips) '${d.city.toLowerCase()}|${d.date}',
    };
    for (final prev in oldDayTrips) {
      if (seenTrips.add('${prev.city.toLowerCase()}|${prev.date}')) {
        mergedDayTrips.add(prev);
      }
    }
    final written = {for (final n in dayNotes) n.date};
    final decided = {
      for (final g in old.cities)
        for (final c in g.cities)
          if (c.transit != null) ...{c.name: c.transit, '${c.name} ${c.arrivalDate}': c.transit},
    };
    return AiSummary.fromMap({
      ...toMap(),
      'cities': [
        for (final g in cities)
          CitiesInCountry(countryName: g.countryName, cities: [
            for (final c in g.cities) c.copyWith(transit: decided['${c.name} ${c.arrivalDate}'] ?? decided[c.name]),
          ]).toMap(),
      ],
      'landmarks': [
        for (final l in landmarks)
          switch (noted.remove(l.name)) {
            final n? => l.copyWith(note: n.note, photos: n.photos).toMap(),
            null => l.toMap(),
          },
        for (final n in noted.values) n.toMap(),
      ],
      'dayTrips': [for (final d in mergedDayTrips) d.toMap()],
      'dayNotes': [
        for (final n in dayNotes) n.toMap(),
        for (final n in old.dayNotes) if (!written.contains(n.date)) n.toMap(),
      ],
      if (mapMarkers.isEmpty && old.mapMarkers.isNotEmpty) 'mapMarkers': old.mapMarkers,
      if (mapRoutes.isEmpty && old.mapRoutes.isNotEmpty) 'mapRoutes': old.mapRoutes,
    });
  }

  /// Nothing was found in the text.
  bool get isEmpty =>
      countries.isEmpty &&
      cities.every((group) => group.cities.isEmpty) &&
      airports.isEmpty &&
      flights.isEmpty &&
      trains.isEmpty &&
      buses.isEmpty &&
      ferries.isEmpty &&
      cars.isEmpty &&
      landmarks.isEmpty &&
      dayTrips.isEmpty &&
      mapMarkers.isEmpty &&
      mapRoutes.isEmpty;

  Map<String, dynamic> toMap() {
    return {
      'countries': countries.map((x) => x.toMap()).toList(),
      'cities': cities.map((x) => x.toMap()).toList(),
      'airports': airports.map((x) => x.toMap()).toList(),
      'flights': flights.map((x) => x.toMap()).toList(),
      'trains': trains.map((x) => x.toMap()).toList(),
      'buses': buses.map((x) => x.toMap()).toList(),
      'ferries': ferries.map((x) => x.toMap()).toList(),
      'cars': cars.map((x) => x.toMap()).toList(),
      'landmarks': landmarks.map((x) => x.toMap()).toList(),
      'dayTrips': dayTrips.map((x) => x.toMap()).toList(),
      'dayNotes': dayNotes.map((x) => x.toMap()).toList(),
      'transitAirports': transitAirports,
      'startLocation': startLocation,
      'endLocation': endLocation,
      if (mapMarkers.isNotEmpty) 'mapMarkers': mapMarkers,
      if (mapRoutes.isNotEmpty) 'mapRoutes': mapRoutes,
    };
  }
}

/// Where a trip log stands with the AI that reads its notes.
enum TripAnalysis { none, pending, done, empty, failed }

/// What the traveller added to one stop of a trip.
enum TripLodgingKind {
  hotel,
  hostel,
  guesthouse,
  airbnb,
  resort,
  apartment,
  camping,
  friends,
  other;

  bool get hasStars => this == hotel || this == resort;
}

/// A place the traveller slept in, as they wrote it.
class TripLodging {
  final TripLodgingKind kind;
  final String name;

  /// One to five, when the traveller says so.
  final int? stars;

  const TripLodging({required this.kind, this.name = '', this.stars});

  factory TripLodging.fromMap(Map<String, dynamic> map) => TripLodging(
    kind: TripLodgingKind.values.asNameMap()[map['kind']] ?? TripLodgingKind.other,
    name: map['name'] as String? ?? '',
    stars: (map['stars'] as num?)?.toInt(),
  );

  Map<String, dynamic> toMap() => {'kind': kind.name, 'name': name, 'stars': ?stars};

  @override
  bool operator ==(Object other) =>
      other is TripLodging && other.kind == kind && other.name == name && other.stars == stars;

  @override
  int get hashCode => Object.hash(kind, name, stars);
}

class TripStopNote {
  final String note;
  final List<String> photos;

  /// Stands for the city everywhere, in place of its painting.
  final String? cover;

  /// Where the traveller slept.
  final List<TripLodging> lodgings;

  const TripStopNote({this.note = '', this.photos = const [], this.cover, this.lodgings = const []});

  bool get isEmpty => note.isEmpty && photos.isEmpty && cover == null && lodgings.isEmpty;

  TripStopNote withLodgings(List<TripLodging> all) =>
      TripStopNote(note: note, photos: photos, cover: cover, lodgings: all);

  factory TripStopNote.fromMap(Map<String, dynamic> map) => TripStopNote(
    note: map['note'] as String? ?? '',
    photos: List<String>.from(map['photos'] as List? ?? const []),
    cover: map['cover'] as String?,
    lodgings: [
      for (final l in map['lodgings'] as List? ?? const [])
        if (l is Map) TripLodging.fromMap(Map<String, dynamic>.from(l)),
    ],
  );

  Map<String, dynamic> toMap() => {
    'note': note,
    'photos': photos,
    'cover': ?cover,
    if (lodgings.isNotEmpty) 'lodgings': [for (final l in lodgings) l.toMap()],
  };
}

class TripLogEntry {
  final String id;
  final String title;
  final String content;
  final DateTime date;
  final AiSummary? summary;
  final String? generatedItinerary;

  /// Dates the traveller picked. They win over the ones the AI read.
  final DateTime? startDate, endDate;

  /// What the AI last read, before anything was changed or added by hand.
  final AiSummary? found;

  /// Two-letter codes picked with "Change Flags"; null follows the summary.
  final List<String>? flags;

  /// Photo files on this phone; they are not uploaded.
  final List<String> photos;

  /// Notes and photos per stop, by city name.
  final Map<String, TripStopNote> stops;

  /// Null when the traveller did not say where home is on this trip.
  final TripHome? home;

  final TripAnalysis analysis;
  final DateTime? updatedAt;

  /// Built from the visits saved in the app, not read by the AI.
  final bool fromVisits;

  /// Corrected by hand, so a new analysis must not replace it unasked.
  final bool summaryEdited, itineraryEdited;

  /// Whether its cities go by the names of the city list; logs of older
  /// versions are brought to them once.
  final bool settled;

  TripLogEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.date,
    this.summary,
    this.found,
    this.generatedItinerary,
    this.startDate,
    this.endDate,
    this.flags,
    this.photos = const [],
    this.stops = const {},
    this.home,
    TripAnalysis? analysis,
    this.updatedAt,
    this.fromVisits = false,
    this.summaryEdited = false,
    this.itineraryEdited = false,
    this.settled = true,
  }) : analysis = analysis ??
            // Older versions saved a failed analysis as an empty summary.
            (summary == null || summary.isEmpty
                ? TripAnalysis.failed
                : TripAnalysis.done);

  TripLogEntry copyWith({
    String? title,
    String? content,
    AiSummary? summary,
    AiSummary? found,
    String? Function()? generatedItinerary,
    DateTime? Function()? startDate,
    DateTime? Function()? endDate,
    List<String>? Function()? flags,
    List<String>? photos,
    Map<String, TripStopNote>? stops,
    TripHome? Function()? home,
    TripAnalysis? analysis,
    DateTime? updatedAt,
    bool? summaryEdited,
    bool? itineraryEdited,
    bool? settled,
  }) => TripLogEntry(
    id: id,
    title: title ?? this.title,
    content: content ?? this.content,
    date: date,
    summary: summary ?? this.summary,
    found: found ?? this.found,
    generatedItinerary: generatedItinerary == null
        ? this.generatedItinerary
        : generatedItinerary(),
    startDate: startDate == null ? this.startDate : startDate(),
    endDate: endDate == null ? this.endDate : endDate(),
    flags: flags == null ? this.flags : flags(),
    photos: photos ?? this.photos,
    stops: stops ?? this.stops,
    home: home == null ? this.home : home(),
    analysis: analysis ?? this.analysis,
    updatedAt: updatedAt ?? this.updatedAt,
    fromVisits: fromVisits,
    summaryEdited: summaryEdited ?? this.summaryEdited,
    itineraryEdited: itineraryEdited ?? this.itineraryEdited,
    settled: settled ?? this.settled,
  );

  /// The notes without the editor's formatting.
  String get plainText {
    try {
      if (content.trimLeft().startsWith('[')) {
        return (jsonDecode(content) as List)
            .map((op) => op is Map && op['insert'] is String ? op['insert'] : '')
            .join()
            .trim();
      }
    } catch (_) {}
    return content.trim();
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'date': date.toIso8601String(),
      'summary': summary != null ? json.encode(summary!.toMap()) : null,
      'generatedItinerary': generatedItinerary,
      // One column, so app versions that don't know these fields ignore it.
      'extra': json.encode({
        'startDate': startDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'flags': flags,
        'photos': photos,
        'stops': stops.map((k, v) => MapEntry(k, v.toMap())),
        'home': home?.toMap(),
        'analysis': analysis.name,
        'updatedAt': updatedAt?.toUtc().toIso8601String(),
        'fromVisits': fromVisits,
        'summaryEdited': summaryEdited,
        'itineraryEdited': itineraryEdited,
        'settled': settled,
        if (found != null) 'found': found!.toMap(),
      }),
    };
  }

  factory TripLogEntry.fromMap(Map<String, dynamic> map) {
    AiSummary? parsedSummary;
    if (map['summary'] != null) {
      try {
        if (map['summary'] is String) {
          parsedSummary = AiSummary.fromMap(json.decode(map['summary']));
        } else if (map['summary'] is Map<String, dynamic>) {
          parsedSummary = AiSummary.fromMap(map['summary']);
        }
      } catch (e) {
        developer.log('[ERROR] Failed to parse summary for Log ID: ${map['id']}');
        parsedSummary = null;
      }
    }

    var extra = const <String, dynamic>{};
    try {
      if (map['extra'] is String) {
        extra = json.decode(map['extra']) as Map<String, dynamic>;
      }
    } catch (_) {}
    DateTime? day(String key) => DateTime.tryParse(extra[key] as String? ?? '');
    AiSummary? found;
    try {
      if (extra['found'] is Map<String, dynamic>) found = AiSummary.fromMap(extra['found']);
    } catch (_) {}

    return TripLogEntry(
      id: map['id'].toString(),
      title: map['title'] ?? '',
      content: map['content'] ?? '',
      date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
      summary: parsedSummary,
      found: found,
      generatedItinerary: map['generatedItinerary'] as String?,
      startDate: day('startDate'),
      endDate: day('endDate'),
      flags: (extra['flags'] as List?)?.cast<String>(),
      photos: List<String>.from(extra['photos'] as List? ?? const []),
      stops: {
        for (final e in ((extra['stops'] as Map?) ?? const {}).entries)
          e.key as String:
              TripStopNote.fromMap(Map<String, dynamic>.from(e.value as Map)),
      },
      home: extra['home'] is Map ? TripHome.fromMap(Map<String, dynamic>.from(extra['home'] as Map)) : null,
      analysis: TripAnalysis.values
          .where((a) => a.name == extra['analysis'])
          .firstOrNull,
      updatedAt: day('updatedAt'),
      fromVisits: extra['fromVisits'] == true,
      summaryEdited: extra['summaryEdited'] == true,
      itineraryEdited: extra['itineraryEdited'] == true,
      settled: extra['settled'] == true,
    );
  }
}
