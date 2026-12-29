// lib/providers/personality_provider.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/models/personality_question.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Firebase Imports
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/traveler_type_store.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';

class PersonalityProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  List<PersonalityQuestion> _questions = [];
  Map<int, int> _responses = {}; // Question ID -> Score (1..7)
  Map<String, double> _finalScores = {};
  bool _isCalculated = false;

  static const String _dnaUpdatedKey = 'dna_updated_at';

  List<PersonalityQuestion> get questions => _questions;
  Map<int, int> get responses => _responses;
  Map<String, double> get finalScores => _finalScores;
  bool get isCalculated => _isCalculated;

  final List<String> dimensions = [
    "solo_social",
    "nature_culture",
    "relaxed_intensive",
    "planned_spontaneous",
    "budget_luxury",
    "transit_drive",
    "documenter_minimalist",
    "morning_night"
  ];

  late final Future<void> _firstLoad;

  PersonalityProvider() {
    _firstLoad = _loadSavedState();
  }

  @override
  String get recordsName => 'personality';

  @override
  Map<String, Object?> encodeRecords() => {
        'dna_responses': json.encode(_responses.map((key, value) => MapEntry(key.toString(), value))),
        'dna_final_scores': json.encode(_finalScores),
        'dna_is_calculated': _isCalculated,
      };

  @override
  void decodeRecords(Map<String, Object?> values) {
    final responses = json.decode(values['dna_responses'] as String? ?? '{}') as Map<String, dynamic>;
    final scores = json.decode(values['dna_final_scores'] as String? ?? '{}') as Map<String, dynamic>;
    _responses = responses.map((key, value) => MapEntry(int.parse(key), value as int));
    _finalScores = scores.map((key, value) => MapEntry(key, (value as num).toDouble()));
    _isCalculated = values['dna_is_calculated'] as bool? ?? false;
  }

  @override
  void saveRecords(Set<String> changed) => _saveState();

  // Load saved state from Local & Server
  Future<void> _loadSavedState() async {
    beginLoading();
    await _loadRecords(TravelerTypeStore.sync);
  }

  Future<void> _loadRecords(
      Future<void> Function(SharedPreferences, Map<String, dynamic>) syncResult) async {
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;

    // 예전 계산식으로 만든 AI 분석 결과는 로컬에서 폐기
    await TravelerTypeStore.purgeStaleLocal(prefs);

    applyLoaded(prefs, () => _readRecords(prefs, null), done: user == null);
    notifyListeners();
    if (user == null) return;

    Map<String, dynamic>? server;
    try {
      server = (await UserDocLoader.instance.load(user.uid)).data();
    } catch (e) {
      print("Failed to load personality state from server: $e");
    }
    // updated_at 이 더 최신인 쪽이 이긴다. 기기가 더 최신(오프라인 중 응답 등)이면 서버로 올린다.
    final deviceIsNewer = server != null && _deviceIsNewer(prefs, server);
    applyLoaded(prefs, () => _readRecords(prefs, deviceIsNewer ? null : server));
    if (deviceIsNewer) await _saveState();
    notifyListeners();

    // AI 분석 결과: 최신 쪽 기준 동기화 + 옛 버전 결과는 서버에서도 삭제
    if (server != null) {
      try {
        await syncResult(prefs, server);
      } catch (e) {
        print("Failed to sync ai_analysis_result with server: $e");
      }
      notifyListeners();
    }
  }

  static bool _deviceIsNewer(SharedPreferences prefs, Map<String, dynamic> server) =>
      prefs.containsKey('dna_responses') &&
      (prefs.getInt(_dnaUpdatedKey) ?? 0) > ((server[_dnaUpdatedKey] as num?)?.toInt() ?? 0);

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    Map<String, Object?> read(Object? Function(String field) of) =>
        {for (final field in encodeRecords().keys) field: of(field)};
    try {
      decodeRecords(read(prefs.get));
    } catch (e) {
      print("Error loading saved personality state: $e");
    }
    if (server == null) return;
    try {
      decodeRecords(read((field) => server[field] ?? prefs.get(field)));
    } catch (e) {
      print("Failed to read personality state from server: $e");
      return;
    }
    for (final field in encodeRecords().keys) {
      final value = server[field];
      if (value is String) prefs.setString(field, value);
      if (value is bool) prefs.setBool(field, value);
    }
    final stamp = (server[_dnaUpdatedKey] as num?)?.toInt() ?? 0;
    if (stamp > 0) prefs.setInt(_dnaUpdatedKey, stamp);
  }

  // Save state to Local & Server
  Future<void> _saveState() async {
    if (holdSave()) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final user = _auth.currentUser;

      Map<String, int> stringKeyResponses = _responses.map((key, value) => MapEntry(key.toString(), value));
      String responsesJson = json.encode(stringKeyResponses);
      String scoresJson = json.encode(_finalScores);

      final now = DateTime.now().millisecondsSinceEpoch;

      // 1. Save Local
      await prefs.setInt(_dnaUpdatedKey, now);
      await prefs.setString('dna_responses', responsesJson);
      await prefs.setString('dna_final_scores', scoresJson);
      await prefs.setBool('dna_is_calculated', _isCalculated);

      // 2. Save Server
      if (user != null) {
        UserRecords.instance.write(user.uid, {
          'dna_responses': responsesJson,
          'dna_final_scores': scoresJson,
          'dna_is_calculated': _isCalculated,
          _dnaUpdatedKey: now,
        });
      }
    } catch (e) {
      print("Error saving personality state: $e");
    }
  }

  Future<void> loadQuestions() async {
    if (_questions.isNotEmpty) return;
    try {
      final String response =
      await rootBundle.loadString('assets/personality_questions.json');
      final List<dynamic> data = json.decode(response);
      _questions =
          data.map((json) => PersonalityQuestion.fromJson(json)).toList();
      notifyListeners();
    } catch (e) {
      print("Error loading personality questions: $e");
    }
  }

  void answerQuestion(int questionId, int score) {
    _responses[questionId] = score;
    _saveState(); // Save & Sync
    notifyListeners();
  }

  Future<void> resetQuiz() async {
    eraseRecords();
    notifyListeners();

    // 기다리지 않고 한꺼번에 지워야 바로 이어서 한 답이 함께 지워지지 않는다.
    final prefs = await SharedPreferences.getInstance();
    final removed = Future.wait([
      for (final key in [...encodeRecords().keys, _dnaUpdatedKey]) prefs.remove(key),
    ]);

    // Also remove from server
    final user = _auth.currentUser;
    if (user != null) {
      UserRecords.instance.write(user.uid, {
        'dna_responses': FieldValue.delete(),
        'dna_final_scores': FieldValue.delete(),
        'dna_is_calculated': FieldValue.delete(),
        _dnaUpdatedKey: FieldValue.delete(),
      });
    }
    await removed;
  }

  void calculateScores() {
    Map<String, double> rawScores = {for (var d in dimensions) d: 0.0};
    Map<String, double> maxRawScores = {for (var d in dimensions) d: 0.0};

    // Precompute Max Raw for normalization
    for (var q in _questions) {
      for (var entry in q.weights.entries) {
        if (dimensions.contains(entry.key)) {
          maxRawScores[entry.key] =
              (maxRawScores[entry.key] ?? 0) + (3.0 * entry.value.abs());
        }
      }
    }

    // Calculate Raw Scores
    for (var q in _questions) {
      if (_responses.containsKey(q.id)) {
        int r = _responses[q.id]!;
        int v = r - 4; // 1..7 -> -3..+3

        for (var entry in q.weights.entries) {
          if (dimensions.contains(entry.key)) {
            rawScores[entry.key] =
                (rawScores[entry.key] ?? 0) + (v * entry.value);
          }
        }
      }
    }

    // Normalize and Clamp (0-100)
    for (var d in dimensions) {
      if ((maxRawScores[d] ?? 0) == 0) {
        _finalScores[d] = 50.0;
      } else {
        double z = rawScores[d]! / maxRawScores[d]!;
        double score = 50 + 50 * z;
        _finalScores[d] = score.clamp(0.0, 100.0);
      }
    }

    _isCalculated = true;
    _saveState(); // Save & Sync
    notifyListeners();
  }

  // Helper to get formatted labels
  String getLeftLabel(String dimension) {
    switch (dimension) {
      case "solo_social":
        return "Social";
      case "nature_culture":
        return "Culture/City";
      case "relaxed_intensive":
        return "Intensive";
      case "planned_spontaneous":
        return "Spontaneous";
      case "budget_luxury":
        return "Luxury";
      case "transit_drive":
        return "Drive";
      case "documenter_minimalist":
        return "Minimalist";
      case "morning_night":
        return "Night";
      default:
        return "";
    }
  }

  String getRightLabel(String dimension) {
    switch (dimension) {
      case "solo_social":
        return "Solo";
      case "nature_culture":
        return "Nature";
      case "relaxed_intensive":
        return "Relaxed";
      case "planned_spontaneous":
        return "Planned";
      case "budget_luxury":
        return "Budget";
      case "transit_drive":
        return "Public transit";
      case "documenter_minimalist":
        return "Documenter";
      case "morning_night":
        return "Morning";
      default:
        return "";
    }
  }
  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    await _loadRecords(TravelerTypeStore.adoptServer);
  }


}