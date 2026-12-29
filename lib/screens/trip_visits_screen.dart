// lib/screens/trip_visits_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/trips/trip_visits.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart' show landmarkImageUrlCandidates;
import 'package:provider/provider.dart';

/// Picks what of a trip goes into the visits, the maps and the statistics.
class TripVisitsScreen extends StatefulWidget {
  const TripVisitsScreen({super.key, required this.entry});

  final TripLogEntry entry;

  @override
  State<TripVisitsScreen> createState() => _TripVisitsScreenState();
}

class _TripVisitsScreenState extends State<TripVisitsScreen> {
  late final List<VisitChoice> _all = findVisits(context, widget.entry);
  late final _facts = context.tripFacts(widget.entry);

  /// A visit on days there already starts unticked, all others ticked.
  late final _picked = {for (final c in _all) if (c.clash == null) c};
  late final _clashes = _all.length - _picked.length;
  bool _adding = false;

  void _toggle(Iterable<VisitChoice> some) => setState(
    () => _picked.containsAll(some) ? _picked.removeAll(some) : _picked.addAll(some),
  );

  Future<void> _add() async {
    setState(() => _adding = true);
    final navigator = Navigator.of(context), messenger = ScaffoldMessenger.of(context);
    var added = 0;
    for (final c in _all) {
      if (!_picked.contains(c)) continue;
      try {
        await c.add();
        added++;
      } catch (e) {
        debugPrint('Visit not added: ${c.title}: $e');
      }
    }
    if (added > 0) TripAds.instance.recorded();
    final missed = _picked.length - added;
    messenger.showSnackBar(SnackBar(
      content: Text(tr(missed == 0 ? 'Added to your visits' : 'Some places could not be added. Please try again.')),
    ));
    if (mounted) navigator.pop();
  }

  /// Until every list is read, a visit there already would look new.
  bool _loading(BuildContext context) =>
      context.select((CountryProvider p) => p.isLoading) ||
      context.select((CityProvider p) => p.isLoading) ||
      context.select((AirlineProvider p) => p.isLoading) ||
      context.select((AirportProvider p) => p.isLoading) ||
      context.select((LandmarksProvider p) => p.isLoading) ||
      context.select((UnescoProvider p) => p.isLoading);

  bool _ready = false;

  @override
  Widget build(BuildContext context) {
    // Once shown, the list stays: adding must not take it away.
    if (!_ready && !(_ready = !_loading(context))) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, foregroundColor: tripInk),
        body: const Center(child: CircularProgressIndicator(color: tripInk)),
      );
    }
    return _page();
  }

  Widget _page() => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, foregroundColor: tripInk),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Text(tr('Add to my visits'), style: TripText.display),
        const SizedBox(height: 8),
        if (_facts.start != null) ...[
          Text(tripDates(_facts.start, _facts.end), style: TripText.title),
          const SizedBox(height: 4),
        ],
        Text(
          tr(_all.isEmpty
              ? 'No results found'
              : _clashes == _all.length
              ? 'Everything from this trip is already in your visits.'
              : 'Your maps and statistics will count what you pick here.'),
          style: TripText.meta.copyWith(fontSize: 15),
        ),
        if (_clashes > 0 && _clashes < _all.length) ...[
          const SizedBox(height: 4),
          Text(tr('Visits on dates you already have are not ticked.'), style: TripText.meta.copyWith(fontSize: 15)),
        ],
        if (_all.length > 1)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _adding ? null : () => _toggle(_all),
              style: TextButton.styleFrom(foregroundColor: tripAccent, padding: EdgeInsets.zero),
              icon: Icon(_picked.length == _all.length ? Icons.remove_done_rounded : Icons.done_all_rounded, size: 20),
              label: Text(tr(_picked.length == _all.length ? 'Deselect All' : 'Select All')),
            ),
          ),
        for (final kind in VisitKind.values)
          if (_all.where((c) => c.kind == kind).toList() case final some when some.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 28, bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(tr(kind.label), style: TripText.section),
                    ),
                  ),
                  if (some.length > 1)
                    TextButton(
                      onPressed: _adding ? null : () => _toggle(some),
                      style: TextButton.styleFrom(foregroundColor: tripAccent),
                      child: Text(tr(_picked.containsAll(some) ? 'Deselect All' : 'Select All')),
                    ),
                ],
              ),
            ),
            for (final c in some) _Row(c, picked: _picked.contains(c), onTap: _adding ? null : () => _toggle([c])),
          ],
      ],
    ),
    bottomNavigationBar: _all.isEmpty
        ? null
        : DecoratedBox(
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: tripLine))),
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: FilledButton(
                onPressed: _picked.isEmpty || _adding ? null : _add,
                style: tripPrimary(height: 54),
                child: _adding
                    ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : TripLabel(_picked.length == 1 ? tr('Add 1 item') : tr('Add {0} items').replaceAll('{0}', tripNumber(_picked.length)), size: 16.5),
              ),
            ),
          ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.choice, {required this.picked, this.onTap});

  final VisitChoice choice;

  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: picked,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            SizedBox.square(dimension: 52, child: Center(child: _picture())),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(choice.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TripText.title.copyWith(fontSize: 16.5)),
                  const SizedBox(height: 3),
                  Text(
                    choice.when ?? tr('No date'),
                    style: TripText.label.copyWith(
                      fontSize: 14,
                      color: choice.when == null ? tripMuted : tripInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if ([?choice.subtitle, if (choice.again && choice.clash == null) tr('Another visit')] case final more when more.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(more.join(' · '), style: TripText.label.copyWith(fontSize: 13.5)),
                  ],
                  if (choice.clash case final days?) ...[
                    const SizedBox(height: 2),
                    Text(
                      [tr('Already in your visits'), if (days.isNotEmpty) days].join(' · '),
                      style: TripText.label.copyWith(fontSize: 13.5, color: tripAccent),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: picked ? tripInk : Colors.transparent,
                border: picked ? null : Border.all(color: const Color(0xFFC3CBD6), width: 2),
              ),
              child: picked ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _picture() {
    if (choice.kind == VisitKind.country) return TripFlag(choice.iso ?? '', size: 44, ring: tripLine);
    if (choice.stop case final stop?) return TripThumb(stop: stop, size: 52);
    return TripPicture(
      icon: choice.kind.icon,
      urls: [if (choice.place case final p?) ...landmarkImageUrlCandidates(p)],
    );
  }
}
