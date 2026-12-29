import 'dart:math' as math;

import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/trips/place_match.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_settle.dart' show joinStays;
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/trip_places.dart';
import 'package:latlong2/latlong.dart';

final _number = RegExp(r'\s*\(\d+\)$');
final _bracket = RegExp(r'\s*\([^)]*\)');
final _around = RegExp(r'^(greater|downtown|central|old|city) | (city|old town|downtown|prefecture|province|county|metropolitan|area|centre|center|dc)$');
final _saint = RegExp(r'\bst\b');
final _umlaut = RegExp(r'([aou])e');

const _marked = {
  'a': 'ạảấầẩẫậắằẳẵặǎ', 'e': 'ẹẻẽếềểễệ', 'i': 'ỉịĩį', 'o': 'ọỏốồổỗộớờởỡợơ', 'u': 'ụủứừửữựưũų',
  'y': 'ỳỵỷỹ', 'g': 'ģġ', 'k': 'ķ', 'n': 'ņŋ', 'l': 'ļĺ', 'h': 'ħ', 'c': 'ċ',
};
final _plainOf = {for (final MapEntry(:key, :value) in _marked.entries) for (final c in value.split('')) c: key};

/// Lands that have a code of their own but are often written under another.
const _under = {
  'CN': ['HK', 'MO', 'TW'],
  'US': ['PR', 'GU', 'VI', 'MP', 'AS'],
  'GB': ['GI', 'JE', 'GG', 'IM', 'BM', 'KY', 'VG', 'TC', 'FK'],
  'FR': ['GP', 'MQ', 'GF', 'RE', 'YT', 'NC', 'PF', 'MC'],
  'NL': ['AW', 'CW', 'SX', 'BQ'],
  'DK': ['GL', 'FO'],
  'IT': ['VA', 'SM'],
  'IL': ['PS'],
  'RS': ['XK'],
};

String _plain(String name) {
  var n = name.replaceAll(_number, '').toLowerCase();
  if (n.codeUnits.any((c) => c > 0x7F)) n = [for (final c in n.split('')) _plainOf[c] ?? c].join();
  return plainName(n);
}

/// A city and how good a name led to it: 0 is its own.
typedef _Named = (City, int);

/// Finds the city meant by a name that is not quite the one in the app: another
/// name of it, other marks and spaces, or a slip of the pen.
class CityMatcher {
  CityMatcher(this._cities, this._spots, this._country);

  final Iterable<City> _cities;
  final Iterable<TripPlace> _spots;

  /// The name of a country by its two letters.
  final String? Function(String iso) _country;

  final _names = <String?, Map<String, List<_Named>>>{};
  final _known = <String, City?>{};

  /// All names of the cities in [land], or everywhere: only that takes long.
  Map<String, List<_Named>> _of(String? land) => _names.putIfAbsent(land, () {
    final out = <String, List<_Named>>{};
    void add(String name, City city, int rank) {
      final plain = _plain(name).replaceAll(_saint, 'saint');
      if (plain.isEmpty) return;
      (out[plain] ??= []).add((city, rank));
      if (plain.contains(' ')) (out[plain.replaceAll(' ', '')] ??= []).add((city, rank));
    }

    final byKey = <String, City>{};
    for (final c in _cities) {
      if (land != null && c.countryIsoA2.toUpperCase() != land) continue;
      byKey[c.name] = c;
      final label = cityLabel(c.name);
      add(label, c, 0);
      if (cityListV2Active && plainCityName(c.name) != label) add(c.name, c, 0);
      if (c.name.startsWith('Washington') && c.name.contains('D')) add('Washington', c, 0);
      final near = TripPlaces.cityAliases[c.name]?.split('|').toSet() ?? const {};
      for (final a in cityAliases(c.name)) {
        add(a, c, near.contains(a) ? 4 : 1);
      }
    }
    for (final p in _spots) {
      if (land != null && p.countryIsoA2.toUpperCase() != land) continue;
      add(p.name, p, 1);
      for (final a in p.aliases) {
        add(a, p, 2);
      }
    }
    // Names of the list before, and of what is now part of a larger city.
    CityListV2.current?.moved.forEach((from, to) {
      if (byKey[to] case final c?) add(from, c, 3);
    });
    return out;
  });

  /// The city [written] in the country [iso]; the largest of its name when
  /// the country is not known. [near] tells cities of one name apart.
  City? find(String written, String? iso, {LatLng? near}) =>
      _known.putIfAbsent('$written|$iso|${near?.latitude},${near?.longitude}', () => _find(written, iso, near));

