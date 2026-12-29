import 'dart:convert';

import 'package:collection/collection.dart';

/// 여행 기록이 기기(SharedPreferences)와 서버(users/{uid})에 저장되는 이름표와,
/// 두 쪽을 합치는 순수 계산. 저장·네트워크는 user_records.dart가 맡는다.

enum RecordKind { string, stringList, boolean, integer }

class RecordField {
  const RecordField(
    this.field,
    this.kind, {
    String? key,
    this.follows,
    this.isSetting = false,
    this.sensitive = false,
  }) : key = key ?? field;

  /// users/{uid} 문서의 필드 이름.
  final String field;

  /// 기기 저장 키.
  final String key;
  final RecordKind kind;

  /// 이 필드와 한 몸인 필드. 그쪽이 서버 것이면 이것도 서버 것을 쓴다.
  final String? follows;

  /// 화면 설정이라 이것만으로는 "기록이 있는 계정"으로 보지 않는다.
  final bool isSetting;

  /// 신분 정보라 사용자가 직접 저장할 때만 서버로 올린다.
  final bool sensitive;
}

/// 동명 도시의 저장 이름 이전을 마쳤다는 표시.
const cityKeyMigrationField = 'cityKeyMigrationV1';

const List<RecordField> recordFields = [
  // 나라
  RecordField('country_visits_v2', RecordKind.string, key: 'visit_details_v2'),
  RecordField('homeCountryIsoA3', RecordKind.string),
  RecordField('includeTerritories', RecordKind.boolean, isSetting: true),
  RecordField('useDefaultRankingBarColor', RecordKind.boolean, isSetting: true),
  // 도시
  RecordField('city_visit_details_v3', RecordKind.string),
  RecordField(cityKeyMigrationField, RecordKind.boolean,
      follows: 'city_visit_details_v3', isSetting: true),
  RecordField('homeCityName', RecordKind.string, follows: 'city_visit_details_v3'),
  // 새 도시 목록으로 옮기기 전 원본과 사용자의 선택 (utils/city_changes.dart)
  RecordField('city_changes_v2', RecordKind.string,
      follows: 'city_visit_details_v3', isSetting: true),
  RecordField('saved_custom_cities', RecordKind.string),
  RecordField('useDefaultCityRankingBarColor', RecordKind.boolean, isSetting: true),
  // 공항
  RecordField('airport_visit_history', RecordKind.string),
  RecordField('airport_ratings', RecordKind.string),
  RecordField('airport_hubs', RecordKind.string),
  RecordField('airport_favorites', RecordKind.string),
  RecordField('airport_memos', RecordKind.string),
  RecordField('airport_photos', RecordKind.string),
  // 비행
  RecordField('saved_airlines_data', RecordKind.string),
  RecordField('saved_flight_connections', RecordKind.string, follows: 'saved_airlines_data'),
  RecordField('saved_itineraries_data', RecordKind.string, follows: 'saved_airlines_data'),
  // 랜드마크
  RecordField('visited_landmarks', RecordKind.stringList),
  RecordField('landmark_visit_history', RecordKind.string, follows: 'visited_landmarks'),
  RecordField('visited_landmark_sublocations', RecordKind.stringList, follows: 'visited_landmarks'),
  RecordField('wishlisted_landmarks', RecordKind.stringList),
  RecordField('landmark_ratings', RecordKind.string),
  // 유네스코
  RecordField('unesco_visited_sites', RecordKind.stringList, key: 'visited_unesco_sites'),
  RecordField('unesco_history', RecordKind.string,
      key: 'unesco_site_visit_history', follows: 'unesco_visited_sites'),
  RecordField('unesco_sub_locations', RecordKind.string,
      key: 'visited_unesco_sub_locations', follows: 'unesco_visited_sites'),
  RecordField('unesco_wishlisted_sites', RecordKind.stringList, key: 'wishlisted_unesco_sites'),
  RecordField('unesco_ratings', RecordKind.string, key: 'unesco_site_ratings'),
  // 지역
  RecordField('visited_subregions', RecordKind.string),
  RecordField('subregionKeyMigrationVersion', RecordKind.integer,
      follows: 'visited_subregions', isSetting: true),
  RecordField('region_visit_records', RecordKind.string),
  // 메모·일정
  RecordField('calendarMemos', RecordKind.string),
  RecordField('calendarLook', RecordKind.string, isSetting: true),
  RecordField('calendarMarks', RecordKind.string),
  RecordField('saved_itineraries', RecordKind.string),
  // 비행 지도
  RecordField('route_thickness_by_freq', RecordKind.boolean, isSetting: true),
  RecordField('route_show_hubs', RecordKind.boolean, isSetting: true),
  RecordField('route_color_1', RecordKind.integer, isSetting: true),
  RecordField('route_color_2', RecordKind.integer, isSetting: true),
  RecordField('hidden_log_ids', RecordKind.stringList, isSetting: true),
  // 성향
  RecordField('dna_responses', RecordKind.string),
  RecordField('dna_final_scores', RecordKind.string, follows: 'dna_responses'),
  RecordField('dna_is_calculated', RecordKind.boolean, follows: 'dna_responses', isSetting: true),
  RecordField('dna_updated_at', RecordKind.integer, follows: 'dna_responses', isSetting: true),
  RecordField('ai_analysis_result', RecordKind.string),
  // 여권·비자
  RecordField('selectedPassportIso', RecordKind.string, isSetting: true),
  RecordField('user_visas', RecordKind.stringList, key: 'user_visas_list'),
  RecordField('userPassports', RecordKind.string, sensitive: true),
];

