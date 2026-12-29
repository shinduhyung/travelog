// lib/providers/landmarks_provider.dart

import 'package:jidoapp/trips/trip_landmarks.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:jidoapp/utils/landmark_aliases.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Firebase Imports
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';

class LandmarksProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isLoading = true;
  List<Landmark> _allLandmarks = [];
  Set<String> _visitedLandmarks = {};
  Set<String> _visitedSubLocations = {};
  Set<String> _wishlistedLandmarks = {};
  CountryProvider? _countryProvider;
  CityProvider? _cityProvider;

  static const int _notProvided = -9999;

  String? _selectedCountryIsoA3;

  bool get isLoading => _isLoading;
  List<Landmark> get allLandmarks => _allLandmarks;

  static void keepNamesInEnglish(Iterable<String> names) =>
      AppLocale.instance.keepInEnglish(names);
  Set<String> get visitedLandmarks => _visitedLandmarks;
  Set<String> get visitedSubLocations => _visitedSubLocations;
  Set<String> get wishlistedLandmarks => _wishlistedLandmarks;

  String? get selectedCountryIsoA3 => _selectedCountryIsoA3;

  List<Landmark> get landmarksBySelectedCountry {
    if (_selectedCountryIsoA3 == null) {
      return _allLandmarks;
    }
    return getLandmarksByCountry (_selectedCountryIsoA3!);
  }

  List<Landmark> getLandmarksByCountry (String countryIsoA3) {
    return _allLandmarks.where ((landmark) {
      return landmark.countriesIsoA3.contains (countryIsoA3);
    }).toList ();
  }

  List<Landmark> getLandmarksByAttributes (List<String> attributes) {
    if (attributes.isEmpty) {
      return _allLandmarks;
    }
    return _allLandmarks.where ((landmark) {
      return attributes.any ((attr) => landmark.attributes.contains (attr));
    }).toList ();
  }

  late final Future<void> _firstLoad;

  LandmarksProvider () {
    _firstLoad = _loadAllData ();
  }

  void updateProviders (CountryProvider countryProvider, CityProvider cityProvider) {
    _countryProvider = countryProvider;
    _cityProvider = cityProvider;
  }

  void selectCountryFilter (String? countryIsoA3) {
    _selectedCountryIsoA3 = countryIsoA3;
    notifyListeners ();
  }

  Future<void> _loadAllData () async {
    print ('[DEBUG_LANDMARKS] _loadAllData started. Setting _isLoading = true');
    _isLoading = true;
    beginLoading ();
    notifyListeners ();

    List<dynamic> globalRankData = [];

    try {
// 1. 기본 랜드마크 데이터 로드
      print ('[DEBUG_LANDMARKS] Loading all_landmarks.json...');
      final String response = await rootBundle.loadString ('assets/all_landmarks.json');
      final data = await json.decode (response);

      _allLandmarks = (data as List).map ((json) => Landmark.fromJson (json)).toList ();
      keepNamesInEnglish(_allLandmarks.map((l) => l.name));
      TripLandmarks.source = _allLandmarks;
      print ('[DEBUG_LANDMARKS] Loaded ${_allLandmarks.length} landmarks info.');

// 2. 새로운 Global Rank 데이터 로드 및 적용
      try {
        print ('[DEBUG_LANDMARKS] Loading global_rank.json...');
        final String globalRankResponse = await rootBundle.loadString ('assets/global_rank.json');
        globalRankData = json.decode (globalRankResponse);

// 기존 랭크 초기화
        for (var l in _allLandmarks) {
          l.global_rank = 0;
        }

        List<String> missingFromAllLandmarks = [];
        int updateCount = 0;

        for (var item in globalRankData) {
          final String? targetName = item['name'];
          final int? newRank = item['rank'];

          if (targetName != null && newRank != null) {
            try {
              final landmark = _allLandmarks.firstWhere ((l) => l.name == targetName);
              landmark.global_rank = newRank;
              updateCount++;
            } catch (_) {
              missingFromAllLandmarks.add (targetName);
            }
          }
        }

// 불일치 리스트 출력
        print ('\n[Global Rank Name Mismatch Check]');
        if (missingFromAllLandmarks.isEmpty) {
          print ('결과: global_rank.json의 모든 랜드마크가 all_landmarks.json에 존재합니다.');
        } else {
          print ('결과: 총 ${missingFromAllLandmarks.length}개의 랜드마크가 all_landmarks.json에서 발견되지 않았습니다 (스펠링 확인 필요):');
          for (var name in missingFromAllLandmarks) {
            print ('- $name');
          }
        }
        print ('[DEBUG_LANDMARKS] Successfully updated $updateCount landmarks with new global ranks.');
      } catch (e) {
        print ('[DEBUG_LANDMARKS] Warning: Could not load or apply global_rank.json: $e');
      }

// 3. 디버그 로그 및 Local Rank 매핑
      try {
        final bracketLandmarks = _allLandmarks.where ((l) => l.name.contains ('(') || l.name.contains (')')).toList ();
        print ('\n[Landmarks with Parentheses in Name Check]');
        if (bracketLandmarks.isEmpty) {
          print ('결과: 이름에 괄호가 포함된 랜드마크가 데이터셋에 하나도 없습니다.');
        } else {
          print ('총 ${bracketLandmarks.length}개 발견:');
          for (var l in bracketLandmarks) {
            print ('- ${l.name}');
          }
        }
      } catch (e) {
        print ('Error during parentheses check: $e');
      }

      final Map<String, Landmark> landmarkMap = {
        for (var l in _allLandmarks) l.name: l
      };

      try {
        final String rankResponse = await rootBundle.loadString ('assets/local_rank.json');
        final rankData = await json.decode (rankResponse) as List;

        print ('\n[Local Rank Missing Landmarks Check]');
        List<String> missingLocalLandmarks = [];

        for (var countryGroup in rankData) {
          final String? countryCode = countryGroup['country'];
          final List? items = countryGroup['items'];

          if (countryCode != null && items != null) {
            for (var item in items) {
              final String? landmarkName = item['name'];
              final int? rank = item['local_rank'];

              if (landmarkName != null && rank != null) {
                if (landmarkMap.containsKey (landmarkName)) {
                  landmarkMap[landmarkName]!.localRanks[countryCode] = rank;
                } else {
                  missingLocalLandmarks.add ('[$countryCode] Rank $rank: $landmarkName');
                }
              }
            }
          }
        }

        if (missingLocalLandmarks.isEmpty) {
          print ('결과: local_rank.json의 모든 랜드마크가 존재합니다.');
        } else {
          print ('결과: 총 ${missingLocalLandmarks.length}개의 랜드마크가 누락되었습니다:');
          for (var msg in missingLocalLandmarks) {
            print (msg);
          }
        }

      } catch (e) {
        print ('Error loading local ranks: $e');
      }

      await _loadUserData ();
      printLandmarksByCityCount ();
      printTopUniversities ();
      printSpecificCityLandmarks(); // <--- 새로 추가된 함수 호출 부분
      await checkMissingFromCityRank();

      if (globalRankData.isNotEmpty) {
        printGlobalRankEmptyCityCheck (globalRankData);
      }

    } catch (e, stackTrace) {
      print ('CRITICAL ERROR in _loadAllData: $e');
      print ('StackTrace: $stackTrace');
    }

    _isLoading = false;
    print ('[DEBUG_LANDMARKS] _loadAllData finished. _isLoading = false');
    notifyListeners ();
  }

  Future<void> checkMissingFromCityRank() async {
    try {
      final String response = await rootBundle.loadString('assets/city_rank.json');
      final Map<String, dynamic> cityRankData = json.decode(response);

      final Set<String> dbNames = _allLandmarks.map((l) => l.name.toLowerCase().trim()).toSet();
      List<String> missingLandmarks = [];

      cityRankData.forEach((city, landmarks) {
        if (landmarks is List) {
          for (var landmark in landmarks) {
            final String lmName = landmark.toString();
            if (!dbNames.contains(lmName.toLowerCase().trim())) {
              missingLandmarks.add('[$city] $lmName');
            }
          }
        }
      });

      print('\n[City Rank Missing Landmarks Check]');
      if (missingLandmarks.isEmpty) {
        print('결과: city_rank.json의 모든 관광지가 all_landmarks.json에 존재합니다.');
      } else {
        print('결과: 총 ${missingLandmarks.length}개의 관광지가 누락되었습니다:');
        for (var name in missingLandmarks) {
          print('- $name');
        }
      }
    } catch (e) {
      print('Error loading or checking city_rank.json: $e');
    }
  }

  void printTopUniversities () {
    print ('\n[Top Universities Check - Attribute Rank <= 100]');

    final topUniversities = _allLandmarks.where ((l) {
      final isUniversity = l.attributes.any((attr) => attr.toLowerCase() == 'university');
      return isUniversity &&
          l.attribute_rank > 0 &&
          l.attribute_rank <= 100;
    }).toList ();

    topUniversities.sort ((a, b) => a.attribute_rank.compareTo (b.attribute_rank));

    if (topUniversities.isEmpty) {
      print ('결과: 조건에 맞는 대학교 랜드마크가 없습니다.');
    } else {
      print ('총 ${topUniversities.length}개 발견:');
      for (var l in topUniversities) {
        print ('- Attribute Rank ${l.attribute_rank}: ${l.name}');
      }
    }
  }

  void printGlobalRankEmptyCityCheck (List<dynamic> globalRankData) {
    print ('\n[Global Rank - Empty City Check]');
    int count = 0;

    for (var item in globalRankData) {
      final String? targetName = item['name'];
      final int? newRank = item['rank'];

      if (targetName != null && newRank != null) {
        try {
          final landmark = _allLandmarks.firstWhere ((l) => l.name == targetName);

          String cityVal = 'null';
          try {
            final dynamic c = (landmark as dynamic).city;
            if (c != null) {
              cityVal = c.toString();
            }
          } catch (_) {}

          String checkVal = cityVal.trim().toLowerCase();

          if (checkVal.isEmpty ||
              checkVal == 'null' ||
              checkVal.contains('unknown') ||
              checkVal == 'n/a' ||
              checkVal == 'none' ||
              checkVal == '-' ||
              checkVal == 'not specified') {
            print ('Rank: $newRank | Name: $targetName | 현재 도시값: "$cityVal"');
            count++;
          }
        } catch (_) {
        }
      }
    }

    if (count == 0) {
      print ('결과: global_rank.json에 정의된 랜드마크 중 도시명이 비어있는 항목이 없습니다.');
    } else {
      print ('결과: 총 $count 개의 랜드마크의 도시명이 비어있거나 확인 불가 상태입니다.');
    }
  }


  void printLandmarksByCityCount () {
    if (_allLandmarks.isEmpty) return;

    final Map<String, List<Landmark>> cityGroups = {};

    for (var landmark in _allLandmarks) {
      final city = landmark.city;
      if (!cityGroups.containsKey (city)) {
        cityGroups[city] = [];
      }
      cityGroups[city]!.add (landmark);
    }

    final sortedEntries = cityGroups.entries.toList ()
      ..sort ((a, b) => b.value.length.compareTo (a.value.length));

    print ('\n[Landmarks Count by City Rank (Top 50)]');
    for (var entry in sortedEntries.take (50)) {
      final cityName = entry.key;
      final count = entry.value.length;
      final landmarkNames = entry.value.map ((l) => l.name).join (', ');

      print ('$cityName ($count) $landmarkNames');
    }
  }

  // 기기 기록을 먼저 읽고, 서버를 읽는 데 성공하면 서버 값으로 바꾼다. 그동안 바꾼 것은
  // applyLoaded가 읽은 기록 위에 얹는다.
  Future<void> _loadUserData () async {
    final prefs = await SharedPreferences.getInstance ();
    final user = _auth.currentUser;
    applyLoaded (prefs, () => _readRecords (prefs, null), done: user == null);
    if (user == null) return;
    notifyListeners ();
    Map<String, dynamic>? server;
    try {
      server = (await UserDocLoader.instance.load(user.uid)).data ();
    } catch (e) {
      print ('Error loading user data from Firestore: $e');
    }
    applyLoaded (prefs, () => _readRecords (prefs, server));
  }

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords (SharedPreferences prefs, Map<String, dynamic>? server) {
    final values = <String, Object?>{};
    for (final field in encodeRecords ().keys) {
      values[field] = prefs.get (field);
      final fromServer = server?[field];
      if (fromServer is String) {
        prefs.setString (field, fromServer);
        values[field] = fromServer;
      } else if (fromServer is List) {
        prefs.setStringList (field, fromServer.cast<String> ());
        values[field] = fromServer;
      }
    }
    decodeRecords (values);
  }

  @override
  String get recordsName => 'landmark';

  @override
  Map<String, Object?> encodeRecords () => {
        'visited_landmarks': _visitedLandmarks.toList (),
        'visited_landmark_sublocations': _visitedSubLocations.toList (),
        'wishlisted_landmarks': _wishlistedLandmarks.toList (),
        'landmark_ratings': _encodeRatings (),
        'landmark_visit_history': _encodeVisitHistory (),
      };

  @override
  void decodeRecords (Map<String, Object?> values) {
    Set<String> names (String field, String Function(String) canonical) => {
          for (final name in values[field] as List? ?? const []) canonical ('$name'),
        };
    _visitedLandmarks = names ('visited_landmarks', canonicalLandmarkName);
    _visitedSubLocations =
        names ('visited_landmark_sublocations', canonicalLandmarkSubLocationKey);
    _wishlistedLandmarks = names ('wishlisted_landmarks', canonicalLandmarkName);

    final ratings = mergeLandmarkRatings ({
      for (final e in (json.decode (values['landmark_ratings'] as String? ?? '{}') as Map).entries)
        '${e.key}': (e.value as num).toDouble (),
    });
    final history = mergeLandmarkVisitHistory (Map<String, List<dynamic>>.from (
        json.decode (values['landmark_visit_history'] as String? ?? '{}')));
    for (var landmark in _allLandmarks) {
      landmark.rating = ratings[landmark.name];
      landmark.visitDates = history[landmark.name] ?? [];
      // 날짜가 있는 곳은 방문한 곳이다.
      if (landmark.visitDates.isNotEmpty) _visitedLandmarks.add (landmark.name);
    }
  }

  @override
  void saveRecords (Set<String> changed) {
    if (changed.contains ('visited_landmarks')) _saveVisitedLandmarks ();
    if (changed.contains ('visited_landmark_sublocations')) _saveVisitedSubLocations ();
    if (changed.contains ('wishlisted_landmarks')) _saveWishlistedLandmarks ();
    if (changed.contains ('landmark_ratings')) _saveLandmarkRatings ();
    if (changed.contains ('landmark_visit_history')) _saveVisitHistory ();
  }

  String _encodeRatings () => json.encode ({
        for (var landmark in _allLandmarks)
          if (landmark.rating != null && landmark.rating! > 0)
            landmark.name: landmark.rating!
      });

  String _encodeVisitHistory () => json.encode ({
        for (var landmark in _allLandmarks)
          if (landmark.visitDates.isNotEmpty)
            landmark.name: landmark.visitDates.map ((d) => d.toJson ()).toList ()
      });

  Future<void> _saveVisitedLandmarks () async {
    if (holdSave ()) return;
    final prefs = await SharedPreferences.getInstance ();
    final list = _visitedLandmarks.toList ();
    await prefs.setStringList ('visited_landmarks', list);

    final user = _auth.currentUser;
    if (user != null) {
      UserRecords.instance.write (user.uid, {
        'visited_landmarks': list,
      });
    }
  }

  Future<void> _saveVisitedSubLocations () async {
    if (holdSave ()) return;
    final prefs = await SharedPreferences.getInstance ();
    final list = _visitedSubLocations.toList ();
    await prefs.setStringList ('visited_landmark_sublocations', list);

    final user = _auth.currentUser;
    if (user != null) {
      UserRecords.instance.write (user.uid, {
        'visited_landmark_sublocations': list,
      });
    }
  }

  Future<void> _saveWishlistedLandmarks () async {
    if (holdSave ()) return;
    final prefs = await SharedPreferences.getInstance ();
    final list = _wishlistedLandmarks.toList ();
    await prefs.setStringList ('wishlisted_landmarks', list);

    final user = _auth.currentUser;
    if (user != null) {
      UserRecords.instance.write (user.uid, {
        'wishlisted_landmarks': list,
      });
    }
  }

  Future<void> _saveLandmarkRatings () async {
    if (holdSave ()) return;
    final prefs = await SharedPreferences.getInstance ();
    final jsonStr = _encodeRatings ();
    await prefs.setString ('landmark_ratings', jsonStr);

    final user = _auth.currentUser;
    if (user != null) {
      UserRecords.instance.write (user.uid, {
        'landmark_ratings': jsonStr,
      });
    }
  }

  Future<void> _saveVisitHistory () async {
    if (holdSave ()) return;
    final prefs = await SharedPreferences.getInstance ();
    final jsonStr = _encodeVisitHistory ();
    await prefs.setString ('landmark_visit_history', jsonStr);

    final user = _auth.currentUser;
    if (user != null) {
      UserRecords.instance.write (user.uid, {
        'landmark_visit_history': jsonStr,
      });
    }
  }

  void toggleWishlistStatus (String landmarkName) {
    if (_wishlistedLandmarks.contains (landmarkName)) {
      _wishlistedLandmarks.remove (landmarkName);
    } else {
      _wishlistedLandmarks.add (landmarkName);
    }
    _saveWishlistedLandmarks ();
    notifyListeners ();
  }

  Future<void> updateLandmarkRating (String landmarkName, double newRating) async {
    try {
      final landmark = _allLandmarks.firstWhere ((l) => l.name == landmarkName);
      landmark.rating = (newRating == 0.0) ? null : newRating;
      await _saveLandmarkRatings ();
      notifyListeners ();
    } catch (e) {
      print ('Error updating landmark rating: $e');
    }
  }

  Future<void> addVisitDate (String landmarkName, {DateTime? date}) async {
    try {
      final landmark = _allLandmarks.firstWhere ((l) => l.name == landmarkName);
      final targetDate = date ?? DateTime.now ();

      final newVisit = VisitDate (
        year: targetDate.year,
        month: targetDate.month,
        day: targetDate.day,
        title: '',
        memo: null,
        photos: [],
        visitedDetails: [],
      );

      landmark.visitDates.insert (0, newVisit);
      _visitedLandmarks.add (landmarkName);
      notifyListeners ();
      await _saveVisitHistory ();
      await _saveVisitedLandmarks ();

    } catch (e) {
      print ('Error adding visit date: $e');
    }
  }

  Future<void> removeVisitDate (String landmarkName, int index) async {
    try {
      final landmark = _allLandmarks.firstWhere ((l) => l.name == landmarkName);
      if (index >= 0 && index < landmark.visitDates.length) {
        landmark.visitDates.removeAt (index);
        if (landmark.visitDates.isEmpty) {
          _visitedLandmarks.remove (landmarkName);
        }
        notifyListeners ();
        await _saveVisitHistory ();
        await _saveVisitedLandmarks ();
      }
    } catch (e) {
      print ('Error removing visit date: $e');
    }
  }

  Future<void> updateLandmarkVisit (String landmarkName, int index, {
    int? year = _notProvided,
    int? month = _notProvided,
    int? day = _notProvided,
    String? title,
    String? memo,
    List<String>? photos,
    List<String>? visitedDetails,
  }) async {
    try {
      final landmark = _allLandmarks.firstWhere ((l) => l.name == landmarkName);
      if (index >= 0 && index < landmark.visitDates.length) {
        final visit = landmark.visitDates[index];
        bool dateChanged = false;

        if (year != _notProvided) {
          visit.year = year;
          dateChanged = true;
        }
        if (month != _notProvided) {
          visit.month = month;
          dateChanged = true;
        }
        if (day != _notProvided) {
          visit.day = day;
          dateChanged = true;
        }
        if (title != null) visit.title = title;
        if (memo != null) visit.memo = memo.trim ().isNotEmpty ? memo.trim () : null;
        if (photos != null) visit.photos = photos;
        if (visitedDetails != null) visit.visitedDetails = visitedDetails;

        if (dateChanged) {
          landmark.visitDates.sort ((a, b) {
            final dateA = DateTime (a.year ?? 1900, a.month ?? 1, a.day ?? 1);
            final dateB = DateTime (b.year ?? 1900, b.month ?? 1, b.day ?? 1);
            return dateB.compareTo (dateA);
          });
        }
        notifyListeners ();
        await _saveVisitHistory ();
      }
    } catch (e) {
      print ('Error updating landmark visit: $e');
    }
  }

  void toggleVisitedStatus (String landmarkName) {
    if (_visitedLandmarks.contains (landmarkName)) {
      final landmark = _allLandmarks.firstWhere ((l) => l.name == landmarkName);
      landmark.visitDates.clear ();
      _visitedLandmarks.remove (landmarkName);

      if (landmark.locations != null) {
        for (var loc in landmark.locations!) {
          _visitedSubLocations.remove ('${landmarkName}_${loc.name}');
        }
        _saveVisitedSubLocations ();
      }

      _saveVisitHistory ();
      _saveVisitedLandmarks ();
      notifyListeners ();
    } else {
      addVisitDate (landmarkName);
    }
  }

  String _getSubLocationKey (String parentName, String subLocationName) {
    return '${parentName}_$subLocationName';
  }

  bool isSubLocationVisited (String parentName, String subLocationName) {
    return _visitedSubLocations.contains (_getSubLocationKey (parentName, subLocationName));
  }

  void toggleSubLocation (String parentName, String subLocationName) {
    final key = _getSubLocationKey (parentName, subLocationName);
    if (_visitedSubLocations.contains (key)) {
      _visitedSubLocations.remove (key);
    } else {
      _visitedSubLocations.add (key);
      if (!_visitedLandmarks.contains (parentName)) {
        addVisitDate (parentName);
      }
    }
    _saveVisitedSubLocations ();
    notifyListeners ();
  }

  int getVisitedSubLocationCount (String parentName) {
    final landmark = _allLandmarks.firstWhere ((l) => l.name == parentName);
    if (landmark.locations == null || landmark.locations!.isEmpty) return 0;

    int count = 0;
    for (var loc in landmark.locations!) {
      if (isSubLocationVisited (parentName, loc.name)) {
        count++;
      }
    }
    return count;
  }

  String getCountryNames (List<String> isoA3Codes) {
    if (_countryProvider == null) return isoA3Codes.join (', ');

    return isoA3Codes.map ((code) {
      final matches = _countryProvider!.allCountries.where ((c) => c.isoA3 == code);
      return matches.isNotEmpty ? matches.first.name : code;
    }).join (', ');
  }

  Future<void> reloadFromServer() async {
    await restartLoading (_firstLoad);
    await _loadUserData ();
    notifyListeners();
  }


