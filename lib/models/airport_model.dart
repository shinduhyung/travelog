// lib/models/airport_model.dart

class Airport {
  final String iataCode;
  final String? icaoCode;
  final String name;
  final String country; // country field
  final String? city;
  final String? continent; // continent field
  final double latitude;
  final double longitude;
  int visitCount; // visit count
  double? rating; // rating (0.0 ~ 5.0)
  bool isTransit; // transit status
  bool isHub; // My Hub status
  bool isFavorite; // Favorite status

  /// Two-letter country of every airport loaded so far, by IATA code.
  static final Map<String, String> _countries = {};

  static String? countryOf(String iata) => _countries[iata.toUpperCase()];

  Airport({
    required this.iataCode,
    this.icaoCode,
    required this.name,
    required this.country,
    this.city,
    required this.latitude,
    required this.longitude,
    this.continent,
    this.visitCount = 0,
    this.rating,
    this.isTransit = false,
    this.isHub = false,
    this.isFavorite = false,
  }) {
    if (iataCode.isNotEmpty && iataCode != 'N/A' && country.length == 2) {
      _countries[iataCode] = country.toUpperCase();
    }
  }

  factory Airport.fromJson(Map<String, dynamic> json) {
    final iata = (json['iata'] as String?)?.trim() ?? '';
    final icao = (json['icao'] as String?)?.trim() ?? '';
    return Airport(
      iataCode: iata.isNotEmpty ? iata : (icao.isNotEmpty ? icao : 'N/A'),
      icaoCode: icao.isNotEmpty ? icao : null,
      name: json['name'] ?? 'Unknown',
      country: json['country'] ?? 'Unknown',
      city: json['city'],
      continent: json['continent'],
      latitude: (json['lat'] is String) ? double.tryParse(json['lat']) ?? 0.0 : (json['lat'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['lon'] is String) ? double.tryParse(json['lon']) ?? 0.0 : (json['lon'] as num?)?.toDouble() ?? 0.0,
      visitCount: (json['visitCount'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble(),
      isTransit: json['isTransit'] ?? false,
      isHub: json['isHub'] ?? false,
      isFavorite: json['isFavorite'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'iata': iataCode,
      if (icaoCode != null) 'icao': icaoCode,
      'name': name,
      'country': country,
      'city': city,
      'continent': continent,
      'lat': latitude.toString(),
      'lon': longitude.toString(),
      'visitCount': visitCount,
      'rating': rating,
      'isTransit': isTransit,
      'isHub': isHub,
      'isFavorite': isFavorite,
    };
  }
}

/// An airport code with its country's flag in front, e.g. 🇰🇷 ICN.
String flagIata(String? code, [String fallback = 'N/A']) {
  if (code == null || code.isEmpty) return fallback;
  final country = Airport._countries[code];
  if (country == null) return code;
  final flag = String.fromCharCodes([
    for (final letter in country.codeUnits) 0x1F1E6 + letter - 0x41,
  ]);
  return '$flag $code';
}
