// Every logged flight flown again, first to last, on one still map.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/passport_kit.dart';
import 'package:jidoapp/flight_plus/passport_stats.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/widgets/flight_design/flight_parts.dart';

/// Flights that can be replayed: dated, with both airports known, oldest first.
List<LoggedFlight> replayOf(PassportStats stats) => [
  for (final f in stats.items.reversed)
    if (f.timing.day != null && f.from != null && f.to != null && f.pair != null) f,
];

class FlightReplayScreen extends StatefulWidget {
  const FlightReplayScreen({super.key, required this.stats});
  final PassportStats stats;

  @override
  State<FlightReplayScreen> createState() => _FlightReplayScreenState();
}

class _FlightReplayScreenState extends State<FlightReplayScreen> with SingleTickerProviderStateMixin {
  late final _flights = replayOf(widget.stats);

  /// Short logs take their time; long ones finish in about forty seconds.
  late final _run = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: _flights.length * (40000 / math.max(1, _flights.length)).clamp(60, 1500).round() + 1,
    ),
  );

  @override
  void initState() {
    super.initState();
    // Made here even with nothing to play: dispose must not be the first use.
    final run = _run;
    if (_flights.isNotEmpty) run.forward();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() {
      if (_run.isAnimating) {
        _run.stop();
      } else {
        _run.forward(from: _run.isCompleted ? 0 : null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final world = worldPathOf(context);
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: dayMap.sea,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Pp.ink,
          title: Text(tr('Replay'), style: ppText(18, bold: true)),
        ),
        body: _flights.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    tr('Flights with a date and two airports play here.'),
                    textAlign: TextAlign.center,
                    style: ppText(16, color: Pp.muted),
                  ),
                ),
              )
            : AnimatedBuilder(
                animation: _run,
                builder: (context, _) {
                  final at = _run.value * _flights.length;
                  final index = math.min(at.floor(), _flights.length - 1);
                  // Each plane lands a little before the next one leaves.
                  final t = Curves.easeInOut.transform(((at - index) / .85).clamp(0, 1).toDouble());
                  return SafeArea(
                    top: false,
                    bottom: false,
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _counters(index, t),
                              SizedBox(
                                height: math.min(box.maxWidth * .86, box.maxHeight * .6),
                                width: double.infinity,
                                child: CustomPaint(painter: _map(world, index, t)),
                              ),
                              _controls(context, index),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  DeckMapPainter _map(ui.Path? world, int index, double t) {
    final ends = <String, (Airport, Airport)>{}, count = <String, int>{};
    for (final f in _flights.take(index)) {
      ends[f.pair!] = (f.from!, f.to!);
      count[f.pair!] = (count[f.pair!] ?? 0) + f.log.times;
    }
    final f = _flights[index];
    return DeckMapPainter(
      world: world,
      routes: ends.values.toList(),
      weights: [for (final k in ends.keys) count[k]!],
      flying: ((f.from!, f.to!), t),
      skin: const MapSkin(
        sea: Color(0xFFDCEAF7),
        land: Colors.white,
        border: Color(0xFFC3D2E6),
        route: Pp.blue,
        dot: Pp.ink,
        plane: Pp.coral,
        glow: false,
      ),
    );
  }

  Widget _counters(int index, double t) {
    var flights = 0;
    var km = _flights[index].km * t;
    final countries = <String>{_flights[index].from!.country};
    for (final f in _flights.take(index)) {
      flights += f.log.times;
      km += f.km * f.log.times;
      countries.addAll([f.from!.country, f.to!.country]);
    }
    if (t == 1) {
      final f = _flights[index];
      flights += f.log.times;
      km += f.km * (f.log.times - 1);
      countries.add(f.to!.country);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_flights[index].timing.day!.year}',
            style: ppText(52, bold: true, height: 1, spacing: -1.5),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (final (label, value, flex) in [
                ('Flights', '$flights', 2),
                ('Distance', distanceText(km), 3),
                ('Countries', '${countries.length}', 2),
              ])
                Expanded(
                  flex: flex,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Fit(tr(label), ppText(13, color: Pp.muted)),
                      Fit(value, ppText(21, bold: true)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _controls(BuildContext context, int index) {
    final f = _flights[index];
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Fit(
            '${f.from!.city ?? f.from!.iataCode} → ${f.to!.city ?? f.to!.iataCode}',
            ppText(22, bold: true),
          ),
          const SizedBox(height: 3),
          Fit(
            [
              dateFormat('d MMM y', DateFormat.yMMMd, dateLocale(context)).format(f.timing.day!),
              if (f.log.flightNumber != 'Unknown') f.log.flightNumber,
            ].join('  ·  '),
            ppText(14.5, color: Pp.muted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              IconButton.filled(
                key: const ValueKey('replay-play'),
                tooltip: _run.isAnimating ? tr('Pause') : trPlay(),
                style: IconButton.styleFrom(
                  backgroundColor: Pp.ink,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(50, 50),
                ),
                onPressed: _toggle,
                icon: Icon(
                  _run.isAnimating
                      ? Icons.pause_rounded
                      : _run.isCompleted
                      ? Icons.replay_rounded
                      : Icons.play_arrow_rounded,
                ),
              ),
              Expanded(
                child: Slider(
                  value: _run.value,
                  activeColor: Pp.coral,
                  inactiveColor: Pp.line,
                  onChanged: (v) {
                    _run.stop();
                    _run.value = v;
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
