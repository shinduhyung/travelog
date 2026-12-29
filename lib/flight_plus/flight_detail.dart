// One flight in full: live map, gates, both clocks, when to leave, the
// connection, what the log already knows, and what to expect on arrival.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/flight_plus/airport_page.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/deck_share.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/flight_share.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/overflight.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/visa_data_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/passport_provider.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:provider/provider.dart';

/// Which side of the plane the sun is on, or null at night or when it stands
/// ahead, behind or overhead for most of the way.
({bool left, double share, bool rises, bool sets})? sunSide(LoggedFlight f) {
  final a = f.from, b = f.to;
  final start = f.timing.actualDeparture, end = f.timing.actualArrival;
  if (a == null || b == null || start == null || end == null || !f.timing.exact) {
    return null;
  }
  const steps = 48;
  var left = 0, right = 0, day = 0;
  var rises = false, sets = false;
  double? last;
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    final spot = alongRoute(a, b, t);
    final moment = start.add(end.difference(start) * t);
    final height = sunAltitude(spot.lat, spot.lon, moment);
    if (last != null) {
      if (last < -1 && height >= -1) rises = true;
      if (last >= -1 && height < -1) sets = true;
    }
    last = height;
    if (height < -1) continue;
    day++;
    if (height > 55) continue;
    final side = math.sin(
      sunBearing(spot.lat, spot.lon, moment) - spot.bearing,
    );
    if (side > .3) right++;
    if (side < -.3) left++;
  }
  if (day == 0 || left == right) return null;
  final most = math.max(left, right);
  if (most * 2 < day) return null;
  return (left: left > right, share: most / day, rises: rises, sets: sets);
}

/// Compass direction of the sun in radians, clockwise from north.
double sunBearing(double lat, double lon, DateTime moment) {
  // The sun climbs fastest toward its own bearing: read it off the slope.
  const d = .5;
  final north = sunAltitude(lat + d, lon, moment) - sunAltitude(lat - d, lon, moment);
  final wide = math.max(.05, math.cos(lat * math.pi / 180));
  final east = (sunAltitude(lat, lon + d, moment) - sunAltitude(lat, lon - d, moment)) / wide;
  return math.atan2(east, north);
}

class FlightDetailScreen extends StatefulWidget {
  const FlightDetailScreen({super.key, required this.log, this.now});
  final FlightLog log;
  final DateTime? now;

  @override
  State<FlightDetailScreen> createState() => _FlightDetailScreenState();
}