// List of Target Cities Request
  void printSpecificCityLandmarks() {
    print('\n[Specific City Landmarks Check]');
    int printedCount = 0;

    final targetCities = [
      'Abu Dhabi', 'Accra', 'Adelaide', 'Ahmedabad', 'Almaty', 'Amman', 'Amsterdam',
      'Antwerp', 'Athens', 'Atlanta', 'Auckland', 'Austin', 'Baku', 'Baltimore',
      'Bangkok', 'Barcelona', 'Beijing', 'Beirut', 'Belgrade', 'Bengaluru', 'Berlin',
      'Bilbao', 'Birmingham', 'Bogotá', 'Bologna', 'Boston', 'Bratislava', 'Brisbane',
      'Bristol', 'Brussels', 'Bucharest', 'Budapest', 'Buenos Aires', 'Cairo', 'Calgary',
      'Cali', 'Cape Town', 'Caracas', 'Casablanca', 'Changchun', 'Changsha', 'Charlotte',
      'Chengdu', 'Chennai', 'Chicago', 'Chongqing', 'Cleveland', 'Colombo', 'Copenhagen',
      'Dallas', 'Dar es Salaam', 'Denver', 'Detroit', 'Dhaka', 'Doha', 'Dubai', 'Dublin',
      'Düsseldorf', 'Edinburgh', 'Frankfurt', 'Fuzhou', 'Geneva', 'George Town',
      'Guangzhou', 'Guatemala City', 'Haikou', 'Hamburg', 'Hangzhou', 'Hanoi', 'Harbin',
      'Hefei', 'Helsinki', 'Ho Chi Minh City', 'Hong Kong', 'Houston', 'Hyderabad',
      'Islamabad', 'Istanbul', 'Jakarta', 'Jeddah', 'Jinan', 'Johannesburg', 'Kampala',
      'Karachi', 'Katowice', 'Kuala Lumpur', 'Kunming', 'Kuwait City', 'Kyiv', 'Kyoto',
      'Labuan', 'Lagos', 'Lahore', 'Lima', 'Lisbon', 'Ljubljana', 'London', 'Los Angeles',
      'Luxembourg', 'Lyon', 'Madrid', 'Managua', 'Manama', 'Manchester', 'Manila',
      'Marseille', 'Melbourne', 'Mexico City', 'Miami', 'Milan', 'Minneapolis', 'Monterrey',
      'Montevideo', 'Montreal', 'Moscow', 'Mumbai', 'Munich', 'Muscat', 'Nairobi',
      'Nanchang', 'Nanjing', 'Nashville', 'New Delhi', 'New York City', 'Nicosia', 'Ningbo',
      'Osaka', 'Oslo', 'Panama City', 'Paris', 'Perth', 'Philadelphia', 'Phnom Penh',
      'Pittsburgh', 'Port Louis', 'Porto', 'Poznań', 'Prague', 'Pune', 'Qingdao', 'Quito',
      'Riga', 'Rio de Janeiro', 'Riyadh', 'Rome', 'Rotterdam', 'San Diego', 'San Francisco',
      'San Jose', 'San José', 'San Salvador', 'Santiago', 'Santo Domingo', 'São Paulo',
      'Seattle', 'Seoul', 'Shanghai', 'Shenyang', 'Shenzhen', 'Singapore', 'Sofia',
      'St. Louis', 'St. Petersburg', 'Stockholm', 'Stuttgart', 'Surabaya', 'Suzhou',
      'Sydney', 'Taipei', 'Taiyuan', 'Tampa', 'Tbilisi', 'Tegucigalpa', 'Tel Aviv', 'Tianjin',
      'Tirana', 'Tokyo', 'Toronto', 'Tunis', 'Turin', 'Valencia', 'Vancouver', 'Vienna',
      'Warsaw', 'Washington D.C.', 'Wellington', 'Wuhan', "Xi'an", 'Xiamen', 'Zagreb',
      'Zhengzhou', 'Zurich'
    ];

    for (var landmark in _allLandmarks) {
      if (landmark.city != null && targetCities.contains(landmark.city)) {
        print('City: ${landmark.city}, Landmark: ${landmark.name}');
        printedCount++;
      }
    }
    print('Total landmarks found for specific cities: $printedCount\n');
  }
}
