// lib/providers/airline_provider.dart

import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/flight_plus/flight_tools.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Firebase Imports
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:jidoapp/utils/airline_merge.dart';

class FlightScatterPlotPoint {
  final FlightLog flight;
  final double durationMinutes;
  final double distanceKm;
  final Color color;

  FlightScatterPlotPoint({
    required this.flight,
    required this.durationMinutes,
    required this.distanceKm,
    required this.color,
  });
}

// 변경됨: 항공사 이름 대신 ICAO (Code3) 코드로 매핑
const Map<String, String> airlineAlliances = {
  // SkyTeam
  "AMX": "SkyTeam", // Aeroméxico
  "AEA": "SkyTeam", // Air Europa
  "AFR": "SkyTeam", // Air France
  "CAL": "SkyTeam", // China Airlines
  "CES": "SkyTeam", // China Eastern
  "DAL": "SkyTeam", // Delta Air Lines
  "GIA": "SkyTeam", // Garuda Indonesia
  "KLM": "SkyTeam", // KLM
  "KAL": "SkyTeam", // Korean Air
  "MEA": "SkyTeam", // Middle East Airlines
  "SVA": "SkyTeam", // Saudia
  "SAS": "SkyTeam", // Scandinavian Airlines (SAS)
  "ROT": "SkyTeam", // Tarom
  "HVN": "SkyTeam", // Vietnam Airlines
  "VIR": "SkyTeam", // Virgin Atlantic
  "CXA": "SkyTeam", // Xiamen Airlines
  "KQA": "SkyTeam", // Kenya Airways
  "ARG": "SkyTeam", // Aerolineas Argentinas

  // Star Alliance
  "AEE": "Star Alliance", // Aegean Airlines
  "ACA": "Star Alliance", // Air Canada
  "CCA": "Star Alliance", // Air China
  "AIC": "Star Alliance", // Air India
  "ANZ": "Star Alliance", // Air New Zealand
  "ANA": "Star Alliance", // All Nippon Airways
  "AAR": "Star Alliance", // Asiana Airlines
  "AUA": "Star Alliance", // Austrian Airlines
  "AVA": "Star Alliance", // Avianca
  "BEL": "Star Alliance", // Brussels Airlines
  "CMP": "Star Alliance", // Copa Airlines
  "CTN": "Star Alliance", // Croatia Airlines
  "MSR": "Star Alliance", // EgyptAir
  "ETH": "Star Alliance", // Ethiopian Airlines
  "EVA": "Star Alliance", // EVA Air
  "LOT": "Star Alliance", // LOT Polish Airlines
  "DLH": "Star Alliance", // Lufthansa
  "CSZ": "Star Alliance", // Shenzhen Airlines
  "SIA": "Star Alliance", // Singapore Airlines
  "SAA": "Star Alliance", // South African Airways
  "SWR": "Star Alliance", // SWISS International Air Lines
  "TAP": "Star Alliance", // TAP Air Portugal
  "THA": "Star Alliance", // Thai Airways International
  "THY": "Star Alliance", // Turkish Airlines
  "UAL": "Star Alliance", // United Airlines

  // OneWorld
  "ASA": "OneWorld", // Alaska Airlines
  "ALK": "OneWorld", // SriLankan Airlines
  "AAL": "OneWorld", // American Airlines
  "BAW": "OneWorld", // British Airways
  "CPA": "OneWorld", // Cathay Pacific
  "FJI": "OneWorld", // Fiji Airways
  "FIN": "OneWorld", // Finnair
  "IBE": "OneWorld", // Iberia
  "JAL": "OneWorld", // Japan Airlines
  "MAS": "OneWorld", // Malaysia Airlines
  "OMA": "OneWorld", // Oman Air
  "QFA": "OneWorld", // Qantas
  "QTR": "OneWorld", // Qatar Airways
  "RAM": "OneWorld", // Royal Air Maroc
  "RJA": "OneWorld"  // Royal Jordanian
};

/// Some members share their ICAO code with other carriers (SIA is also Air
/// Sicilia, THY also Thalys), so those count only under the member's IATA code.
const _sharedCodeMembers = {
  'AAL': 'AA',
  'ARG': 'AR',
  'CMP': 'CM',
  'ETH': 'ET',
  'GIA': 'GA',
  'SAA': 'SA',
  'SIA': 'SQ',
  'SWR': 'LX',
  'THY': 'TK',
};

/// Preferred IATA carrier when multiple airlines share an ICAO (code3) code.
const _code3Owners = {
  ..._sharedCodeMembers,
  'ABL': 'BX', // Air Busan
  'ARE': 'LA', // LATAM Colombia
  'AWQ': 'QZ', // Indonesia AirAsia
  'AZW': 'UM', // Air Zimbabwe
  'BHA': 'U4', // Buddha Air
  'COA': 'CO', // Continental Airlines
  'KNE': 'XY', // Flynas
  'LDA': 'LW', // Lauda Europe
  'LNI': 'JT', // Lion Air
  'MXD': 'OD', // Batik Air Malaysia
  'PAL': 'PR', // Philippine Airlines
  'PGT': 'PC', // Pegasus Airlines
  'ROU': 'RV', // Air Canada Rouge
  'SKW': 'OO', // SkyWest Airlines
  'TAI': 'TA', // Avianca El Salvador
  'TOK': 'BV', // Toki Air
  'TUI': 'X3', // TUI fly Deutschland
  'VRE': 'HF', // Air Côte d'Ivoire
};

int _code3Rank(Airline a, String? ownerCode) {
  var score = 0;
  if (ownerCode != null && a.code == ownerCode) score += 100;
  if (a.code.length == 2 && a.code != 'N/A') score += 10;
  if (RegExp(r'^[A-Z]{2}$').hasMatch(a.code)) score += 5;
  if (a.airlineType == 'FSC' || a.airlineType == 'LCC') score += 3;
  return score;
}

/// Resolves a 3-letter ICAO [code3] to the preferred active carrier.
Airline? airlineWithCode3(Iterable<Airline> airlines, String code3) {
  final upper = code3.toUpperCase();
  final owner = _code3Owners[upper];
  Airline? best;
  var bestScore = -1;
  for (final a in airlines) {
    if (a.code3?.toUpperCase() != upper) continue;
    final score = _code3Rank(a, owner);
    if (best == null || score > bestScore) {
      best = a;
      bestScore = score;
    }
  }
  return best;
}