  City? _find(String written, String? iso, LatLng? near) {
    final names = _spellings(written, iso == null ? null : _country(iso));
    if (names.isEmpty) return null;
    if (near != null) {
      // The place itself decides, also about a country named wrongly.
      final here = _best([for (final n in names) ...?_of(null)[n]], near, 80) ?? _close(names, _of(iso), near);
      if (here != null) return here;
    }
    if (iso == null) {
      for (final n in names) {
        if (_best((_of(null)[n] ?? const []).where((e) => e.$1 is! TripPlace)) case final c?) return c;
      }
      return null;
    }
    for (final land in [iso, ...?_under[iso]]) {
      for (final n in names) {
        if (_best(_of(land)[n] ?? const [], near) case final c?) return c;
      }
    }
    final there = _of(iso);
    // "Frankfurt" is Frankfurt am Main.
    for (final n in names) {
      if (n.length < 5 || const {'santa', 'saint', 'north', 'south', 'porto', 'villa', 'monte', 'grand', 'great'}.contains(n)) continue;
      if (_best([for (final MapEntry(:key, :value) in there.entries) if (key.startsWith('$n ')) ...value.where((e) => e.$2 == 0)], near) case final c?) return c;
    }
    return near == null ? _close(names, there, null) : null;
  }

  /// The ways to write a name, the likeliest first.
  static Set<String> _spellings(String written, String? country) {
    final out = <String>{};
    void add(String text) {
      final n = _plain(text).replaceAll(_saint, 'saint');
      if (n.isEmpty) return;
      out.add(n);
      out.add(n.replaceAll(' ', ''));
      // "Santiago de Chile"
      if (country != null && n.endsWith(' $country')) out.add(n.substring(0, n.length - country.length - 1));
      final core = n.replaceAll(_around, '').trim();
      if (core.length > 2) out.add(core);
      out.add('$n city');
      if (_umlaut.hasMatch(n)) out.add(n.replaceAllMapped(_umlaut, (m) => m[1]!));
    }

    if (country != null) country = _plain(country);
    final text = written.replaceAll(_bracket, '').trim();
    add(text);
    // "Portland, Maine", "Mestre / Venice"
    if (text.contains(RegExp(r'[,/]'))) add(text.split(RegExp(r'[,/]')).first);
    return out;
  }

  static const _distance = Distance();
  static double _km(City c, LatLng p) => _distance.as(LengthUnit.Meter, LatLng(c.latitude, c.longitude), p) / 1000;

  static City? _best(Iterable<_Named> found, [LatLng? near, double within = double.infinity]) {
    City? best;
    var rank = 0;
    var size = 0.0;
    for (final (c, r) in found) {
      final far = near == null ? 0.0 : _km(c, near);
      if (far > within) continue;
      // The nearest of a name, or else the largest.
      final s = near == null ? -math.max(c.population, 0).toDouble() : far;
      if (best == null || r < rank || r == rank && s < size) {
        best = c;
        rank = r;
        size = s;
      }
    }
    return best;
  }

  /// One or two letters off. Without a place to check it by, only long names
  /// that leave no doubt.
  static City? _close(Set<String> names, Map<String, List<_Named>> there, LatLng? near) {
    City? best;
    var least = double.infinity;
    var twins = false;
    for (final n in names) {
      final most = near != null ? math.max(1, n.length ~/ 3) : n.length < 6 ? 0 : n.length < 9 ? 1 : 2;
      if (most == 0 || n.length < 4) continue;
      for (final MapEntry(key: name, value: found) in there.entries) {
        if ((name.length - n.length).abs() > most || near == null && name[0] != n[0]) continue;
        final off = _off(n, name, most);
        if (off > most) continue;
        final c = _best(found.where((e) => e.$2 < 3), near, near == null ? double.infinity : 30);
        if (c == null) continue;
        final score = off * 1e9 - math.min(c.population, 900000000);
        if (score < least) {
          twins = best != null && best.name != c.name && off * 1e9 - 2e8 <= least && best.population * 5 > c.population;
          best = c;
          least = score;
        } else if (c.name != best?.name && off * 1e9 - 9e8 <= least && c.population * 5 > (best?.population ?? 0)) {
          twins = true;
        }
      }
      if (best != null) break;
    }
    return twins && near == null ? null : best;
  }

  /// Letters added, left out, changed or swapped, up to [most].
  static int _off(String a, String b, int most) {
    var before = List<int>.filled(b.length + 1, 0);
    var last = [for (var j = 0; j <= b.length; j++) j];
    for (var i = 1; i <= a.length; i++) {
      final row = List<int>.filled(b.length + 1, i);
      var low = i;
      for (var j = 1; j <= b.length; j++) {
        final same = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1);
        var v = math.min(math.min(row[j - 1], last[j]) + 1, last[j - 1] + (same ? 0 : 1));
        if (i > 1 && j > 1 && a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) && a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
          v = math.min(v, before[j - 2] + 1);
        }
        row[j] = v;
        low = math.min(low, v);
      }
      if (low > most) return most + 1;
      before = last;
      last = row;
    }
    return last[b.length];
  }
}

