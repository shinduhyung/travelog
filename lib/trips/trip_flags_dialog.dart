import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:provider/provider.dart';

Future<void> showTripFlagsDialog(BuildContext context, TripLogEntry entry, List<String> current) async {
  final provider = context.read<TripLogProvider>();
  final flags = await showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _FlagPicker(countries: context.read<CountryProvider>().allCountries, chosen: {...current}),
  );
  // Saved without a change, they go on following the cities.
  if (flags != null && !setEquals(flags, {...current})) await provider.setFlags(entry.id, flags.toList());
}

class _FlagPicker extends StatefulWidget {
  const _FlagPicker({required this.countries, required this.chosen});

  final List<Country> countries;
  final Set<String> chosen;

  @override
  State<_FlagPicker> createState() => _FlagPickerState();
}

class _FlagPickerState extends State<_FlagPicker> {
  final _query = TextEditingController();
  late final _chosen = {...widget.chosen};

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.text.trim().toLowerCase();
    bool on(Country c) => widget.chosen.contains(c.isoA2.toUpperCase());
    // The flags of the trip first, so they are easy to take away.
    final shown = [
      for (final c in widget.countries)
        if (c.name.toLowerCase().contains(q) || tr(c.name).toLowerCase().contains(q)) c,
    ]..sort((a, b) => on(a) != on(b) ? (on(a) ? -1 : 1) : tr(a.name).compareTo(tr(b.name)));
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .86,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          children: [
            const TripHandle(),
            Text(tr('Change Flags'), style: TripText.section),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: TextField(
                controller: _query,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr('Search Country'),
                  hintStyle: TripText.body.copyWith(color: tripMuted),
                  prefixIcon: const Icon(Icons.search_rounded, color: tripMuted),
                  filled: true,
                  fillColor: tripPaper,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: shown.length,
                itemBuilder: (context, i) {
                  final iso = shown[i].isoA2.toUpperCase();
                  return CheckboxListTile(
                    value: _chosen.contains(iso),
                    onChanged: (v) => setState(() => v == true ? _chosen.add(iso) : _chosen.remove(iso)),
                    activeColor: tripInk,
                    checkboxShape: const CircleBorder(),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    secondary: TripFlag(iso, size: 32),
                    title: Text(tr(shown[i].name), style: TripText.title.copyWith(fontSize: 16.5, fontWeight: FontWeight.w500)),
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_chosen),
                    style: tripPrimary(height: 54),
                    child: TripLabel(tr('Save')),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