final Map<String, RecordField> recordFieldByName = {
  for (final f in recordFields) f.field: f,
};

Object? _tryDecode(String value) {
  try {
    return jsonDecode(value);
  } catch (_) {
    return null;
  }
}

/// 항공사 목록은 기록이 없어도 번들 항공사 전체가 저장돼 있을 수 있다.
bool airlineJsonHasUserData(Map<String, dynamic> a) =>
    (a['logs'] as List? ?? const []).isNotEmpty ||
    (a['otherUsages'] as List? ?? const []).isNotEmpty ||
    ((a['rating'] as num?) ?? 0) > 0 ||
    a['isFavorite'] == true ||
    ((a['mileageBalance'] as num?) ?? 0) != 0;

/// 저장된 값에 실제 내용이 없는가 (빈 목록·빈 JSON 포함).
bool isEmptyRecordValue(String field, Object? value) {
  if (value == null) return true;
  if (value is Iterable) return value.isEmpty;
  if (value is! String) return false;
  final text = value.trim();
  if (text.isEmpty || text == '{}' || text == '[]') return true;
  if (field == 'saved_airlines_data') {
    final decoded = _tryDecode(text);
    if (decoded is List) {
      return !decoded.any((a) => a is Map<String, dynamic> && airlineJsonHasUserData(a));
    }
  }
  return false;
}

/// 서버 문서에 실제 여행 기록이 하나라도 있는가 (이메일 같은 계정 정보와 설정은 제외).
bool serverHasRecords(Map<String, dynamic> server) => recordFields
    .any((f) => !f.isSetting && !isEmptyRecordValue(f.field, server[f.field]));

/// 기록이 있는 항공사만 남긴다. 불러올 때 번들 항공사 목록과 이름으로 합쳐지므로
/// 나머지를 빼도 화면은 같고, 서버 문서(최대 1MB)를 훨씬 덜 차지한다.
String slimAirlinesJson(String text) {
  final decoded = _tryDecode(text);
  if (decoded is! List) return text;
  return jsonEncode([
    for (final a in decoded)
      if (a is! Map<String, dynamic> || airlineJsonHasUserData(a)) a,
  ]);
}

class RecordPlan {
  /// 서버에 쓸 값 (필드 → 값, null이면 비움).
  final Map<String, Object?> upload = {};

  /// 기기에 쓸 값 (필드 → 값, null이면 지움).
  final Map<String, Object?> local = {};
}

/// 숨긴 비행은 설정이지만 하나하나 고르는 목록이라 기록처럼 항목마다 합친다.
const _hiddenFlights = 'hidden_log_ids';

