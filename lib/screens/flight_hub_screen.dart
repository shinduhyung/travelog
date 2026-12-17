// lib/screens/flight_hub_screen.dart
//
// The totals, the three travel screens, then one ticket for every statistics
// screen.

import 'package:jidoapp/widgets/new_tag.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:jidoapp/screens/flight_connection_screen.dart';
import 'package:jidoapp/screens/flight_log_list_screen.dart';
import 'package:jidoapp/screens/flight_route_map_screen.dart';
import 'package:jidoapp/screens/login_prompt_screen.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';

// Statistics Screens
import 'package:jidoapp/screens/aircraft_stats_screen.dart';
import 'package:jidoapp/screens/flight_frequency_stats_screen.dart';
import 'package:jidoapp/screens/flight_overview_stats_screen.dart';
import 'package:jidoapp/screens/flight_transfer_stats_screen.dart';
import 'package:jidoapp/screens/purchase_stats_screen.dart';
import 'package:jidoapp/screens/seat_class_stats_screen.dart';

const _ink = Color(0xFF1F2430);
const _grey = Color(0xFF80848F);
const _purple = Color(0xFF5B2BC9);
const _blue = Color(0xFF3B7BF6);
const _orange = Color(0xFFF07B3F);
const _pink = Color(0xFFE5487F);

class FlightHubScreen extends StatelessWidget {
  const FlightHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final airlines = context.watch<AirlineProvider>();
    final airports = {
      for (final a in context.watch<AirportProvider>().allAirports)
        a.iataCode: a,
    };
    final stats = _HubStats.of(airlines, airports);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F5F8),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
            children: [
              _header(context),
              const SizedBox(height: 18),
              _totals(stats),
              const SizedBox(height: 18),
              _travel(context),
              const SizedBox(height: 6),
              ..._tickets(stats),
            ],
          ),
        ),
      ),
    );
  }

  static void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Widget _header(BuildContext context) => Row(
    children: [
      const BackButton(color: _ink),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            tr('Flight Hub'),
            maxLines: 1,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: _ink,
              letterSpacing: -.5,
            ),
          ),
        ),
      ),
      IconButton.filled(
        key: const ValueKey('fhub-add'),
        tooltip: tr('Add flight'),
        style: IconButton.styleFrom(backgroundColor: const Color(0xFF6D4AE0)),
        icon: const Icon(Icons.add, color: Colors.white),
        onPressed: () => _open(context, const AddFlightLogScreen()),
      ),
    ],
  );

  /// The three big numbers, straight on the background.
  Widget _totals(_HubStats s) {
    final number = NumberFormat('#,###');
    Widget figure(IconData icon, Color color, int value, String label) =>
        Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                number.format(value),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                  color: _ink,
                ),
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: _grey),
            ),
          ],
        );
    return Row(
      key: const ValueKey('fhub-totals'),
      children: [
        Expanded(
          flex: 2,
          child: figure(
            Icons.airplanemode_active,
            _purple,
            s.flights,
            tr('Flights'),
          ),
        ),
        Expanded(
          flex: 3,
          child: figure(Icons.public, _blue, s.kilometres, tr('Kilometres')),
        ),
        Expanded(
          flex: 2,
          child: figure(Icons.schedule, _orange, s.hours, tr('Hours')),
        ),
      ],
    );
  }

  Widget _travel(BuildContext context) {
    Widget newIf(bool isNew, Widget child) =>
        isNew ? NewTagged(id: 'flight_logs', top: -7, right: -4, child: child) : child;
    Widget button(
      String key,
      IconData icon,
      Color color,
      String label,
      Widget screen, {
      bool isNew = false,
    }) => Expanded(
      child: newIf(
        isNew,
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: ValueKey(key),
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              if (isNew) NewTags.open('flight_logs');
              _open(context, screen);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
              child: Column(
                children: [
                  Icon(icon, color: color, size: 24),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        button(
          'fhub-logs',
          Icons.airplane_ticket_outlined,
          _purple,
          tr('Flight Logs'),
          const FlightLogListScreen(),
          isNew: true,
        ),
        const SizedBox(width: 10),
        button(
          'fhub-map',
          Icons.public,
          _blue,
          tr('Route Map'),
          const FlightRouteMapScreen(),
        ),
        const SizedBox(width: 10),
        button(
          'fhub-connections',
          Icons.connecting_airports_rounded,
          _pink,
          tr('Connections'),
          const FlightConnectionScreen(),
        ),
      ],
    );
  }

  List<Widget> _tickets(_HubStats s) => [
    _Ticket(
      id: 'overview',
      color: const Color(0xFF4B57C9),
      icon: Icons.explore,
      title: tr('Flight Overview'),
      detail: tr('${s.uniqueRoutes} unique routes'),
      value: '${s.flights}',
      screen: const FlightOverviewStatsScreen(),
    ),
    _Ticket(
      id: 'aircraft',
      color: const Color(0xFF12998A),
      icon: Icons.airplanemode_active,
      title: tr('Aircraft'),
      detail: s.topAircraft == null ? '' : tr('Most: ${s.topAircraft}'),
      value: '${s.aircraftTypes}',
      screen: const AircraftStatsScreen(),
    ),
    _Ticket(
      id: 'transfer',
      color: _orange,
      icon: Icons.swap_horiz,
      title: tr('Transfer'),
      detail: s.longestTransfer == null
          ? ''
          : tr('Longest ${s.longestTransfer}'),
      value: '${s.transfers}',
      screen: const FlightTransferStatsScreen(),
    ),
    _Ticket(
      id: 'frequency',
      color: const Color(0xFF8B5CF6),
      icon: Icons.repeat,
      title: tr('Frequency'),
      detail: s.topRoute ?? '',
      value: '${s.uniqueRoutes}',
      screen: const FlightFrequencyStatsScreen(),
    ),
    _Ticket(
      id: 'purchase',
      color: const Color(0xFFC8951E),
      icon: Icons.credit_card,
      title: tr('Purchase'),
      detail: s.averagePrice == null
          ? ''
          : tr('Avg \$${_money(s.averagePrice!)}'),
      value: s.spent > 0 ? '\$${_money(s.spent)}' : '0',
      screen: const PurchaseStatsScreen(),
    ),
    _Ticket(
      id: 'cabins',
      color: _pink,
      icon: Icons.airline_seat_flat,
      title: tr('Premium Cabins'),
      detail: tr('Business & First'),
      value: '${s.premium}',
      screen: const SeatClassStatsScreen(),
    ),
  ];

  static String _money(double amount) {
    if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(1)}M';
    if (amount >= 1000) return '${(amount / 1000).toStringAsFixed(1)}K';
    return amount.toStringAsFixed(0);
  }
}

