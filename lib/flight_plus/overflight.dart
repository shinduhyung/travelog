// Which countries lie under a route, from the map the app already carries.

import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:latlong2/latlong.dart';

typedef Overflight = ({Country country, double from, double to});

class _Outline {
  _Outline(this.ring) {
    for (final p in ring) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
  }
  final List<LatLng> ring;
  double south = 90, north = -90, west = 180, east = -180;

  bool holds(double lat, double lon) {
    if (lat < south || lat > north || lon < west || lon > east) return false;
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      if ((a.latitude > lat) != (b.latitude > lat) &&
          lon <
              (b.longitude - a.longitude) *
                      (lat - a.latitude) /
                      (b.latitude - a.latitude) +
                  a.longitude) {
        inside = !inside;
      }
    }
    return inside;
  }
}

final _outlines = Expando<List<(Country, List<_Outline>)>>();

/// The country at a point, or null over the sea.
Country? countryAt(List<Country> countries, double lat, double lon) {
  final all = _outlines[countries] ??= [
    for (final c in countries)
      (c, [for (final p in c.polygonsData) if (p.isNotEmpty) _Outline(p.first)]),
  ];
  for (final (country, outlines) in all) {
    if (outlines.any((o) => o.holds(lat, lon))) return country;
  }
  return null;
}

/// Countries under the great circle in flying order, each with the stretch
/// of the way (0..1) from first to last sight.
List<Overflight> overflights(Airport a, Airport b, List<Country> countries) {
  const steps = 160;
  final out = <Overflight>[];
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    final p = alongRoute(a, b, t);
    final here = countryAt(countries, p.lat, p.lon);
    if (here == null) continue;
    final at = out.indexWhere((o) => identical(o.country, here));
    if (at < 0) {
      out.add((country: here, from: t, to: t));
    } else {
      out[at] = (country: here, from: out[at].from, to: t);
    }
  }
  return out;
}