/// 사용자가 값 하나를 고르는 설정인가. 다른 기록에 딸린 표시는 아니다.
bool isPickedSetting(String field) {
  final f = recordFieldByName[field];
  return f != null && f.isSetting && f.follows == null && field != _hiddenFlights;
}

/// 답 하나하나가 아니라 전체가 한 결과라, 게스트 답을 서버 답에 섞지 않는 필드.
const _wholeAnswers = {'dna_responses', 'dna_final_scores', 'ai_analysis_result'};

/// 이 기기의 기록과 서버 기록을 한 계정의 기록으로 맞추는 계획.
///
/// - [server]: 방금 서버에서 읽은 문서.
/// - [device]: 이 기기에 저장된 값 (필드 → 값).
/// - [deviceIsGuest]: 기기 기록이 로그인 전에 쌓인 것인가. 서버가 비어 있는 종류는 기기
///   값을 올리고, 서버에 있는 종류는 서버에 없는 항목만 더한다. false면 이미 이 계정의
///   기록이므로 기기에 없는 것만 채운다.
/// - [guestIsSure]: 게스트 기록이 이 기기를 쓰는 사람 것이 확실한가. 옛 버전에서 넘어온
///   주인 모를 기록은 이미 기록이 있는 계정에 섞지 않는다.
/// - [baseline]: 로그아웃한 순간의 기기 값. 있으면 그 뒤 바뀐 필드를 서버와 3자 비교한다.
/// - [deviceNewer]: 기기 저장 시각이 서버보다 늦어, 같은 항목이 부딪치면 기기 값을 쓰는 필드.
/// - [unsent]: 이 계정으로 저장했지만 서버에 닿지 못한 필드. [baseline]에는 그 전 값이 있다.
/// - [held]: 서버를 못 읽는 동안 이 계정으로 저장한 값. 서버 값을 지우지 않고 더한다.
/// - [heldFrom]: [held] 가운데 설정을 고르기 전 값. 그때와 달라진 설정은 서버 값을 이긴다.
RecordPlan planRecords({
  required Map<String, dynamic> server,
  required Map<String, Object?> device,
  required bool deviceIsGuest,
  bool guestIsSure = true,
  Map<String, Object?>? baseline,
  Set<String> deviceNewer = const {},
  Set<String> unsent = const {},
  Map<String, Object?> held = const {},
  Map<String, Object?> heldFrom = const {},
}) {
  final plan = RecordPlan();
  // 필드 → 서버 값을 쓰는가. 둘 다 비면 넣지 않는다.
  final fromServer = <String, bool>{};
  final keepOut = deviceIsGuest && !guestIsSure && serverHasRecords(server);

  void useServer(RecordField f, Object? serverValue, Object? deviceValue) {
    final merged = f.isSetting && f.field != _hiddenFlights ||
            f.sensitive ||
            f.field == cityKeyMigrationField ||
            _wholeAnswers.contains(f.field)
        ? serverValue
        : addMissingRecords(f.field, serverValue, deviceValue);
    plan.local[f.field] = merged;
    if (!sameRecordValue(f.field, merged, serverValue)) plan.upload[f.field] = merged;
  }

  for (final f in recordFields) {
    final serverValue = server[f.field];
    final deviceValue = device[f.field];
    final serverEmpty = isEmptyRecordValue(f.field, serverValue);
    final deviceEmpty = isEmptyRecordValue(f.field, deviceValue);

    if (keepOut) {
      // 원본처럼 서버에 있는 종류는 서버 것을 쓰고, 없는 종류는 기기에만 그대로 둔다.
      final leader = f.follows == null ? null : fromServer[f.follows];
      fromServer[f.field] = !serverEmpty;
      if (!serverEmpty || leader == true) plan.local[f.field] = serverValue;
      continue;
    }
    if (deviceIsGuest) {
      // 사용자가 직접 저장하지 않은 신분 정보는 자동으로 올리지 않는다.
      if (f.sensitive && serverEmpty) continue;
      final leader = f.follows == null ? null : fromServer[f.follows];
      if (leader == true) {
        useServer(f, serverValue, deviceValue);
      } else if (leader == false) {
        if (!deviceEmpty) {
          plan.upload[f.field] = deviceValue;
        } else if (!serverEmpty) {
          plan.local[f.field] = serverValue;
        }
      } else if (!serverEmpty) {
        fromServer[f.field] = true;
        useServer(f, serverValue, deviceValue);
      } else if (!deviceEmpty) {
        fromServer[f.field] = false;
        plan.upload[f.field] = deviceValue;
      }
    } else if (baseline != null &&
        f.field != cityKeyMigrationField &&
        !held.containsKey(f.field) &&
        !sameRecordValue(f.field, baseline[f.field], deviceValue)) {
      final merged = mergeSinceBaseline(
        f.field,
        baseline[f.field],
        serverValue,
        deviceValue,
        preferDevice: deviceNewer.contains(f.field) || unsent.contains(f.field),
      );
      plan.local[f.field] = merged;
      if (!sameRecordValue(f.field, merged, serverValue)) plan.upload[f.field] = merged;
    } else if (deviceEmpty && !serverEmpty) {
      plan.local[f.field] = serverValue;
    }
  }

  // 서버에 표시가 없으면 도시 이름 이전이 끝난 기록인지 알 수 없다. 기기 표시를 남겨
  // 이미 새 이름인 기록을 한 번 더 바꾸지 않게 한다.
  if (server[cityKeyMigrationField] == null) plan.local.remove(cityKeyMigrationField);

  // 이름을 이전한 도시 기록과 이전했다는 표시는 함께 올라가야 한다.
  if (unsent.contains(cityKeyMigrationField) &&
      device[cityKeyMigrationField] == true &&
      server[cityKeyMigrationField] != true) {
    plan.upload[cityKeyMigrationField] = true;
  }

  held.forEach((field, value) {
    if (!recordFieldByName.containsKey(field) || value == null) return;
    final current = plan.upload[field] ?? plan.local[field] ?? server[field];
    var merged = heldFrom.containsKey(field)
        ? mergeSinceBaseline(field, heldFrom[field], current, value, preferDevice: true)
        : mergeHeldValue(field, current, value);
    if (baseline != null && !sameRecordValue(field, baseline[field], device[field])) {
      merged = mergeSinceBaseline(field, baseline[field], merged, device[field],
          preferDevice: deviceNewer.contains(field) || unsent.contains(field));
    }
    if (merged == null) return;
    plan.local[field] = merged;
    if (sameRecordValue(field, merged, server[field])) {
      plan.upload.remove(field);
    } else {
      plan.upload[field] = merged;
    }
  });
  return plan;
}

