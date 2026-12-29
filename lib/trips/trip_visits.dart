import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_timeline.dart' show tripDayKey;
import 'package:intl/intl.dart' show DateFormat;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:jidoapp/utils/trip_places.dart';

enum VisitKind {
  country('Countries', Icons.flag_rounded),
  city('Cities', Icons.location_city_rounded),
  flight('Flights', Icons.flight_rounded),
  airport('Airports', Icons.connecting_airports_rounded),
  sight('Landmarks', Icons.account_balance_rounded),
  unesco('UNESCO Sites', Icons.public_rounded);

  const VisitKind(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Something of the trip that belongs in the traveller's visits.
class VisitChoice {
  const VisitChoice(
    this.kind,
    this.title,
    this.add, {
    this.date,
    this.when,
    this.subtitle,
    this.iso,
    this.stop,
    this.place,
    this.again = false,
    this.clash,
  });

  final VisitKind kind;
  final String title;

  /// The first day, and the days as they are shown; null when not known.
  final DateTime? date;
  final String? when;
  final String? subtitle;

  /// What to draw beside it.
  final String? iso;
  final TripStop? stop;
  final Landmark? place;

  /// Been there before, on other days.
  final bool again;

  /// The days of a visit there already that this one shares a day with, or ''
  /// when neither has a date. Such a one is only sent when it is picked by hand.
  final String? clash;

  /// Adds one more visit; asked again, it does nothing.
  final Future<void> Function() add;
}

DateTime? _date(String? text) => DateTime.tryParse((known(text) ?? '').split(' ').first);

DateTime? _moment(String? date, String? time, String otherwise) {
  final day = _date(date);
  if (day == null) return null;
  final clock = known(time)?.padLeft(5, '0') ?? otherwise;
  return DateTime.tryParse('${day.toIso8601String().substring(0, 10)} $clock:00') ?? day;
}

DateTime _endOf(DateTime day) => DateTime(day.year, day.month, day.day, 23, 59);

/// Days a stay counts for: a started day is a day.
int? _days(DateTime? from, DateTime? to) =>
    from == null || to == null ? null : (to.difference(from).inHours / 24).ceil().clamp(1, 100000);

bool _sameDay(DateTime? a, DateTime? b) => a != null && b != null && daysBetween(a, b) == 0;

/// Whether the days from [from] to [to] hold all of [day] to [until].
bool _holds(DateTime? from, DateTime? to, DateTime day, DateTime until) =>
    from != null && daysBetween(from, day) >= 0 && daysBetween(until, to ?? from) >= 0;

/// The days of the first of [visits] that shares a day with the stay from [day]
/// to [until]. A visit without a date shares none, unless the stay has none too.
String? _clash(Iterable<DateRange> visits, DateTime? day, DateTime? until) {
  for (final v in visits) {
    final a = v.arrival ?? v.departure, length = v.userDefinedDuration;
    if (a == null || day == null) {
      if (a == null && day == null) return '';
      continue;
    }
    final end = v.departure ?? (length == null || length < 1 ? a : DateTime(a.year, a.month, a.day + length - 1));
    if (daysBetween(a, until ?? day) >= 0 && daysBetween(day, end) >= 0) return tripDates(a, end);
  }
  return null;
}

/// The same for visits of one day, of which only the year or the month may be known.
String? _clashOn(Iterable<(int?, int?, int?)> visits, DateTime? day) {
  for (final (y, m, d) in visits) {
    if (y == null || day == null) {
      if (y == null && day == null) return '';
      continue;
    }
    if (y != day.year || (m ?? day.month) != day.month || (m == null ? day.day : d ?? day.day) != day.day) continue;
    return m == null ? '$y' : d == null ? DateFormat.yMMM(AppLocale.instance.locale.languageCode).format(DateTime(y, m)) : tripDates(day, null);
  }
  return null;
}

bool _same(String a, String b) => plainName(a) == plainName(b);

/// The airline by the name, or the code, the notes give; and with it the full
/// flight number, as in "AA4350" for 4350 by American.
(String, String) tidyFlight(List<Airline> airlines, String airline, String number) {
  final name = airline.trim(), flight = number.trim();
  final code = (name.length == 2 || (name.length == 3 && name == name.toUpperCase()))
      ? name.toUpperCase()
      : RegExp(r'^([A-Z0-9]{2})\d+').firstMatch(name)?.group(1) ??
            (known(name) == null ? RegExp(r'^([A-Z0-9]{2})\d+').firstMatch(flight)?.group(1) : null);
  if (code == null) return (name, flight);
  for (final a in airlines) {
    if (a.code.toUpperCase() != code && a.code3?.toUpperCase() != code) continue;
    return (a.name, RegExp(r'^\d+$').hasMatch(flight) ? '${a.code}$flight' : flight);
  }
  return (name, flight);
}

/// "KE 0901" and "ke901" are one flight.
String _plainNumber(String number) =>
    number.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '').replaceFirstMapped(RegExp(r'^([A-Z]{2,3}|[A-Z]\d|\d[A-Z])0+(?=\d)'), (m) => m[1]!);

/// Whether two flights of one day, or both without one, are the same. A number
/// can fly on after a stop, so the second leg is another flight.
bool _sameFlight((String?, String, String, DateTime?) a, (String?, String, String, DateTime?) b) {
  if (a.$4 == null || b.$4 == null ? a.$4 != b.$4 : !_sameDay(a.$4!, b.$4!)) return false;
  final route = a.$2 == b.$2 && a.$3 == b.$3;
  if (a.$1 == null || b.$1 == null) return route;
  final x = _plainNumber(a.$1!), y = _plainNumber(b.$1!);
  // One of them may lack the airline: "901" is KE901.
  final bare = RegExp(r'^\d+$').hasMatch(x) || RegExp(r'^\d+$').hasMatch(y);
  if (x != y && !(bare && route && (x.endsWith(y) || y.endsWith(x)))) return false;
  return route || a.$3 != b.$2 && a.$2 != b.$3;
}

/// What was seen at one place on one day.
class _Seen {
  _Seen(this.day);

