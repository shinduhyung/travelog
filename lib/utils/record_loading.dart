import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 저장된 기록을 읽는 동안 사용자가 바꾼 것을 지키는 Provider 도우미.
///
/// 목록은 떴는데 기록은 아직 못 읽은 사이에 도시 하나를 체크하면, 예전에는 그 하나만 든
/// 기록이 통째로 저장돼 나머지가 모두 지워졌다. 이제 다 읽기 전의 변경은 화면에만 보이고,
/// 다 읽으면 바뀐 것만 읽은 기록 위에 얹어 저장한다.
///
/// 쓰는 법: [beginLoading] → (서버를 기다림) → [applyLoaded]. 저장 메서드는 맨 앞에서
/// [holdSave]가 true면 그냥 돌아간다.
mixin RecordLoading on ChangeNotifier {
  /// 저장 키에 쓰는 이름.
  String get recordsName;

  /// 지금 메모리의 기록 (record_merge.dart의 필드 → 저장 값).
  Map<String, Object?> encodeRecords();

  /// 메모리의 기록을 [values]로 통째로 바꾼다. 없는 필드는 비운다.
  void decodeRecords(Map<String, Object?> values);

  /// 메모리의 기록 가운데 적어도 [changed] 필드를 기기와 서버에 저장한다.
  void saveRecords(Set<String> changed);

  bool _loaded = false;
  bool _reading = false;
  bool _gone = false;
  bool _restarting = false;

  /// 읽는 중에 [eraseRecords]를 불렀다. 적어 둔 목록에는 [_erasedMark]로 남는다.
  bool _erased = false;
  static const _erasedMark = 'erased';
  String? _loadingUid;
  Map<String, Object?> _shown = const {};
  List<dynamic>? _earlier;

  static String? get _currentUid => FirebaseAuth.instance.currentUser?.uid;

  String _keptKey(String? uid) => 'edits_while_loading_${recordsName}_${uid ?? ''}';

  /// 이 계정으로 적어 둔 것과, 그 전에 로그인하지 않은 채 적어 둔 것.
  Set<String> get _keptKeys => {_keptKey(null), _keptKey(_loadingUid)};

  void beginLoading() {
    _loadingUid = _currentUid;
    _loaded = false;
    _erased = false;
    _earlier = null;
    _shown = encodeRecords();
  }

  /// 기기 기록까지 비우고 처음부터 다시 읽을 준비를 한다. [firstLoad]가 아직 돌고 있으면
  /// 그 결과는 버린다. 늦게 끝난 옛 읽기가 비운 기록을 되살리지 않게 하기 위해서다.
  Future<void> restartLoading(Future<void> firstLoad) async {
    _restarting = true;
    await firstLoad;
    _restarting = false;
    final prefs = await SharedPreferences.getInstance();
    for (final field in encodeRecords().keys) {
      unawaited(prefs.remove(recordFieldByName[field]?.key ?? field));
    }
    for (final key in _keptKeys) {
      unawaited(prefs.remove(key));
    }
    decodeRecords(const {});
    beginLoading();
  }

  /// 사용자가 이 기록을 처음부터 다시 시작한다. 아직 읽는 중이면 뒤늦게 읽은 옛 기록이
  /// 되살아나지 않게 읽은 값을 버리고, 이 뒤에 바꾸는 것만 남긴다.
  void eraseRecords() {
    decodeRecords(const {});
    if (_loaded) return;
    final keys = _keptKeys;
    unawaited(SharedPreferences.getInstance().then((prefs) => Future.wait(keys.map(prefs.remove))));
    _erased = true;
    _earlier = [_erasedMark];
    _shown = encodeRecords();
    holdSave();
  }

  /// 아직 다 못 읽어서 지금 저장하면 안 되는가. 바뀐 것만 따로 적어 두어, 읽는 도중 앱이
  /// 꺼지거나 로그인으로 Provider가 새로 만들어져도 다음에 이어서 얹는다.
  bool holdSave() {
    if (_loaded || _reading) return false;
    unawaited(_keep(_edits()));
    return true;
  }

  Map<String, Object?> _edits() {
    final now = encodeRecords();
    return {
      for (final field in now.keys)
        if (!_equal(_shown[field], now[field])) field: [_shown[field], now[field]],
    };
  }

  static bool _equal(Object? a, Object? b) => a is List && b is List ? listEquals(a, b) : a == b;

  Future<void> _keep(Map<String, Object?> edits) async {
    final key = _keptKey(_loadingUid);
    final prefs = await SharedPreferences.getInstance();
    if (_loaded) return;
    _earlier ??= _readKept(prefs, key);
    await prefs.setString(key, jsonEncode([..._earlier!, edits]));
  }

  static List<dynamic> _readKept(SharedPreferences prefs, String key) {
    try {
      return jsonDecode(prefs.getString(key) ?? '[]') as List;
    } catch (_) {
      return const [];
    }
  }

  /// [read]가 저장된 값으로 메모리를 채운다. await 없이 한 번에 끝나야 한다. 그 전에 화면에서
  /// 바꾼 것은 읽은 값 위에 다시 얹는다. [done]이면 더 읽을 것이 없으므로 저장도 시작한다.
  void applyLoaded(SharedPreferences prefs, void Function() read, {bool done = true}) {
    // 로그인 등으로 새로 만들어진 Provider가 이어받는다.
    if (_gone || _restarting) return;
    if (_loadingUid != null && _loadingUid != _currentUid) return;
    final edits = _edits();
    final mine = _keptKey(_loadingUid);
    final kept = [
      if (done) ...[
        for (final key in _keptKeys)
          if (key == mine || !_erased)
            ...key == mine ? _earlier ?? _readKept(prefs, key) : _readKept(prefs, key),
      ],
    ];
    if (kept.contains(_erasedMark)) _erased = true;
    _reading = true;
    try {
      decodeRecords(const {});
      if (!_erased) read();
    } catch (e) {
      // 기기 기록이 깨져도 서버 기록은 읽는다.
      if (done) rethrow;
      debugPrint('[$recordsName] 기기 기록을 읽지 못함: $e');
    } finally {
      _reading = false;
    }
    _shown = encodeRecords();
    final changes = [...kept.whereType<Map>(), if (edits.isNotEmpty) edits];
    if (changes.isNotEmpty) {
      final values = {..._shown};
      for (final change in changes) {
        change.forEach((field, pair) {
          if (pair is! List || pair.length != 2 || !values.containsKey(field)) return;
          values['$field'] = putEditsOnLoaded('$field', pair[0], values[field], pair[1]);
        });
      }
      decodeRecords(values);
    }
    if (!done) return;
    _loaded = true;
    if (changes.isNotEmpty || _erased) {
      saveRecords(_erased
          ? _shown.keys.toSet()
          : {for (final change in changes) for (final field in change.keys) '$field'});
      for (final key in _keptKeys) {
        unawaited(prefs.remove(key));
      }
    }
  }

  /// 읽는 도중 Provider가 새로 만들어지면 옛 것은 알릴 곳이 없다.
  @override
  void notifyListeners() {
    if (!_gone) super.notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// 화면에 [before]가 보이던 때 [after]로 바꾼 것을 방금 읽은 [loaded] 위에 얹는다.
Object? putEditsOnLoaded(String field, Object? before, Object? loaded, Object? after) {
  if (sameRecordValue(field, loaded, before)) return after;
  if (after is Iterable || before is Iterable || loaded is Iterable) {
    final was = {...?before as Iterable?}, now = {...?after as Iterable?};
    return <String>[
      ...{
        for (final e in {...?loaded as Iterable?, ...now})
          if (now.contains(e) || !was.contains(e)) '$e',
      },
    ];
  }
  // 허브는 하나뿐이라 새로 고른 것이 예전 것을 대신한다.
  if (field == 'airport_hubs' && !isEmptyRecordValue(field, after)) return after;

  final b = _map(before), l = _map(loaded), a = _map(after);
  if (l != null && a != null) {
    for (final key in a.keys.toList()) {
      if (b?.containsKey(key) != true) a[key] = _withoutRepeatedTap(field, l[key], a[key]);
    }
    after = jsonEncode(a);
  }
  final merged = mergeSinceBaseline(field, before, loaded, after, preferDevice: true);
  if (merged is! String) return merged;
  final json = _json(merged);
  if (json is! Map && json is! List) return merged;
  // 지운 항목은 null로 남아 있다.
  final clean = _withoutNulls(json);
  if (clean is Map && l != null && _newestFirst.contains(field)) {
    clean.updateAll((key, list) => _newFirst(list, l[key]));
  }
  return jsonEncode(clean);
}

/// 새 방문을 맨 앞에 넣는 기록.
const _newestFirst = {'landmark_visit_history', 'unesco_history'};

Object? _newFirst(Object? list, Object? loaded) {
  if (list is! List || loaded is! List) return list;
  final old = {for (final e in loaded) jsonEncode(_withoutNulls(e))};
  bool isNew(Object? e) => !old.contains(jsonEncode(e));
  return [...list.where(isNew), ...list.where((e) => !isNew(e))];
}

/// 비어 보이던 화면에서 체크했는데 읽어 보니 이미 방문한 곳이면, 체크가 만든 빈 방문은 뺀다.
Object? _withoutRepeatedTap(String field, Object? loaded, Object? tapped) {
  if (tapped is Map && loaded is Map) {
    final had = loaded['visitDateRanges'], added = tapped['visitDateRanges'];
    if (had is! List || had.isEmpty || added is! List) return tapped;
    final real = [for (final e in added) if (!_blank(e)) e];
    if (real.length == added.length) return tapped;
    return {...tapped, 'visitDateRanges': real}..remove('visitCount');
  }
  if (_newestFirst.contains(field) && tapped is List && loaded is List && loaded.isNotEmpty) {
    final now = DateTime.now();
    return [
      for (final e in tapped)
        if (!(e is Map &&
            e['year'] == now.year &&
            e['month'] == now.month &&
            e['day'] == now.day &&
            e.entries.every((v) => const {'year', 'month', 'day'}.contains(v.key) || _blank(v.value))))
          e,
    ];
  }
  return tapped;
}

bool _blank(Object? v) =>
    v == null ||
    v == false ||
    v == 0 ||
    v == '' ||
    (v is List && v.isEmpty) ||
    (v is Map && v.values.every(_blank));

Object? _json(Object? value) {
  if (value is! String) return null;
  try {
    return jsonDecode(value);
  } catch (_) {
    return null;
  }
}

Map<String, dynamic>? _map(Object? value) => switch (_json(value)) {
      final Map<String, dynamic> m => m,
      _ => null,
    };

Object? _withoutNulls(Object? v) => switch (v) {
      Map() => {
          for (final e in v.entries)
            if (e.value != null) '${e.key}': _withoutNulls(e.value),
        },
      List() => [for (final e in v) if (e != null) _withoutNulls(e)],
      _ => v,
    };