Object? _decoded(String field, Object? value) {
  if (value is! String) return value;
  final text = field == 'saved_airlines_data' ? slimAirlinesJson(value) : value;
  var json = _tryDecode(text);
  if (field == 'saved_airlines_data' && json is List) json = _joinAirlines(json);
  return json is Map || json is List ? json : value;
}

/// 번들 목록에는 이름과 코드가 같은 항공사가 두 번 들어 있기도 하다. 하나로 모아야 합칠 때
/// 비행이 겹치거나 빠지지 않는다.
List _joinAirlines(List airlines) {
  final out = [];
  final at = <String, int>{};
  for (final a in airlines) {
    final id = _identity(a);
    final index = id == null ? null : at[id];
    if (index != null) {
      out[index] = _mergeJson(out[index], a);
      continue;
    }
    if (id != null) at[id] = out.length;
    out.add(a);
  }
  return out;
}

/// 저장 형식 차이(빠진 기본값)를 빼고 같은 값인가.
bool sameRecordValue(String field, Object? a, Object? b) =>
    _same(_decoded(field, a), _decoded(field, b));

/// 로그아웃한 동안 바뀐 값을 서버 값과 합친다. 항목마다 한쪽만 바뀌었으면 바뀐 쪽을
/// (수정·삭제 포함), 둘 다 바뀌었으면 서버 값을 쓰되 기기에서 더한 것은 남긴다.
Object? mergeSinceBaseline(
  String field,
  Object? before,
  Object? server,
  Object? device, {
  bool preferDevice = false,
}) {
  if (sameRecordValue(field, server, before)) return device;
  final b = _decoded(field, before);
  final s = _decoded(field, server);
  final d = field == 'calendarMemos' ? _withPathsOf(b, _decoded(field, device)) : _decoded(field, device);
  final merged = _threeWay(b, s, d, preferDevice);
  if (merged is Iterable && (server is Iterable || device is Iterable)) return <String>[...merged.cast()];
  return merged is Map || merged is List ? jsonEncode(merged) : merged;
}

