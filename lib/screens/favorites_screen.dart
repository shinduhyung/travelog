import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:country_flags/country_flags.dart';
import 'package:collection/collection.dart';

// Models
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';

// Providers
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/airport_provider.dart';

// Widgets
import 'package:jidoapp/widgets/flight_design/airline_banner.dart';

// Screens
import 'package:jidoapp/screens/airline_detail_screen.dart';
import 'package:jidoapp/screens/badge_detail_screen.dart' show showAirportDetailsModal;
import 'package:jidoapp/screens/country_detail_screen.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';
import 'package:jidoapp/widgets/city_detail_modal.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  final Color primaryPink = const Color(0xFFEC4899);
  final Color bgLight = const Color(0xFFF8FAFC);
  final Color primaryBlue = const Color(0xFF2563EB);

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final countryProvider = context.watch<CountryProvider>();
    final cityProvider = context.watch<CityProvider>();
    final landmarkProvider = context.watch<LandmarksProvider>();
    final airlineProvider = context.watch<AirlineProvider>();
    final airportProvider = context.watch<AirportProvider>();

    final favoriteCountries = countryProvider.allCountries
        .where((c) => countryProvider.wishlistedCountries.contains(c.name))
        .toList();

    final favoriteCities = cityProvider.allCities
        .where((c) => cityProvider.visitDetails[c.name]?.isWishlisted ?? false)
        .toList();

    final favoriteLandmarks = landmarkProvider.allLandmarks
        .where((l) => landmarkProvider.wishlistedLandmarks.contains(l.name))
        .toList();

    final favoriteAirports = airportProvider.allAirports
        .where((a) => airportProvider.isFavorite(a.iataCode))
        .toList();

    final favoriteAirlines = airlineProvider.airlines
        .where((a) => a.isFavorite)
        .toList();

    final bool isEmpty = favoriteCountries.isEmpty &&
        favoriteCities.isEmpty &&
        favoriteLandmarks.isEmpty &&
        favoriteAirports.isEmpty &&
        favoriteAirlines.isEmpty;

    return Scaffold(
      backgroundColor: bgLight,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 40.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 48),
              if (isEmpty)
                _buildEmptyState()
              else ...[
                _buildSection('Countries', Icons.public_outlined, favoriteCountries, (item) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CountryDetailScreen(country: item as Country),
                    ),
                  );
                }),
                const SizedBox(height: 56),
                _buildSection('Cities', Icons.location_city_outlined, favoriteCities, (item) {
                  if (item is City) {
                    _showCityDetailSheet(context, item.name, item.countryIsoA2);
                  }
                }),
                const SizedBox(height: 56),
                _buildSection('Landmarks', Icons.explore_outlined, favoriteLandmarks, (item) {
                  if (item is Landmark) {
                    _showLandmarkDetailsModal(context, item, primaryPink);
                  }
                }),
                const SizedBox(height: 56),
                _buildSection('Airports', Icons.local_airport_outlined, favoriteAirports, (item) {
                  if (item is Airport) {
                    showAirportDetailsModal(context, item, airportProvider, countryProvider);
                  }
                }),
                const SizedBox(height: 56),
                _buildSection('Airlines', Icons.flight_takeoff_outlined, favoriteAirlines, (item) {
                  if (item is Airline) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AirlineDetailScreen(airlineName: item.name),
                      ),
                    );
                  }
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
               Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tr('My Favorites'),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      letterSpacing: -1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 4,
            width: 40,
            margin: const EdgeInsets.only(left: 2),
            decoration: BoxDecoration(
              color: primaryPink,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 100),
          Icon(Icons.favorite_border, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            tr('No favorites added yet.'),
            style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title, IconData icon, List<dynamic> items, Function(dynamic) onTap) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Row(
            children: [
              Icon(icon, size: 18, color: Colors.grey.shade400),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  tr(title.toUpperCase()),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade500,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 160,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return _buildFavoriteCard(item, onTap);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFavoriteCard(dynamic item, Function(dynamic) onTap) {
    String name = '';
    String? countryCode;
    String? imageAsset;
    Color? accentColor;

    if (item is Country) {
      name = tr(item.name);
      countryCode = item.isoA2;
      accentColor = item.themeColor;
    } else if (item is City) {
      name = item.name;
      countryCode = item.countryIsoA2;
    } else if (item is Landmark) {
      name = item.name;
      countryCode = item.countriesIsoA3.isNotEmpty ? item.countriesIsoA3.first : null;
    } else if (item is Airport) {
      name = item.name;
      countryCode = item.country;
    } else if (item is Airline) {
      name = item.name;
      imageAsset = airlineBannerPath(item);
    }

    return GestureDetector(
      onTap: () => onTap(item),
      child: Container(
        width: 150,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: _buildCardContent(name, countryCode, imageAsset, accentColor),
      ),
    );
  }

  Widget _buildCardContent(String name, String? countryCode, String? imageAsset, Color? accentColor) {
    if (imageAsset != null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Image.asset(
                imageAsset,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Icon(
                    Icons.flight,
                    color: Colors.grey.shade300,
                    size: 40,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (countryCode != null)
              Container(
                width: 36,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.grey.shade100),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: CountryFlag.fromCountryCode(countryCode),
                ),
              )
            else if (accentColor != null)
              Icon(Icons.stars, color: accentColor, size: 24)
            else
              const Icon(Icons.favorite, color: Colors.pink, size: 24),
          ],
        ),
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  void _showCityDetailSheet(BuildContext context, String cityName, String countryCode) {
    final city = context.read<CityProvider>().allCities.firstWhereOrNull((c) => c.name == cityName) ??
        City(name: cityName, country: '', countryIsoA2: countryCode, continent: '', population: 0, latitude: 0, longitude: 0);
    showCityDetailModal(context, city);
  }


  void _showLandmarkDetailsModal(BuildContext context, Landmark landmark, Color fallbackThemeColor) {
    showLandmarkDetailSheet(context, landmark, fallbackThemeColor);
  }
}


// ─── Landmark Visit Editor Card ───────────────────────────────────────────────


