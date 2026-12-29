import 'package:shared_preferences/shared_preferences.dart';

/// Store only prompts actually shown, including the last one in a failed run.
class QuestionHistory {
  QuestionHistory(this.mode);
  final String mode;
  static SharedPreferences? _prefs;
  static final _memory = <String, List<String>>{};
  String get _key => 'game_questions_v1_$mode';

  static Future<void> prepare() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
    } catch (_) {
      // In-memory rotation still works when storage is unavailable.
    }
  }

  List<String> get _recent => _memory.putIfAbsent(_key, () {
    try {
      return _prefs?.getStringList(_key) ?? <String>[];
    } catch (_) {
      return <String>[];
    }
  });

  static void clear() => _memory.clear();

  Set<String> get keys => _recent.toSet();
  bool contains(String key) => _recent.contains(key);

  Future<void> record(String key, {int limit = 100}) async {
    final recent = _recent;
    recent.remove(key);
    recent.add(key);
    if (recent.length > limit) recent.removeRange(0, recent.length - limit);
    try {
      await _prefs?.setStringList(_key, List.of(recent));
    } catch (_) {
      // A failed preference write must never interrupt the game.
    }
  }

  /// Preserve the caller's shuffle among unseen items. Reuse oldest first
  /// only when the bank cannot supply a full run of unseen questions.
  List<T> draw<T>(Iterable<T> shuffled, int count, String Function(T) id) {
    final available = {for (final item in shuffled) id(item): item};
    final repeats = <T>[];
    for (final key in _recent) {
      if (available.containsKey(key)) repeats.add(available.remove(key) as T);
    }
    return available.values.followedBy(repeats).take(count).toList();
  }
}