/// 달력 메모의 사진 경로는 기기와 앱 업데이트마다 폴더가 다르다. 같은 파일이면 [base]에 적힌
/// 경로로 맞춰, 손대지 않은 메모를 고친 것으로 보지 않게 한다.
Object? _withPathsOf(Object? base, Object? memos) {
  if (base is! List || memos is! List) return memos;
  String name(String path) => path.split(RegExp(r'[/\\]')).last;
  final known = <String, String>{};
  void each(Object? v) {
    if (v is Map) v.values.forEach(each);
    if (v is List) v.forEach(each);
    if (v is String && v.contains('memo_images')) known[name(v)] = v;
  }

  each(base);
  Object? fix(Object? v) => switch (v) {
        Map() => {for (final e in v.entries) '${e.key}': fix(e.value)},
        List() => [for (final e in v) fix(e)],
        final String s when s.contains('memo_images') => known[name(s)] ?? s,
        _ => v,
      };
  return known.isEmpty ? memos : fix(memos);
}

/// 이 기기가 저장할 때 서버에 쓸 값. [base]는 이 기기가 고치기 전에 보던 값이다. 이 기기가
/// 더하고 고치고 지운 항목만 [server]에 반영하므로, 다른 기기가 그 사이 바꾼 항목은 남는다.
/// 같은 항목을 양쪽이 고쳤으면 나중에 저장한 이 기기 값을 쓰고, 한쪽이 지우고 다른 쪽이
/// 고쳤으면 고친 것을 남긴다.
Object? mergeForSave(String field, Object? base, Object? server, Object? value) {
  final f = recordFieldByName[field];
  // 서버에 아예 없는 종류는 지금처럼 이 기기 것을 통째로 올린다.
  if (f == null || server == null || _wholeAnswers.contains(field)) return value;
  // 고르지 않은 설정까지 함께 저장하는 화면이 있다. [base]와 같으면 서버 값을 둔다.
  if (f.isSetting && !isPickedSetting(field) && field != _hiddenFlights) return value;
  return mergeSinceBaseline(field, base, server, value, preferDevice: true);
}

Object? _threeWay(Object? before, Object? server, Object? device, bool preferDevice) {
  if (_same(server, device) || _same(before, device)) return server;
  if (_same(before, server)) return device;
  if (server is Map && device is Map) {
    final base = before is Map ? before : const {};
    final out = <String, dynamic>{};
    for (final key in {...server.keys, ...device.keys}) {
      final value = _threeWay(base[key], server[key], device[key], preferDevice);
      // 지운 항목이 null로 남으면 읽을 때 깨진다.
      if (value != null || (server.containsKey(key) && server[key] == null)) out['$key'] = value;
    }
    _fixVisitCount(out);
    return out;
  }
  if (server is List && device is List) {
    return _threeWayList(before is List ? before : const [], server, device, preferDevice);
  }
  // 이름 목록이 통째로 없어진 것은 하나씩 다 지운 것이다. 다른 쪽이 더한 이름만 남긴다.
  if (_isTexts(before) && (_isTexts(server) && device == null || server == null && _isTexts(device))) {
    final left = [
      for (final e in (server ?? device) as List)
        if (!(before as List).contains(e)) e,
    ];
    return left.isEmpty ? null : left;
  }
  // 한쪽이 지우고 다른 쪽이 고쳤으면 고친 값을 남긴다.
  if (server == null || _isBlank(server)) return device;
  return preferDevice && device != null ? device : server;
}

bool _isTexts(Object? v) => v is List && v.isNotEmpty && v.every((e) => e is String);

