// lib/providers/unesco_provider.dart

import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:jidoapp/models/unesco_model.dart';
import 'package:jidoapp/models/unesco_renames.dart';
import 'package:jidoapp/models/visit_date_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';
import 'package:jidoapp/utils/record_merge.dart';

class UnescoProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isLoading = true;
  List<UnescoSite> _allSites = [];
  Set<String> _visitedSites = {};
  Set<String> _wishlistedSites = {};
  Map<String, Set<String>> _visitedSubLocations = {};

  static const int _notProvided = -9999;

  bool get isLoading => _isLoading;
  List<UnescoSite> get allSites => _allSites;
  Set<String> get visitedSites => _visitedSites;
  Set<String> get wishlistedSites => _wishlistedSites;

  int get totalCount => _allSites.length;

  late final Future<void> _firstLoad;

  UnescoProvider() {
    _firstLoad = _loadAllData();
  }

  static void keepNamesInEnglish(Iterable<String> names) =>
      AppLocale.instance.keepInEnglish(names);

  Future<void> _loadAllData() async {
    _isLoading = true;
    beginLoading();
    notifyListeners();
    try {
      final String response = await rootBundle.loadString('assets/unesco_landmarks.json');
      final data = await json.decode(response);
      _allSites = (data as List).map((json) => UnescoSite.fromJson(json)).toList();
      keepNamesInEnglish(
          _allSites.expand((site) => [site.name, site.displayName]));

      await _loadUserData();

    } catch (e) {
      if (kDebugMode) {
        print('Error loading UNESCO sites: $e');
      }
    }
    _isLoading = false;
    notifyListeners();
  }

  // 기기 기록을 먼저 읽고, 서버를 읽는 데 성공하면 서버 값으로 바꾼다. 그동안 바꾼 것은
  // applyLoaded가 읽은 기록 위에 얹는다.
  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;
    applyLoaded(prefs, () => _readRecords(prefs, null), done: user == null);
    if (user == null) return;
    notifyListeners();
    Map<String, dynamic>? server;
    try {
      server = (await UserDocLoader.instance.load(user.uid)).data();
    } catch (e) {
      if (kDebugMode) print("Failed to sync UNESCO data (Offline or Error): $e");
    }
    applyLoaded(prefs, () => _readRecords(prefs, server));
  }

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    try {
      _loadFromLocal(prefs);
    } catch (e) {
      if (kDebugMode) print("Failed to load local UNESCO data: $e");
    }
    // 서버를 읽었으면 서버 값으로 바꾼다. 합치면 다른 기기에서 지운 것이 되살아난다.
    if (server == null || !server.keys.any((key) => key.startsWith('unesco_'))) return;
    try {
      decodeRecords(server);
      _saveToLocal(prefs, encodeRecords());
    } catch (e) {
      if (kDebugMode) print("Failed to read server UNESCO data: $e");
    }
  }

  @override
  String get recordsName => 'unesco';

  @override
  Map<String, Object?> encodeRecords() => {
        'unesco_visited_sites': _visitedSites.toList(),
        'unesco_wishlisted_sites': _wishlistedSites.toList(),
        'unesco_sub_locations': json.encode(
            _visitedSubLocations.map((key, value) => MapEntry(key, value.toList()))),
        'unesco_ratings': json.encode({
          for (var site in _allSites)
            if (site.rating != null && site.rating! > 0) site.name: site.rating!
        }),
        'unesco_history': json.encode({
          for (var site in _allSites)
            if (site.visitDates.isNotEmpty)
              site.name: site.visitDates.map((d) => d.toJson()).toList()
        }),
      };

  @override
  void decodeRecords(Map<String, Object?> values) {
    _clearUserData();
    if (values['unesco_visited_sites'] case final List list) {
      _visitedSites.addAll(List<String>.from(list).map(canonicalUnescoName));
    }
    if (values['unesco_wishlisted_sites'] case final List list) {
      _wishlistedSites.addAll(List<String>.from(list).map(canonicalUnescoName));
    }
    if (values['unesco_sub_locations'] case final String text) {
      _mergeSubLocations(json.decode(text) as Map<String, dynamic>);
    }
    if (values['unesco_ratings'] case final String text) _applyRatings(text);
    if (values['unesco_history'] case final String text) _applyHistory(text);
  }

  @override
  void saveRecords(Set<String> changed) => _syncAllToFirestore();

  void _clearUserData() {
    _visitedSites.clear();
    _wishlistedSites.clear();
    _visitedSubLocations.clear();
    for (var site in _allSites) {
      site.visitDates = [];
      site.rating = null;
    }
  }

  void _applyRatings(String encoded) {
    final ratingsMap = canonicalUnescoKeys(Map<String, dynamic>.from(json.decode(encoded)));
    for (var site in _allSites) {
      if (ratingsMap.containsKey(site.name)) {
        site.rating = (ratingsMap[site.name] as num).toDouble();
      }
    }
  }

  void _applyHistory(String encoded) {
    final historyMap = _canonicalHistory(encoded);
    for (var site in _allSites) {
      if (historyMap.containsKey(site.name)) {
        site.visitDates = (historyMap[site.name] as List)
            .map((visitJson) => VisitDate.fromJson(visitJson as Map<String, dynamic>))
            .toList();
      }
    }
  }

  // 세부 장소는 유산 이름이 키이고, 세부 장소가 없는 유산은 값도 유산 이름이다.
  void _mergeSubLocations(Map<String, dynamic> decoded) {
    decoded.forEach((key, value) {
      _visitedSubLocations
          .putIfAbsent(canonicalUnescoName(key), () => {})
          .addAll(Set<String>.from(value).map(canonicalUnescoName));
    });
  }

  Map<String, dynamic> _canonicalHistory(String encoded) {
    final history = canonicalUnescoKeys<dynamic>(
      Map<String, dynamic>.from(json.decode(encoded)),
      merge: (current, old) => [...current as List, ...old as List],
    );
    for (final visits in history.values) {
      for (final visit in visits as List) {
        final details = (visit as Map)['visitedDetails'];
        if (details is List) {
          visit['visitedDetails'] = [
            for (final d in details) canonicalUnescoName(d.toString())
          ];
        }
      }
    }
    return history;
  }

  void _loadFromLocal(SharedPreferences prefs) {
    final visited = prefs.getStringList('visited_unesco_sites')?.map(canonicalUnescoName);
    if (visited != null) _visitedSites.addAll(visited);

    final wishlisted = prefs.getStringList('wishlisted_unesco_sites')?.map(canonicalUnescoName);
    if (wishlisted != null) _wishlistedSites.addAll(wishlisted);

    final subData = prefs.getString('visited_unesco_sub_locations');
    if (subData != null) {
      try {
        final decoded = json.decode(subData) as Map<String, dynamic>;
        _mergeSubLocations(decoded);
      } catch (e) {}
    }

    final ratingsJson = prefs.getString('unesco_site_ratings');
    if (ratingsJson != null) _applyRatings(ratingsJson);

    final historyJson = prefs.getString('unesco_site_visit_history');
    if (historyJson != null) _applyHistory(historyJson);
  }

  // 로컬 저장소를 한 번에 업데이트하는 헬퍼 메서드
  Future<void> _saveToLocal(SharedPreferences prefs, Map<String, Object?> values) => Future.wait([
        for (final entry in values.entries)
          if (entry.value case final List list)
            prefs.setStringList(recordFieldByName[entry.key]!.key, list.cast<String>())
          else
            prefs.setString(recordFieldByName[entry.key]!.key, entry.value as String),
      ]);

  // 모든 유저 데이터를 하나의 Map으로 묶어 Firestore에 단일 호출로 저장합니다.
  Future<void> _syncAllToFirestore() async {
    if (holdSave()) return;
    final prefs = await SharedPreferences.getInstance();
    final values = encodeRecords();
    await _saveToLocal(prefs, values); // 로컬 저장까지는 확실하게 완료를 대기

    final user = _auth.currentUser;
    if (user == null) return;
    UserRecords.instance.write(user.uid, values);
  }

  bool isSubLocationVisited(String siteName, String subLocName) {
    return _visitedSubLocations[siteName]?.contains(subLocName) ?? false;
  }

  int getVisitedSubLocationCount(String siteName) {
    return _visitedSubLocations[siteName]?.length ?? 0;
  }

  void toggleSubLocation(String siteName, String subLocName) {
    if (!_visitedSubLocations.containsKey(siteName)) {
      _visitedSubLocations[siteName] = {};
    }

    final subLocs = _visitedSubLocations[siteName]!;
    bool isAdding = false;

    if (subLocs.contains(subLocName)) {
      subLocs.remove(subLocName);
    } else {
      subLocs.add(subLocName);
      isAdding = true;
    }

    if (subLocs.isNotEmpty) {
      _visitedSites.add(siteName);
      if (isAdding) {
        final site = _allSites.firstWhere((s) => s.name == siteName);
        if (site.visitDates.isEmpty) {
          addVisitDate(siteName, initialSubLocations: [subLocName]);
          return; // addVisitDate 내부에서 sync 호출됨
        }
      }
    }

    _syncAllToFirestore();
    notifyListeners();
  }

  void toggleWishlistStatus(String siteName) {
    if (_wishlistedSites.contains(siteName)) {
      _wishlistedSites.remove(siteName);
    } else {
      _wishlistedSites.add(siteName);
    }
    _syncAllToFirestore();
    notifyListeners();
  }

  void toggleVisitedStatus(String siteName) {
    if (_visitedSites.contains(siteName)) {
      final site = _allSites.firstWhere((l) => l.name == siteName);
      site.visitDates.clear();
      _visitedSites.remove(siteName);
      _visitedSubLocations.remove(siteName);

      _syncAllToFirestore();
      notifyListeners();
    } else {
      addVisitDate(siteName);
    }
  }

  Future<void> updateLandmarkRating(String siteName, double newRating) async {
    try {
      final site = _allSites.firstWhere((l) => l.name == siteName);
      site.rating = (newRating == 0.0) ? null : newRating;
      await _syncAllToFirestore();
      notifyListeners();
    } catch (e) {
      if (kDebugMode) print('Error updating rating: $e');
    }
  }

  Future<void> addVisitDate(String siteName, {List<String>? initialSubLocations, DateTime? date}) async {
    try {
      final site = _allSites.firstWhere((l) => l.name == siteName);
      final targetDate = date ?? DateTime.now();

      final newVisit = VisitDate(
        year: targetDate.year,
        month: targetDate.month,
        day: targetDate.day,
        title: '',
        memo: null,
        photos: [],
        visitedDetails: initialSubLocations ?? [],
      );

      site.visitDates.insert(0, newVisit);
      _visitedSites.add(siteName);

      await _syncAllToFirestore();
      notifyListeners();

    } catch (e) {
      if (kDebugMode) print('Error adding visit date: $e');
    }
  }

  Future<void> removeVisitDate(String siteName, int index) async {
    try {
      final site = _allSites.firstWhere((l) => l.name == siteName);
      if (index >= 0 && index < site.visitDates.length) {
        site.visitDates.removeAt(index);

        if (site.visitDates.isEmpty && getVisitedSubLocationCount(siteName) == 0) {
          _visitedSites.remove(siteName);
        }
        await _syncAllToFirestore();
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) print('Error removing visit date: $e');
    }
  }

  Future<void> updateLandmarkVisit(String siteName, int index, {
    int? year = _notProvided,
    int? month = _notProvided,
    int? day = _notProvided,
    String? title,
    String? memo,
    List<String>? photos,
    List<String>? visitedDetails,
  }) async {
    try {
      final site = _allSites.firstWhere((l) => l.name == siteName);
      if (index >= 0 && index < site.visitDates.length) {
        final visit = site.visitDates[index];
        bool dateChanged = false;

        if (year != _notProvided) { visit.year = year; dateChanged = true; }
        if (month != _notProvided) { visit.month = month; dateChanged = true; }
        if (day != _notProvided) { visit.day = day; dateChanged = true; }
        if (title != null) visit.title = title;
        if (memo != null) visit.memo = memo.trim().isNotEmpty ? memo.trim() : null;
        if (photos != null) visit.photos = photos;
        if (visitedDetails != null) visit.visitedDetails = visitedDetails;

        if (dateChanged) {
          site.visitDates.sort((a, b) {
            final dateA = DateTime(a.year ?? 1900, a.month ?? 1, a.day ?? 1);
            final dateB = DateTime(b.year ?? 1900, b.month ?? 1, b.day ?? 1);
            return dateB.compareTo(dateA);
          });
        }
        await _syncAllToFirestore();
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) print('Error updating visit: $e');
    }
  }
  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    await _loadUserData();
    notifyListeners();
  }


}