  final DateTime? day;
  var note = '';
  final photos = <String>[];

  void take(String more, Iterable<String> pictures) {
    if (more.trim().isNotEmpty && note != more.trim()) note = [note, more.trim()].where((s) => s.isNotEmpty).join('\n\n');
    photos.addAll({...pictures}.difference({...photos}));
  }
}

typedef _VisitUpdate = Future<void> Function(int index, {String? memo, List<String>? photos});

/// The saved visits of a sight or a UNESCO site, and how to add to them.
class _Records {
  const _Records({required this.visits, required this.visited, required this.addOn, required this.update, required this.undate});

  final List<VisitDate> Function() visits;
  final bool Function() visited;
  final Future<void> Function(DateTime day) addOn;
  final _VisitUpdate update;

  /// Takes the day off a visit, or puts the visits in order when it has one.
  final Future<void> Function(int index, DateTime? day) undate;

  /// Marked as visited, with no visit written down.
  bool get _bare => visited() && visits().isEmpty;

  String? clash(DateTime? day) => _bare
      ? (day == null ? '' : null)
      : _clashOn([for (final v in visits()) (v.year, v.month, v.day)], day);

  /// What the traveller wrote before is never touched.
  Future<void> add(_Seen seen) async {
    // The mark was a visit too: it stays one beside the new one.
    if (_bare) await _put(_Seen(null));
    await _put(seen);
  }