List _threeWayList(List before, List server, List device, bool preferDevice) {
  int find(List list, Object? item) => list.indexWhere((e) => _same(e, item));
  final ids = {
    for (final list in [before, server, device])
      for (final e in list) _identity(e),
  };
  if (!ids.contains(null)) {
    Map<String?, Object?> byId(List list) => {for (final e in list) _identity(e): e};
    final b = byId(before), s = byId(server), d = byId(device);
    return [
      for (final id in {...s.keys, ...d.keys})
        if (_threeWay(b[id], s[id], d[id], preferDevice) case final Object value) value,
    ];
  }
  final out = [...server];
  final removed = [...before];
  final added = [];
  for (final e in device) {
    final at = find(removed, e);
    at == -1 ? added.add(e) : removed.removeAt(at);
  }
  int count(List list, Object? item) => list.where((e) => _same(e, item)).length;
  void add(Object? e) {
    if (count(out, e) < count(device, e)) out.add(e);
  }

  final texts = ![...before, ...server, ...device].any((e) => e is! String);
  if (!texts && removed.length == added.length) {
    // 뺀 만큼 더했으면 하나씩 고친 것으로 본다.
    for (var i = 0; i < removed.length; i++) {
      final at = find(out, removed[i]);
      final slot = before.indexWhere((e) => identical(e, removed[i]));
      if (at != -1) {
        out[at] = added[i];
      } else if (server.length == before.length && find(before, server[slot]) == -1) {
        out[slot] = _threeWay(removed[i], server[slot], added[i], preferDevice);
      } else {
        add(added[i]);
      }
    }
    return out;
  }
  for (final e in removed) {
    final at = find(out, e);
    if (at != -1) out.removeAt(at);
  }
  added.forEach(add);
  return out;
}

/// 게스트 기록에서 서버에 없는 항목만 더한다. 이미 방문이 적힌 항목은 서버 것을 그대로
/// 둔다 (첫 설정에서 다시 고른 나라가 방문을 두 번으로 만들지 않게).
Object? addMissingRecords(String field, Object? server, Object? guest) {
  if (isEmptyRecordValue(field, guest)) return server;
  if (isEmptyRecordValue(field, server)) return guest;
  if (server is List && guest is List) return mergeHeldValue(field, server, guest);
  final s = _decoded(field, server);
  final g = _decoded(field, guest);
  if (s is List && g is List) return jsonEncode(_mergeJson(s, g));
  if (s is! Map || g is! Map) return server;
  final out = <String, dynamic>{for (final e in s.entries) '${e.key}': e.value};
  g.forEach((key, value) {
    final mine = out['$key'];
    if (_isBlank(mine)) {
      out['$key'] = value;
    } else if (mine is Map && value is Map) {
      final ranges = mine['visitDateRanges'];
      if (ranges is! List || ranges.isEmpty) out['$key'] = _mergeJson(mine, value);
    } else if (mine is List && value is List && [...mine, ...value].every((e) => e is String)) {
      // 지역·세부 장소 이름 목록
      out['$key'] = {...mine, ...value}.toList();
    }
  });
  return jsonEncode(out);
}

/// 서버 값에 [held]를 더한다. 겹치면 서버 값을 지킨다.
Object? mergeHeldValue(String field, Object? server, Object? held) {
  if (isEmptyRecordValue(field, server)) return held ?? server;
  if (isEmptyRecordValue(field, held)) return server;
  if (server is List && held is List) return <String>{...server.cast(), ...held.cast()}.toList();
  if (server is String && held is String) {
    final a = _decoded(field, server);
    final b = _decoded(field, held);
    if ((a is Map && b is Map) || (a is List && b is List)) {
      return jsonEncode(_mergeJson(a, b));
    }
  }
  return server;
}

/// [before]에서 [after]로 바뀌는 동안 더해지거나 고쳐진 부분만. 없으면 null.
Object? recordAdditions(String field, Object? before, Object? after) {
  if (isEmptyRecordValue(field, after) || sameRecordValue(field, before, after)) return null;
  if (isEmptyRecordValue(field, before)) return after;
  if (before is List && after is List) {
    final added = after.where((e) => !before.contains(e)).toList();
    return added.isEmpty ? null : added;
  }
  if (before is String && after is String) {
    final a = _tryDecode(before);
    final b = _tryDecode(after);
    if (a is Map && b is Map) {
      final added = {
        for (final e in b.entries)
          if (!a.containsKey(e.key) || !_same(a[e.key], e.value)) e.key: e.value,
      };
      return added.isEmpty ? null : jsonEncode(added);
    }
    if (a is List && b is List) {
      final added = b.where((e) => !a.any((old) => _same(old, e))).toList();
      return added.isEmpty ? null : jsonEncode(added);
    }
  }
  return after;
}

