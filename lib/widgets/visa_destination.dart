import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/visa_data_model.dart';
import 'package:latlong2/latlong.dart';

/// A country on the visa map with its entry rule and what tap detection needs.
class VisaDestination {
  VisaDestination(this.country, this.info, {required bool isHome})
      : status = isHome ? VisaStatus.home : info?.status ?? VisaStatus.unknown {
    for (final rings in country.polygonsData) {
      if (rings.isEmpty || rings.first.isEmpty) continue;
      final box = LatLngBounds.fromPoints(rings.first);
      _parts.add((box, rings));
      final area = _areaOf(box);
      boxArea += area;
      if (mainBounds == null || area > _areaOf(mainBounds!)) mainBounds = box;
    }
  }

  final Country country;
  final DestinationVisaInfo? info;
  final VisaStatus status;
  final List<(LatLngBounds, List<List<LatLng>>)> _parts = [];

  /// The largest landmass, used to center the map.
  LatLngBounds? mainBounds;
  double boxArea = 0;

  static double _areaOf(LatLngBounds box) =>
      (box.east - box.west) * (box.north - box.south);

  String get displayName => AppLocale.instance.countryName(country.name);

  String get durationText =>
      status == VisaStatus.home ? '' : info?.durationText ?? '';

  bool matches(String query) =>
      query.isEmpty ||
      country.name.toLowerCase().contains(query) ||
      displayName.toLowerCase().contains(query) ||
      country.isoA3.toLowerCase() == query;

  bool contains(LatLng point) {
    for (final (box, rings) in _parts) {
      if (box.contains(point) &&
          _inRing(point, rings.first) &&
          !rings.skip(1).any((hole) => _inRing(point, hole))) {
        return true;
      }
    }
    return false;
  }

  /// Distance in degrees to the outline, or [limit] when it is not closer.
  double distanceTo(LatLng point, double limit) {
    var best = limit;
    for (final (box, rings) in _parts) {
      if (point.latitude < box.south - best ||
          point.latitude > box.north + best ||
          point.longitude < box.west - best ||
          point.longitude > box.east + best) {
        continue;
      }
      for (final vertex in rings.first) {
        final dx = vertex.longitude - point.longitude;
        final dy = vertex.latitude - point.latitude;
        best = math.min(best, math.sqrt(dx * dx + dy * dy));
      }
    }
    return best;
  }

  static bool _inRing(LatLng point, List<LatLng> ring) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      if ((a.latitude > point.latitude) != (b.latitude > point.latitude) &&
          point.longitude <
              (b.longitude - a.longitude) *
                      (point.latitude - a.latitude) /
                      (b.latitude - a.latitude) +
                  a.longitude) {
        inside = !inside;
      }
    }
    return inside;
  }
}

/// The country under [point]. Enclaves lie inside a bigger neighbor's outline,
/// so the smallest match wins. Small islands are hard to hit with a finger, so
/// a tap within [reach] degrees of one counts too.
VisaDestination? visaDestinationAt(
    List<VisaDestination> destinations, LatLng point, double reach) {
  VisaDestination? hit;
  for (final destination in destinations) {
    if (destination.contains(point) &&
        (hit == null || destination.boxArea < hit.boxArea)) {
      hit = destination;
    }
  }
  if (hit != null) return hit;
  var best = reach;
  for (final destination in destinations) {
    final distance = destination.distanceTo(point, best);
    if (distance < best) {
      best = distance;
      hit = destination;
    }
  }
  return hit;
}