class _FlightDetailScreenState extends State<FlightDetailScreen> {
  Timer? _tick;
  late FlightLog _log = widget.log;
  List<Overflight>? _under;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    FlightExtras.instance.load();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _edit() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AddFlightLogScreen(initialLog: _log, isEditing: true),
      ),
    );
    if (mounted) setState(() => _under = null);
  }

  Future<void> _calendar(LoggedFlight f) => shareBytes(
    context,
    'travelog_${f.log.flightNumber.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}.ics',
    utf8.encode(icsOf([f], FlightExtras.instance.of, now: _now)),
    mimeType: 'text/calendar',
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final provider = context.watch<AirlineProvider>();
    final airportList = context.watch<AirportProvider>().allAirports;
    final airports = {for (final a in airportList) a.iataCode: a};
    final logs = provider.allFlightLogs;
    // The log may have been edited, or deleted, on the edit screen.
    _log = logs.where((l) => flightKey(l) == flightKey(widget.log)).firstOrNull ?? _log;
    final flight = LoggedFlight(_log, airports);
    final view = FlightView.of(_log, provider.airlines, airports);
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Day.ink,
        body: ListenableBuilder(
          listenable: FlightExtras.instance,
          builder: (context, _) {
            final extra = FlightExtras.instance.of(_log);
            return CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 330 - top.clamp(0, 40),
                  backgroundColor: Day.sheet,
                  surfaceTintColor: Colors.transparent,
                  foregroundColor: Day.text,
                  title: Fit(
                    '${_log.flightNumber}  ${flight.route?.replaceAll('-', ' → ') ?? ''}',
                    dayText(17, weight: FontWeight.w700),
                  ),
                  actions: [
                    IconButton(
                      key: const ValueKey('detail-edit'),
                      tooltip: tr('Edit'),
                      onPressed: _edit,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    const SizedBox(width: 4),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: CustomPaint(
                      painter: DeckMapPainter(
                        skin: dayMap,
                        world: worldPathOf(context),
                        routes: const [],
                        focus: flight.from == null || flight.to == null
                            ? null
                            : (flight.from!, flight.to!),
                        faint: _log.isCanceled,
                        progress: _log.isCanceled
                            ? null
                            : flight.timing.exact
                            ? flight.timing.progressAt(_now)
                            : null,
                        inset: EdgeInsets.fromLTRB(24, top + 56, 24, 24),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    14,
                    14,
                    MediaQuery.paddingOf(context).bottom + 24,
                  ),
                  sliver: SliverList.list(
                    children: [
                      FlightHero(flight: flight, view: view, now: _now),
                      _actions(flight, view),
                      ..._sections(flight, extra, logs, airports),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _actions(LoggedFlight f, FlightView view) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        for (final (key, label, icon, action) in [
          ('detail-calendar', 'Calendar', Icons.event_rounded, f.timing.day == null ? null : () => _calendar(f)),
          ('detail-share', 'Share', Icons.ios_share_rounded, () => _shareCard(f, view)),
          ('detail-seat', 'Seat & notes', Icons.airline_seat_recline_extra_rounded, () => _editExtra(f)),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Material(
                color: Day.tile,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  key: ValueKey(key),
                  borderRadius: BorderRadius.circular(14),
                  onTap: action,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                    child: Column(
                      children: [
                        Icon(icon, size: 21, color: action == null ? Day.line : Day.text),
                        const SizedBox(height: 4),
                        Fit(tr(label), dayText(12.5, color: Day.muted), align: Alignment.center),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Future<void> _shareCard(LoggedFlight f, FlightView view) => showFlightShare(
    context,
    flight: f,
    view: view,
    world: worldPathOf(context),
  );

  Future<void> _editExtra(LoggedFlight f) async {
    final now = FlightExtras.instance.of(f.log);
    final result = await showModalBottomSheet<FlightExtra>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Day.sheet,
      showDragHandle: true,
      builder: (_) => _ExtraSheet(extra: now),
    );
    if (result != null) await FlightExtras.instance.save(f.log, result);
  }

  // ---------------------------------------------------------- sections

  List<Widget> _sections(
    LoggedFlight f,
    FlightExtra extra,
    List<FlightLog> logs,
    Map<String, Airport> airports,
  ) {
    final upcoming = f.timing.isUpcoming(_now) && !f.log.isCanceled;
    final airborne = f.timing.phaseAt(_now) == FlightPhase.airborne;
    final others = [
      for (final l in logs)
        if (flightKey(l) != flightKey(f.log) && !l.isCanceled) LoggedFlight(l, airports),
    ];
    Connection? next;
    for (final o in others) {
      final c = Connection.between(f, o);
      if (c != null && (next == null || c.layover < next.layover)) next = c;
    }
    final history = FlightHistory.of(f, logs, airports, _now);
    return [
      if (extra.seat.isNotEmpty || extra.booking.isNotEmpty || extra.tail.isNotEmpty || f.log.aircraft != null)
        _aircraft(f, extra),
      if (upcoming && !airborne) _leave(f, extra),
      if (next != null) _connection(next),
      if (f.km > 300 && f.from != null && f.to != null) _below(f, airborne),
      if (f.timing.departure != null && f.from != null && f.to != null) _clocks(f),
      if (upcoming) _arrival(f),
      _history(f, history),
    ];
  }

  Widget _section(String title, Widget child, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Day.sheet,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: dayText(17, weight: FontWeight.w700)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );

  Widget _aircraft(LoggedFlight f, FlightExtra extra) {
    final name = f.log.aircraft;
    final sun = sunSide(f);
    return _section(
      tr('Your plane'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (name != null)
            SizedBox(
              height: 104,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFA9CDF5), Color(0xFF5B9BE3)],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                  child: CustomPaint(painter: CraftPainter(name, Pp.violet)),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 24,
            runSpacing: 10,
            children: [
              for (final (label, value) in [
                ('Aircraft', name ?? ''),
                ('Seat', extra.seat),
                ('Cabin', f.log.seatClass == null ? '' : trSeatClass(f.log.seatClass)),
                ('Registration', extra.tail),
                ('Booking', extra.booking),
              ])
                if (value.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(label), style: dayText(12, color: Day.muted)),
                      Text(value, style: dayText(17, weight: FontWeight.w600)),
                    ],
                  ),
            ],
          ),
          if (sun != null) ...[
            const SizedBox(height: 14),
            _tip(
              Icons.wb_sunny_rounded,
              Day.amber,
              sun.left ? tr('Sun on the left side') : tr('Sun on the right side'),
              sun.sets
                  ? tr('Pick that side to watch the sunset.')
                  : sun.rises
                  ? tr('Pick that side to watch the sunrise.')
                  : tr('Pick the other side for shade.'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tip(IconData icon, Color color, String title, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: color, size: 22),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: dayText(15, weight: FontWeight.w600)),
            Text(text, style: dayText(13.5, color: Day.muted)),
          ],
        ),
      ),
    ],
  );

  Widget _leave(LoggedFlight f, FlightExtra extra) {
    final plan = leavePlan(f, extra);
    if (plan.isEmpty) {
      return _section(
        tr('When to leave'),
        Text(
          tr('Add a departure time to see when to leave.'),
          style: dayText(14, color: Day.muted),
        ),
      );
    }
    final moment = _now.toUtc();
    final next = plan.where((p) => p.at.isAfter(moment)).firstOrNull;
    final minutes = extra.travelMinutes ?? 60;
    void change(FlightExtra e) => FlightExtras.instance.save(f.log, e);
    return _section(
      tr('When to leave'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('Travel to airport'), style: dayText(14.5)),
              ),
              IconButton(
                key: const ValueKey('travel-less'),
                tooltip: tr('Less'),
                onPressed: minutes <= 10 ? null : () => change(extra.copyWith(travelMinutes: minutes - 10)),
                icon: const Icon(Icons.remove_circle_outline_rounded),
                color: Day.text,
                disabledColor: Day.line,
              ),
              Text(spanText(Duration(minutes: minutes)), style: dayText(15, weight: FontWeight.w700)),
              IconButton(
                key: const ValueKey('travel-more'),
                tooltip: tr('More'),
                onPressed: minutes >= 360 ? null : () => change(extra.copyWith(travelMinutes: minutes + 10)),
                icon: const Icon(Icons.add_circle_outline_rounded),
                color: Day.text,
                disabledColor: Day.line,
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Text(tr('Checked bag'), style: dayText(14.5))),
              Switch.adaptive(
                value: extra.checkedBag,
                activeTrackColor: Day.violet,
                onChanged: (v) => change(extra.copyWith(checkedBag: v)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final (i, step) in plan.indexed)
            _timelineRow(
              label: tr(step.step.label),
              time: clockText(wallClock(f.from, step.at)),
              done: !step.at.isAfter(moment),
              current: step == next,
              last: i == plan.length - 1,
              note: step == next ? tr('in ${spanText(step.at.difference(moment))}') : null,
            ),
          const SizedBox(height: 6),
          Text(
            tr('Typical times. Your airline and airport may differ.'),
            style: dayText(12.5, color: Day.muted),
          ),
        ],
      ),
    );
  }

  Widget _timelineRow({
    required String label,
    required String time,
    required bool done,
    required bool current,
    required bool last,
    String? note,
  }) {
    final color = current ? Day.violet : (done ? Day.muted : Day.text);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const SizedBox(height: 5),
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done || current ? color : Colors.transparent,
                    border: Border.all(color: color, width: 2),
                  ),
                ),
                if (!last)
                  Expanded(child: Container(width: 2, color: Day.line)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: dayText(14.5, weight: current ? FontWeight.w700 : FontWeight.w500, color: color),
                  ),
                  if (note != null) Text(note, style: dayText(13, color: Day.violet)),
                ],
              ),
            ),
          ),
          Text(time, style: dayText(15, weight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }

  Widget _connection(Connection c) {
    final (label, color) = switch (c.verdict) {
      ConnectionVerdict.missed => (tr('Very short'), Day.red),
      ConnectionVerdict.tight => (tr('Tight'), Day.amber),
      ConnectionVerdict.fair => (tr('Should work'), Day.green),
      ConnectionVerdict.relaxed => (tr('Plenty of time'), Day.green),
    };
    final country = c.arriving.to!.country;
    return _section(
      tr('Connection in ${c.arriving.to!.iataCode}', entities: [c.arriving.to!.iataCode]),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Fit(spanText(c.layover), dayText(34, weight: FontWeight.w800, height: 1)),
              ),
              Text('${c.leaving.log.flightNumber} → ${c.leaving.to?.iataCode ?? ''}', style: dayText(14, color: Day.muted)),
            ],
          ),
          const SizedBox(height: 12),
          ConnectionBar(connection: c),
          const SizedBox(height: 12),
          for (final step in c.steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Container(width: 9, height: 9, color: stepColor(step)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(tr(step.label), style: dayText(14.5))),
                  Text(tr('~${step.minutes} min'), style: dayText(14, color: Day.muted)),
                ],
              ),
            ),
          if (c.entersCountry && _entry(country) != null) ...[
            const SizedBox(height: 6),
            _entry(country)!,
          ],
          const SizedBox(height: 6),
          Text(
            tr('Estimated from your route and terminals. Bags on one ticket often go straight through.'),
            style: dayText(12.5, color: Day.muted),
          ),
        ],
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label, style: dayText(13, weight: FontWeight.w700, color: color)),
      ),
    );
  }

  Widget _below(LoggedFlight f, bool airborne) {
    final world = loadedCountries(context);
    if (world.isEmpty) return const SizedBox.shrink();
    _under ??= overflights(f.from!, f.to!, world);
    final under = _under!;
    if (under.length < 2) return const SizedBox.shrink();
    final at = f.timing.exact ? f.timing.progressAt(_now) : 0.0;
    final Country? here;
    if (airborne) {
      final spot = alongRoute(f.from!, f.to!, at);
      here = countryAt(world, spot.lat, spot.lon);
    } else {
      here = null;
    }
    return _section(
      !airborne
          ? tr('Below the wings')
          : here == null
          ? tr('Now over the sea')
          : tr('Now over ${here.name}', entities: [here.name]),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 9,
            children: [
              for (final o in under)
                Opacity(
                  opacity: airborne && o.to < at && !identical(o.country, here) ? .45 : 1,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flag(o.country.isoA2, width: 23),
                      const SizedBox(width: 6),
                      Text(
                        tr(o.country.name),
                        style: dayText(14, weight: identical(o.country, here) ? FontWeight.w800 : FontWeight.w500),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(tr('On the shortest path. The real route may differ.'), style: dayText(12.5, color: Day.muted)),
        ],
      ),
    );
  }

  Widget _clocks(LoggedFlight f) {
    final shift = f.timing.zoneShift;
    final here = wallClock(f.from, _now), there = wallClock(f.to, _now);
    final hours = shift.inMinutes / 60;
    final text = hours == hours.roundToDouble()
        ? '${hours.abs().round()}'
        : hours.abs().toStringAsFixed(hours * 2 == (hours * 2).roundToDouble() ? 1 : 2);
    return _section(
      tr('Time difference'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final (airport, local) in [(f.from!, here), (f.to!, there)])
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: CustomPaint(painter: ClockFace(local)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Fit(airport.city ?? airport.iataCode, dayText(13, color: Day.muted)),
                            Text(clockText(local), style: dayText(20, weight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            shift == Duration.zero
                ? tr('Same time at both ends.')
                : shift.isNegative
                ? tr('Set your watch back $text hours.')
                : tr('Set your watch forward $text hours.'),
            style: dayText(15, weight: FontWeight.w600),
          ),
          if (shift.inHours.abs() >= 4)
            Text(
              tr('Your body may need about ${jetLagDays(shift)} days to adjust.'),
              style: dayText(13.5, color: Day.muted),
            ),
        ],
      ),
    );
  }

  Widget? _entry(String country) {
    final PassportProvider passport;
    try {
      passport = context.watch<PassportProvider>();
    } on ProviderNotFoundException {
      return null;
    }
    final world = countriesOf(context);
    final iso = world[country];
    final rule = passport.selectedPassportData?.visaRequirements
        .where((v) => v.destinationIsoA3 == iso)
        .firstOrNull;
    if (rule == null || rule.status == VisaStatus.unknown) return null;
    final easy = rule.status == VisaStatus.visaFree || rule.status == VisaStatus.home;
    return _tip(
      easy ? Icons.verified_user_outlined : Icons.assignment_late_outlined,
      easy ? Day.green : Day.amber,
      '${tr(rule.status.label)}${rule.durationText.isEmpty ? '' : ' · ${tr(rule.durationText)}'}',
      '${tr(rule.status.explanation)} ${tr('Check the official source before you fly.')}',
    );
  }

  Widget _arrival(LoggedFlight f) {
    final to = f.to;
    if (to == null) return const SizedBox.shrink();
    final entry = f.international ? _entry(to.country) : null;
    final land = f.timing.arrivalLocal;
    return _section(
      tr('On arrival in ${to.city ?? to.iataCode}', entities: [to.city ?? to.iataCode]),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (land != null && f.timing.exact)
            _tip(
              sunAltitude(to.latitude, to.longitude, f.timing.actualArrival!) > 0
                  ? Icons.light_mode_rounded
                  : Icons.nights_stay_rounded,
              Day.blue,
              tr('Landing at ${clockText(wallClock(to, f.timing.actualArrival!))}'),
              sunAltitude(to.latitude, to.longitude, f.timing.actualArrival!) > 0
                  ? tr('It will be light outside.')
                  : tr('It will be dark outside.'),
            ),
          if (entry != null) ...[const SizedBox(height: 14), entry],
        ],
      ),
      trailing: Flag(to.country, width: 28),
    );
  }

  Widget _history(LoggedFlight f, FlightHistory h) {
    String place(int n) => n == 0 ? tr('First time') : tr(n == 1 ? 'Flown once before' : 'Flown $n times before');
    final late = h.airline.delayShare;
    return _section(
      tr('Your history'),
      Column(
        children: [
          for (final (icon, label, value, topic) in [
            if (f.log.airlineName != null && f.log.airlineName != 'Unknown')
              (Icons.airlines_rounded, f.log.airlineName!, place(h.airline.flights), LogTopic.airline),
            if (f.log.departureIata != null)
              (Icons.flight_takeoff_rounded, f.log.departureIata!, place(h.departure.flights), LogTopic.airport),
            if (f.log.arrivalIata != null)
              (Icons.flight_land_rounded, f.log.arrivalIata!, place(h.destination.flights), LogTopic.airport),
            if (f.pair != null) (Icons.route_rounded, f.pair!, place(h.route.flights), LogTopic.route),
            if (f.log.aircraft != null)
              (Icons.flight_rounded, f.log.aircraft!, place(h.aircraft.flights), LogTopic.aircraft),
            if (h.airline.flights >= 3)
              (
                Icons.schedule_rounded,
                tr('Late flights with this airline'),
                '${(late * 100).round()}%',
                null,
              ),
          ])
            InkWell(
              onTap: topic == null
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => LogTopicScreen(topic: topic, name: label, now: widget.now),
                      ),
                    ),
              child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Icon(icon, size: 19, color: Day.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: dayText(14.5)),
                  ),
                  const SizedBox(width: 10),
                  Text(value, style: dayText(14, weight: FontWeight.w600, color: Day.muted)),
                  if (topic != null)
                    const Icon(Icons.chevron_right_rounded, size: 18, color: Day.muted),
                ],
              ),
            ),
            ),
        ],
      ),
    );
  }
}

