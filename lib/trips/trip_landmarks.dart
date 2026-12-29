import 'dart:math' as math;

import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/utils/city_content_name.dart' show cityDistanceKm;
import 'package:latlong2/latlong.dart' show LatLng;

/// Sights that can stand for a city without a painting of its own.
abstract final class TripLandmarks {
  static List<Landmark> _all = const [];
  static Map<(int, int), List<Landmark>>? _grid;

  /// Set once the landmarks are loaded.
  static set source(List<Landmark> all) {
    _all = all;
    _grid = null;
  }

  static const _km = 15.0;

  /// These pictures say nothing about the city.
  static const _dull = {
    'Restaurant', 'Fast Food', 'Food', 'Cafe', 'Starbucks Reserve', 'Brewery', 'Bookstore', 'Hotel', 'Resort', //
    'Painting', 'Artwork', 'Festival', 'Cruise Tour', 'Filming Location', 'University', 'Tomb',
  };

  static (int, int) _cell(double lat, double lon) => (lat.floor(), lon.floor());

  static int _rank(Landmark l) => l.localRanks.values.fold(1 << 30, math.min);

  /// The best known sights in or next to the city at [p], in country [iso3].
  static List<Landmark> near(LatLng p, {String? iso3, int count = 2}) {
    final grid = _grid ??= () {
      final g = <(int, int), List<Landmark>>{};
      for (final l in _all) {
        if (l.latitude == 0 && l.longitude == 0 || l.attributes.any(_dull.contains)) continue;
        (g[_cell(l.latitude, l.longitude)] ??= []).add(l);
      }
      return g;
    }();
    final (y, x) = _cell(p.latitude, p.longitude);
    // Degrees of longitude shrink towards the poles.
    final wide = (_km / (111 * math.max(math.cos(p.latitudeInRad), .1))).ceil();
    final found = <(int, double, Landmark)>[
      for (var i = y - 1; i <= y + 1; i++)
        for (var j = x - wide; j <= x + wide; j++)
          for (final l in grid[(i, (j + 180) % 360 - 180)] ?? const <Landmark>[])
            if (iso3 == null || l.countriesIsoA3.contains(iso3))
              if (cityDistanceKm(p.latitude, p.longitude, l.latitude, l.longitude) case final km when km <= _km) (_rank(l), km, l),
    ];
    found.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    return [for (final f in found.take(count)) f.$3];
  }
}