const _deep = DeepCollectionEquality();

/// 빈 값은 저장 형식에 따라 빠지기도 하므로 빼고 비교한다.
bool _same(Object? a, Object? b) => _deep.equals(_withoutBlanks(a), _withoutBlanks(b));

Object? _withoutBlanks(Object? v) {
  if (v is Map) {
    final out = {
      for (final e in v.entries)
        if (_withoutBlanks(e.value) case final Object value) '${e.key}': value,
    };
    return out.isEmpty ? null : out;
  }
  if (v is List) return v.isEmpty ? null : [for (final e in v) _withoutBlanks(e)];
  return _isBlank(v) ? null : v;
}

bool _isBlank(Object? v) =>
    v == null ||
    v == false ||
    v == 0 ||
    v == '' ||
    (v is List && v.isEmpty) ||
    (v is Map && v.values.every(_isBlank));

void _fixVisitCount(Map<String, dynamic> entry) {
  final ranges = entry['visitDateRanges'];
  final count = entry['visitCount'];
  if (ranges is List && count is num && count < ranges.length) {
    entry['visitCount'] = ranges.length;
  }
}

Object? _mergeJson(Object? server, Object? held) {
  if (server is Map && held is Map) {
    final out = <String, dynamic>{};
    for (final key in {...server.keys, ...held.keys}) {
      out['$key'] = !server.containsKey(key)
          ? held[key]
          : !held.containsKey(key)
              ? server[key]
              : _mergeJson(server[key], held[key]);
    }
    _fixVisitCount(out);
    return out;
  }
  if (server is List && held is List) {
    final out = [...server];
    for (final item in held) {
      final id = _identity(item);
      final index = id == null ? -1 : out.indexWhere((e) => _identity(e) == id);
      if (index != -1) {
        out[index] = _mergeJson(out[index], item);
      } else if (!out.any((e) => _deep.equals(e, item)) && !(out.isNotEmpty && _isBlank(item))) {
        out.add(item);
      }
    }
    return out;
  }
  return _isBlank(server) ? held : server;
}

/// 목록 항목을 알아보는 값: id, 없으면 이름+코드(항공사).
String? _identity(Object? item) {
  if (item is! Map) return null;
  if (item['id'] != null) return 'id:${item['id']}';
  if (item['name'] != null && item['code'] != null) return '${item['name']}|${item['code']}';
  return null;
}

/// "전체 초기화"에서 남겨 둘 기기 저장 키: 여행 기록이 아니라 구독 상태, 광고 실험,
/// 설치 집계, 이미 본 안내, 언어. 다른 계정이 이 기기에 남긴 보관본도 지우지 않는다.
bool keepOnFullReset(String key) {
  // 이 기기에서 로그인 전에 쌓은 기록의 사본은 초기화하는 사람의 것이므로 함께 지운다.
  if (key.startsWith('records_stash_guest_')) return false;
  const exact = {
    'onboarding_tutorial_version',
    'onboarding_ab_v1',
    'app_language',
    'last_seen_build_number',
    'install_referrer_recorded_v1',
    'launch_paywall_last_day',
    'is_premium',
    'is_lifetime',
    'has_ever_been_premium',
    'ever_owned_lifetime',
    'active_product_id',
    'new_landmarks_2026_12_opened',
    'new_tags_seen_2026_12',
    'trip_logs_owners',
  };
  const prefixes = [
    'ad_experiment_',
    'ad_purchase_',
    'adservices_',
    'banner_ab_',
    'return_visit_',
    'insane_trial_used_',
    'notice_',
    'country_regions_notice_',
    'records_stash_',
    'records_move_',
    'game_scores_aside_',
    'trip_logs_synced_',
    'trip_logs_deleted_',
    'trip_unlock_count_',
  ];
  return exact.contains(key) || prefixes.any(key.startsWith);
}
