import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/new_tag.dart';
import 'package:jidoapp/widgets/flight_log_delete.dart';
// lib/screens/flight_log_list_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/widgets/flight_design/design_picker.dart';
import 'package:jidoapp/widgets/flight_design/flight_design_prefs.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';
import 'package:jidoapp/widgets/flight_design/log_designs.dart';
import 'package:jidoapp/screens/add_flight_log_screen.dart';
import 'package:provider/provider.dart';

class FlightLogListScreen extends StatefulWidget {
  final String? highlightLogId;

  const FlightLogListScreen({super.key, this.highlightLogId});

  @override
  State<FlightLogListScreen> createState() => _FlightLogListScreenState();
}

class _FlightLogListScreenState extends State<FlightLogListScreen> {
  final GlobalKey _targetKey = GlobalKey();
  bool _hasScrolled = false;
  bool _deleteMode = false;
  bool _compactView = false;

  /// The wallet pass the user pulled out of the stack.
  String? _openPass;

  Map<String, Airport> _airports = const {};
  List<Airport>? _airportSource;

  @override
  void initState() {
    super.initState();
    FlightDesignPrefs.load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.highlightLogId != null && _targetKey.currentContext != null) {
        if (!_hasScrolled) {
          Scrollable.ensureVisible(
            _targetKey.currentContext!,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
            alignment: 0.2,
          );
          _hasScrolled = true;
        }
      }
    });
  }

  Map<String, Airport> _airportsByCode(BuildContext context) {
    final List<Airport> all;
    try {
      all = context.watch<AirportProvider>().allAirports;
    } on ProviderNotFoundException {
      return const {};
    }
    if (!identical(all, _airportSource) || _airports.isEmpty) {
      _airportSource = all;
      _airports = {for (final a in all) a.iataCode: a};
    }
    return _airports;
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return ValueListenableBuilder<FlightLogStyle>(
      valueListenable: FlightDesignPrefs.log,
      // Subscribing (or lapsing) changes which saved design may be drawn.
      builder: (context, _, _) => ListenableBuilder(
        listenable: SubscriptionService.instance,
        builder: (context, _) =>
            _buildScreen(context, FlightDesignPrefs.shownLog),
      ),
    );
  }

  Widget _buildScreen(BuildContext context, FlightLogStyle style) {
    final dark = isDarkLog(style) && !_compactView;
    final onBackground = dark ? Colors.white : const Color(0xFF1F2430);
    return Scaffold(
      backgroundColor: _compactView
          ? Colors.grey.shade100
          : logBackground(style),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 6),
              child: Row(
                children: [
                  BackButton(color: onBackground),
                  Expanded(
                    // Shrinks rather than cuts off beside the four buttons.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        tr('Flight Logs'),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: onBackground,
                        ),
                      ),
                    ),
                  ),
                  NewTagged(
                    id: 'flight_log_design',
                    top: -3,
                    right: -8,
                    child: _headerButton(
                      key: const ValueKey('flight-log-design'),
                      icon: Icons.palette_outlined,
                      tooltip: tr('Design'),
                      onPressed: () {
                        NewTags.open('flight_log_design');
                        _pickDesign(context);
                      },
                    ),
                  ),
                  _headerButton(
                    key: const ValueKey('flight-delete-mode'),
                    icon: Icons.close_rounded,
                    tooltip: tr(
                      _deleteMode ? 'Finish deleting' : 'Delete flights',
                    ),
                    onPressed: () => setState(() => _deleteMode = !_deleteMode),
                    background: _deleteMode
                        ? Colors.red.shade600
                        : Colors.white,
                    foreground: _deleteMode
                        ? Colors.white
                        : Colors.red.shade600,
                  ),
                  _headerButton(
                    key: const ValueKey('flight-view-toggle'),
                    icon: _compactView
                        ? Icons.view_agenda_rounded
                        : Icons.view_list_rounded,
                    tooltip: tr(_compactView ? 'Ticket view' : 'Compact list'),
                    onPressed: () =>
                        setState(() => _compactView = !_compactView),
                  ),
                  _headerButton(
                    key: const ValueKey('flight-add'),
                    icon: Icons.add,
                    tooltip: tr('Add flight'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddFlightLogScreen(),
                      ),
                    ),
                    background: Colors.deepPurple.shade600,
                    foreground: Colors.white,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Consumer<AirlineProvider>(
                builder: (context, provider, child) {
                  if (provider.isLoading) {
                    return Center(
                      child: CircularProgressIndicator(
                        color: Colors.deepPurple.shade700,
                      ),
                    );
                  }

                  if (provider.allFlightLogs.isEmpty) {
                    return Center(
                      child: Text(
                        tr(
                          'No flight logs yet.\nTap the + button below to add one!',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                    );
                  }

                  final items = _buildItems(context, provider, style);

                  // 렌더링 후 스크롤 로직 트리거
                  if (widget.highlightLogId != null && !_hasScrolled) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (_targetKey.currentContext != null) {
                        Scrollable.ensureVisible(
                          _targetKey.currentContext!,
                          duration: const Duration(milliseconds: 600),
                          curve: Curves.easeInOut,
                          alignment: 0.2,
                        );
                        _hasScrolled = true;
                      }
                    });
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.only(top: 4, bottom: 24),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      return items[index];
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One of the four round buttons at the top right.
  Widget _headerButton({
    Key? key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Color background = Colors.white,
    Color? foreground,
  }) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Tooltip(
      message: tooltip,
      child: Material(
        key: key,
        color: background,
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 20,
              color: foreground ?? Colors.deepPurple.shade600,
            ),
          ),
        ),
      ),
    ),
  );

  /// Connected trips and single flights, newest first.
  List<Widget> _buildItems(
    BuildContext context,
    AirlineProvider provider,
    FlightLogStyle style,
  ) {
    final airports = _airportsByCode(context);
    final allLogs = provider.allFlightLogs;
    final logMap = {for (var log in allLogs) log.id: log};
    FlightView view(FlightLog log) =>
        FlightView.of(log, provider.airlines, airports);

    final trips = <(List<FlightView>, List<ConnectionInfo>)>[];
    final connectedIds = <String>{};
    for (final itinerary in provider.flightConnections) {
      final flights = <FlightView>[];
      for (final id in itinerary.flightLogIds) {
        final log = logMap[id];
        if (log != null) {
          flights.add(view(log));
          connectedIds.add(id);
        }
      }
      if (flights.isNotEmpty) trips.add((flights, itinerary.connections));
    }
    for (final log in allLogs) {
      if (!connectedIds.contains(log.id)) trips.add(([view(log)], const []));
    }
    DateTime dateOf((List<FlightView>, List<ConnectionInfo>) trip) =>
        trip.$1.first.day ?? DateTime(0);
    trips.sort((a, b) => dateOf(b).compareTo(dateOf(a)));

    final compact = _compactView;
    final dark = !compact && isDarkLog(style);
    final grouped = !compact && style == FlightLogStyle.itinerary;
    final stacked = !compact && style == FlightLogStyle.wallet;
    final flush =
        !compact &&
        (style == FlightLogStyle.board || style == FlightLogStyle.logbook);
    final gap = EdgeInsets.symmetric(
      horizontal: flush && style == FlightLogStyle.board ? 0 : 16,
      vertical: stacked || flush ? 0 : 6,
    );

    var openId = _openPass ?? widget.highlightLogId;
    if (openId == null || !logMap.containsKey(openId)) {
      openId = trips.first.$1.first.log.id;
    }
    var seen = 0;
    final total = trips.fold<int>(0, (sum, t) => sum + t.$1.length);

    Widget card(FlightView f) {
      final isLast = ++seen == total;
      return _buildFlightItem(
        context,
        f.log,
        compact
            ? _buildCompactFlight(context, f)
            : FlightCard(
                style: style,
                flight: f,
                onOpen: () => _openLog(context, f.log),
                expanded: f.log.id == openId,
                onExpand: () => setState(() => _openPass = f.log.id),
                last: isLast,
              ),
      );
    }

    return [
      for (final (flights, connections) in trips)
        Padding(
          padding: gap,
          child: grouped
              ? ItineraryCard(
                  flights: flights,
                  connections: connections,
                  onOpen: (f) => _openLog(context, f.log),
                  wrap: (f, leg) => _buildFlightItem(context, f.log, leg),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < flights.length; i++) ...[
                      card(flights[i]),
                      if (i < connections.length && i < flights.length - 1)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: stacked ? 6 : 8,
                            horizontal: 4,
                          ),
                          child: TransferLine(connections[i], dark: dark),
                        ),
                    ],
                  ],
                ),
        ),
    ];
  }

  void _openLog(BuildContext context, FlightLog log) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => AddFlightLogScreen(initialLog: log, isEditing: true),
    ),
  );

  Future<void> _pickDesign(BuildContext context) async {
    final provider = context.read<AirlineProvider>();
    final airports = _airports;
    final logs = provider.allFlightLogs;
    // Previews use the user's newest flight that has a route.
    final sample = logs.firstWhere(
      (l) => l.departureIata != null && l.arrivalIata != null,
      orElse: () => FlightLog(
        flightNumber: 'KE901',
        date: '2026-11-14',
        airlineCode: 'KE',
        airlineName: 'Korean Air',
        departureIata: 'ICN',
        arrivalIata: 'CDG',
        scheduledDepartureTime: '13:05',
        scheduledArrivalTime: '19:00',
        duration: '13h 55m',
        seatClass: 'Business',
      ),
    );
    final flight = FlightView.of(sample, provider.airlines, airports);
    final picked = await showDesignPicker(
      context,
      labels: [for (final s in FlightLogStyle.values) s.label],
      selected: FlightDesignPrefs.shownLog.index,
      isLocked: (i) =>
          FlightDesignPrefs.isLogLocked(FlightLogStyle.values[i]),
      previewSize: const Size(360, 440),
      preview: (context, index) =>
          LogDesignPreview(style: FlightLogStyle.values[index], flight: flight),
    );
    if (picked == null || !mounted) return;
    if (_compactView) setState(() => _compactView = false);
    await FlightDesignPrefs.setLog(FlightLogStyle.values[picked]);
  }

  Widget _buildFlightItem(BuildContext context, FlightLog log, Widget child) =>
      KeyedSubtree(
        key: widget.highlightLogId == log.id ? _targetKey : null,
        child: Stack(
          key: ValueKey('flight-item-${log.id}'),
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: EdgeInsets.only(
                top: _deleteMode ? 12 : 0,
                right: _deleteMode ? 12 : 0,
              ),
              child: IgnorePointer(ignoring: _deleteMode, child: child),
            ),
            if (_deleteMode)
              Positioned(
                top: 0,
                right: 0,
                child: IconButton.filled(
                  key: ValueKey('delete-flight-${log.id}'),
                  tooltip: tr('Delete flight'),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.red.shade600,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(40, 40),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => deleteFlightLog(context, log),
                ),
              ),
          ],
        ),
      );

  Widget _buildCompactFlight(BuildContext context, FlightView f) {
    final log = f.log;
    final details = [
      if (log.date != 'Unknown') log.date,
      if (f.flightNo != '-') f.flightNo,
      if (log.airlineName != null) log.airlineName!,
    ];
    return Material(
      color: f.isPremiumCabin ? f.cabinTint : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: f.isPremiumCabin
            ? BorderSide(color: f.cabinColor, width: 2)
            : const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: ValueKey('compact-flight-${log.id}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: f.color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            log.isCanceled
                ? Icons.flight_land_rounded
                : Icons.flight_takeoff_rounded,
            color: f.ink,
            size: 22,
          ),
        ),
        title: Text(
          '${flagIata(log.departureIata, "—")} → ${flagIata(log.arrivalIata, "—")}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              details.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
            if (f.cabin != Cabin.economy || f.cancelled || f.delay != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 6,
                  children: [CabinBadge(f), StatusTag(f)],
                ),
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right_rounded, size: 20),
        onTap: () => _openLog(context, log),
      ),
    );
  }
}
