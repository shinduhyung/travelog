// lib/providers/subregion_provider.dart

import 'package:jidoapp/services/country_region_access.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/models/visit_details_model.dart';

// Firebase Imports
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';
import 'package:jidoapp/utils/visit_photos.dart';

class SubregionProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Key: Country ISO A3, Value: Set of visited subregion names/codes
  Map<String, Set<String>> _visitedSubregions = {};

  bool _isLoading = true;
  bool get isLoading => _isLoading;
  Map<String, Set<String>> get visitedSubregions => _visitedSubregions;

  late final Future<void> _firstLoad;

  SubregionProvider() {
    _firstLoad = _loadVisitedSubregions();
  }

  static const String _syncedAtKey = 'visited_subregions_synced_at';
  // 1. 데이터 로드 (로컬 + 서버 동기화)
  Future<void> _loadVisitedSubregions() async {
    _isLoading = true;
    beginLoading();
    notifyListeners();
    await _loadFromDeviceAndServer();
  }

  Future<void> _loadFromDeviceAndServer() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;

    // 기기 기록을 먼저 보여 준다. 그동안 바꾼 것은 applyLoaded가 읽은 기록 위에 얹는다.
    applyLoaded(prefs, () => _readRecords(prefs, null), done: false);
    notifyListeners();
    Map<String, dynamic>? server;
    if (user != null) {
      try {
        server = (await UserDocLoader.instance.load(user.uid)).data();
      } catch (e) {
        if (kDebugMode) debugPrint("Failed to load subregions from server: $e");
      }
    }
    Map<String, dynamic>? moves;
    try {
      moves = json.decode(
        await rootBundle.loadString('assets/admin1_key_migration.json'),
      ) as Map<String, dynamic>;
    } catch (e) {
      if (kDebugMode) debugPrint('[SubregionProvider] key migration failed: $e');
    }
    applyLoaded(prefs, () {
      _readRecords(prefs, server);
      if (moves != null) _applyKeyMigration(prefs, moves, user?.uid, server);
    });
    _isLoading = false;
    notifyListeners();
    // 방문을 끌 때 지워질 기록이 있는지 바로 알 수 있게 미리 읽어 둔다.
    _ensureRecordsLoaded();
  }

  static Map<String, Set<String>> _decodeRegions(String text) =>
      (json.decode(text) as Map<String, dynamic>).map(
        (key, value) => MapEntry(key, Set<String>.from(value as List<dynamic>)),
      );

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    final localJson = prefs.getString('visited_subregions');
    if (localJson != null) {
      try {
        _visitedSubregions = _decodeRegions(localJson);
      } catch (e) {
        if (kDebugMode) debugPrint('Error loading local subregions: $e');
      }
    }
    if (server?['visited_subregions'] case final String serverJson) {
      // CityProvider와 동일한 안전장치: 서버가 로컬보다 최신이거나 이 기기에
      // 동기화 기록이 없을 때만 서버 값으로 덮어쓴다. (서버 저장이 실패했던
      // 경우, 재로드 한 번에 방금 체크한 지역이 사라지는 것을 방지)
      final int localSyncedAtMs = prefs.getInt(_syncedAtKey) ?? 0;
      final dynamic rawTimestamp = server!['lastUpdated'];
      // 방금 이 기기가 쓴 저장이 전송 중이면 시각이 비어 있다. 옛 문서가 아니다.
      final int remoteMs = (rawTimestamp is Timestamp)
          ? rawTimestamp.millisecondsSinceEpoch
          : localSyncedAtMs;
      if (remoteMs < localSyncedAtMs) return;
      try {
        _visitedSubregions = _decodeRegions(serverJson);
        prefs.setString('visited_subregions', serverJson);
        prefs.setInt(_syncedAtKey, remoteMs);
      } catch (e) {
        if (kDebugMode) debugPrint("Failed to read server subregions: $e");
      }
    }
    final localRecords = prefs.getString(_recordsKey);
    if (localRecords != null) {
      try {
        _regionRecords = _decodeRecords(localRecords);
      } catch (e) {
        if (kDebugMode) debugPrint('[SubregionProvider] local records load failed: $e');
      }
    }
    if (server?[_recordsKey] case final String serverRecords) {
      final int localRecordsMs = prefs.getInt(_recordsSyncedAtKey) ?? 0;
      final dynamic serverAt = server!['${_recordsKey}_at'] ?? server['lastUpdated'];
      final int remoteRecordsMs = (serverAt is Timestamp)
          ? serverAt.millisecondsSinceEpoch
          : localRecordsMs;
      if (localRecordsMs == 0 || remoteRecordsMs >= localRecordsMs) {
        try {
          _regionRecords = _decodeRecords(serverRecords);
          prefs.setString(_recordsKey, serverRecords);
          prefs.setInt(_recordsSyncedAtKey, remoteRecordsMs);
        } catch (e) {
          if (kDebugMode) debugPrint('[SubregionProvider] server records load failed: $e');
        }
      }
    }
    _recordsLoaded = true;
  }

  @override
  String get recordsName => 'subregion';

  String _encodeRegionRecords() => json.encode(
        _regionRecords.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
      );

  @override
  Map<String, Object?> encodeRecords() => {
        'visited_subregions': json.encode(
          _visitedSubregions.map((key, value) => MapEntry(key, value.toList())),
        ),
        _recordsKey: _encodeRegionRecords(),
      };

  @override
  void decodeRecords(Map<String, Object?> values) {
    _visitedSubregions =
        _decodeRegions(values['visited_subregions'] as String? ?? '{}');
    // 없는 필드도 비워야 한다. 남겨 두면 읽는 동안 바꾼 것이 바뀐 적 없는 것으로 보여 저장되지 않는다.
    _regionRecords = _decodeRecords(values[_recordsKey] as String? ?? '{}');
    if (values.containsKey(_recordsKey)) _recordsLoaded = true;
  }

  @override
  void saveRecords(Set<String> changed) {
    if (changed.contains('visited_subregions')) _saveVisitedSubregions();
    if (changed.contains(_recordsKey)) _saveRecords();
  }

  // ─── 지역 키 1회 이전 ────────────────────────────────────────────────────
  // 나라의 지역 구성이 바뀌면(몰타 68개 지방의회 → 6개 통계 구역, 크림·
  // 세바스토폴 러시아 → 우크라이나) 저장된 키를 새 키로 옮긴다.
  // 표는 tool/admin1_overrides/apply.py가 만든 assets/admin1_key_migration.json.
  static const String _keyMigrationVersionKey = 'subregionKeyMigrationVersion';

  void _applyKeyMigration(
    SharedPreferences prefs,
    Map<String, dynamic> table,
    String? uid,
    Map<String, dynamic>? server,
  ) {
    try {
      final int version = table['version'] as int;
      int done = prefs.getInt(_keyMigrationVersionKey) ?? 0;
      if (uid != null && done < version) {
        // 서버를 못 읽었으면 이미 옮긴 기록인지 알 수 없다. 다음 실행에서 정한다.
        if (server == null) return;
        final remote = server[_keyMigrationVersionKey];
        if (remote is int && remote > done) done = remote;
      }
      if (done >= version) return;

      // 되돌릴 수 있게 옮기기 전 기록을 기기에 남긴다.
      final before = prefs.getString('visited_subregions');
      if (before != null) prefs.setString('visited_subregions_before_v$version', before);
      final changed = migrateVisitedRegionKeys(_visitedSubregions, table, done: done);
      if (changed) _saveVisitedSubregions();
      prefs.setInt(_keyMigrationVersionKey, version);
      if (uid != null) {
        UserRecords.instance.write(uid, {_keyMigrationVersionKey: version});
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[SubregionProvider] key migration failed: $e');
    }
  }

  /// [visited]의 키를 [table]('moves': from/to 나라 ISO A3 + 옛 키 → 새 키)
  /// 대로 옮긴다. 자식 지역 중 하나라도 방문했으면 새 지역도 방문.
  /// 바뀐 게 있으면 true. 테스트용으로 public static.
  static bool migrateVisitedRegionKeys(
    Map<String, Set<String>> visited,
    Map<String, dynamic> table, {
    int done = 0,
  }) {
    bool changed = false;
    for (final move in (table['moves'] as List).cast<Map<String, dynamic>>()) {
      // 이미 마친 version의 이동은 건너뛴다. 새 키가 옛 키와 같은 이름인 곳을
      // 다시 옮기거나 지우면 그 뒤에 새로 찍은 방문이 사라진다.
      if (((move['version'] as int?) ?? done + 1) <= done) continue;
      final from = move['from'] as String;
      final to = move['to'] as String;
      final keys = Map<String, String>.from(move['keys'] as Map);
      final source = visited[from];
      if (source == null) continue;
      // 여러 새 지역으로 쪼개져 어디를 갔는지 알 수 없는 기록은 안 간 상태로.
      for (final key in (move['drop'] as List? ?? const [])) {
        if (source.remove(key)) changed = true;
      }
      // 새 키가 다른 옛 키와 같을 수 있어, 다 뺀 다음에 넣는다.
      final added = <String>{
        for (final entry in keys.entries)
          if (source.remove(entry.key)) entry.value,
      };
      if (added.isNotEmpty) {
        visited.putIfAbsent(to, () => <String>{}).addAll(added);
        changed = true;
      }
      if (source.isEmpty && from != to) visited.remove(from);
    }
    return changed;
  }

  // 2. 데이터 저장 (로컬 + 서버)
  Future<void> _saveVisitedSubregions() async {
    if (holdSave()) return;
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;
    final jsonString = encodeRecords()['visited_subregions'] as String;

    // 2-1. 로컬 저장
    await prefs.setString('visited_subregions', jsonString);
    await prefs.setInt(_syncedAtKey, DateTime.now().millisecondsSinceEpoch);

    // 2-2. 서버 저장
    if (user != null) {
      UserRecords.instance.write(user.uid, {'visited_subregions': jsonString});
    }
  }

  bool isSubregionVisited(String countryIsoA3, String subregionName) {
    return _visitedSubregions[countryIsoA3]?.contains(subregionName) ?? false;
  }

  void toggleVisitedStatus(String countryIsoA3, String subregionName) {
    if (!_visitedSubregions.containsKey(countryIsoA3)) {
      _visitedSubregions[countryIsoA3] = {};
    }

    if (isSubregionVisited(countryIsoA3, subregionName)) {
      _visitedSubregions[countryIsoA3]!.remove(subregionName);
    } else {
      _visitedSubregions[countryIsoA3]!.add(subregionName);
    }

    _saveVisitedSubregions();
    notifyListeners();
  }

  // ─── Admin-1 지역 (CountryDetail 지역 지도) ────────────────────────────
  // 저장 키는 ISO 3166-2 코드(예: "US-CA"). 이름은 국가 내 중복이 있어서
  // 키로 쓰지 않는다. 단, 예전 US 프로토타입(CountrySubregionsScreen)은
  // 이름("California")으로 저장했으므로 조회 시 이름도 함께 인정한다.

  bool isRegionVisited(String countryIsoA3, AdminRegion region) {
    final visited = _visitedSubregions[countryIsoA3];
    if (visited == null) return false;
    return visited.contains(region.stableKey) || visited.contains(region.name);
  }

  int visitedRegionCount(String countryIsoA3, Iterable<AdminRegion> regions) {
    return regions.where((r) => isRegionVisited(countryIsoA3, r)).length;
  }

  void _applyRegionVisit(
    String countryIsoA3,
    AdminRegion region,
    bool visited,
  ) {
    if (!CountryRegionAccess.isUnlocked(region.countryIsoA2)) return;
    final set = _visitedSubregions.putIfAbsent(countryIsoA3, () => {});
    if (visited) {
      set.add(region.stableKey);
    } else {
      set
        ..remove(region.stableKey)
        ..remove(region.name);
    }
  }

  void setRegionVisited(String countryIsoA3, AdminRegion region, bool visited) {
    if (!CountryRegionAccess.isUnlocked(region.countryIsoA2)) return;
    _applyRegionVisit(countryIsoA3, region, visited);
    _saveVisitedSubregions();
    visited ? _createBlankRecords([region]) : _forgetRecords([region]);
    notifyListeners();
  }

  /// Apply one selection screen draft with a single local/server save.
  void setRegionVisits(Map<String, Map<AdminRegion, bool>> changes) {
    final allowed = <String, Map<AdminRegion, bool>>{};
    for (final country in changes.entries) {
      final regions = Map<AdminRegion, bool>.fromEntries(
        country.value.entries.where(
          (entry) => CountryRegionAccess.isUnlocked(entry.key.countryIsoA2),
        ),
      );
      if (regions.isNotEmpty) allowed[country.key] = regions;
    }
    if (allowed.isEmpty) return;
    for (final country in allowed.entries) {
      for (final region in country.value.entries) {
        _applyRegionVisit(country.key, region.key, region.value);
      }
    }
    _saveVisitedSubregions();
    _createBlankRecords([
      for (final regions in allowed.values)
        for (final region in regions.entries)
          if (region.value) region.key,
    ]);
    _forgetRecords([
      for (final regions in allowed.values)
        for (final region in regions.entries)
          if (!region.value) region.key,
    ]);
    notifyListeners();
  }

  // ─── 지역 방문 기록 (나라 방문 기록과 같은 DateRange: 날짜·사진·메모·도시) ──
  // 키는 지역의 stableKey(예: "US-CA"). 로컬 'region_visit_records' + 서버 같은 이름 필드.
  static const String _recordsKey = 'region_visit_records';
  static const String _recordsSyncedAtKey = 'region_visit_records_synced_at';
  Map<String, List<DateRange>> _regionRecords = {};
  Future<void>? _recordsLoading;
  bool _recordsLoaded = false;

  List<DateRange> regionRecords(AdminRegion region) {
    _ensureRecordsLoaded();
    _fillBlankRecord(region);
    return _regionRecords[region.stableKey] ?? const [];
  }

  /// 방문한 지역에는 나라·도시처럼 기록이 적어도 하나(날짜 모름) 있다.
  /// 기록 없이 방문만 저장돼 있던 지역도 여기서 채운다. 채웠으면 true.
  bool _fillBlankRecord(AdminRegion region) {
    if (!_recordsLoaded || (_regionRecords[region.stableKey]?.isNotEmpty ?? false)) return false;
    final visited = _visitedSubregions.values.any((keys) => keys.contains(region.stableKey)) ||
        // 예전 미국 화면은 이름으로 저장했다.
        (region.countryIsoA2 == 'US' && isSubregionVisited('USA', region.name));
    if (!visited) return false;
    _regionRecords[region.stableKey] = [DateRange()];
    return true;
  }

  /// 스위치로 방문을 켠 지역에 날짜 모름 기록을 만든다.
  Future<void> _createBlankRecords(List<AdminRegion> regions) async {
    if (regions.isEmpty) return;
    if (!_recordsLoaded) await _ensureRecordsLoaded();
    var changed = false;
    for (final region in regions) {
      if (_fillBlankRecord(region)) changed = true;
    }
    if (!changed) return;
    _saveRecords();
    notifyListeners();
  }

  static Map<String, List<DateRange>> _decodeRecords(String raw) {
    final map = json.decode(raw) as Map<String, dynamic>;
    return map.map((k, v) => MapEntry(
          k,
          (v as List).map((e) => DateRange.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        ));
  }

  Future<void> _ensureRecordsLoaded() => _recordsLoading ??= _loadRecords();

  Future<void> _loadRecords() async {
    if (_recordsLoaded) return;
    final prefs = await SharedPreferences.getInstance();
    try {
      final local = prefs.getString(_recordsKey);
      if (local != null) _regionRecords = _decodeRecords(local);
      final user = _auth.currentUser;
      if (user != null && UserRecords.instance.canUseServer(user.uid)) {
        final doc = await UserDocLoader.instance.load(user.uid);
        final server = doc.data()?[_recordsKey];
        final serverAt = doc.data()?['${_recordsKey}_at'] ?? doc.data()?['lastUpdated'];
        final localMs = prefs.getInt(_recordsSyncedAtKey) ?? 0;
        final remoteMs = serverAt is Timestamp ? serverAt.millisecondsSinceEpoch : localMs;
        if (server is String && (localMs == 0 || remoteMs >= localMs)) {
          _regionRecords = _decodeRecords(server);
          await prefs.setString(_recordsKey, server);
          await prefs.setInt(_recordsSyncedAtKey, remoteMs);
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[SubregionProvider] records load failed: $e');
    }
    _recordsLoaded = true;
    notifyListeners();
  }

  Future<void> _saveRecords() async {
    if (holdSave()) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = _encodeRegionRecords();
    await prefs.setString(_recordsKey, raw);
    await prefs.setInt(_recordsSyncedAtKey, DateTime.now().millisecondsSinceEpoch);
    final user = _auth.currentUser;
    if (user != null) {
      UserRecords.instance.write(user.uid, {
        _recordsKey: raw,
        '${_recordsKey}_at': FieldValue.serverTimestamp(),
      });
    }
  }

  void _deleteRemovedPhotos(Iterable<String> paths) {
    for (final path in paths.toSet()) {
      deletePhoto(path).catchError((Object e) {
        if (kDebugMode) debugPrint('[SubregionProvider] photo delete failed: $e');
      });
    }
  }

  /// 새 기록을 추가하고 지역을 방문으로 표시한다.
  Future<void> addRegionRecord(String countryIsoA3, AdminRegion region) async {
    // 불러오는 중에 바꾼 내용이 불러온 값으로 덮이지 않게 한다.
    if (!_recordsLoaded) await _ensureRecordsLoaded();
    _fillBlankRecord(region);
    _regionRecords.putIfAbsent(region.stableKey, () => []).add(DateRange());
    if (!isRegionVisited(countryIsoA3, region)) {
      _applyRegionVisit(countryIsoA3, region, true);
      _saveVisitedSubregions();
    }
    _saveRecords();
    notifyListeners();
  }

  Future<void> saveRegionRecord(AdminRegion region, int index, DateRange range) async {
    if (!_recordsLoaded) await _ensureRecordsLoaded();
    final list = _regionRecords[region.stableKey];
    if (list == null || index >= list.length) return;
    final removedPhotos = list[index].photos.where((p) => !range.photos.contains(p));
    list[index] = range;
    _deleteRemovedPhotos(removedPhotos);
    _saveRecords();
    notifyListeners();
  }

  /// 시·군·구를 직접 켠 표시. 도시 기록의 구처럼 지역 기록의 districts에 둔다.
  bool isAreaMarked(AdminRegion region, String area) {
    _ensureRecordsLoaded();
    return _regionRecords[region.stableKey]?.any((r) => r.districts.contains(area)) ?? false;
  }

  /// 켜면 가장 최근에 만든 기록에 넣고 지역도 방문이 된다. 끄면 모든 기록에서 빼고 지역은 그대로 둔다.
  Future<void> setAreaMarked(String countryIsoA3, AdminRegion region, String area, bool marked) async {
    if (!CountryRegionAccess.isUnlocked(region.countryIsoA2)) return;
    if (!_recordsLoaded) await _ensureRecordsLoaded();
    if (marked == isAreaMarked(region, area)) return;
    if (marked && !isRegionVisited(countryIsoA3, region)) {
      _applyRegionVisit(countryIsoA3, region, true);
      _saveVisitedSubregions();
    }
    _fillBlankRecord(region);
    final list = _regionRecords.putIfAbsent(region.stableKey, () => [DateRange()]);
    if (marked) {
      list.last = list.last.copyWith(districts: [...list.last.districts, area]);
    } else {
      for (var i = 0; i < list.length; i++) {
        if (!list[i].districts.contains(area)) continue;
        list[i] = list[i].copyWith(districts: [
          for (final d in list[i].districts)
            if (d != area) d,
        ]);
      }
    }
    _saveRecords();
    notifyListeners();
  }

  /// 방문을 끈 지역의 기록을 지운다. 나라·도시처럼 방문과 기록은 함께 없어진다.
  Future<void> _forgetRecords(List<AdminRegion> regions) async {
    if (regions.isEmpty) return;
    if (!_recordsLoaded) await _ensureRecordsLoaded();
    var changed = false;
    final photosToDelete = <String>[];
    for (final region in regions) {
      final removed = _regionRecords.remove(region.stableKey);
      if (removed != null) {
        changed = true;
        for (final r in removed) {
          photosToDelete.addAll(r.photos);
        }
      }
    }
    if (!changed) return;
    _deleteRemovedPhotos(photosToDelete);
    _saveRecords();
    notifyListeners();
  }

  /// 마지막 기록을 지우면 나라·도시처럼 방문도 꺼진다.
  Future<void> removeRegionRecord(String countryIsoA3, AdminRegion region, int index) async {
    if (!_recordsLoaded) await _ensureRecordsLoaded();
    final list = _regionRecords[region.stableKey];
    if (list == null || index >= list.length) return;
    final removed = list.removeAt(index);
    _deleteRemovedPhotos(removed.photos);
    if (list.isEmpty) {
      _regionRecords.remove(region.stableKey);
      _applyRegionVisit(countryIsoA3, region, false);
      _saveVisitedSubregions();
    }
    _saveRecords();
    notifyListeners();
  }

  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    if (_recordsLoading != null) await _recordsLoading;
    _recordsLoaded = false;
    _recordsLoading = null;
    _regionRecords = {};
    final prefs0 = await SharedPreferences.getInstance();
    await prefs0.remove(_recordsKey);
    await prefs0.remove(_recordsSyncedAtKey);
    await prefs0.remove(_syncedAtKey);
    await _loadFromDeviceAndServer();
  }

}
