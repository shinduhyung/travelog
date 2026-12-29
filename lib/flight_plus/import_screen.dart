// Paste flights from another app, a booking mail or a boarding pass code.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/flight_plus/day_kit.dart';
import 'package:jidoapp/flight_plus/deck_kit.dart';
import 'package:jidoapp/flight_plus/flight_clock.dart';
import 'package:jidoapp/flight_plus/flight_import.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:provider/provider.dart';

class FlightImportScreen extends StatefulWidget {
  const FlightImportScreen({super.key});

  @override
  State<FlightImportScreen> createState() => _FlightImportScreenState();
}

class _FlightImportScreenState extends State<FlightImportScreen> {
  final _text = TextEditingController();
  List<ImportedFlight>? _found;
  final _picked = <ImportedFlight>{};
  int _skipped = 0;
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _read() {
    FocusScope.of(context).unfocus();
    final airlines = context.read<AirlineProvider>();
    final importer = FlightImporter(
      airports: context.read<AirportProvider>().allAirports,
      airlines: airlines.airlines,
    );
    final found = importer.read(_text.text, airlines.allFlightLogs);
    setState(() {
      _found = found;
      _skipped = importer.skipped;
      _picked
        ..clear()
        ..addAll(found.where((f) => !f.duplicate));
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('The clipboard has no text.'))));
      return;
    }
    _text.text = text;
    _read();
  }

  void _recordAirportVisit(AirportProvider airports, String? iata, DateTime day) {
    if (iata == null || iata.isEmpty || iata == 'Unknown' || iata == 'N/A') {
      return;
    }
    try {
      if (airports.isDuplicateVisit(iata, day)) return;
    } on NoSuchMethodError {
      try {
        final dup = airports.getVisitEntries(iata).any(
          (e) => e.year == day.year && e.month == day.month && e.day == day.day,
        );
        if (dup) return;
      } on NoSuchMethodError {
        return;
      }
    }
    try {
      airports.addVisitEntry(
        iata,
        year: day.year,
        month: day.month,
        day: day.day,
      );
    } on NoSuchMethodError {
      // Test fake without addVisitEntry.
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final provider = context.read<AirlineProvider>();
    final airportProvider = context.read<AirportProvider>();
    final knownAirports = {
      for (final a in airportProvider.allAirports) a.iataCode: a,
    };
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final chosen = _found!.where(_picked.contains).toList();
    for (final f in chosen) {
      provider.addDetailedFlightLog(f.log.airlineName ?? 'Unknown', f.log);
      if (f.extra.toJson().isNotEmpty) {
        await FlightExtras.instance.save(f.log, f.extra);
      }
      if (!f.log.isCanceled) {
        final parsed = DateTime.tryParse(f.log.date);
        if (parsed != null) {
          final depDay = DateTime(parsed.year, parsed.month, parsed.day);
          if (!depDay.isAfter(today) &&
              knownAirports.containsKey(f.log.departureIata)) {
            _recordAirportVisit(airportProvider, f.log.departureIata, depDay);
          }
          final timing = FlightTiming.of(f.log, knownAirports);
          final arrLocal = (timing.exact &&
                  timing.from != null &&
                  timing.to != null)
              ? timing.arrivalLocal
              : null;
          final arrDay = arrLocal != null
              ? DateTime(arrLocal.year, arrLocal.month, arrLocal.day)
              : depDay;
          if (!arrDay.isAfter(today) &&
              knownAirports.containsKey(f.log.arrivalIata)) {
            _recordAirportVisit(airportProvider, f.log.arrivalIata, arrDay);
          }
        }
      }
    }
    if (!mounted) return;
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(tr(chosen.length == 1 ? '1 flight added' : '${chosen.length} flights added'))));
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final found = _found;
    return Scaffold(
      backgroundColor: Day.ink,
      appBar: AppBar(
        backgroundColor: Day.ink,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Day.text,
        title: Fit(tr('Import flights'), dayText(19, weight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  Text(
                    tr('Paste a CSV export from Flighty, Flightradar24 or OpenFlights, a booking email, or the text of a boarding pass code.'),
                    style: dayText(15, color: Day.muted, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: const ValueKey('import-text'),
                    controller: _text,
                    minLines: found == null ? 7 : 2,
                    maxLines: found == null ? 12 : 4,
                    autocorrect: false,
                    style: dayText(14),
                    onChanged: (_) => setState(() => _found = null),
                    decoration: InputDecoration(
                      hintText: tr('Paste here'),
                      hintStyle: dayText(14, color: Day.muted),
                      filled: true,
                      fillColor: Day.sheet,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Day.text,
                            side: const BorderSide(color: Day.line),
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: _paste,
                          icon: const Icon(Icons.content_paste_rounded, size: 19),
                          label: Fit(tr('Paste'), dayText(15), align: Alignment.center),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('import-read'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Day.violet,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Day.tile,
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: _text.text.trim().isEmpty ? null : _read,
                          child: Text(tr('Find flights')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (found != null) ...[
                    Text(
                      found.isEmpty ? tr('No flights found') : tr(found.length == 1 ? '1 flight found' : '${found.length} flights found'),
                      style: dayText(18, weight: FontWeight.w700),
                    ),
                    if (found.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          tr('Each flight needs a date and two airport codes.'),
                          style: dayText(14.5, color: Day.muted),
                        ),
                      ),
                    if (_skipped > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          tr('Lines left out for an unclear date or airport: $_skipped'),
                          style: dayText(14, color: Day.amber),
                        ),
                      ),
                    const SizedBox(height: 10),
                    for (final f in found)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _picked.contains(f),
                        activeColor: Day.violet,
                        checkColor: Colors.white,
                        side: const BorderSide(color: Day.muted, width: 2),
                        onChanged: (v) => setState(() => v! ? _picked.add(f) : _picked.remove(f)),
                        title: Text(
                          '${f.log.flightNumber}   ${f.log.departureIata} → ${f.log.arrivalIata}',
                          style: dayText(16, weight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          [
                            f.log.date,
                            ?f.log.scheduledDepartureTime,
                            if (f.log.airlineName != 'Unknown') f.log.airlineName!,
                            if (f.duplicate) tr('Already in your log'),
                          ].join(' · '),
                          style: dayText(13.5, color: f.duplicate ? Day.amber : Day.muted),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (found != null && found.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    key: const ValueKey('import-save'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Day.violet,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Day.tile,
                    ),
                    onPressed: _picked.isEmpty || _saving ? null : _save,
                    child: Text(tr(_picked.length == 1 ? 'Add 1 flight' : 'Add ${_picked.length} flights'), style: dayText(16, weight: FontWeight.w700, color: _picked.isEmpty ? Day.muted : Colors.white)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