class _HubStats {
  int flights = 0, kilometres = 0, hours = 0;
  int uniqueRoutes = 0, aircraftTypes = 0, transfers = 0, premium = 0;
  double spent = 0;
  double? averagePrice;
  String? topAircraft, topRoute, longestTransfer;

  static _HubStats of(AirlineProvider data, Map<String, Airport> airports) {
    final s = _HubStats();
    final logs = data.allFlightLogs.where((log) => !log.isCanceled).toList();
    final totals = FlightTotals.of(logs, airports);
    s.flights = totals.flights;
    s.kilometres = totals.kilometres;
    s.hours = totals.hours;

    final aircraft = <String, int>{};
    final routes = <String>{};
    // Both directions of a pair count together for the busiest route.
    final pairs = <String, int>{};
    for (final log in logs) {
      routes.add('${log.departureIata}-${log.arrivalIata}');
      final ends = [log.departureIata ?? '', log.arrivalIata ?? '']..sort();
      if (ends.every((e) => e.isNotEmpty)) {
        final key = ends.map(flagIata).join(' ↔ ');
        pairs[key] = (pairs[key] ?? 0) + log.times;
      }
      final type = log.aircraft;
      if (type != null && type.isNotEmpty) {
        aircraft[type] = (aircraft[type] ?? 0) + log.times;
      }
      final seat = log.seatClass?.toLowerCase() ?? '';
      if (seat.contains('business') || seat.contains('first')) {
        s.premium += log.times;
      }
    }
    s.uniqueRoutes = routes.length;
    s.aircraftTypes = aircraft.length;
    MapEntry<String, int>? most(Map<String, int> counts) => counts.entries.fold(
      null,
      (a, b) => a == null || b.value > a.value ? b : a,
    );
    s.topAircraft = most(aircraft)?.key;
    final route = most(pairs);
    if (route != null) s.topRoute = '${route.key} ×${route.value}';

    var longest = 0;
    for (final itinerary in data.flightConnections) {
      for (final stop in itinerary.connections) {
        if (stop.type != 'Transfer') continue;
        s.transfers++;
        final minutes = FlightTotals.minutesOf(stop.duration);
        if (minutes > longest) {
          longest = minutes;
          s.longestTransfer = '${minutes ~/ 60}h ${minutes % 60}m';
        }
      }
    }

    var priced = 0;
    for (final p in data.purchases) {
      if (p.isMileage || p.price == null) continue;
      s.spent += p.price!;
      priced++;
    }
    if (priced > 0) s.averagePrice = s.spent / priced;
    return s;
  }
}

/// One statistics screen. Opening it needs a signed-in user.
class _Ticket extends StatelessWidget {
  const _Ticket({
    required this.id,
    required this.color,
    required this.icon,
    required this.title,
    required this.detail,
    required this.value,
    required this.screen,
  });

  final String id, title, detail, value;
  final Color color;
  final IconData icon;
  final Widget screen;

  void _tap(BuildContext context) {
    if (context.read<AuthProvider>().user == null) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const LoginPromptScreen(),
      );
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('fhub-$id'),
        onTap: () => _tap(context),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 52,
                color: color,
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 72),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                        if (detail.isNotEmpty)
                          Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: _grey),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const CustomPaint(size: Size(2, 0), painter: _Perforation()),
              SizedBox(
                width: 92,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: _ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The dashed tear line before the stub.
class _Perforation extends CustomPainter {
  const _Perforation();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFDDDDDD);
    for (var y = 3.0; y < size.height - 3; y += 9) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 5), paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => false;
}
