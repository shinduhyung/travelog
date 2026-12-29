import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/widgets/new_tag.dart';
import 'package:jidoapp/widgets/flight_log_delete.dart';
// lib/screens/flight_log_list_screen.dart

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_share.dart';
import 'package:jidoapp/flight_plus/departure_board.dart';
import 'package:jidoapp/flight_plus/flight_detail.dart';
import 'package:jidoapp/flight_plus/flight_import.dart' show csvOf;
import 'package:jidoapp/flight_plus/flight_plus.dart';
import 'package:jidoapp/flight_plus/flight_row.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/flight_plus/import_screen.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart' show LoggedFlight, showMiles;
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
  final ScrollController _scroll = ScrollController();
  bool _hasScrolled = false;
  bool _deleteMode = false;
  bool _compactView = false;

  /// The wallet pass the user pulled out of the stack.
  String? _openPass;

  final _search = TextEditingController();
  String _query = '';

  Map<String, Airport> _airports = const {};
  List<Airport>? _airportSource;

  @override
  void initState() {
    super.initState();
    FlightDesignPrefs.load();
    if (kFlightPlus) FlightExtras.instance.load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Cards below the screen are not built yet, so this walks down the list
  /// until the highlighted flight exists.
  void _scrollToTarget() {
    if (!mounted || !_scroll.hasClients) return;
    final target = _targetKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
        alignment: 0.2,
      );
      return;
    }
    final position = _scroll.position;
    if (position.pixels >= position.maxScrollExtent) return;
    position.jumpTo(
      (position.pixels + position.viewportDimension).clamp(
        0.0,
        position.maxScrollExtent,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTarget());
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
    _airportsByCode(context);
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
            if (kFlightPlus) _tools(dark),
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
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            tr('No flight logs yet.'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18, color: Colors.grey),
                          ),
                          if (kFlightPlus) ...[
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              key: const ValueKey('flight-import-empty'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Day.violet,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _push(const FlightImportScreen()),
                              icon: const Icon(Icons.download_rounded, size: 20),
                              label: Text(tr('Import flights')),
                            ),
                          ],
                        ],
                      ),
                    );
                  }

                  final items = _buildItems(context, provider, style);
                  if (items.isEmpty) {
                    return Center(
                      child: Text(
                        tr('No flights found'),
                        style: const TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                    );
                  }

                  // 렌더링 후 스크롤 로직 트리거
                  if (widget.highlightLogId != null && !_hasScrolled) {
                    _hasScrolled = true;
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _scrollToTarget(),
                    );
                  }

                  return ListView.builder(
                    controller: _scroll,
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

  void _push(Widget screen) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => screen),
  );

  /// Search, and everything that works on the whole log.
  Widget _tools(bool dark) {
    final provider = context.watch<AirlineProvider>();
    if (provider.isLoading || provider.allFlightLogs.isEmpty) {
      return const SizedBox.shrink();
    }
    final front = dark ? Colors.white : Day.text;
    final soft = dark ? const Color(0xFFB4B8C4) : Day.muted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('flight-search'),
              controller: _search,
              style: dayText(15, color: front),
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                prefixIcon: Icon(Icons.search_rounded, size: 21, color: soft),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: tr('Clear'),
                        icon: Icon(Icons.close_rounded, size: 20, color: soft),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
                hintText: tr('City, airline, flight or year'),
                hintMaxLines: 2,
                hintStyle: dayText(14.5, color: soft),
                filled: true,
                fillColor: dark ? const Color(0xFF262932) : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: FlightExtras.instance,
            builder: (context, _) => PopupMenuButton<String>(
              key: const ValueKey('flight-more'),
              tooltip: tr('More'),
              icon: Icon(Icons.more_vert_rounded, color: front),
              onSelected: _more,
              itemBuilder: (_) => [
                for (final (id, label, icon) in [
                  ('import', 'Import flights', Icons.download_rounded),
                  ('csv', 'Export all as CSV', Icons.table_rows_outlined),
                  if (_ahead().isNotEmpty)
                    (
                      'calendar',
                      'Add upcoming to calendar',
                      Icons.event_available_rounded,
                    ),
                  ('board', 'Full-screen departures board', Icons.tv_rounded),
                  (
                    'unit',
                    showMiles ? 'Show kilometres' : 'Show miles',
                    Icons.straighten_rounded,
                  ),
                ])
                  PopupMenuItem(
                    key: ValueKey('flight-more-$id'),
                    value: id,
                    child: Row(
                      children: [
                        Icon(icon, size: 21, color: Day.violet),
                        const SizedBox(width: 12),
                        Flexible(child: Text(tr(label))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Flights still to come that are not cancelled.
  List<LoggedFlight> _ahead() => [
    for (final f in splitFlights(
      context.read<AirlineProvider>().allFlightLogs,
      _airports,
      DateTime.now(),
    ).upcoming)
      if (!f.log.isCanceled) f,
  ];

  Future<void> _more(String choice) async {
    final extras = FlightExtras.instance;
    await extras.load();
    if (!mounted) return;
    switch (choice) {
      case 'import':
        _push(const FlightImportScreen());
      case 'board':
        _push(const DepartureBoardScreen());
      case 'unit':
        await extras.setMiles(!showMiles);
      case 'csv':
        final logs = context.read<AirlineProvider>().allFlightLogs;
        await shareBytes(
          context,
          'travelog_flights.csv',
          utf8.encode('\uFEFF${csvOf(logs, extras.of)}'),
          mimeType: 'text/csv',
        );
      case 'calendar':
        await shareBytes(
          context,
          'travelog_flights.ics',
          utf8.encode(icsOf(_ahead(), extras.of, now: DateTime.now())),
          mimeType: 'text/calendar',
        );
    }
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
    if (_query.isNotEmpty) {
      // A trip stays whole when one of its flights matches.
      trips.removeWhere(
        (t) => !t.$1.any((f) => matchesFlight(f.log, airports, _query)),
      );
      if (trips.isEmpty) return const [];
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
      builder: (_) => kFlightPlus
          ? FlightDetailScreen(log: log)
          : AddFlightLogScreen(initialLog: log, isEditing: true),
    ),
  );

  Future<void> _pickDesign(BuildContext context) async {
    final provider = context.read<AirlineProvider>();
    var airports = _airports;
    if (airports.isEmpty) {
      try {
        final all = context.read<AirportProvider>().allAirports;
        _airportSource = all;
        _airports = airports = {for (final a in all) a.iataCode: a};
      } on ProviderNotFoundException {
        airports = const {};
      }
    }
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
      if (f.flightNo != '--') f.flightNo,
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
