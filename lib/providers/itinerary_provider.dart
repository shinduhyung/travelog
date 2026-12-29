// lib/providers/itinerary_provider.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:jidoapp/models/itinerary_entry_model.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Firebase Imports
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';

class ItineraryProvider with ChangeNotifier, RecordLoading {
  final AiService _aiService;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  List<ItineraryEntry> _entries = [];
  bool _isLoading = true;

  List<ItineraryEntry> get entries => _entries;
  bool get isLoading => _isLoading;

  late final Future<void> _firstLoad;

  ItineraryProvider(this._aiService) {
    _firstLoad = _loadEntries();
  }

  @override
  String get recordsName => 'itinerary';

  @override
  Map<String, Object?> encodeRecords() =>
      {'saved_itineraries': json.encode(_entries.map((e) => e.toJson()).toList())};

  @override
  void decodeRecords(Map<String, Object?> values) => _entries = [
        for (final j in json.decode(values['saved_itineraries'] as String? ?? '[]') as List)
          ItineraryEntry.fromJson(j),
      ];

  @override
  void saveRecords(Set<String> changed) => _saveEntries();

  // 1. 일정 로드 (서버 + 로컬 동기화)
  Future<void> _loadEntries() async {
    beginLoading();
    await _loadRecords();
  }

  Future<void> _loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;
    applyLoaded(prefs, () => _readRecords(prefs, null), done: user == null);
    if (user != null) {
      notifyListeners();
      Map<String, dynamic>? server;
      try {
        server = (await UserDocLoader.instance.load(user.uid)).data();
      } catch (e) {
        debugPrint("Failed to load itineraries from server: $e");
      }
      applyLoaded(prefs, () => _readRecords(prefs, server));
    }
    _isLoading = false;
    notifyListeners();
  }

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    try {
      decodeRecords({'saved_itineraries': prefs.getString('saved_itineraries')});
    } catch (e) {
      debugPrint("Error parsing local itineraries: $e");
    }
    if (server?['saved_itineraries'] case final String text) {
      try {
        decodeRecords({'saved_itineraries': text});
        prefs.setString('saved_itineraries', text);
      } catch (e) {
        debugPrint("Failed to read server itineraries: $e");
      }
    }
  }

  // 2. 일정 저장 (서버 + 로컬)
  Future<void> _saveEntries() async {
    if (holdSave()) return;
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;

    try {
      final jsonString = json.encode(_entries.map((e) => e.toJson()).toList());

      // 2-1. 로컬 저장
      await prefs.setString('saved_itineraries', jsonString);

      // 2-2. 서버 저장
      if (user != null) {
        UserRecords.instance.write(user.uid, {'saved_itineraries': jsonString});
      }
    } catch (e) {
      debugPrint("Error saving itineraries: $e");
    }
  }

  Future<void> addEntry({required String title, required String content}) async {
    final generatedItinerary = await _aiService.getItineraryFromText(content, title);
    final now = DateTime.now();
    final startDate = DateTime.utc(now.year, now.month, now.day);
    final dailyPlans = ItineraryEntry.parseFromText(generatedItinerary, startDate);

    // ID 생성 (현재 시간 밀리초 사용)
    final newId = DateTime.now().millisecondsSinceEpoch;

    final newEntry = ItineraryEntry(
      id: newId,
      title: title,
      content: content,
      generatedItinerary: generatedItinerary,
      date: startDate,
      dailyPlans: dailyPlans,
    );

    _entries.insert(0, newEntry);
    await _saveEntries(); // 저장 및 동기화
    notifyListeners();
  }

  Future<void> updateEntry({required int id, required String title, required String content}) async {
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index != -1) {
      final oldEntry = _entries[index];
      final generatedItinerary = await _aiService.getItineraryFromText(content, title);
      final dailyPlans = ItineraryEntry.parseFromText(generatedItinerary, oldEntry.date);

      final updatedEntry = ItineraryEntry(
        id: id,
        title: title,
        content: content,
        generatedItinerary: generatedItinerary,
        date: oldEntry.date,
        dailyPlans: dailyPlans,
      );

      _entries[index] = updatedEntry;
      await _saveEntries(); // 저장 및 동기화
      notifyListeners();
    }
  }

  Future<void> deleteEntry(int id) async {
    _entries.removeWhere((entry) => entry.id == id);
    await _saveEntries(); // 저장 및 동기화
    notifyListeners();
  }

  Future<void> saveUserEditedItinerary(int id, String newItineraryText) async {
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index != -1) {
      final oldEntry = _entries[index];
      final newDailyPlans = ItineraryEntry.parseFromText(newItineraryText, oldEntry.date);

      final updatedEntry = ItineraryEntry(
        id: id,
        title: oldEntry.title,
        content: oldEntry.content,
        generatedItinerary: newItineraryText,
        date: oldEntry.date,
        dailyPlans: newDailyPlans,
      );

      _entries[index] = updatedEntry;
      await _saveEntries(); // 저장 및 동기화
      notifyListeners();
    }
  }
  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  // 로컬 데이터를 먼저 비운 후 Firestore에서 새로 로드
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    await _loadRecords();
  }


}