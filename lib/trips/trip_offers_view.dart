import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jidoapp/calendar/calendar_data.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/services/affiliate_click.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_offers.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/widgets/affiliate_seen.dart';
import 'package:jidoapp/widgets/city_report_screen.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// The screen a link was seen and tapped on.
const tripOfferSource = 'trip_detail', calendarOfferSource = 'calendar_day';

@visibleForTesting
Future<bool> Function(Uri uri)? debugOpenOffer;

Future<void> openOffer(BuildContext context, TripOffer offer, String source) async {
  final uri = offer.uri;
  if (uri == null) return openCityReport(context, offer.city);
  final messenger = ScaffoldMessenger.maybeOf(context);
  var opened = false;
  try {
    opened = await (debugOpenOffer?.call(uri) ?? launchUrl(uri, mode: LaunchMode.externalApplication));
  } catch (_) {}
  if (opened) {
    AffiliateClick.log(uri, city: offer.city, source: source);
  } else {
    messenger?.showSnackBar(SnackBar(content: Text(tr('Could not open the link.'))));
  }
}

IconData _icon(TripOfferKind k) => switch (k) {
  TripOfferKind.guide => Icons.map_outlined,
  TripOfferKind.stay => Icons.bed_outlined,
  TripOfferKind.tours => Icons.confirmation_number_outlined,
  TripOfferKind.esim => Icons.sim_card_outlined,
  TripOfferKind.bags => Icons.luggage_outlined,
};

String _name(TripOfferKind k) => switch (k) {
  TripOfferKind.guide => tr('City guide'),
  TripOfferKind.stay => tr('Places to stay'),
  TripOfferKind.tours => tr('Tours and activities'),
  TripOfferKind.esim => tr('Travel eSIM'),
  TripOfferKind.bags => tr('Luggage storage'),
};

String _partner(TripOfferKind k) => switch (k) {
  TripOfferKind.guide => tr('Itineraries, getting around, costs, weather and hotels'),
  TripOfferKind.stay => 'Hotels.com',
  TripOfferKind.tours => 'GetYourGuide',
  TripOfferKind.esim => 'Airalo',
  TripOfferKind.bags => 'Bounce',
};

List<TripOffer> _offers(BuildContext context, OfferPages pages, TripStop stop, List<TripStop> stops,
    DateTime? start, DateTime? end, DateTime day, DateTime today) {
  final places = context.tripPlaces;
  return tripOffers(
    stop: stop,
    stops: stops,
    start: start,
    end: end,
    day: day,
    today: today,
    city: places.city(stop.name, stop.iso),
    pages: pages,
    home: places.country(context.read<CountryProvider>().homeCountryIsoA3)?.isoA2,
  );
}

Widget _seen(TripOffer o, Widget child) => o.uri == null ? child : AffiliateSeen(url: '${o.uri}', child: child);

/// Reads the partner pages, once, and only for a trip that is not over.
class _WithPages extends StatelessWidget {
  const _WithPages(this.builder);
  final Widget Function(BuildContext context, OfferPages pages) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<OfferPages>(
    future: OfferPages.load(),
    initialData: OfferPages.loaded,
    builder: (context, snap) => snap.data == null ? const SizedBox.shrink() : builder(context, snap.data!),
  );
}

/// "Before you go" on the page of a trip: one city at a time.
class TripOffersSection extends StatefulWidget {
  const TripOffersSection({super.key, required this.facts, this.today});

  final TripFacts facts;
  final DateTime? today;

  @override
  State<TripOffersSection> createState() => _TripOffersSectionState();
}

class _TripOffersSectionState extends State<TripOffersSection> {
  String? _chosen;

  static String _key(TripStop s) => '${s.name}|${s.iso}|${s.arrival}';