Color stepColor(ConnectionStep step) => switch (step) {
  ConnectionStep.deplane => Day.blue,
  ConnectionStep.passport => Day.violet,
  ConnectionStep.bags => const Color(0xFFFF8A5B),
  ConnectionStep.terminal => const Color(0xFF3FD6C6),
  ConnectionStep.security => const Color(0xFFFF6FB1),
  ConnectionStep.walk => Day.green,
};

/// The layover as a bar, filled with what has to be done in it.
class ConnectionBar extends StatelessWidget {
  const ConnectionBar({super.key, required this.connection});
  final Connection connection;

  @override
  Widget build(BuildContext context) {
    final all = math.max(connection.needed, connection.available.inMinutes);
    final spare = all - connection.needed;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 14,
        child: Row(
          children: [
            for (final step in connection.steps)
              Expanded(flex: step.minutes, child: ColoredBox(color: stepColor(step), child: const SizedBox.expand())),
            if (spare > 0) Expanded(flex: spare, child: const ColoredBox(color: Day.line, child: SizedBox.expand())),
          ],
        ),
      ),
    );
  }
}

class ClockFace extends CustomPainter {
  ClockFace(this.time);
  final DateTime time;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    final day = time.hour >= 6 && time.hour < 18;
    final ink = day ? Day.text : Colors.white;
    canvas.drawCircle(c, r, Paint()..color = day ? const Color(0xFFFFE9B0) : const Color(0xFF2B3150));
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      canvas.drawCircle(
        c + Offset(math.sin(a), -math.cos(a)) * (r * .8),
        i % 3 == 0 ? 1.5 : .8,
        Paint()..color = ink.withValues(alpha: .6),
      );
    }
    void hand(double turn, double length, double width) => canvas.drawLine(
      c,
      c + Offset(math.sin(turn), -math.cos(turn)) * (r * length),
      Paint()
        ..color = ink
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    hand((time.hour % 12 + time.minute / 60) * math.pi / 6, .48, 2.8);
    hand(time.minute * math.pi / 30, .7, 1.8);
  }

  @override
  bool shouldRepaint(ClockFace old) => old.time.minute != time.minute || old.time.hour != time.hour;
}

