import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/discover_recommendation_runtime.dart';
import 'package:jidoapp/services/discover_recommender.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/widgets/city_report_screen.dart';

final _tourTargets = <String, Future<DiscoverPlace?>>{};

Future<DiscoverPlace?> resolveCityTour(String city,
    {String? countryCode, double? latitude, double? longitude}) {
  final country = countryCode == null || countryCode.isEmpty ? null : countryCode.toUpperCase();
  final key = '$city|$country|$latitude|$longitude';
  return _tourTargets.putIfAbsent(key, () async {
    try {
      final model = await DiscoverRecommendationRuntime.load();
      // 동명 도시의 번호("George Town(1)")는 나라를 알 때만 떼고 찾는다.
      final place = model.resolve('city', country == null ? city : plainCityName(city), country: country,
          latitude: latitude, longitude: longitude);
      if (place == null || !place.candidate || !await CityReports.has(place.name)) return null;
      return place;
    } catch (_) {
      _tourTargets.remove(key);
      return null;
    }
  });
}

/// Direct navigation for recommendations; shared by every city Tour button.
Future<void> openCityTour(BuildContext context, String city,
    {String? countryCode, double? latitude, double? longitude}) async {
  final place = await resolveCityTour(city, countryCode: countryCode,
      latitude: latitude, longitude: longitude);
  if (!context.mounted) return;
  if (place != null) {
    openCityReport(context, place.name);
  } else {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Could not load this guide.'))));
  }
}

/// Compact Tour button; takes zero space when the exact city has no Tour.
class CityTourButton extends StatelessWidget {
  final String city;
  final String? countryCode;
  final double? latitude, longitude;
  const CityTourButton({super.key, required this.city, this.countryCode,
    this.latitude, this.longitude});

  @override
  Widget build(BuildContext context) => FutureBuilder<DiscoverPlace?>(
    future: resolveCityTour(city, countryCode: countryCode,
        latitude: latitude, longitude: longitude),
    builder: (context, snapshot) {
      final target = snapshot.data;
      if (target == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.travel_explore_rounded, size: 18),
            label: Text(tr('Tour')),
            onPressed: () => openCityReport(context, target.name),
          ),
        ),
      );
    },
  );
}

/// Small icon-only Tour shortcut for list rows; takes no space when there is no Tour.
class CityTourIconButton extends StatelessWidget {
  final String city;
  final String? countryCode;
  final Color color;
  const CityTourIconButton({super.key, required this.city, this.countryCode, required this.color});

  @override
  Widget build(BuildContext context) => FutureBuilder<DiscoverPlace?>(
    future: resolveCityTour(city, countryCode: countryCode),
    builder: (context, snapshot) {
      final target = snapshot.data;
      if (target == null) return const SizedBox.shrink();
      return IconButton(
        icon: const Icon(Icons.travel_explore_rounded),
        color: color,
        padding: const EdgeInsets.all(8),
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        iconSize: 24,
        tooltip: tr('Tour'),
        onPressed: () => openCityReport(context, target.name),
      );
    },
  );
}