  @override
  Widget build(BuildContext context) {
    final f = widget.facts;
    final today = dayOnly(widget.today ?? DateTime.now());
    if (f.start == null || (f.end ?? f.start!).isBefore(today)) return const SizedBox.shrink();
    return _WithPages((context, pages) {
      final all = [
        for (final s in f.stops)
          if (_offers(context, pages, s, f.stops, f.start, f.end, today, today) case final o when o.isNotEmpty) (s, o),
      ];
      if (all.isEmpty) return const SizedBox.shrink();
      final (stop, offers) = all.firstWhere((e) => _key(e.$1) == _chosen, orElse: () => all.first);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 36, 20, 12),
            child: Text(tr(f.start!.isAfter(today) ? 'Before you go' : 'On this trip'), style: TripText.section),
          ),
          if (all.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Row(
                children: [
                  for (final (s, _) in all)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(placeName(s.name)),
                        selected: identical(s, stop),
                        onSelected: (_) => setState(() => _chosen = _key(s)),
                        showCheckmark: false,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        backgroundColor: tripPaper,
                        selectedColor: tripInk,
                        labelStyle: TripText.meta.copyWith(color: identical(s, stop) ? Colors.white : tripInk),
                      ),
                    ),
                ],
              ),
            ),
          // Each city is its own visit.
          AffiliateSeenScope(
            key: ValueKey(_key(stop)),
            city: offers.first.city,
            source: tripOfferSource,
            child: Column(
              children: [
                for (final o in offers)
                  _seen(o, ListTile(
                    onTap: () => openOffer(context, o, tripOfferSource),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(color: tripPaper, borderRadius: BorderRadius.circular(13)),
                      child: Icon(_icon(o.kind), color: tripInk, size: 21),
                    ),
                    title: Text(_name(o.kind), style: TripText.button.copyWith(color: tripInk)),
                    subtitle: Text(
                      [
                        _partner(o.kind),
                        if (o.kind == TripOfferKind.stay && stop.arrival != null) tripSpan(stop.arrival!, stop.departure),
                      ].join('  ·  '),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TripText.meta,
                    ),
                    trailing: Icon(
                      o.uri == null ? Icons.chevron_right_rounded : Icons.north_east_rounded,
                      size: o.uri == null ? 24 : 18,
                      color: const Color(0xFFA9B3C0),
                    ),
                  )),
              ],
            ),
          ),
          if (offers.any((o) => o.uri != null))
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Text(
                tr('We may earn a commission from bookings made through links in this app, at no extra cost to you.'),
                style: TripText.label,
              ),
            ),
        ],
      );
    });
  }
}

/// Up to three small buttons under a trip on the chosen day of the calendar.
class CalendarOffers extends StatelessWidget {
  const CalendarOffers({super.key, required this.trip, required this.day, required this.skin, required this.today});

  final CalTrip trip;
  final CalDay day;
  final CalSkin skin;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    if (trip.stops.isEmpty || day.date.isBefore(dayOnly(today))) return const SizedBox.shrink();
    final here = identical(day.stay?.trip, trip) ? day.stay!.stop : trip.stops.length == 1 ? trip.stops.first : null;
    final left = [
      for (final s in trip.stops)
        if (!identical(s, here) && s.departure != null && dayId(s.departure!) == dayId(day.date)) s,
    ];
    if (here == null && left.isEmpty) return const SizedBox.shrink();
    return _WithPages((context, pages) {
      List<TripOffer> of(TripStop s) => _offers(context, pages, s, trip.stops, trip.start, trip.end, day.date, today);
      final offers = here == null ? <TripOffer>[] : of(here);
      // Moving on: the bags wait in the city being left.
      if (left.isNotEmpty) {
        final bags = of(left.first).where((o) => o.kind == TripOfferKind.bags).firstOrNull;
        if (bags != null) offers..removeWhere((o) => o.kind == TripOfferKind.bags)..insert(0, bags);
      }
      if (offers.isEmpty) return const SizedBox.shrink();
      final shown = offers.take(3).toList();
      final city = shown.last.city;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AffiliateSeenScope(
              key: ValueKey(city),
              city: city,
              source: calendarOfferSource,
              child: Wrap(spacing: 8, children: [for (final o in shown) _chip(context, o, city)]),
            ),
            if (shown.any((o) => o.uri != null))
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 4, top: 2),
                child: Text(tr('Includes partner links'), style: TripText.label.copyWith(color: skin.muted)),
              ),
          ],
        ),
      );
    });
  }

  Widget _chip(BuildContext context, TripOffer o, String city) {
    final chip = _seen(
      o,
      ActionChip(
        onPressed: () => openOffer(context, o, calendarOfferSource),
        avatar: Icon(_icon(o.kind), size: 17, color: skin.accent),
        label: Text(_name(o.kind)),
        tooltip: '${placeName(o.city)} · ${_partner(o.kind)}',
        labelStyle: TripText.meta.copyWith(color: skin.ink),
        backgroundColor: skin.card,
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
    );
    // Views are counted by city, and this one is of the city being left.
    return o.city == city ? chip : AffiliateSeenScope(city: o.city, source: calendarOfferSource, child: chip);
  }
}