/// Gives the cities the AI wrote down the names the app knows them by, so that
/// their pictures, sights and visits are found. [at] holds where the AI says a
/// city is, by [cityAt].
AiSummary settleCities(AiSummary summary, PlaceIndex? places, Map<String, LatLng> at) {
  if (places == null) return summary;
  final now = <String, String>{};
  (String, String?) settle(String name, String? iso) {
    final near = at[cityAt(name, iso)] ?? at[cityAt(name, null)];
    final city = places.city(name, iso, near);
    if (city == null) return (name, iso);
    now.putIfAbsent(name.trim().toLowerCase(), () => city.name);
    return (city.name, city.countryIsoA2.toUpperCase());
  }

  final cities = [
    for (final g in summary.cities)
      CitiesInCountry(countryName: g.countryName, cities: joinStays([
        for (final c in g.cities)
          if ((places.stay(g.countryName, c.name).$2) case final iso)
            if (settle(c.name.split('|').first, iso) case (final name, final land))
              // Written under another country, as Hong Kong under China.
              (
                c.copyWith(name: land == null || land == iso && !c.name.contains('|') ? name : '$name|$land'),
                _plain(c.name.split('|').first) != _plain(name),
              ),
      ])),
  ];
  final slept = {for (final g in cities) for (final c in g.cities) c.name.split('|').first};
  final trips = [
    for (final d in summary.dayTrips)
      if (settle(d.city, d.iso?.toUpperCase()) case (final name, final iso))
        // A part of the city slept in is no day trip out of it.
        if (_plain(d.city) == _plain(name) || !slept.contains(name)) (d, name, iso),
  ];
  String known(String name) => now[name.trim().toLowerCase()] ?? name;
  final map = summary.toMap();
  void ends(String kind, [String? inner]) {
    for (final e in map[kind] as List? ?? const []) {
      for (final x in inner == null ? [e] : e[inner] as List) {
        for (final k in const ['origin', 'destination']) {
          if (x[k] case final String s) x[k] = known(s);
        }
      }
    }
  }

  for (final k in const ['trains', 'buses', 'ferries', 'cars']) {
    ends(k);
  }
  final moved = AiSummary.fromMap(map);
  return AiSummary(
    countries: moved.countries, cities: cities, airports: moved.airports, flights: moved.flights,
    trains: moved.trains, buses: moved.buses, ferries: moved.ferries, cars: moved.cars,
    landmarks: [
      for (final l in moved.landmarks)
        AiLandmarkLog(name: l.name, visitDate: l.visitDate, city: l.city == null ? null : known(l.city!), note: l.note, photos: l.photos),
    ],
    dayTrips: [
      for (final (d, name, iso) in trips)
        DayTripLog(city: name, iso: iso, date: d.date, base: d.base == null ? null : known(d.base!), note: d.note, photos: d.photos),
    ],
    dayNotes: moved.dayNotes, transitAirports: moved.transitAirports,
    startLocation: moved.startLocation == null ? null : known(moved.startLocation!),
    endLocation: moved.endLocation == null ? null : known(moved.endLocation!),
  );
}

String cityAt(String name, String? iso) => '${_plain(name)}|${iso?.toUpperCase() ?? ''}';

final _spot = RegExp(r'^([^()]+?)\s*(?:\(([A-Za-z]{2})(?:-[A-Za-z0-9]+)?\))?\s*\(\s*(-?\d+(?:\.\d+)?)[°\s]*,\s*(-?\d+(?:\.\d+)?)[°\s]*\)');

/// Reads "Coordinates: Portland(US)(43.66, -70.26); …" of the AI's answer.
Map<String, LatLng> readCoordinates(String answer) {
  final out = <String, LatLng>{};
  final line = RegExp(r'^\W*Coordinates:\W*(.*)$', multiLine: true, caseSensitive: false).firstMatch(answer.replaceAll(RegExp(r'Coordinates:\s*\n'), 'Coordinates:'))?.group(1);
  for (final item in line?.split(';') ?? const <String>[]) {
    final m = _spot.firstMatch(item.trim());
    if (m == null) continue;
    final lat = double.parse(m[3]!), lon = double.parse(m[4]!);
    if (lat.abs() > 90 || lon.abs() > 180 || lat == 0 && lon == 0) continue;
    final key = cityAt(m[1]!, m[2]);
    // Two cities of one name on one trip: neither place can be trusted.
    if (out[key] case final before? when const Distance()(before, LatLng(lat, lon)) > 50000) {
      out.remove(key);
      continue;
    }
    out[key] = LatLng(lat, lon);
    out.putIfAbsent(cityAt(m[1]!, null), () => LatLng(lat, lon));
  }
  return out;
}
