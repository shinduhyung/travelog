import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_sight_sheet.dart' show tripSheetShape;
import 'package:jidoapp/trips/trip_style.dart';
import 'package:provider/provider.dart';

extension TripLodgingLook on TripLodgingKind {
  IconData get icon => switch (this) {
    TripLodgingKind.hotel => Icons.hotel_rounded,
    TripLodgingKind.hostel => Icons.bedroom_child_rounded,
    TripLodgingKind.guesthouse => Icons.cottage_rounded,
    TripLodgingKind.airbnb => Icons.house_rounded,
    TripLodgingKind.resort => Icons.beach_access_rounded,
    TripLodgingKind.apartment => Icons.apartment_rounded,
    TripLodgingKind.camping => Icons.cabin_rounded,
    TripLodgingKind.friends => Icons.group_rounded,
    TripLodgingKind.other => Icons.bed_rounded,
  };

  String get label => switch (this) {
    TripLodgingKind.hotel => 'Hotel',
    TripLodgingKind.hostel => 'Hostel',
    TripLodgingKind.guesthouse => 'Guesthouse',
    TripLodgingKind.airbnb => 'Airbnb',
    TripLodgingKind.resort => 'Resort',
    TripLodgingKind.apartment => 'Apartment',
    TripLodgingKind.camping => 'Camping',
    TripLodgingKind.friends => 'Friends or family',
    TripLodgingKind.other => 'Other',
  };
}

/// Adds a place to sleep in [stop], or changes the one at [index].
Future<void> showTripLodgingSheet(BuildContext context, String entryId, TripStop stop, [int? index]) async {
  final logs = context.read<TripLogProvider>(), messenger = ScaffoldMessenger.maybeOf(context);
  List<TripLodging> now() => logs.entryById(entryId)?.stops[stop.name]?.lodgings ?? const [];
  final old = index == null ? null : now().elementAtOrNull(index);
  final picked = await showModalBottomSheet<({TripLodging? lodging})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: tripSheetShape,
    builder: (_) => _LodgingSheet(stop, old),
  );
  if (picked == null) return;
  // The latest: another phone may have added to it meanwhile.
  final all = [...now()], next = picked.lodging;
  final at = old == null ? -1 : all.indexOf(old);
  if (at >= 0) {
    next == null ? all.removeAt(at) : all[at] = next;
  } else if (next != null) {
    all.add(next);
  }
  try {
    final note = logs.entryById(entryId)?.stops[stop.name] ?? const TripStopNote();
    await logs.setStopNote(entryId, stop.name, note.withLodgings(all));
  } catch (e) {
    debugPrint('Lodging not saved: $e');
    messenger?.showSnackBar(SnackBar(content: Text(tr('Your changes could not be saved. Please try again.'))));
  }
}

class _LodgingSheet extends StatefulWidget {
  const _LodgingSheet(this.stop, this.old);

  final TripStop stop;
  final TripLodging? old;

  @override
  State<_LodgingSheet> createState() => _LodgingSheetState();
}

class _LodgingSheetState extends State<_LodgingSheet> {
  late final _name = TextEditingController(text: widget.old?.name);
  late var _kind = widget.old?.kind ?? TripLodgingKind.hotel;
  late int? _stars = widget.old?.stars;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TripHandle(),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Where you stayed'), style: TripText.section),
                    Text(placeName(widget.stop.name), style: TripText.meta),
                  ],
                ),
              ),
              if (widget.old != null)
                IconButton(
                  onPressed: () => Navigator.of(context).pop((lodging: null)),
                  tooltip: tr('Remove'),
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final k in TripLodgingKind.values) _choice(k)],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: _kind.hasStars ? _starRow() : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            style: TripText.body,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: tr('Name (optional)'),
              hintMaxLines: 2,
              hintStyle: TripText.body.copyWith(color: const Color(0xFF8A95A5)),
              counterText: '',
              filled: true,
              fillColor: tripPaper,
              contentPadding: const EdgeInsets.all(16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop((
              lodging: TripLodging(kind: _kind, name: _name.text.trim(), stars: _kind.hasStars ? _stars : null),
            )),
            style: tripPrimary(height: 54),
            child: TripLabel(tr('Save'), size: 16.5),
          ),
        ],
      ),
    ),
  );

  Widget _choice(TripLodgingKind kind) {
    final on = kind == _kind, color = on ? Colors.white : tripInk;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? tripInk : tripPaper,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _kind = kind),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 15, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(kind.icon, size: 19, color: color),
                const SizedBox(width: 7),
                Flexible(child: Text(tr(kind.label), style: TripText.button.copyWith(fontSize: 14.5, color: color))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _starRow() => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var n = 1; n <= 5; n++)
          IconButton(
            // The same star once more takes them away.
            onPressed: () => setState(() => _stars = _stars == n ? null : n),
            tooltip: '$n',
            icon: Icon(
              n <= (_stars ?? 0) ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 34,
              color: n <= (_stars ?? 0) ? const Color(0xFFF5A623) : const Color(0xFFB4BECB),
            ),
          ),
      ],
    ),
  );
}

/// Where the traveller slept, one below the other, and room to add.
class TripLodgingRows extends StatelessWidget {
  const TripLodgingRows({super.key, required this.entryId, required this.stop, required this.lodgings});

  final String entryId;
  final TripStop stop;
  final List<TripLodging> lodgings;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, l) in lodgings.indexed)
        _row(
          onTap: () => showTripLodgingSheet(context, entryId, stop, i),
          icon: l.kind.icon,
          title: l.name.isEmpty ? tr(l.kind.label) : l.name,
          under: l.name.isEmpty ? null : tr(l.kind.label),
          stars: l.stars ?? 0,
          end: i > 0
              ? null
              : IconButton(
                  onPressed: () => showTripLodgingSheet(context, entryId, stop),
                  tooltip: tr('Add a stay'),
                  icon: const Icon(Icons.add_rounded, size: 21, color: tripInk),
                ),
        ),
      if (lodgings.isEmpty)
        _row(
          onTap: () => showTripLodgingSheet(context, entryId, stop),
          icon: Icons.bed_outlined,
          title: tr('Add a stay'),
          quiet: true,
          end: const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.add_rounded, size: 21, color: Color(0xFF8A95A5))),
        ),
    ],
  );

  Widget _row({
    required VoidCallback onTap,
    required IconData icon,
    required String title,
    String? under,
    int stars = 0,
    Widget? end,
    bool quiet = false,
  }) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFDFE4EA)))),
      child: Row(
        children: [
          Icon(icon, size: 21, color: quiet ? tripMuted : tripInk),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: quiet ? TripText.meta : TripText.title.copyWith(fontSize: 15.5)),
                  if (under != null || stars > 0)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        if (under != null) Text(under, style: TripText.label.copyWith(fontSize: 13)),
                        if (stars > 0)
                          Semantics(
                            label: '$stars / 5',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var n = 0; n < stars; n++) const Icon(Icons.star_rounded, size: 15, color: Color(0xFFF5A623)),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          ?end,
        ],
      ),
    ),
  );
}