  Future<void> _put(_Seen seen) async {
    // The new visit comes first, and nothing can move it until the first wait.
    final before = visits().length;
    final saved = addOn(seen.day ?? DateTime.now());
    if (visits().length == before) throw StateError('visit not saved');
    final written = update(0, memo: seen.note.isEmpty ? null : seen.note, photos: seen.photos.isEmpty ? null : [...seen.photos]);
    final placed = undate(0, seen.day);
    await Future.wait([saved, written, placed]);
  }
}

/// Everything in [entry] the app's lists know, with what adding it does.
List<VisitChoice> findVisits(BuildContext context, TripLogEntry entry) {
  final summary = entry.summary ?? AiSummary();
  final countries = context.read<CountryProvider>(), cities = context.read<CityProvider>();
  final airlines = context.read<AirlineProvider>(), airports = context.read<AirportProvider>();
  final landmarks = context.read<LandmarksProvider>(), unesco = context.read<UnescoProvider>();
  final places = context.tripPlaces;
  final facts = TripFacts.of(entry, places);
  final choices = <VisitChoice>[];

  void offer(
    VisitKind kind,
    String title, {
    required String? clash,
    required Future<void> Function() write,
    DateTime? from,
    DateTime? to,
    List<String> details = const [],
    String? iso,
    TripStop? stop,
    Landmark? place,
    bool again = false,
  }) {
    var sent = false;
    choices.add(VisitChoice(
      kind,
      title,
      () async {
        if (sent) return;
        await write();
        sent = true;
      },
      date: from,
      when: from == null ? null : tripDates(from, to),
      subtitle: details.isEmpty ? null : details.join(' · '),
      iso: iso,
      stop: stop,
      place: place,
      again: again,
      clash: clash,
    ));
  }

  // Cities that share a name are "Toledo" and "Toledo(1)" in the app; people
  // and the AI write the name alone, and the country tells which is meant.
  City? numbered(String name, String? iso) {
    if (iso == null) return null;
    final plain = name.split('|').first.trim().toLowerCase();
    City? best;
    for (final c in cities.allCities) {
      if (c.countryIsoA2.toUpperCase() != iso || !c.name.toLowerCase().startsWith('$plain(')) continue;
      if (!RegExp(r'^\(\d+\)$').hasMatch(c.name.substring(plain.length))) continue;
      if (best == null || c.population > best.population) best = c;
    }
    return best;
  }

  // The facts leave out the stay at home; what they do not hold is home.
  final open = [...facts.stops];
  final stays = <({String? iso, City? city, CityVisitDetail log, DateTime? from, DateTime? to, TripStop? stop, bool outing})>[];
  final atHome = <(DateTime, DateTime)>[];
  for (final g in summary.cities) {
    for (final c in g.cities) {
      final (name, iso, found) = places.stay(g.countryName, c.name);
      if (name.isEmpty) continue;
      final from = _moment(c.arrivalDate, c.arrivalTime, '00:00');
      final to = _moment(c.departureDate, c.departureTime, '23:59');
      bool same(DateTime? a, DateTime? b) => a == null ? b == null : _sameDay(a, b);
      final at = open.indexWhere((s) => s.name == name && s.iso == iso && same(s.arrival, from) && same(s.departure, to));
      if (at < 0) {
        // Only passed through: neither a visit nor a day at home.
        if (c.transit == true) continue;
        if (from != null) atHome.add((from, to ?? from));
        continue;
      }
      stays.add((iso: iso, city: found is TripPlace ? null : found ?? numbered(name, iso), log: c, from: from, to: to, stop: open.removeAt(at), outing: false));
    }
  }
  final stayed = stays.length;
  for (final d in summary.dayTrips) {
    final found = places.city(d.city, d.iso?.toUpperCase()) ?? numbered(d.city, d.iso?.toUpperCase()), day = _date(d.date);
    // A place such as Petra is no city to have visited.
    final city = found is TripPlace ? null : found;
    final iso = d.iso?.toUpperCase() ?? found?.countryIsoA2.toUpperCase();
    final key = day == null ? 'Unknown' : tripDayKey(day);
    stays.add((
      iso: iso,
      city: city,
      log: CityVisitDetail(name: d.city, arrivalDate: key, departureDate: key),
      from: day,
      to: day == null ? null : _endOf(day),
      stop: TripStop(
        name: d.city,
        iso: iso,
        point: found == null ? null : LatLng(found.latitude, found.longitude),
        arrival: day,
        departure: day,
      ),
      outing: true,
    ));
  }

  // Days in one country that follow each other are one visit to it.
  final code = RegExp(r'\(([A-Za-z]{2,3})\)');
  final passed = {
    ?entry.home?.iso?.toUpperCase(),
    ?entry.home?.back?.iso?.toUpperCase(),
    ...TripFacts.writtenEnds(entry, places),
    for (final s in facts.route) if (s.transit == true) ?s.iso,
  };
  final spans = <String, List<(DateTime?, DateTime?)>>{};
  for (final s in [...stays]..sort((a, b) => (a.from ?? DateTime(9999)).compareTo(b.from ?? DateTime(9999)))) {
    if (s.iso == null) continue;
    final list = spans[s.iso!] ??= [];
    final to = s.to ?? (s.from == null ? null : _endOf(s.from!));
    if (list.isEmpty) {
      list.add((s.from, to));
    } else if (s.from != null) {
      final (a, b) = list.last;
      if (daysBetween(b!, s.from!) <= 1) {
        list.last = (a, to!.isAfter(b) ? to : b);
      } else {
        list.add((s.from, to));
      }
    }
  }
  final all = <String, (Country, List<(DateTime?, DateTime?)>)>{};
  for (final c in summary.countries) {
    final country = places.country(code.firstMatch(c.name)?.group(1)) ?? places.countryNamed(c.name.replaceAll(code, '').trim());
    if (country == null) continue;
    final iso = country.isoA2.toUpperCase(), from = _date(c.arrivalDate);
    var there = spans[iso] ?? const <(DateTime?, DateTime?)>[];
    if (passed.contains(iso)) {
      // Its dates are those of the days at home.
      if (there.isEmpty && stayed > 0) continue;
      if (there.isNotEmpty) {
        all[iso] = (country, there);
        continue;
      }
    }
    if (there.isEmpty || there.first.$1 == null) {
      final length = int.tryParse(RegExp(r'(\d+)\s*d').firstMatch(c.duration)?.group(1) ?? '');
      there = [(from, from == null || length == null ? null : _endOf(DateTime(from.year, from.month, from.day + length - 1)))];
    } else if (from != null && from.isBefore(there.first.$1!)) {
      there = [(from, there.first.$2), ...there.skip(1)];
    }
    all[iso] = (country, there);
  }
  for (final MapEntry(key: iso, value: there) in spans.entries) {
    if (places.country(iso) case final c?) all.putIfAbsent(iso, () => (c, there));
  }
  for (final (country, there) in all.values) {
    for (final (from, to) in there) {
      final had = countries.getVisitDetails(country.name);
      // Visits may be counted without being written down.
      final bare = had != null && had.isVisited && had.visitCount > 0 && had.visitDateRanges.isEmpty;
      offer(
        VisitKind.country,
        tr(country.name),
        clash: _clash([...?had?.visitDateRanges, if (bare) DateRange()], from, to),
        write: () async {
          if (bare) countries.setVisitedStatus(country.name, true);
          countries.addVisitWithDetails(country.name, arrival: from, departure: to, userDefinedDuration: _days(from, to));
        },
        from: from,
        to: to,
        iso: country.isoA2,
        again: had?.isVisited ?? false,
      );
    }
  }

  final inCity = <String, List<(DateTime?, DateTime?)>>{};
  for (final s in stays) {
    final city = s.city;
    if (city == null) continue;
    final before = inCity[city.name] ??= [];
    // A day out to where the trip stays that day anyway, or the same one twice.
    if (before.any((b) => s.from == null || _holds(b.$1, b.$2, s.from!, s.to ?? s.from!))) continue;
    before.add((s.from, s.to));
    final had = cities.getCityVisitDetail(city.name)?.visitDateRanges ?? const <DateRange>[];
    offer(
      VisitKind.city,
      placeName(city.name),
      clash: _clash(had, s.from, s.to),
      write: () => _addCity(cities, city.name, s.log, s.from, s.to),
      from: s.from,
      to: s.to,
      details: [if (s.outing) tr('Day trip')],
      iso: s.iso,
      stop: s.stop,
      again: had.isNotEmpty,
    );
  }

  final flown = <(String?, String, String, DateTime?)>[];
  final landings = <(String, DateTime)>[];
  final byCode = {for (final a in airports.allAirports) a.iataCode.toUpperCase(): a};
  for (final a in summary.flights) {
    for (final f in a.flights) {
      final from = known(f.origin), to = known(f.destination), day = _date(known(f.flightDate));
      if (from == null || to == null) continue;
      final (airline, number) = tidyFlight(airlines.airlines, a.airlineName, f.flightNumber);
      final own = (known(number), from.toUpperCase(), to.toUpperCase(), day);
      if (flown.any((o) => _sameFlight(o, own))) continue;
      flown.add(own);
      final log = FlightLog(
        id: const Uuid().v4(),
        flightNumber: number,
        times: 1,
        // As the app's own form saves a flight without a day.
        date: day == null ? 'Unknown' : known(f.flightDate)!,
        airlineName: known(airline) ?? 'Unknown Airline',
        airlineCode: known(airline) == null ? 'N/A' : null,
        departureIata: from,
        arrivalIata: to,
        scheduledDepartureTime: f.departureTime,
        scheduledArrivalTime: f.arrivalTime,
        duration: f.duration,
        seatClass: 'Unknown',
      );
      if (day != null) landings.addAll([(own.$2, day), (own.$3, _landing(log, f, byCode) ?? day)]);
      offer(
        VisitKind.flight,
        '$from → $to',
        clash: airlines.allFlightLogs.any((l) {
          return _sameFlight((
            known(l.flightNumber),
            (l.departureIata ?? '').toUpperCase(),
            (l.arrivalIata ?? '').toUpperCase(),
            _date(l.date),
          ), own);
        }) ? (day == null ? '' : tripDates(day, null)) : null,
        write: () async => airlines.addDetailedFlightLog(known(airline) ?? 'Unknown Airline', log),
        from: day,
        details: [?known(number), ?known(airline)],
      );
    }
  }

  // The airports the notes name, and those of the flights they leave out.
  final landed = <(String, DateTime, String?, bool)>[];
  for (final a in summary.airports) {
    final day = _date(a.visitDate), iata = a.iataCode.trim().toUpperCase();
    if (day == null || iata.isEmpty || landed.any((l) => l.$1 == iata && _sameDay(l.$2, day))) continue;
    landed.add((iata, day, known(a.name), a.isTransit));
  }
  final named = [...landed];
  for (final (iata, day) in landings) {
    if (!byCode.containsKey(iata) || landed.any((l) => l.$1 == iata && _sameDay(l.$2, day))) continue;
    // The notes may give the day of departure for a landing the day after.
    if (named.any((l) => l.$1 == iata && daysBetween(l.$2, day).abs() == 1)) continue;
    landed.add((iata, day, null, false));
  }
  for (final (iata, day, name, transit) in landed) {
    offer(
      VisitKind.airport,
      byCode[iata]?.name ?? name ?? iata,
      clash: _clashOn([for (final v in airports.getVisitEntries(iata)) (v.year, v.month, v.day)], day),
      write: () async =>
          airports.addVisitEntry(iata, year: day.year, month: day.month, day: day.day, isTransfer: transit, isLayover: false),
      from: day,
      details: [iata, if (transit) tr('Transit')],
    );
  }

  // People rarely write the full registered name.
  final near = {for (final c in all.values) c.$1.isoA3};
  final sights = PlaceMatcher<Landmark>(landmarks.allLandmarks,
      name: (l) => l.name, countries: (l) => l.countriesIsoA3, rank: (l) => l.global_rank);
  final sites = PlaceMatcher<UnescoSite>(unesco.allSites, name: (u) => u.name, countries: (u) => u.countriesIsoA3);
  final seenSights = <Landmark, List<_Seen>>{}, seenSites = <UnescoSite, List<_Seen>>{};
  final home = entry.home;
  for (final l in summary.landmarks) {
    final written = l.name.replaceAll(RegExp(r'\s*\(.*\)\s*$'), '').trim();
    final there = l.city == null ? null : stays.where((s) => _same(l.city!, s.log.name.split('|').first)).toList();
    var day = _date(l.visitDate);
    // Seen while still at home, or back there.
    final homely = home != null && atHome.isNotEmpty;
    if (homely && l.city != null && [home, ?home.back].any((h) => _same(l.city!, h.city)) && there!.isEmpty) continue;
    if (homely &&
        l.city == null &&
        day != null &&
        atHome.any((h) => _holds(h.$1, h.$2, day!, day)) &&
        !stays.any((s) => _holds(s.from, s.to, day!, day))) {
      continue;
    }
    // A day out is one day, so what was seen there was seen that day.
    if (day == null && there != null && there.length == 1 && there.single.outing) day = there.single.from;
    final own = {for (final s in there ?? const []) ?places.country(s.iso)?.isoA3};
    void see<T extends Object>(PlaceMatcher<T> known, Map<T, List<_Seen>> seen) {
      final place = (own.isEmpty ? null : known.find(written, own)) ?? known.find(written, near);
      if (place == null) return;
      final days = seen[place] ??= [];
      var on = days.where((s) => day == null ? s.day == null : _sameDay(s.day, day)).firstOrNull;
      if (on == null) days.add(on = _Seen(day));
      on.take(l.note, l.photos);
    }

    see(sights, seenSights);
    see(sites, seenSites);
  }

  void offerSight(VisitKind kind, String title, List<_Seen> days, _Records records, {String? type, Landmark? place}) {
    // Without a day it says no more than the days known.
    final loose = days.where((s) => s.day == null).firstOrNull;
    final dated = days.where((s) => s.day != null).toList()..sort((a, b) => a.day!.compareTo(b.day!));
    if (loose != null && dated.isNotEmpty) dated.first.take(loose.note, loose.photos);
    for (final s in dated.isEmpty ? days : dated) {
      offer(
        kind,
        title,
        clash: records.clash(s.day),
        write: () => records.add(s),
        from: s.day,
        details: [?type, if (s.note.isNotEmpty) tr('Notes'), if (s.photos.isNotEmpty) tr('Photos')],
        place: place,
        again: records.visited(),
      );
    }
  }

  for (final MapEntry(key: l, value: days) in seenSights.entries) {
    offerSight(
      VisitKind.sight,
      l.name,
      days,
      _Records(
        visits: () => l.visitDates,
        visited: () => landmarks.visitedLandmarks.contains(l.name),
        addOn: (day) => landmarks.addVisitDate(l.name, date: day),
        update: (i, {memo, photos}) => landmarks.updateLandmarkVisit(l.name, i, memo: memo, photos: photos),
        undate: (i, day) => landmarks.updateLandmarkVisit(l.name, i, year: day?.year, month: day?.month, day: day?.day),
      ),
      place: l,
    );
  }
  for (final MapEntry(key: u, value: days) in seenSites.entries) {
    offerSight(
      VisitKind.unesco,
      u.displayName,
      days,
      _Records(
        visits: () => u.visitDates,
        visited: () => unesco.visitedSites.contains(u.name),
        addOn: (day) => unesco.addVisitDate(u.name, date: day),
        update: (i, {memo, photos}) => unesco.updateLandmarkVisit(u.name, i, memo: memo, photos: photos),
        undate: (i, day) => unesco.updateLandmarkVisit(u.name, i, year: day?.year, month: day?.month, day: day?.day),
      ),
      type: tr(u.type),
    );
  }

  // By day inside each kind; the order they came in decides between equals.
  final order = {for (final (i, c) in choices.indexed) c: i};
  return choices
    ..sort((a, b) {
      var by = a.kind.index.compareTo(b.kind.index);
      if (by == 0) by = (a.date ?? DateTime(9999)).compareTo(b.date ?? DateTime(9999));
      return by != 0 ? by : order[a]!.compareTo(order[b]!);
    });
}

/// The local day of landing, when the clock times tell it.
DateTime? _landing(FlightLog log, FlightDetail f, Map<String, Airport> airports) {
  if (known(f.departureTime) == null || known(f.arrivalTime) == null) return null;
  try {
    final timing = FlightTiming.of(log, airports);
    return timing.from == null || timing.to == null ? null : timing.arrivalLocal;
  } catch (_) {
    return null;
  }
}

/// What was written about the city before, its rating, memo and photos, stays.
Future<void> _addCity(CityProvider cities, String name, CityVisitDetail stay, DateTime? from, DateTime? to) async {
  if (cities.getCityVisitDetail(name) == null) {
    cities.updateCityVisitDetail(name, stay.copyWith(name: name, visitDateRanges: const []));
  }
  await cities.addVisitWithDetails(name, arrival: from, departure: to, userDefinedDuration: _days(from, to) ?? 1);
}
