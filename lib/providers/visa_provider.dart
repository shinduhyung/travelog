// lib/providers/visa_provider.dart

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jidoapp/models/user_visa_model.dart';
import 'dart:convert'; // jsonEncode 사용을 위해

// Firebase Imports
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';

class VisaProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  List<UserVisaInfo> _visas = [];

  List<UserVisaInfo> get visas => _visas;

  late final Future<void> _firstLoad;

  VisaProvider() {
    _firstLoad = _loadVisas();
  }

  @override
  String get recordsName => 'visa';

  @override
  Map<String, Object?> encodeRecords() =>
      {'user_visas': [for (final visa in _visas) visa.toJson()]};

  @override
  void decodeRecords(Map<String, Object?> values) => _visas = [
        for (final item in values['user_visas'] as List? ?? const [])
          UserVisaInfo.fromJson('$item'),
      ];

  @override
  void saveRecords(Set<String> changed) => _saveVisas();

  // 1. 비자 불러오기 (로컬 + 서버)
  Future<void> _loadVisas() async {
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
      print("Failed to load visas from server: $e");
    }
    applyLoaded(prefs, () => _readRecords(prefs, server));
    notifyListeners();
  }

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    try {
      decodeRecords({'user_visas': prefs.getStringList('user_visas_list')});
    } catch (e) {
      print('Error loading local visas: $e');
    }
    if (server?['user_visas'] case final List list) {
      try {
        decodeRecords({'user_visas': list});
        prefs.setStringList('user_visas_list', list.cast<String>());
      } catch (e) {
        print("Failed to read server visas: $e");
      }
    }
  }

  // 2. 비자 저장 (로컬 + 서버)
  Future<void> _saveVisas() async {
    if (holdSave()) return;
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;

    final List<String> jsonList = _visas.map((visa) => visa.toJson()).toList();

    // 2-1. 로컬 저장
    await prefs.setStringList('user_visas_list', jsonList);

    // 2-2. 서버 저장
    if (user != null) {
      UserRecords.instance.write(user.uid, {'user_visas': jsonList});
    }
  }

  Future<void> addVisa(UserVisaInfo visa) async {
    _visas.add(visa);
    await _saveVisas();
    notifyListeners();
  }

  Future<void> removeVisa(int index) async {
    if (index >= 0 && index < _visas.length) {
      _visas.removeAt(index);
      await _saveVisas();
      notifyListeners();
    }
  }

  Future<void> updateVisa(int index, UserVisaInfo newVisa) async {
    if (index >= 0 && index < _visas.length) {
      _visas[index] = newVisa;
      await _saveVisas();
      notifyListeners();
    }
  }
  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    await _loadRecords();
  }


}