final _isoMaps = Expando<Map<String, String>>();

/// Two-letter to three-letter country codes from the loaded map.
Map<String, String> countriesOf(BuildContext context) {
  final all = loadedCountries(context);
  if (all.isEmpty) return const {};
  return _isoMaps[all] ??= {for (final c in all) c.isoA2: c.isoA3};
}

/// The big status card at the top of a flight.
class FlightHero extends StatelessWidget {
  const FlightHero({
    super.key,
    required this.flight,
    required this.view,
    required this.now,
    this.onTap,
  });
  final LoggedFlight flight;
  final FlightView view;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = flight.timing;
    final status = dayPhase(t, now);
    final phase = t.phaseAt(now);
    final moment = now.toUtc();
    final depNow = (t.from != null || t.to != null)
        ? wallClock(t.from ?? t.to, moment)
        : now.toLocal();
    final (String big, String small) = switch (phase) {
      _ when t.day == null => (view.flightNo, tr('Date unknown')),
      FlightPhase.cancelled => (tr('Cancelled'), ''),
      FlightPhase.airborne => (
        spanText(t.actualArrival!.difference(moment)),
        tr('until landing'),
      ),
      FlightPhase.landed => (
        t.arrivalEstimated && !t.exact
            ? dateFormat('d MMM y', DateFormat.yMMMd, dateLocale(context)).format(t.day!)
            : clockText(wallClock(t.to ?? t.from, t.actualArrival!)),
        t.exact ? tr('landed') : tr('flown'),
      ),
      _ when !t.exact => (
        phase == FlightPhase.today
            ? tr('Today')
            : spanText(
                Duration(days: DateTime.utc(t.day!.year, t.day!.month, t.day!.day).difference(DateTime.utc(depNow.year, depNow.month, depNow.day)).inDays),
              ),
        phase == FlightPhase.today ? '' : tr('until departure'),
      ),
      _ => (
        spanText(t.actualDeparture!.difference(moment)),
        tr('until departure'),
      ),
    };
    // Violet as on the ticket in the menu; delays and cancellations stand out.
    final band = status.color == Day.red || status.color == Day.amber ? status.color : Day.violet;
    return Material(
      color: Day.sheet,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              color: band,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Row(
                children: [
                  _Pulse(color: Colors.white, live: phase == FlightPhase.airborne || phase == FlightPhase.boarding),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Fit(status.text, dayText(14.5, weight: FontWeight.w700, color: Colors.white)),
                  ),
                  const SizedBox(width: 8),
                  if (t.day != null)
                    Text(
                      dateFormat('EEE d MMM', DateFormat.MMMEd, dateLocale(context)).format(t.day!),
                      style: dayText(13.5, weight: FontWeight.w700, color: Colors.white),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      AirlineLogo(view, height: 19, chip: true),
                      const SizedBox(width: 10),
                      Expanded(flex: 2, child: Fit(view.flightNo, dayText(15, color: Day.muted))),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Fit(big, dayText(25, weight: FontWeight.w800, height: 1.1), align: Alignment.centerRight),
                            if (small.isNotEmpty)
                              Fit(small, dayText(12.5, color: Day.muted), align: Alignment.centerRight),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _end(true)),
                      const SizedBox(width: 12),
                      Expanded(child: _end(false)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FlightTrack(progress: phase == FlightPhase.landed ? 1 : (t.exact ? t.progressAt(now) : 0), color: band),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: Fit(
                          [
                            if (flight.minutes > 0) spanText(Duration(minutes: flight.minutes)),
                            if (flight.km > 0) distanceText(flight.km),
                          ].join(' · '),
                          dayText(13, color: Day.muted),
                        ),
                      ),
                      if (t.zoneShift != Duration.zero)
                        Text(
                          'UTC${_signed(offsetAt(t.to, t.arrival!))}',
                          style: dayText(13, color: Day.muted),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _signed(Duration d) {
    final m = d.inMinutes.abs();
    return '${d.isNegative ? '−' : '+'}${m ~/ 60}${m % 60 == 0 ? '' : ':${(m % 60).toString().padLeft(2, '0')}'}';
  }

  Widget _end(bool leaving) {
    final t = flight.timing;
    final airport = leaving ? t.from : t.to;
    final clockAirport = airport ?? (leaving ? t.to : t.from);
    final code = (leaving ? flight.log.departureIata : flight.log.arrivalIata) ?? '---';
    final planned = leaving ? t.departure : t.arrival;
    final shown = t.exact && (leaving || !t.arrivalEstimated || t.arrival != null);
    final real = planned?.add(t.delay);
    final terminal = terminalName(leaving ? flight.log.departureTerminal : flight.log.arrivalTerminal);
    final gate = leaving ? flight.log.departureGate : flight.log.arrivalGate;
    final align = leaving ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    final side = leaving ? Alignment.centerLeft : Alignment.centerRight;
    return Column(
      crossAxisAlignment: align,
      children: [
        Fit(code, dayText(36, weight: FontWeight.w800, height: 1), align: side),
        const SizedBox(height: 2),
        Fit(airport?.city ?? airport?.name ?? '', dayText(13.5, color: Day.muted), align: side),
        const SizedBox(height: 7),
        if (shown)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: side,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${!leaving && t.arrivalEstimated ? '~' : ''}${clockText(wallClock(clockAirport, real!))}',
                    style: dayText(20, weight: FontWeight.w700, color: t.delay > Duration.zero ? Day.amber : Day.green),
                  ),
                  if (!leaving && t.dayShift != 0)
                    TextSpan(
                      text: ' ${t.dayShift > 0 ? '+' : '−'}${t.dayShift.abs()}',
                      style: dayText(13, weight: FontWeight.w700, color: Day.amber),
                    ),
                  if (t.delay > Duration.zero)
                    TextSpan(
                      text: '  ${clockText(wallClock(clockAirport, planned!))}',
                      style: dayText(14, color: Day.muted).copyWith(decoration: TextDecoration.lineThrough),
                    ),
                ],
              ),
              maxLines: 1,
            ),
          ),
        if (terminal.isNotEmpty || (gate ?? '').isNotEmpty) ...[
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: side,
            child: GateSign(terminal: terminal, gate: gate ?? ''),
          ),
        ],
      ],
    );
  }
}

