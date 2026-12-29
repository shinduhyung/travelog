// lib/providers/flight_map_settings_provider.dart

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';

class FlightMapSettingsProvider with ChangeNotifier, RecordLoading {
  // --- Firebase Instances ---
  final FirebaseAuth _auth = FirebaseAuth.instance;
  // --------------------------

  // Default settings
  bool _useThicknessByFrequency = true;
  bool _showHubs = true;
  Color _routeColor1 = Colors.pink[300]!;
  Color _routeColor2 = Colors.purple[200]!;

  // Hidden individual flight log IDs
  Set<String> _hiddenLogIds = {};

  // Getters
  bool get useThicknessByFrequency => _useThicknessByFrequency;
  bool get showHubs => _showHubs;
  Color get routeColor1 => _routeColor1;
  Color get routeColor2 => _routeColor2;
  Set<String> get hiddenLogIds => _hiddenLogIds;

  late final Future<void> _firstLoad;

  FlightMapSettingsProvider() {
    _firstLoad = _loadSettings();
  }

  @override
  String get recordsName => 'flight_map';

  @override
  Map<String, Object?> encodeRecords() => {
        'route_thickness_by_freq': _useThicknessByFrequency,
        'route_show_hubs': _showHubs,
        'route_color_1': _routeColor1.value,
        'route_color_2': _routeColor2.value,
        'hidden_log_ids': _hiddenLogIds.toList(),
      };

  @override
  void decodeRecords(Map<String, Object?> values) {
    _useThicknessByFrequency = values['route_thickness_by_freq'] as bool? ?? true;
    _showHubs = values['route_show_hubs'] as bool? ?? true;
    _routeColor1 = Color(values['route_color_1'] as int? ?? Colors.pink[300]!.value);
    _routeColor2 = Color(values['route_color_2'] as int? ?? Colors.purple[200]!.value);
    _hiddenLogIds = {...?(values['hidden_log_ids'] as Iterable?)?.cast<String>()};
  }

  @override
  void saveRecords(Set<String> changed) => _saveSettings();

  Future<void> _loadSettings() async {
    beginLoading();
    await _loadRecords();
  }

  Future<void> _loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;
    applyLoaded(prefs, () => _readRecords(prefs, null), done: user == null);
    notifyListeners();
    if (user == null) return;
    Map<String, dynamic>? server;
    try {
      server = (await UserDocLoader.instance.load(user.uid)).data();
    } catch (e) {
      debugPrint("Failed to load map settings from server: $e");
    }
    applyLoaded(prefs, () => _readRecords(prefs, server));
    notifyListeners();
  }

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    final values = <String, Object?>{
      for (final field in encodeRecords().keys) field: server?[field] ?? prefs.get(field),
    };
    try {
      decodeRecords(values);
    } catch (e) {
      debugPrint("Failed to read map settings: $e");
      return;
    }
    if (server != null) _saveToDevice(prefs);
  }

  Future<void> _saveToDevice(SharedPreferences prefs) => Future.wait([
        prefs.setBool('route_thickness_by_freq', _useThicknessByFrequency),
        prefs.setBool('route_show_hubs', _showHubs),
        prefs.setInt('route_color_1', _routeColor1.value),
        prefs.setInt('route_color_2', _routeColor2.value),
        prefs.setStringList('hidden_log_ids', _hiddenLogIds.toList()),
      ]);

  Future<void> _saveSettings() async {
    notifyListeners();
    if (holdSave()) return;
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;

    // 1. Local save
    final values = encodeRecords();
    await _saveToDevice(prefs);

    // 2. Server save (if logged in)
    if (user != null) UserRecords.instance.write(user.uid, values);
  }

  // Setters
  void setThicknessByFrequency(bool value) {
    _useThicknessByFrequency = value;
    _saveSettings();
  }

  void setShowHubs(bool value) {
    _showHubs = value;
    _saveSettings();
  }

  void setRouteColor1(Color color) {
    _routeColor1 = color;
    _saveSettings();
  }

  void setRouteColor2(Color color) {
    _routeColor2 = color;
    _saveSettings();
  }

  // Toggle individual log visibility
  void toggleLogVisibility(String logId, bool isVisible) {
    if (isVisible) {
      _hiddenLogIds.remove(logId);
    } else {
      _hiddenLogIds.add(logId);
    }
    _saveSettings();
  }

  // Check if a specific log is hidden (required method)
  bool isLogHidden(String logId) {
    return _hiddenLogIds.contains(logId);
  }

  Future<void> resetSettings() async {
    eraseRecords();
    await _saveSettings();
  }
  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  // 로컬 데이터를 먼저 기본값으로 초기화 후 Firestore에서 새로 로드
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    await _loadRecords();
  }


}