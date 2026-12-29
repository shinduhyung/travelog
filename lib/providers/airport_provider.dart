// lib/providers/airport_provider.dart

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:jidoapp/models/airport_model.dart';
import 'package:jidoapp/models/airport_visit_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Firebase Imports
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';

const int _notProvided = -9999;

class AirportProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isLoading = true;
  String? _error;
  List<Airport> _allAirports = [];

  Map<String, List<AirportVisitEntry>> _airportVisitHistory = {};
  Map<String, double> _airportRatings = {};
  Map<String, bool> _airportHubs = {};
  Map<String, bool> _airportFavorites = {};

  Map<String, String> _airportMemos = {};
  Map<String, List<String>> _airportPhotos = {};

  bool get isLoading => _isLoading;
  String? get error => _error;
  List<Airport> get allAirports => _allAirports;

  List<AirportVisitEntry> getVisitEntries(String iataCode) => _airportVisitHistory[iataCode] ?? [];
  int getVisitCount(String iataCode) => getVisitEntries(iataCode).length;
  bool isVisited(String iataCode) => getVisitCount(iataCode) > 0;

  Set<String> get visitedAirports => _airportVisitHistory.keys.toSet();

  double getRating(String iataCode) => _airportRatings[iataCode] ?? 0.0;

  bool isHub(String iataCode) => _airportHubs[iataCode] ?? false;
  // Hub는 항상 0개 또는 1개만 존재 — 현재 지정된 Hub의 IATA 코드 (없으면 null)
  String? get currentHubIata => _airportHubs.keys.isEmpty ? null : _airportHubs.keys.first;
  bool isFavorite(String iataCode) => _airportFavorites[iataCode] ?? false;

  String getMemo(String iataCode) => _airportMemos[iataCode] ?? '';
  List<String> getPhotos(String iataCode) => _airportPhotos[iataCode] ?? [];

  int getLoungeVisitCount(String iataCode) {
    final entries = getVisitEntries(iataCode);
    return entries.where((e) => e.isLoungeUsed).length;
  }

  double getAverageLoungeRating(String iataCode) {
    final entries = getVisitEntries(iataCode);
    final ratedVisits = entries.where((e) => e.isLoungeUsed && e.loungeRating != null && e.loungeRating! > 0).toList();
    if (ratedVisits.isEmpty) {
      return 0.0;
    }
    final sum = ratedVisits.fold<double>(0, (prev, e) => prev + e.loungeRating!);
    return sum / ratedVisits.length;
  }

  late final Future<void> _firstLoad;

  AirportProvider() {
    _firstLoad = _initializeData();
  }

  Future<void> _initializeData() async {
    beginLoading();
    try {
      final String jsonStr = await rootBundle.loadString('assets/airports.json');
      final Map<String, dynamic> jsonMap = json.decode(jsonStr);

      _allAirports = jsonMap.values
          .map((json) => Airport.fromJson(json))
          .where((airport) => airport.iataCode.length == 3 && airport.iataCode != 'N/A')
          .toList();

      await _loadAirportData();

    } catch (e) {
      _error = 'Failed to load airport data: $e';
      if (kDebugMode) {
        print(_error);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // --- Synchronization Logic (Local + Firestore) ---

  // 기기 기록을 먼저 읽고, 서버를 읽는 데 성공하면 서버 값으로 바꾼다. 그동안 바꾼 것은
  // applyLoaded가 읽은 기록 위에 얹는다.
  Future<void> _loadAirportData() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;
    applyLoaded(prefs, () => _readRecords(prefs, null), done: user == null);
    if (user != null) {
      notifyListeners();
      Map<String, dynamic>? server;
      try {
        server = (await UserDocLoader.instance.load(user.uid)).data();
      } catch (e) {
        if (kDebugMode) print("Failed to load airport data from server: $e");
      }
      applyLoaded(prefs, () => _readRecords(prefs, server));
    }
    // ⭐️ 마이그레이션: 과거에 여러 개 등록된 Hub를 1개로 정리
    _migrateToSingleHub();
  }

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    final fields = encodeRecords().keys.toList();
    _readFields({for (final field in fields) field: prefs.getString(field)});
    if (server != null) {
      for (final field in fields) {
        if (server[field] case final String text) prefs.setString(field, text);
      }
      _readFields(server);
    }
  }

  /// 값이 있는 필드만 메모리에 옮긴다. 하나가 깨져도 나머지는 읽는다.
  void _readFields(Map<String, Object?> values) {
    void read(String field, void Function(String) parse) {
      final text = values[field];
      if (text is! String) return;
      try {
        parse(text);
      } catch (e) {
        if (kDebugMode) print("Failed to read $field: $e");
      }
    }

    read('airport_visit_history', _parseHistory);
    read('airport_ratings', _parseRatings);
    read('airport_hubs', _parseHubs);
    read('airport_favorites', _parseFavorites);
    read('airport_memos',
        (text) => _airportMemos = Map<String, String>.from(json.decode(text)));
    read('airport_photos', _parsePhotos);
  }

  @override
  String get recordsName => 'airport';

  @override
  Map<String, Object?> encodeRecords() => {
        'airport_visit_history': json.encode(_airportVisitHistory.map(
            (iata, visits) => MapEntry(iata, visits.map((v) => v.toJson()).toList()))),
        'airport_ratings': json.encode(_airportRatings),
        'airport_hubs': json.encode(_airportHubs),
        'airport_favorites': json.encode(_airportFavorites),
        'airport_memos': json.encode(_airportMemos),
        'airport_photos': json.encode(_airportPhotos),
      };

  @override
  void decodeRecords(Map<String, Object?> values) {
    _airportVisitHistory = {};
    _airportRatings = {};
    _airportHubs = {};
    _airportFavorites = {};
    _airportMemos = {};
    _airportPhotos = {};
    _readFields(values);
  }

  @override
  void saveRecords(Set<String> changed) => _saveAirportData();

  // ─── Hub는 1개만 유지되도록 정리 (기존 다중 Hub 유저 대응) ──────────────
  // 방문 횟수가 많은 공항을 남기고, 동점이면 IATA 코드 알파벳순으로 결정 (항상 같은 결과 보장)
  void _migrateToSingleHub() {
    if (_airportHubs.length > 1) {
      final sortedHubs = _airportHubs.keys.toList()
        ..sort((a, b) {
          final visitCompare = getVisitCount(b).compareTo(getVisitCount(a));
          if (visitCompare != 0) return visitCompare;
          return a.compareTo(b); // 동점 시 IATA 코드 알파벳순
        });
      final keepIata = sortedHubs.first;
      _airportHubs = {keepIata: true};
      _saveAirportData();
      if (kDebugMode) {
        print("Migrated multiple hubs down to single hub: $keepIata");
      }
    }
  }

  void _parseHistory(String jsonStr) {
    Map<String, dynamic> decodedHistory = json.decode(jsonStr);
    _airportVisitHistory = decodedHistory.map((iata, visitsJson) {
      final List<dynamic> visitsList = visitsJson as List<dynamic>;
      return MapEntry(
        iata,
        visitsList.map((v) => AirportVisitEntry.fromJson(v)).toList(),
      );
    });
  }

  void _parseRatings(String jsonStr) {
    Map<String, dynamic> decodedRatings = json.decode(jsonStr);
    _airportRatings = decodedRatings.map((key, value) => MapEntry(key, (value as num).toDouble()));
  }

  void _parseHubs(String jsonStr) {
    Map<String, dynamic> decodedHubs = json.decode(jsonStr);
    _airportHubs = decodedHubs.map((key, value) => MapEntry(key, value as bool));
  }

  void _parseFavorites(String jsonStr) {
    Map<String, dynamic> decodedFavorites = json.decode(jsonStr);
    _airportFavorites = decodedFavorites.map((key, value) => MapEntry(key, value as bool));
  }

  void _parsePhotos(String jsonStr) {
    Map<String, dynamic> decodedPhotos = json.decode(jsonStr);
    _airportPhotos = decodedPhotos.map((iata, photoListJson) {
      return MapEntry(iata, List<String>.from(photoListJson));
    });
  }

  Future<void> _saveAirportData() async {
    if (holdSave()) return;
    final prefs = await SharedPreferences.getInstance();
    final values = encodeRecords();
    for (final entry in values.entries) {
      await prefs.setString(entry.key, entry.value as String);
    }

    final user = _auth.currentUser;
    if (user != null) UserRecords.instance.write(user.uid, values);
  }

  // --- Public Methods ---

  /// [undated]면 날짜 없는 방문으로 남긴다. 아니면 빈 날짜는 오늘로 채운다.
  void addVisitEntry(String iataCode, {bool undated = false, int? year, int? month, int? day, bool isTransfer = false, bool isLayover = false, bool isStopover = false}) {
    final now = DateTime.now();
    if (!_airportVisitHistory.containsKey(iataCode)) {
      _airportVisitHistory[iataCode] = [];
    }
    _airportVisitHistory[iataCode]!.add(
      AirportVisitEntry(
          year: undated ? null : year ?? now.year,
          month: undated ? null : month ?? now.month,
          day: undated ? null : day ?? now.day,
          isTransfer: isTransfer,
          isLayover: isLayover,
          isStopover: isStopover
      ),
    );
    _saveAirportData();
    notifyListeners();
  }

  void updateVisitEntry(String iataCode, int index, {
    int? year = _notProvided, int? month = _notProvided, int? day = _notProvided,
    bool? isTransfer, bool? isLayover, bool? isStopover,
    bool? isLoungeUsed, double? loungeRating,
    String? loungeMemo, List<String>? loungePhotos, int? loungeDurationInMinutes = _notProvided
  }) {
    final entries = _airportVisitHistory[iataCode];
    if (entries != null && index >= 0 && index < entries.length) {
      final entry = entries[index];

      if (year != _notProvided) entry.year = year;
      if (month != _notProvided) entry.month = month;
      if (day != _notProvided) entry.day = day;
      if (entry.day != null && entry.month != null) {
        final maxDay = DateUtils.getDaysInMonth(
          entry.year ?? 2024,
          entry.month!.clamp(1, 12),
        );
        if (entry.day! > maxDay) entry.day = maxDay;
      }

      if (isTransfer != null) entry.isTransfer = isTransfer;
      if (isLayover != null) entry.isLayover = isLayover;
      if (isStopover != null) entry.isStopover = isStopover;

      if (isLoungeUsed != null) {
        entry.isLoungeUsed = isLoungeUsed;
        if (!isLoungeUsed) {
          entry.loungeRating = null;
          entry.loungeMemo = null;
          entry.loungePhotos = [];
          entry.loungeDurationInMinutes = null;
        }
      }

      if (loungeRating != null) entry.loungeRating = loungeRating;

      if (loungeMemo != null) {
        entry.loungeMemo = loungeMemo.trim().isNotEmpty ? loungeMemo.trim() : null;
      }
      if (loungePhotos != null) {
        entry.loungePhotos = loungePhotos;
      }
      if (loungeDurationInMinutes != _notProvided) {
        entry.loungeDurationInMinutes = loungeDurationInMinutes;
      }

      _saveAirportData();
      notifyListeners();
    }
  }

  void removeVisitEntry(String iataCode, int index) {
    final entries = _airportVisitHistory[iataCode];
    if (entries != null && index >= 0 && index < entries.length) {
      entries.removeAt(index);
      if (entries.isEmpty) {
        _airportVisitHistory.remove(iataCode);
      }
      _saveAirportData();
      notifyListeners();
    }
  }

  void updateRating(String iataCode, double rating) {
    _airportRatings[iataCode] = rating;
    _saveAirportData();
    notifyListeners();
  }

  void updateHubStatus(String iataCode, bool isHub) {
    if (isHub) {
      _airportHubs.clear(); // ⭐️ Hub는 한 번에 1개만 — 기존 Hub 전부 해제 후 새로 지정
      _airportHubs[iataCode] = true;
    } else {
      _airportHubs.remove(iataCode);
    }
    _saveAirportData();
    notifyListeners();
  }

  void updateFavoriteStatus(String iataCode, bool isFavorite) {
    if (isFavorite) {
      _airportFavorites[iataCode] = true;
    } else {
      _airportFavorites.remove(iataCode);
    }
    _saveAirportData();
    notifyListeners();
  }

  void updateMemoAndPhotos(String iataCode, String memo, List<String> photos) {
    if (memo.trim().isNotEmpty) {
      _airportMemos[iataCode] = memo.trim();
    } else {
      _airportMemos.remove(iataCode);
    }

    if (photos.isNotEmpty) {
      _airportPhotos[iataCode] = photos;
    } else {
      _airportPhotos.remove(iataCode);
    }

    _saveAirportData();
    notifyListeners();
  }

  Future<Map<String, dynamic>> getAirportFrequencyStats(String pattern) async {
    if (_airportVisitHistory.isEmpty) {
      return {'distribution': {}, 'most_frequent': 'N/A', 'count': 0};
    }

    final Map<String, int> periodCounts = {};
    final format = DateFormat(pattern);

    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final allEntries = _airportVisitHistory.values.expand((entries) => entries);

    for (var entry in allEntries) {
      final date = entry.date;
      if (date != null && !date.isAfter(endOfToday)) {
        String period = format.format(date);
        periodCounts[period] = (periodCounts[period] ?? 0) + 1;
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

  bool isDuplicateVisit(String iataCode, DateTime date) {
    final entries = _airportVisitHistory[iataCode];
    if (entries == null || entries.isEmpty) {
      return false;
    }
    return entries.any((entry) {
      return entry.year == date.year &&
          entry.month == date.month &&
          entry.day == date.day;
    });
  }
  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  // 로컬 데이터를 먼저 완전히 비운 후 Firestore에서 새로 로드
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    await _loadAirportData();
    notifyListeners();
  }


}