/// Airport signage: terminal and gate on yellow.
class GateSign extends StatelessWidget {
  const GateSign({super.key, required this.terminal, required this.gate});
  final String terminal, gate;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (terminal.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Day.line,
              borderRadius: BorderRadius.horizontal(
                left: const Radius.circular(6),
                right: Radius.circular(gate.isEmpty ? 6 : 0),
              ),
            ),
            // Named terminals such as "MAIN" stand alone.
            child: Text(terminal.startsWith(RegExp(r'\d')) || terminal.length == 1 ? 'T$terminal' : terminal, style: dayText(14, weight: FontWeight.w700)),
          ),
        if (gate.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Deck.amber,
              borderRadius: BorderRadius.horizontal(
                left: Radius.circular(terminal.isEmpty ? 6 : 0),
                right: const Radius.circular(6),
              ),
            ),
            child: Text(gate, style: dayText(14, weight: FontWeight.w800, color: Day.text)),
          ),
      ],
    ),
  );
}

/// The way flown so far, with the plane at its head.
class FlightTrack extends StatelessWidget {
  const FlightTrack({super.key, required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${(progress * 100).round()}%',
    child: SizedBox(
      height: 22,
      width: double.infinity,
      child: CustomPaint(painter: _TrackPainter(progress, color)),
    ),
  );
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.progress, this.color);
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final x = 11 + (size.width - 22) * progress;
    final line = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(2, y), Offset(size.width - 2, y), line..color = Day.line);
    if (progress > 0) canvas.drawLine(Offset(2, y), Offset(x, y), line..color = color);
    if (progress >= 1) return;
    canvas.translate(x, y);
    canvas.rotate(math.pi / 2);
    canvas.drawPath(
      topPlane(24),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = Day.sheet,
    );
    canvas.drawPath(topPlane(24), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrackPainter old) => old.progress != progress || old.color != color;
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.color, required this.live});
  final Color color;
  final bool live;
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Pulse old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final move = widget.live && !MediaQuery.disableAnimationsOf(context);
    if (move && !_c.isAnimating) _c.repeat();
    if (!move) {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 16,
    height: 16,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 8 + 8 * _c.value,
            height: 8 + 8 * _c.value,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: .45 * (1 - _c.value)),
            ),
          ),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
          ),
        ],
      ),
    ),
  );
}

