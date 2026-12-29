import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:jidoapp/data/airalo_country_pages.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/storage_name.dart';

/// What can be prepared for a stop of a trip that is not over.
enum TripOfferKind { guide, stay, tours, esim, bags }

class TripOffer {
  const TripOffer(this.kind, this.city, this.uri);

  final TripOfferKind kind;

  /// The city as the click log and the city guides name it.
  final String city;

  /// The partner's page; null for the app's own city guide.
  final Uri? uri;
}

/// Which cities have a page of their own at each partner, and a guide here.
class OfferPages {
  const OfferPages({this.tours = const {}, this.bags = const {}, this.guides = const {}});

  /// City -> path of its GetYourGuide page.
  final Map<String, String> tours;

  /// City -> its name in Bounce's addresses.
  final Map<String, String> bags;
  final Set<String> guides;

  static Future<OfferPages>? _loading;
  static OfferPages? loaded;

  static Future<OfferPages> load() => _loading ??= () async {
    Future<Object?> read(String name) async {
      try {
        return json.decode(await rootBundle.loadString('assets/$name'));
      } catch (_) {
        return null;
      }
    }

    final [tours, bags, guides] = await Future.wait([
      read('city_tour_links.json'),
      read('bounce_city_pages.json'),
      read('city_reports/index.json'),
    ]);
    return loaded = OfferPages(
      tours: tourPages(tours as List? ?? const []),
      bags: (bags as Map? ?? const {}).cast<String, String>(),
      guides: {...(guides as Map? ?? const {}).keys.cast<String>()},
    );
  }();

  static final _page = RegExp(r'getyourguide\.com(/([a-z0-9-]+)-l\d+/)');

  // Cities GetYourGuide writes in its own way.
  static const _slugs = {'Bengaluru': 'bangalore', 'Washington D.C.': 'washington-dc'};

  /// The city's own page. The picked tours of a city may start in another one,
  /// so a page counts only when it carries the city's name.
  static Map<String, String> tourPages(List<dynamic> list) {
    final pages = <String, String>{};
    for (final e in list) {
      final city = e['city'] as String;
      var page = e['gygPage'] as String?;
      if (page == null) {
        final slug = _slugs[city] ?? foldedSnake(city).replaceAll('_', '-');
        for (final t in e['tours'] as List) {
          final m = _page.firstMatch(t['url'] as String);
          if (m == null) continue;
          if (m[2] == slug) {
            page = m[1];
            break;
          }
          if (m[2]!.startsWith('$slug-')) page ??= m[1];
        }
      }
      if (page != null && page.isNotEmpty) pages[city] = page;
    }
    return pages;
  }
}

// The same accounts as in city_travel_modal.dart; a test compares them.
const _airalo = 'https://airalo.pxf.io/c/7592796/1268485/15608';
const _hotelsCamref = '1011l6uqXc', _hotelsCreative = '1011l66481';
const _bounce = 'TRAVELOG999083578969';
const _gygPartner = 'EMZVISH';

// Hotels.com does not sell stays here.
const _noStays = {'RU', 'KP', 'IR', 'SY'};

String _iso(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

Uri stayUri(City city, {DateTime? from, DateTime? to}) {
  final search = Uri.https('www.hotels.com', '/Hotel-Search', {
    'destination': [plainCityName(city.name), city.country].where((s) => s.isNotEmpty).join(', '),
    if (from != null && to != null) ...{'startDate': _iso(from), 'endDate': _iso(to)},
  });
  return Uri.parse('https://www.hotels.com/affiliate?landingPage=${Uri.encodeComponent('$search')}'
      '&camref=$_hotelsCamref&creativeref=$_hotelsCreative');
}

/// GetYourGuide's city pages ignore dates in the address (checked 2026-12-26).
Uri toursUri(String page) =>
    Uri.parse('https://www.getyourguide.com$page?partner_id=$_gygPartner&utm_medium=online_publisher');

Uri bagsUri(String slug) =>
    Uri.parse('https://bounce.com/luggage-storage/$slug?ref=$_bounce&utm_source=affiliates&utm_medium=link');

Uri? esimUri(String? iso) {
  final page = airaloCountryPages[iso?.toUpperCase()];
  return page == null ? null : Uri.parse('$_airalo?u=${Uri.encodeComponent('https://www.airalo.com/$page-esim')}');
}

/// What suits [stop], one of the [stops] of a trip from [start] to [end], on
/// [day]; the most useful first. Nothing for days, stops and trips gone by.
List<TripOffer> tripOffers({
  required TripStop stop,
  required List<TripStop> stops,
  required DateTime? start,
  required DateTime? end,
  required DateTime day,
  required DateTime today,
  required City? city,
  required OfferPages pages,
  String? home,
}) {
  final now = DateTime(today.year, today.month, today.day);
  day = DateTime(day.year, day.month, day.day);
  // Without its own dates, a lone stop is the whole trip.
  final whole = stop.arrival == null && stops.length == 1;
  final from = whole ? start : stop.arrival;
  final to = whole ? end : stop.departure ?? stop.arrival;
  final begins = from ?? start, ends = to ?? end;
  if (begins == null || ends == null || day.isBefore(now) || ends.isBefore(day)) return const [];

  final name = city == null ? null : cityContentName(city);
  final before = daysBetween(day, begins);
  final arriving = from != null && before == 0;
  final leaving = to != null && daysBetween(day, to) == 0;
  final staysOver = from == null || to == null || to.isAfter(from);

  // One eSIM serves the whole country: only until the first arrival there.
  final entries = [
    for (final s in stops)
      if (s.iso != null && s.iso == stop.iso) s.arrival ?? start ?? begins,
  ];
  final abroad = stop.iso != null && stop.iso!.toUpperCase() != home?.toUpperCase();
  final esim = abroad && !entries.any((d) => d.isBefore(day)) ? esimUri(stop.iso) : null;

  final found = {
    if (name != null && pages.guides.contains(name)) TripOfferKind.guide: null,
    if (city != null && staysOver && before >= 0 && !_noStays.contains(stop.iso))
      TripOfferKind.stay: stayUri(city, from: from, to: to),
    if (pages.tours[name] case final page? when !(leaving && staysOver)) TripOfferKind.tours: toursUri(page),
    if (esim != null) TripOfferKind.esim: esim,
    if (pages.bags[name] case final slug? when arriving || leaving) TripOfferKind.bags: bagsUri(slug),
  };
  const early = [TripOfferKind.guide, TripOfferKind.stay, TripOfferKind.tours, TripOfferKind.esim];
  const soon = [TripOfferKind.esim, TripOfferKind.bags, TripOfferKind.tours, TripOfferKind.guide, TripOfferKind.stay];
  return [
    for (final k in before > 7 ? early : soon)
      if (found.containsKey(k)) TripOffer(k, name ?? stop.name, found[k]),
  ];
}
