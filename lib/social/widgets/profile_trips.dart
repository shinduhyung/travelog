import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';

import '../models/social_profile.dart';
import '../models/trip_summary.dart';
import '../theme.dart';
import 'cards.dart';
import 'flag.dart';

/// The trips of a profile: where each one went. Notes are never shared.
class TripsSection extends StatefulWidget {
  const TripsSection({super.key, required this.profile});

  final SocialProfile profile;

  @override
  State<TripsSection> createState() => _TripsSectionState();
}

class _TripsSectionState extends State<TripsSection> {
  static const _short = 5;
  var _all = false;

  @override
  Widget build(BuildContext context) {
    final trips = widget.profile.trips;
    if (trips.isEmpty) return const SizedBox.shrink();
    final shown = _all ? trips : trips.take(_short).toList();
    return SectionCard(
      emoji: '🧳',
      title: tr('Trips'),
      subtitle: tr('Tap a trip to see where it went'),
      child: Column(
        children: [
          for (final trip in shown) _TripRow(trip: trip),
          if (trips.length > _short)
            TextButton(
              onPressed: () => setState(() => _all = !_all),
              child: Text(_all ? tr('Show less') : tr('Show all ${trips.length}')),
            ),
        ],
      ),
    );
  }
}

String _dates(TripSummary t) {
  String dots(String d) => d.replaceAll('-', '.');
  final start = t.start, end = t.end;
  if (start == null) return '';
  if (end == null || end == start) return dots(start);
  return '${dots(start)} – ${dots(end)}';
}

class _Flags extends StatelessWidget {
  const _Flags(this.flags);

  final List<String> flags;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [for (final iso in flags) Flag(iso, width: 24, radius: 3)],
  );
}

class _TripRow extends StatelessWidget {
  const _TripRow({required this.trip});

  final TripSummary trip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = _dates(trip);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _showTrip(context, trip),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (dates.isNotEmpty)
                    Text(
                      dates,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.label,
                      ),
                    ),
                  const SizedBox(height: 6),
                  _Flags(trip.flags),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (trip.cities.isNotEmpty) '🏙️ ${trip.cities.length}',
                      if (trip.landmarks.isNotEmpty) '🗼 ${trip.landmarks.length}',
                      if (trip.flights.isNotEmpty) '✈️ ${trip.flights.length}',
                    ].join('   '),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppColors.label,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.label),
          ],
        ),
      ),
    );
  }
}

Future<void> _showTrip(BuildContext context, TripSummary trip) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) {
        final theme = Theme.of(context);
        Widget group(String title, List<String> names) => names.isEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$title (${names.length})',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final name in names)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(name, style: theme.textTheme.labelMedium),
                          ),
                      ],
                    ),
                  ],
                ),
              );
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (context, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              Text(
                trip.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                _dates(trip),
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.label),
              ),
              const SizedBox(height: 10),
              _Flags(trip.flags),
              group(tr('Cities'), trip.cities),
              group(tr('Landmarks'), trip.landmarks),
              group(tr('Flights'), [
                for (final f in trip.flights) f.replaceFirst('-', ' → '),
              ]),
            ],
          ),
        );
      },
    );