/// Lookup map from 3-letter ICAO code to the preferred carrier.
Map<String, Airline> airlinesByCode3(Iterable<Airline> airlines) {
  final out = <String, Airline>{};
  final scores = <String, int>{};
  for (final a in airlines) {
    final c3 = a.code3?.toUpperCase();
    if (c3 == null || c3.isEmpty) continue;
    final score = _code3Rank(a, _code3Owners[c3]);
    if (!out.containsKey(c3) || score > scores[c3]!) {
      out[c3] = a;
      scores[c3] = score;
    }
  }
  return out;
}

/// The alliance this airline belongs to, or null.
String? allianceOf(Airline airline) {
  final member = _sharedCodeMembers[airline.code3];
  if (member != null && airline.code != member) return null;
  return airlineAlliances[airline.code3];
}

enum TimeType { departure, arrival, inFlight }

class AirlineProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isLoading = true;
  List<Airline> _airlines = [];
  List<FlightConnection> _flightConnections = [];
  List<Itinerary> _itineraries = [];

  bool get isLoading => _isLoading;
  List<Airline> get airlines => _airlines;
  List<FlightConnection> get flightConnections => _flightConnections;
  List<Itinerary> get itineraries => _itineraries;

  List<FlightLog> get allFlightLogs {
    final itineraryMap = {for (final i in _itineraries) i.id: i};
    List<FlightLog> logs = [];
    for (var airline in _airlines) {
      logs.addAll(airline.logs.map((log) {
        var ticketPrice = log.ticketPrice;
        var isMileageTicket = log.isMileageTicket;
        var vat = log.vat;
        var bookingDate = log.bookingDate;
        if (log.itineraryId != null) {
          final itinerary = itineraryMap[log.itineraryId];
          if (itinerary != null) {
            ticketPrice = itinerary.ticketPrice;
            isMileageTicket = itinerary.isMileageTicket;
            vat = itinerary.vat;
            bookingDate = itinerary.bookingDate;
          }
        }

        return FlightLog(
          id: log.id,
          flightNumber: log.flightNumber,
          times: log.times,
          date: log.date,
          airlineName: airline.name,
          airlineCode: airline.code,
          departureIata: log.departureIata,
          arrivalIata: log.arrivalIata,
          scheduledDepartureTime: log.scheduledDepartureTime,
          scheduledArrivalTime: log.scheduledArrivalTime,
          aircraft: log.aircraft,
          seatClass: log.seatClass,
          ticketPrice: ticketPrice,
          vat: vat,
          isMileageTicket: isMileageTicket,
          mileageAirline: log.mileageAirline,
          bookingDate: bookingDate,
          duration: log.duration,
          delay: log.delay,
          isCanceled: log.isCanceled,
          departureTerminal: log.departureTerminal,
          departureGate: log.departureGate,
          arrivalTerminal: log.arrivalTerminal,
          arrivalGate: log.arrivalGate,
          ticketPhoto: log.ticketPhoto,
          memo: log.memo,
          photos: log.photos,
          rating: log.rating,
          itineraryId: log.itineraryId,
          upgradePrice: log.upgradePrice,
          isUpgradedWithMiles: log.isUpgradedWithMiles,
          upgradeVat: log.upgradeVat,
          upgradeDate: log.upgradeDate,
          upgradeMileageAirline: log.upgradeMileageAirline,
        );
      }));
    }
    logs.sort((a, b) {
      final dateA = _parseFlexibleDate(a.date);
      final dateB = _parseFlexibleDate(b.date);
      if (dateA == null && dateB == null) return 0;
      if (dateA == null) return 1;
      if (dateB == null) return -1;
      return dateB.compareTo(dateA);
    });
    return logs;
  }

  List<Purchase> get purchases {
    final List<Purchase> purchaseList = [];
    final Set<String> processedLogIds = {};

    for (final itinerary in _itineraries) {
      if (itinerary.flightLogIds.isEmpty) continue;

      final logsInItinerary = itinerary.flightLogIds
          .map((id) => getFlightLogById(id))
          .whereType<FlightLog>()
          .toList();

      if (logsInItinerary.isEmpty) continue;

      logsInItinerary.sort((a, b) {
        final dateA = DateTime.tryParse(a.date);
        final dateB = DateTime.tryParse(b.date);
        if (dateA == null || dateB == null) return 0;
        return dateA.compareTo(dateB);
      });

      final description = logsInItinerary.map((l) => l.flightNumber).join(', ');

      purchaseList.add(Purchase(
          id: itinerary.id,
          description: 'Itinerary: $description',
          price: itinerary.ticketPrice,
          isMileage: itinerary.isMileageTicket,
          date: itinerary.bookingDate ?? logsInItinerary.first.date,
          isItinerary: true,
          flightCount: logsInItinerary.length,
          route: '${logsInItinerary.first.departureIata} → ${logsInItinerary.last.arrivalIata}'
      ));

      processedLogIds.addAll(itinerary.flightLogIds);
    }

    for (final log in allFlightLogs) {
      if (!processedLogIds.contains(log.id) && !log.isCanceled) {
        purchaseList.add(Purchase(
            id: log.id,
            description: '${log.airlineName} ${log.flightNumber}',
            price: log.ticketPrice,
            isMileage: log.isMileageTicket,
            date: log.bookingDate,
            isItinerary: false,
            flightCount: 1,
            route: '${log.departureIata} → ${log.arrivalIata}'
        ));
      }
    }

    purchaseList.sort((a, b) {
      final dateA = DateTime.tryParse(a.date ?? '');
      final dateB = DateTime.tryParse(b.date ?? '');
      if (dateA == null && dateB == null) return 0;
      if (dateA == null) return 1;
      if (dateB == null) return -1;
      return dateB.compareTo(dateA);
    });

    return purchaseList;
  }

  late final Future<void> _firstLoad;

  AirlineProvider() {
    _firstLoad = _initializeData();
  }

  /// 편명 앞의 항공사 코드. 편명 형식이 아니면(예: 'Unknown') 'N/A'.
  @visibleForTesting
  static String extractAirlineCode(String flightNumber) {
    final cleanFlightNumber = flightNumber.toUpperCase().replaceAll(' ', '');
    final regex = RegExp(r'^([A-Z]{3}|[A-Z][A-Z0-9]|[0-9][A-Z])(?=\d{1,4}[A-Z]?$)');
    return regex.firstMatch(cleanFlightNumber)?.group(1) ?? 'N/A';
  }

  /// 편명에서 읽은 코드를 목록의 코드로 맞춘다. 3글자(ICAO)면 2글자 코드로 바꾼다.
  String _codeFromFlightNumber(String flightNumber, String airlineName) {
    final code = extractAirlineCode(flightNumber);
    if (code.length != 3 || code == 'N/A') return code;
    final (normalizedName, _) = currentAirline(airlineName, '');
    for (final airline in _airlines) {
      if (airline.code3 == code &&
          (airline.name == airlineName || airline.name == normalizedName)) {
        return airline.code;
      }
    }
    return airlineWithCode3(_airlines, code)?.code ?? code;
  }

  /// 번들 항공사 목록. 기록을 읽을 때마다 여기서 새로 만든다.
  List<dynamic> _bundled = const [];

  Future<void> _initializeData() async {
    _isLoading = true;
    beginLoading();
    notifyListeners();
    try {
      _bundled = json.decode(await rootBundle.loadString('assets/airlines.json')) as List;
      await _loadRecords();
    } catch (e) {
      if (kDebugMode) print('Error during data initialization: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  // 기기 기록을 먼저 읽고, 서버를 읽는 데 성공하면 서버 값으로 바꾼다. 그동안 바꾼 것은
  // applyLoaded가 읽은 기록 위에 얹는다.
  Future<void> _loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;
    applyLoaded(prefs, () => _readRecords(prefs, null), done: user == null);
    if (user == null) return;
    notifyListeners();
    Map<String, dynamic>? server;
    try {
      server = (await UserDocLoader.instance.load(user.uid)).data();
    } catch (e) {
      if (kDebugMode) print("Failed to load airline data from server: $e");
    }
    applyLoaded(prefs, () => _readRecords(prefs, server));
  }

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    final values = <String, Object?>{};
    for (final field in encodeRecords().keys) {
      values[field] = prefs.getString(field);
      if (server?[field] case final String text) {
        values[field] = text;
        prefs.setString(field, text);
      }
    }
    decodeRecords(values);
  }

  @override
  String get recordsName => 'airline';

  // 기록이 있는 항공사만 저장한다. 나머지는 불러올 때 번들 목록에서 채워진다.
  @override
  Map<String, Object?> encodeRecords() => {
        'saved_airlines_data': json.encode(
            _airlines.map((a) => a.toJson()).where(airlineJsonHasUserData).toList()),
        'saved_flight_connections':
            json.encode(_flightConnections.map((c) => c.toJson()).toList()),
        'saved_itineraries_data': json.encode(_itineraries.map((i) => i.toJson()).toList()),
      };

  @override
  void decodeRecords(Map<String, Object?> values) {
    List<T> read<T>(String field, T Function(Map<String, dynamic>) parse) {
      final text = values[field];
      if (text is! String || text.isEmpty) return [];
      try {
        return [for (final item in json.decode(text) as List) parse(item)];
      } catch (e) {
        if (kDebugMode) print('Failed to read $field: $e');
        return [];
      }
    }

    _airlines = [for (final item in _bundled) Airline.fromJson(item)];
    mergeLoadedAirlines(_airlines, read('saved_airlines_data', Airline.fromJson));
    hideUnusedAirlines(_airlines, _bundled);
    _airlines.sort((a, b) => a.name.compareTo(b.name));
    _itineraries = read('saved_itineraries_data', Itinerary.fromJson);
    _flightConnections = read('saved_flight_connections', FlightConnection.fromJson);
  }

  @override
  void saveRecords(Set<String> changed) => _saveAllData();

  Future<void> _saveAllData() async {
    if (holdSave()) return;
    final prefs = await SharedPreferences.getInstance();
    final values = encodeRecords();
    for (final entry in values.entries) {
      await prefs.setString(entry.key, entry.value as String);
    }

    final user = _auth.currentUser;
    if (user != null) UserRecords.instance.write(user.uid, values);
  }

  void addOrUpdateItinerary(Itinerary itinerary) {
    for (var i = 0; i < itinerary.flightLogIds.length; i++) {
      final logId = itinerary.flightLogIds[i];
      FlightLog? logToUpdate = getFlightLogById(logId);
      if (logToUpdate != null) {
        logToUpdate.itineraryId = itinerary.id;
        logToUpdate.ticketPrice = i == 0 ? itinerary.ticketPrice : null;
        logToUpdate.isMileageTicket = itinerary.isMileageTicket;
        logToUpdate.vat = i == 0 ? itinerary.vat : null;
        logToUpdate.bookingDate = itinerary.bookingDate;
      }
    }

    final index = _itineraries.indexWhere((i) => i.id == itinerary.id);
    if (index != -1) {
      _itineraries[index] = itinerary;
    } else {
      _itineraries.add(itinerary);
    }
    _saveAllData();
    notifyListeners();
  }

  void removeItinerary(String itineraryId, {List<String> excludedLogIds = const []}) {
    Itinerary? itinerary;
    try {
      itinerary = _itineraries.firstWhere((i) => i.id == itineraryId);
    } catch (e) {
      return;
    }

    var keptPrice = excludedLogIds.isNotEmpty;
    for (var logId in itinerary.flightLogIds) {
      if (excludedLogIds.contains(logId)) continue;
      final logToUpdate = getFlightLogById(logId);
      if (logToUpdate == null) continue;
      logToUpdate.itineraryId = null;
      if (!keptPrice) {
        logToUpdate.ticketPrice = itinerary.ticketPrice;
        logToUpdate.vat = itinerary.vat;
        logToUpdate.isMileageTicket = itinerary.isMileageTicket;
        logToUpdate.bookingDate = itinerary.bookingDate;
        keptPrice = true;
      } else if (logToUpdate.ticketPrice == itinerary.ticketPrice) {
        logToUpdate.ticketPrice = null;
        logToUpdate.vat = null;
      }
    }

    _itineraries.removeWhere((i) => i.id == itineraryId);
    _saveAllData();
    notifyListeners();
  }

  FlightLog? getFlightLogById(String logId) {
    for (var airline in _airlines) {
      try {
        final log = airline.logs.firstWhere((l) => l.id == logId);
        return log;
      } catch (e) { }
    }
    return null;
  }

  void addDetailedFlightLog(String airlineName, FlightLog newLog) {
    final String targetCode = (newLog.airlineCode != null && newLog.airlineCode != 'N/A')
        ? newLog.airlineCode!
        : _codeFromFlightNumber(newLog.flightNumber, airlineName);

    var airline = findAirlineFor(_airlines, airlineName, targetCode);
    if (airline == null) {
      airline = Airline(name: airlineName, code: targetCode);
      _airlines.add(airline);
      _airlines.sort((a, b) => a.name.compareTo(b.name));
    }

    if (airline.name != 'Unknown') {
      if (newLog.airlineName == null ||
          newLog.airlineName!.isEmpty ||
          newLog.airlineName == 'Unknown') {
        newLog.airlineName = airline.name;
      }
      if (newLog.airlineCode == null ||
          newLog.airlineCode!.isEmpty ||
          newLog.airlineCode == 'N/A') {
        newLog.airlineCode = airline.code;
      }
    }

    final existingLogIndex = airline.logs.indexWhere((log) => log.id == newLog.id);
    if (existingLogIndex != -1) {
      airline.logs[existingLogIndex] = newLog;
    } else {
      airline.logs.add(newLog);
    }
    notifyListeners();
    _saveAllData();
  }

  void updateFlightLog(FlightLog oldLog, FlightLog updatedLog) {
    Airline? oldAirlineContainer;
    int oldLogIndex = -1;
    for (var airline in _airlines) {
      oldLogIndex = airline.logs.indexWhere((log) => log.id == oldLog.id);
      if (oldLogIndex != -1) {
        oldAirlineContainer = airline;
        break;
      }
    }
    if (oldAirlineContainer != null) {
      oldAirlineContainer.logs.removeAt(oldLogIndex);
    }
    addDetailedFlightLog(updatedLog.airlineName ?? 'Unknown', updatedLog);
  }

  void removeFlightLog(FlightLog logToRemove) {
    Airline? airline;
    try {
      airline = _airlines.firstWhere((a) => a.logs.any((log) => log.id == logToRemove.id));
    } catch (e) {
      return;
    }
    airline.logs.removeWhere((log) => log.id == logToRemove.id);

    if (logToRemove.itineraryId != null) {
      try {
        final itinerary = _itineraries.firstWhere((i) => i.id == logToRemove.itineraryId);
        itinerary.flightLogIds.remove(logToRemove.id);
        if (itinerary.flightLogIds.length < 2) {
          removeItinerary(itinerary.id);
        }
      } catch (e) { }
    }
    _flightConnections.removeWhere((connection) => connection.flightLogIds.contains(logToRemove.id));
    FlightExtras.instance.remove(logToRemove);

    notifyListeners();
    _saveAllData();
  }

  void addOtherMileageUsage(String airlineName, OtherMileageUsage newUsage) {
    final airline = _airlines.firstWhere((a) => a.name == airlineName,
        orElse: () {
          final newAirline = Airline(name: airlineName, code: 'N/A');
          _airlines.add(newAirline);
          _airlines.sort((a, b) => a.name.compareTo(b.name));
          return newAirline;
        });

    airline.otherUsages.add(newUsage);
    notifyListeners();
    _saveAllData();
  }

  void saveFlightConnection(FlightConnection connection) {
    if (connection.flightLogIds.length < 2) return;

    final index = _flightConnections.indexWhere((c) => c.id == connection.id);
    if (index != -1) {
      _flightConnections[index] = connection;
    } else {
      _flightConnections.add(connection);
    }
    _saveAllData();
    notifyListeners();
  }

  void removeFlightConnection(String connectionId) {
    _flightConnections.removeWhere((c) => c.id == connectionId);
    _saveAllData();
    notifyListeners();
  }

  void updateAirlineRating(String airlineName, double newRating) {
    try {
      final airline = _airlines.firstWhere((a) => a.name == airlineName);
      airline.rating = newRating;
      notifyListeners();
      _saveAllData();
    } catch (e) {
      if (kDebugMode) print("Could not find airline $airlineName to update rating.");
    }
  }

  void updateAirlineMileageBalance(String airlineName, double newBalance) {
    try {
      final airline = _airlines.firstWhere((a) => a.name == airlineName);
      airline.mileageBalance = newBalance;
      notifyListeners();
      _saveAllData();
    } catch (e) {
      if (kDebugMode) print("Could not find airline $airlineName to update mileage balance.");
    }
  }

  // 항공사 유형 업데이트 메서드 추가 (필요 시 호출하여 사용)
  void updateAirlineType(String airlineName, String newType) {
    try {
      final airline = _airlines.firstWhere((a) => a.name == airlineName);
      airline.airlineType = newType;
      notifyListeners();
      _saveAllData();
    } catch (e) {
      if (kDebugMode) print("Could not find airline $airlineName to update type.");
    }
  }

  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadiusKm = 6371.0;
    double dLat = _degreesToRadians(lat2 - lat1);
    double dLon = _degreesToRadians(lon2 - lon1);
    lat1 = _degreesToRadians(lat1);
    lat2 = _degreesToRadians(lat2);
    double a = sin(dLat / 2) * sin(dLat / 2) +
        sin(dLon / 2) * sin(dLon / 2) * cos(lat1) * cos(lat2);
    double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degreesToRadians(double degrees) {
    return degrees * pi / 180;
  }

  static DateTime? _parseFlexibleDate(String? raw) {
    if (raw == null) return null;
    final s = raw.trim();
    if (s.isEmpty || s.toLowerCase() == 'unknown' || s == 'N/A') return null;
    final full = DateTime.tryParse(s);
    if (full != null) return DateTime(full.year, full.month, full.day);
    final ym = RegExp(r'^(\d{4})[-/.](\d{1,2})$').firstMatch(s);
    if (ym != null) {
      final y = int.parse(ym[1]!), m = int.parse(ym[2]!);
      if (m >= 1 && m <= 12) return DateTime(y, m, 1);
    }
    final yOnly = RegExp(r'^(\d{4})$').firstMatch(s);
    if (yOnly != null) return DateTime(int.parse(yOnly[1]!), 1, 1);
    return null;
  }

  static (int, int)? _parseYearMonth(String? raw) {
    if (raw == null) return null;
    final s = raw.trim();
    if (s.isEmpty || s.toLowerCase() == 'unknown' || s == 'N/A') return null;
    final full = DateTime.tryParse(s);
    if (full != null) return (full.year, full.month);
    final ym = RegExp(r'^(\d{4})[-/.](\d{1,2})$').firstMatch(s);
    if (ym != null) {
      final y = int.parse(ym[1]!), m = int.parse(ym[2]!);
      if (m >= 1 && m <= 12) return (y, m);
    }
    return null;
  }

  static DateTime _endOfToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, 23, 59, 59);
  }

  static bool _isFutureLog(FlightLog log, DateTime endOfToday) {
    final d = _parseFlexibleDate(log.date);
    return d != null && d.isAfter(endOfToday);
  }

  List<FlightLog> _filterLogsByDate({DateTime? startDate, DateTime? endDate}) {
    final logs = allFlightLogs;
    final effectiveEnd = endDate ?? _endOfToday();
    return logs.where((log) {
      if (log.isCanceled) return false;
      final logDate = _parseFlexibleDate(log.date);
      if (logDate == null) {
        return startDate == null && endDate == null;
      }
      // 날짜만 비교한다. 시작일과 종료일은 둘 다 포함한다.
      if (startDate != null &&
          logDate.isBefore(DateTime(startDate.year, startDate.month, startDate.day))) {
        return false;
      }
      return logDate.isBefore(
        DateTime(effectiveEnd.year, effectiveEnd.month, effectiveEnd.day + 1),
      );
    }).toList();
  }

  Future<Map<String, dynamic>> _calculateDistancesAndLogs({
    DateTime? startDate,
    DateTime? endDate,
    required AirportProvider airportProvider,
  }) async {
    double totalDistance = 0.0;
    final filteredLogs = _filterLogsByDate(startDate: startDate, endDate: endDate);
    final logsWithDistance = <Map<String, dynamic>>[];

    for (var log in filteredLogs) {
      final departureAirport = airportProvider.allAirports.firstWhere(
            (airport) => airport.iataCode == log.departureIata,
        orElse: () => Airport(iataCode: 'N/A', name: 'Unknown', country: 'Unknown', latitude: 0.0, longitude: 0.0),
      );
      final arrivalAirport = airportProvider.allAirports.firstWhere(
            (airport) => airport.iataCode == log.arrivalIata,
        orElse: () => Airport(iataCode: 'N/A', name: 'Unknown', country: 'Unknown', latitude: 0.0, longitude: 0.0),
      );

      double distance = 0.0;
      if (departureAirport.iataCode != 'N/A' && arrivalAirport.iataCode != 'N/A') {
        distance = calculateDistance(
          departureAirport.latitude,
          departureAirport.longitude,
          arrivalAirport.latitude,
          arrivalAirport.longitude,
        );
      }
      totalDistance += distance;
      logsWithDistance.add({'log': log, 'distance': distance});
    }

    return {'totalDistance': totalDistance, 'logs': logsWithDistance};
  }

  Future<Map<String, double>> calculateDistanceStats({
    DateTime? startDate,
    DateTime? endDate,
    required AirportProvider airportProvider,
  }) async {
    final results = await _calculateDistancesAndLogs(
      startDate: startDate,
      endDate: endDate,
      airportProvider: airportProvider,
    );
    final totalDistance = results['totalDistance'] as double;
    final logs = results['logs'] as List<Map<String, dynamic>>;
    final flightCount = logs.length;
    final averageDistance = flightCount > 0 ? totalDistance / flightCount : 0.0;

    return {
      'total': totalDistance,
      'average': averageDistance,
    };
  }

  Future<Map<String, FlightLog?>> findLongestShortestFlightByDistance({
    DateTime? startDate,
    DateTime? endDate,
    required AirportProvider airportProvider,
  }) async {
    final results = await _calculateDistancesAndLogs(
      startDate: startDate,
      endDate: endDate,
      airportProvider: airportProvider,
    );
    // 공항을 몰라 거리가 0인 비행은 최장·최단에서 뺀다.
    final logsWithDistance = (results['logs'] as List<Map<String, dynamic>>)
        .where((entry) => (entry['distance'] as double) > 0)
        .toList();

    if (logsWithDistance.isEmpty) {
      return {'longest': null, 'shortest': null};
    }

    logsWithDistance.sort((a, b) => (b['distance'] as double).compareTo(a['distance'] as double));
    final longestFlight = logsWithDistance.first['log'] as FlightLog;
    final shortestFlight = logsWithDistance.last['log'] as FlightLog;

    return {'longest': longestFlight, 'shortest': shortestFlight};
  }

  int parseDuration(String? duration) {
    if (duration == null || duration.isEmpty) {
      return 0;
    }
    int totalMinutes = 0;
    final parts = duration.split(' ');
    for (var part in parts) {
      if (part.contains('h')) {
        final hours = int.tryParse(part.replaceAll('h', ''));
        if (hours != null) totalMinutes += hours * 60;
      } else if (part.contains('m')) {
        final minutes = int.tryParse(part.replaceAll('m', ''));
        if (minutes != null) totalMinutes += minutes;
      }
    }
    return totalMinutes;
  }

  Future<Map<String, double>> calculateDurationStats({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final filteredLogs = _filterLogsByDate(startDate: startDate, endDate: endDate);
    int totalMinutes = 0;
    for (var log in filteredLogs) {
      totalMinutes += parseDuration(log.duration);
    }
    final flightCount = filteredLogs.length;
    final averageMinutes = flightCount > 0 ? totalMinutes / flightCount : 0.0;

    return {
      'total': totalMinutes.toDouble(),
      'average': averageMinutes,
    };
  }

  Future<Map<String, FlightLog?>> findLongestShortestFlightByDuration({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final filteredLogs = _filterLogsByDate(startDate: startDate, endDate: endDate)
        .where((log) => parseDuration(log.duration) > 0)
        .toList();
    if (filteredLogs.isEmpty) {
      return {'longest': null, 'shortest': null};
    }

    filteredLogs.sort((a, b) => parseDuration(b.duration).compareTo(parseDuration(a.duration)));
    final longestFlight = filteredLogs.first;
    final shortestFlight = filteredLogs.last;

    return {'longest': longestFlight, 'shortest': shortestFlight};
  }

  Future<Map<String, double>> calculateFlightCountStats({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final filteredLogs = _filterLogsByDate(startDate: startDate, endDate: endDate);
    double totalCount = 0;
    for (var log in filteredLogs) {
      totalCount += log.times;
    }

    final daysInPeriod = (endDate != null && startDate != null)
        ? endDate.difference(startDate).inDays + 1
        : 0;

    final averageCount = totalCount > 0 && daysInPeriod > 0 ? totalCount / daysInPeriod : 0.0;

    return {
      'total': totalCount,
      'average': averageCount,
    };
  }

  Future<Map<String, FlightLog?>> findLongestShortestFlightByCount({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final filteredLogs = _filterLogsByDate(startDate: startDate, endDate: endDate);
    if (filteredLogs.isEmpty) {
      return {'longest': null, 'shortest': null};
    }

    filteredLogs.sort((a, b) => b.times.compareTo(a.times));
    final longestFlight = filteredLogs.first;

    filteredLogs.sort((a, b) => a.times.compareTo(b.times));
    final shortestFlight = filteredLogs.first;

    return {'longest': longestFlight, 'shortest': shortestFlight};
  }

  Future<Map<String, dynamic>> calculateMostFrequentPeriod({required DateFormat format}) async {
    final logs = allFlightLogs;
    if (logs.isEmpty) {
      return {'count': 0, 'period': 'N/A'};
    }

    final endOfToday = _endOfToday();
    final Map<String, int> periodCounts = {};
    for (var log in logs.where((log) => !log.isCanceled)) {
      final date = format.pattern == 'yyyy'
          ? _parseFlexibleDate(log.date)
          : DateTime.tryParse(log.date);
      if (date != null && !date.isAfter(endOfToday)) {
        String period;

        if (format.pattern == 'yyyy-ww') {
          final weekNumber = weekNumberOf(date);
          period = '${date.year}-${weekNumber.toString().padLeft(2, '0')}';
        } else {
          period = format.format(date);
        }

        periodCounts[period] = (periodCounts[period] ?? 0) + log.times;
      }
    }

    if (periodCounts.isEmpty) {
      return {'count': 0, 'period': 'N/A'};
    }

    final sortedPeriods = periodCounts.keys.toList()
      ..sort((a, b) {
        final countComparison = periodCounts[b]!.compareTo(periodCounts[a]!);
        if (countComparison != 0) return countComparison;

        final dateA = _parsePeriod(a, format);
        final dateB = _parsePeriod(b, format);
        if (dateA == null && dateB == null) return 0;
        if (dateA == null) return 1;
        if (dateB == null) return -1;
        return dateB.compareTo(dateA);
      });

    final mostFrequentPeriod = sortedPeriods.first;
    final mostFrequentCount = periodCounts[mostFrequentPeriod]!;

    return {'count': mostFrequentCount, 'period': mostFrequentPeriod};
  }

  @visibleForTesting
  static int weekNumberOf(DateTime date) {
    final firstDayOfYear = DateTime.utc(date.year, 1, 1);
    final daysOffset = (firstDayOfYear.weekday == DateTime.sunday) ? 6 : firstDayOfYear.weekday - 1;
    final startOfFirstWeek = firstDayOfYear.subtract(Duration(days: daysOffset));
    final daysSinceFirstWeek =
        DateTime.utc(date.year, date.month, date.day).difference(startOfFirstWeek).inDays;
    return (daysSinceFirstWeek / 7).floor() + 1;
  }

  DateTime? _parsePeriod(String period, DateFormat format) {
    try {
      if (format.pattern == 'yyyy') {
        return DateTime(int.parse(period));
      } else if (format.pattern == 'yyyy-MM') {
        final parts = period.split('-');
        return DateTime(int.parse(parts[0]), int.parse(parts[1]));
      } else if (format.pattern == 'yyyy-ww') {
        final parts = period.split('-');
        final year = int.parse(parts[0]);
        final week = int.parse(parts[1]);
        final firstDayOfYear = DateTime(year, 1, 4);
        final dayOfWeek = firstDayOfYear.weekday;
        final firstMonday = firstDayOfYear.subtract(Duration(days: dayOfWeek - 1));
        return firstMonday.add(Duration(days: (week - 1) * 7));
      }
    } catch(e) {
      return null;
    }
    return null;
  }

  Future<Map<String, dynamic>> calculateLongestStreakByMonthWithPeriod() async {
    final endOfToday = _endOfToday();
    final validLogs = allFlightLogs.where((log) => !log.isCanceled).toList();
    if (validLogs.isEmpty) return {'count': 0, 'period': ''};

    final monthSet = <(int, int)>{};
    for (final log in validLogs) {
      final full = DateTime.tryParse(log.date.trim());
      if (full != null) {
        if (!full.isAfter(endOfToday)) monthSet.add((full.year, full.month));
        continue;
      }
      final ym = _parseYearMonth(log.date);
      if (ym != null && !DateTime(ym.$1, ym.$2, 1).isAfter(endOfToday)) {
        monthSet.add(ym);
      }
    }
    final sortedMonths = monthSet.toList()
      ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));

    if (sortedMonths.isEmpty) return {'count': 0, 'period': ''};
    String fmt((int, int) ym) =>
        '${ym.$1.toString().padLeft(4, '0')}-${ym.$2.toString().padLeft(2, '0')}';

    int maxStreak = 0;
    int currentStreak = 0;
    String longestStreakStartMonth = '';
    String longestStreakEndMonth = '';
    String currentStreakStartMonth = '';

    (int, int)? previousMonth;

    for (int i = 0; i < sortedMonths.length; i++) {
      final current = sortedMonths[i];
      final monthStr = fmt(current);

      if (previousMonth == null) {
        currentStreak = 1;
        currentStreakStartMonth = monthStr;
      } else {
        final isConsecutive =
            (current.$1 == previousMonth.$1 && current.$2 == previousMonth.$2 + 1) ||
            (current.$1 == previousMonth.$1 + 1 && current.$2 == 1 && previousMonth.$2 == 12);

        if (isConsecutive) {
          currentStreak++;
        } else {
          if (currentStreak > maxStreak) {
            maxStreak = currentStreak;
            longestStreakStartMonth = currentStreakStartMonth;
            longestStreakEndMonth = fmt(previousMonth);
          }
          currentStreak = 1;
          currentStreakStartMonth = monthStr;
        }
      }

      if (i == sortedMonths.length - 1) {
        if (currentStreak > maxStreak) {
          maxStreak = currentStreak;
          longestStreakStartMonth = currentStreakStartMonth;
          longestStreakEndMonth = monthStr;
        }
      }
      previousMonth = current;
    }

    if (maxStreak == 0 && sortedMonths.isNotEmpty) {
      maxStreak = 1;
      longestStreakStartMonth = fmt(sortedMonths.first);
      longestStreakEndMonth = longestStreakStartMonth;
    }

    final period = maxStreak > 1 ? '$longestStreakStartMonth ~ $longestStreakEndMonth' : (maxStreak == 1 ? longestStreakStartMonth : '');
    return {'count': maxStreak, 'period': period};
  }

  Future<Map<String, dynamic>> calculateLongestStreakByYearWithPeriod() async {
    final endOfToday = _endOfToday();
    final validLogs = allFlightLogs.where((log) => !log.isCanceled).toList();
    if (validLogs.isEmpty) return {'count': 0, 'period': ''};

    final yearSet = <int>{};
    for (final log in validLogs) {
      final parsed = _parseFlexibleDate(log.date);
      if (parsed != null && !parsed.isAfter(endOfToday)) {
        yearSet.add(parsed.year);
      }
    }
    final uniqueYears = yearSet.toList()..sort();

    if (uniqueYears.isEmpty) return {'count': 0, 'period': ''};

    int maxStreak = 0;
    int currentStreak = 0;
    int longestStreakStartYear = 0;
    int longestStreakEndYear = 0;
    int currentStreakStartYear = 0;

    for (int i = 0; i < uniqueYears.length; i++) {
      final year = uniqueYears[i];
      if (i == 0) {
        currentStreak = 1;
        currentStreakStartYear = year;
      } else {
        if (year == uniqueYears[i - 1] + 1) {
          currentStreak++;
        } else {
          if (currentStreak > maxStreak) {
            maxStreak = currentStreak;
            longestStreakStartYear = currentStreakStartYear;
            longestStreakEndYear = uniqueYears[i - 1];
          }
          currentStreak = 1;
          currentStreakStartYear = year;
        }
      }

      if (i == uniqueYears.length - 1) {
        if (currentStreak > maxStreak) {
          maxStreak = currentStreak;
          longestStreakStartYear = currentStreakStartYear;
          longestStreakEndYear = year;
        }
      }
    }

    if (maxStreak == 0 && uniqueYears.isNotEmpty) {
      maxStreak = 1;
      longestStreakStartYear = uniqueYears.first;
      longestStreakEndYear = uniqueYears.first;
    }

    final period = maxStreak > 1
        ? '$longestStreakStartYear ~ $longestStreakEndYear'
        : (maxStreak == 1 ? '$longestStreakStartYear' : '');

    return {'count': maxStreak, 'period': period};
  }

  Future<Map<String, dynamic>> getFrequencyStats(String pattern) async {
    final logs = allFlightLogs;
    if (logs.isEmpty) {
      return {'distribution': {}, 'most_frequent': 'N/A', 'count': 0};
    }

    final endOfToday = _endOfToday();
    final Map<String, int> periodCounts = {};
    final format = DateFormat(pattern);

    for (var log in logs.where((log) => !log.isCanceled)) {
      DateTime? date;
      if (pattern == 'yyyy') {
        date = _parseFlexibleDate(log.date);
      } else if (pattern == 'MMMM') {
        final ym = _parseYearMonth(log.date);
        date = DateTime.tryParse(log.date.trim()) ??
            (ym != null ? DateTime(ym.$1, ym.$2, 1) : null);
      } else {
        date = DateTime.tryParse(log.date.trim());
      }
      if (date != null && !date.isAfter(endOfToday)) {
        String period = format.format(date);
        periodCounts[period] = (periodCounts[period] ?? 0) + log.times;
      }
    }

    if (periodCounts.isEmpty) {
      return {'distribution': {}, 'most_frequent': 'N/A', 'count': 0};
    }

    final sortedPeriods = periodCounts.keys.toList()
      ..sort((a, b) => periodCounts[b]!.compareTo(periodCounts[a]!));

    final mostFrequentPeriod = sortedPeriods.first;
    final mostFrequentCount = periodCounts[mostFrequentPeriod]!;

    return {'distribution': periodCounts, 'most_frequent': mostFrequentPeriod, 'count': mostFrequentCount};
  }

  Future<Map<String, dynamic>> getHourlyFrequencyStats({required TimeType timeType}) async {
    final logs = allFlightLogs;
    if (logs.isEmpty) {
      return {'distribution': {}, 'most_frequent': 'N/A', 'count': 0};
    }

    final endOfToday = _endOfToday();
    final Map<int, int> hourlyCounts = {for (var i = 0; i < 24; i++) i: 0};

    for (var log in logs.where((log) => !log.isCanceled && !_isFutureLog(log, endOfToday))) {
      if (timeType == TimeType.inFlight) {
        final depTimeStr = log.scheduledDepartureTime;
        final arrTimeStr = log.scheduledArrivalTime;
        if (depTimeStr != null && depTimeStr != 'Unknown' && arrTimeStr != null && arrTimeStr != 'Unknown') {
          final depParts = depTimeStr.split(':');
          final arrParts = arrTimeStr.split(':');
          if (depParts.length == 2 && arrParts.length == 2) {
            final startHour = int.tryParse(depParts[0]);
            final endHour = int.tryParse(arrParts[0]);
            final startMinute = int.tryParse(depParts[1]);
            final flightMinutes = parseDuration(log.duration);
            if (startHour != null && startMinute != null && flightMinutes > 0) {
              // 출발·도착 시각은 각자 현지 시각이라 빼면 시차만큼 틀린다. 비행시간을
              // 알면 출발지 시각에 더해 센다.
              final end = startHour * 60 + startMinute + flightMinutes;
              for (int h = startHour; h * 60 < end && h < startHour + 24; h++) {
                hourlyCounts[h % 24] = (hourlyCounts[h % 24] ?? 0) + log.times;
              }
            } else if (startHour != null && endHour != null) {
              if (startHour <= endHour) {
                for (int h = startHour; h < endHour; h++) {
                  hourlyCounts[h] = (hourlyCounts[h] ?? 0) + log.times;
                }
              } else {
                for (int h = startHour; h < 24; h++) {
                  hourlyCounts[h] = (hourlyCounts[h] ?? 0) + log.times;
                }
                for (int h = 0; h < endHour; h++) {
                  hourlyCounts[h] = (hourlyCounts[h] ?? 0) + log.times;
                }
              }
            }
          }
        }
      } else {
        final timeString = timeType == TimeType.departure ? log.scheduledDepartureTime : log.scheduledArrivalTime;
        if (timeString != null && timeString != 'Unknown') {
          final timeParts = timeString.split(':');
          if (timeParts.length == 2) {
            final hour = int.tryParse(timeParts[0]);
            if (hour != null && hour >= 0 && hour < 24) {
              hourlyCounts[hour] = (hourlyCounts[hour] ?? 0) + log.times;
            }
          }
        }
      }
    }

    if (hourlyCounts.values.every((element) => element == 0)) {
      return {'distribution': {}, 'most_frequent': 'N/A', 'count': 0};
    }

    final sortedHours = hourlyCounts.keys.toList()
      ..sort((a, b) => hourlyCounts[b]!.compareTo(hourlyCounts[a]!));

    final mostFrequentHour = sortedHours.first;
    final mostFrequentCount = hourlyCounts[mostFrequentHour]!;

    final nextHour = (mostFrequentHour + 1) % 24;
    final mostFrequentString = '${mostFrequentHour.toString().padLeft(2, '0')}:00~${nextHour.toString().padLeft(2, '0')}:00';

    final Map<String, int> stringKeyDistribution = hourlyCounts.map((key, value) => MapEntry(key.toString(), value));

    return {
      'distribution': stringKeyDistribution,
      'most_frequent': mostFrequentString,
      'count': mostFrequentCount
    };
  }

  void toggleFavoriteStatus(String airlineName) {
    try {
      final airline = _airlines.firstWhere((a) => a.name == airlineName);
      airline.isFavorite = !airline.isFavorite;
      _saveAllData();
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        print('Error toggling favorite status: $e');
      }
    }
  }

  Future<Map<String, int>> getDurationDistributionStats() async {
    final endOfToday = _endOfToday();
    final logs = allFlightLogs.where(
      (log) =>
          !log.isCanceled &&
          !_isFutureLog(log, endOfToday) &&
          log.duration != null &&
          log.duration != 'Unknown',
    );

    final Map<String, int> distribution = {
      '~1h': 0,
      '1–3h': 0,
      '3–6h': 0,
      '6–10h': 0,
      '10–14h': 0,
      '14h+': 0,
    };

    for (var log in logs) {
      final minutes = parseDuration(log.duration);
      if (minutes > 0) {
        if (minutes < 60) {
          distribution['~1h'] = (distribution['~1h'] ?? 0) + log.times;
        } else if (minutes < 180) {
          distribution['1–3h'] = (distribution['1–3h'] ?? 0) + log.times;
        } else if (minutes < 360) {
          distribution['3–6h'] = (distribution['3–6h'] ?? 0) + log.times;
        } else if (minutes < 600) {
          distribution['6–10h'] = (distribution['6–10h'] ?? 0) + log.times;
        } else if (minutes < 840) {
          distribution['10–14h'] = (distribution['10–14h'] ?? 0) + log.times;
        } else {
          distribution['14h+'] = (distribution['14h+'] ?? 0) + log.times;
        }
      }
    }
    return distribution;
  }

  Future<Map<String, int>> getDistanceDistributionStats({required AirportProvider airportProvider}) async {
    final endOfToday = _endOfToday();
    final logs = allFlightLogs.where(
      (log) => !log.isCanceled && !_isFutureLog(log, endOfToday),
    );

    final Map<String, int> distribution = {
      '~500km': 0,
      '500-1,500km': 0,
      '1,500-4,000km': 0,
      '4,000-8,000km': 0,
      '8,000-12,000km': 0,
      '12,000km+': 0,
    };

    for (var log in logs) {
      final departureAirport = airportProvider.allAirports.firstWhere(
            (airport) => airport.iataCode == log.departureIata,
        orElse: () => Airport(iataCode: '', name: '', country: '', latitude: 0, longitude: 0),
      );
      final arrivalAirport = airportProvider.allAirports.firstWhere(
            (airport) => airport.iataCode == log.arrivalIata,
        orElse: () => Airport(iataCode: '', name: '', country: '', latitude: 0, longitude: 0),
      );

      if (departureAirport.iataCode.isNotEmpty && arrivalAirport.iataCode.isNotEmpty) {
        final distance = calculateDistance(
          departureAirport.latitude,
          departureAirport.longitude,
          arrivalAirport.latitude,
          arrivalAirport.longitude,
        );
        if (distance > 0) {
          if (distance < 500) {
            distribution['~500km'] = (distribution['~500km'] ?? 0) + log.times;
          } else if (distance < 1500) {
            distribution['500-1,500km'] = (distribution['500-1,500km'] ?? 0) + log.times;
          } else if (distance < 4000) {
            distribution['1,500-4,000km'] = (distribution['1,500-4,000km'] ?? 0) + log.times;
          } else if (distance < 8000) {
            distribution['4,000-8,000km'] = (distribution['4,000-8,000km'] ?? 0) + log.times;
          } else if (distance < 12000) {
            distribution['8,000-12,000km'] = (distribution['8,000-12,000km'] ?? 0) + log.times;
          } else {
            distribution['12,000km+'] = (distribution['12,000km+'] ?? 0) + log.times;
          }
        }
      }
    }
    return distribution;
  }

  Future<List<FlightScatterPlotPoint>> getScatterPlotData({required AirportProvider airportProvider}) async {
    final List<FlightScatterPlotPoint> plotData = [];
    final logs = allFlightLogs;

    Color colorFromHex(String? hexString, {Color fallback = Colors.grey}) {
      if (hexString == null || hexString.isEmpty) return fallback;
      final buffer = StringBuffer();
      if (hexString.length == 6 || hexString.length == 7) buffer.write('ff');
      buffer.write(hexString.replaceFirst('#', ''));
      try {
        return Color(int.parse(buffer.toString(), radix: 16));
      } catch (e) {
        return fallback;
      }
    }

    final endOfToday = _endOfToday();
    for (var log in logs) {
      if (log.duration == null ||
          log.duration == 'Unknown' ||
          log.isCanceled ||
          _isFutureLog(log, endOfToday)) {
        continue;
      }

      final durationMinutes = parseDuration(log.duration).toDouble();
      if (durationMinutes <= 0) continue;

      final departureAirport = airportProvider.allAirports.firstWhere((a) => a.iataCode == log.departureIata, orElse: () => Airport(iataCode: '', name: '', country: '', latitude: 0, longitude: 0));
      final arrivalAirport = airportProvider.allAirports.firstWhere((a) => a.iataCode == log.arrivalIata, orElse: () => Airport(iataCode: '', name: '', country: '', latitude: 0, longitude: 0));

      if (departureAirport.iataCode.isEmpty || arrivalAirport.iataCode.isEmpty) continue;

      final distanceKm = calculateDistance(
          departureAirport.latitude,
          departureAirport.longitude,
          arrivalAirport.latitude,
          arrivalAirport.longitude
      );
      if (distanceKm <= 0) continue;

      Color pointColor = Colors.grey;
      if (log.airlineName != null && log.airlineName != 'Unknown') {
        final airline = findAirlineFor(_airlines, log.airlineName!, log.airlineCode ?? 'N/A');
        if (airline != null) pointColor = colorFromHex(airline.themeColorHex, fallback: Colors.grey);
      }

      plotData.add(FlightScatterPlotPoint(
        flight: log,
        durationMinutes: durationMinutes,
        distanceKm: distanceKm,
        color: pointColor,
      ));
    }
    return plotData;
  }

  bool isDuplicateFlight({
    String? flightNumber,
    String? date,
    String? originIata,
    String? destinationIata,
  }) {
    if (date == null || date.isEmpty || date == 'Unknown') return false;

    if (flightNumber != null && flightNumber.isNotEmpty && flightNumber != 'N/A' && flightNumber != 'Unknown') {
      return allFlightLogs.any((log) =>
      log.flightNumber == flightNumber &&
          log.date == date
      );
    }
    else if (originIata != null && originIata.isNotEmpty && destinationIata != null && destinationIata.isNotEmpty) {
      return allFlightLogs.any((log) =>
      log.departureIata == originIata &&
          log.arrivalIata == destinationIata &&
          log.date == date
      );
    }

    return false;
  }
  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  // prefs 로컬 데이터를 먼저 비운 후 Firestore에서 새로 로드
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    _isLoading = true;
    notifyListeners();
    await _loadRecords();
    await FlightExtras.instance.reload();
    _isLoading = false;
    notifyListeners();
  }


}