class _ExtraSheet extends StatefulWidget {
  const _ExtraSheet({required this.extra});
  final FlightExtra extra;
  @override
  State<_ExtraSheet> createState() => _ExtraSheetState();
}

class _ExtraSheetState extends State<_ExtraSheet> {
  late final _fields = [
    for (final v in [widget.extra.seat, widget.extra.tail, widget.extra.booking]) TextEditingController(text: v),
  ];

  @override
  void dispose() {
    for (final f in _fields) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Seat & notes'), style: dayText(20, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          for (final (i, label, hint) in const [
            (0, 'Seat', '12A'),
            (1, 'Registration', 'HL8250'),
            (2, 'Booking', 'ABC123'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                key: ValueKey('extra-$i'),
                controller: _fields[i],
                style: dayText(17),
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                maxLength: 12,
                decoration: InputDecoration(
                  counterText: '',
                  labelText: tr(label),
                  hintText: hint,
                  labelStyle: dayText(15, color: Day.muted),
                  hintStyle: dayText(17, color: Day.line),
                  filled: true,
                  fillColor: Day.tile,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
            ),
          Text(tr('Saved on this phone only.'), style: dayText(13, color: Day.muted)),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              key: const ValueKey('extra-save'),
              style: FilledButton.styleFrom(backgroundColor: Day.violet, foregroundColor: Colors.white),
              onPressed: () {
                String v(int i) => _fields[i].text.trim().toUpperCase();
                Navigator.pop(context, widget.extra.copyWith(seat: v(0), tail: v(1), booking: v(2)));
              },
              child: Text(tr('Save')),
            ),
          ),
        ],
      ),
    ),
  );
}
