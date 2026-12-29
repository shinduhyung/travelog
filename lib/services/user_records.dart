import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 기기에 저장된 여행 기록이 어느 계정 것인지 관리하고, users/{uid} 쓰기를 한곳에서 막거나
/// 내보낸다.
///
/// - 기기 기록의 주인(uid)을 적어 둔다. '' = 로그인 전(게스트)에 쌓인 기록.
/// - 로그인하면 서버 문서를 먼저 읽고 [planRecords]로 맞춘다. 서버를 읽지 못하면 아무것도
///   올리지 않고 [retry]로 나중에 다시 맞춘다.
/// - 서버에 무엇이 있는지 모르는 종류의 저장은 [_heldKey]에 모아 두었다가 서버를 읽은 뒤
///   더한다. 빈 기록이 서버의 진짜 기록을 덮어쓰지 못하게 하기 위함이다.
/// - 저장은 통째로 덮지 않고, 서버의 지금 값에 이 기기가 바꾼 항목만 반영한다([_flush]).
///   같은 계정을 쓰는 다른 기기가 그 사이 더한 기록을 지우지 않기 위함이다.
class UserRecords {
  UserRecords._();
  static final UserRecords instance = UserRecords._();

  static const _ownerKey = 'records_owner_uid';
  static const _hydratedKey = 'records_hydrated';
  static const _heldKey = 'records_held_v1';
  static const _stashPrefix = 'records_stash_';

  /// 로그아웃한 순간의 기록. 같은 계정으로 돌아왔을 때 그동안 더한 것을 알아낸다.
  static const _signedOutKey = 'records_signed_out_v1';

  /// 지역 기록만 따로 적어 두던 예전 주인 표시.
  static const _oldRegionOwnerKey = 'visited_subregions_owner_uid';

  /// 옛 버전에서 넘어온 기록인데 흔적이 여러 계정이라 주인을 모른다는 표시. 실제 uid와
  /// 겹치지 않으므로 누가 로그인해도 보관만 한다.
  static const _unknownOwner = '?';

  /// 게스트 기록이 이 기기에서 빈 상태부터 쌓여, 지금 쓰는 사람 것이 확실하다는 표시.
  static const _guestSureKey = 'records_guest_sure_v1';

  /// 로그인했지만 아직 서버와 못 맞춘 게스트 기록의, 로그인한 순간의 값.
  static const _guestBaseKey = 'records_guest_base_v1';

  /// 보관본이 서버와 못 맞춘 게스트 상태였다는 표시.
  static const _stashedGuestKey = 'records_stashed_guest';

  /// 기록을 옮기는 중이거나 되돌린 보관본의 표시: 'stash:uid'(치우는 중),
  /// 'restore:uid'(되돌리는 중), 'live:uid'(되돌렸고 서버 저장 확인 전이라 보관본도 둠).
  static const _moveKey = 'records_move_v1';

  /// 서버에 아직 닿지 않은 저장이 있는 필드마다, 고치기 전(서버에 반영된 마지막) 값.
  static const _basePrefix = 'records_base_';

  /// 서버에서 읽었지만 아직 화면이 받아 가지 않은 값. 다음에 앱을 켤 때 채운다.
  static const _leftKey = 'records_left_v1';

  /// 옛 버전에서 쓰던 기록을 아직 서버와 견줘 보지 않은 계정. 옛 버전은 로그인할 때 기기
  /// 기록을 서버에 올리지 않아, 기기에만 있는 기록이 있을 수 있다([_backfill]).
  static const _backfillKey = 'records_backfill_v1';

  /// 아직 고른 적이 없을 때 화면이 쓰는 설정값. 여러 설정을 한꺼번에 저장하는 화면이 있어,
  /// 이 값과 같으면 사용자가 고른 것이 아니라고 본다.
  static final Map<String, Object?> _defaults = {
    'includeTerritories': true,
    'useDefaultRankingBarColor': false,
    'route_thickness_by_freq': true,
    'route_show_hubs': true,
    'route_color_1': 0xFFF06292,
    'route_color_2': 0xFFCE93D8,
    'calendarLook': jsonEncode(const CalendarLook().toJson()),
  };

  /// 화면이 서버 값을 받아 갈 때 스스로 기기에 적는 필드(RecordLoading을 쓰는 Provider).
  /// 여기서 먼저 채우지 않으면, 기기에 값이 생긴 것이 곧 받아 갔다는 증거가 된다.
  static const _takenByScreen = {
    'country_visits_v2', 'homeCountryIsoA3', //
    'city_visit_details_v3', 'homeCityName', 'saved_custom_cities', 'city_changes_v2',
    'airport_visit_history', 'airport_ratings', 'airport_hubs', 'airport_favorites',
    'airport_memos', 'airport_photos',
    'saved_airlines_data', 'saved_flight_connections', 'saved_itineraries_data',
    'visited_landmarks', 'landmark_visit_history', 'visited_landmark_sublocations',
    'wishlisted_landmarks', 'landmark_ratings',
    'unesco_visited_sites', 'unesco_history', 'unesco_sub_locations',
    'unesco_wishlisted_sites', 'unesco_ratings',
    'visited_subregions', 'region_visit_records', 'user_visas', 'saved_itineraries',
    'calendarMemos', 'calendarLook', 'calendarMarks',
    'route_thickness_by_freq', 'route_show_hubs', 'route_color_1', 'route_color_2', 'hidden_log_ids',
    'dna_responses', 'dna_final_scores', 'dna_is_calculated', 'dna_updated_at',
    'selectedPassportIso',
  };

  /// "어느 쪽이 최신인가" 표시 → 그 표시가 가리키는 필드.
  static const _syncMarks = {
    'visited_subregions_synced_at': 'visited_subregions',
    'region_visit_records_synced_at': 'region_visit_records',
    'city_visit_details_synced_at': 'city_visit_details_v3',
    _oldRegionOwnerKey: 'visited_subregions',
  };

  /// users 문서에는 없지만 계정마다 달라야 하는 기기 기록. 서버에 저장되는 게임
  /// 점수는 GameScoresSyncService가 같은 방식으로 따로 관리한다.
  static bool _isSideKey(String key) =>
      _syncMarks.containsKey(key) ||
      const {
        'traveler_type',
        'second_city_scores',
        'reveal_country_scores',
        'reveal_city_scores',
        'flight_passport_name',
        'flight_passport_style',
        'flight_plus_extras',
        'trip_map_transport_styles_v1',
      }.contains(key) ||
      key.startsWith('respawn_history_') ||
      key.startsWith('trip_passport_') ||
      key.startsWith('game_questions_v1_');

  String? _uid;
  bool _owned = false; // 기기 기록이 _uid 것이다
  bool _hydrated = false; // _uid의 서버 기록이 기기에 모두 있다
  Set<String> _writable = {}; // 아직 !_hydrated일 때 서버에 써도 되는 필드
  Map<String, Object?> _held = {};
  Map<String, Object?> _heldFrom = {}; // 보류한 설정을 고르기 전 값
  Map<String, Object?>? _baseline; // 로그아웃 뒤 바뀐 것을 서버와 아직 못 맞췄다
  bool _signedOutChanges = false; // _baseline이 로그아웃 중 바뀐 것 때문이다
  bool _paused = false;

  // ── 저장 대기 ──
  SharedPreferences? _prefs;
  final Map<String, Object?> _seen = {}; // 필드 → 화면(Provider)이 지금 들고 있는 값
  final Map<String, Object?> _pending = {}; // 필드 → 아직 서버에 닿지 않은 값
  final Map<String, Object?> _bases = {}; // _pending 필드 → 고치기 전 값
  Map<String, Object?> _extras = {}; // 함께 보낼 부속 필드 (저장 시각 등)
  final Map<String, Object?> _fresh = {}; // 방금 읽은 서버 값. 화면이 받아 갔는지 지켜본다
  Map<String, Object?> _changed = {}; // _observe에서 한 번 본, 바뀐 기기 값
  final Map<String, Object?> _toFill = {}; // 화면이 끝내 안 받아 가면 다음 실행 때 기기에 채울 서버 값
  bool _leftKept = false;
  final Map<String, Object?> _filled = {}; // 여기서 채운 값. 기기에 있어도 화면이 봤다는 뜻이 아니다
  Set<String> _unsent = {}; // 앱을 다시 켜기 전에 못 보낸 필드
  Future<void>? _flight;
  Timer? _timer;
  final List<Timer> _watchers = [];
  int _epoch = 0;
  int _failures = 0;

  /// 이어지는 저장을 묶는 시간과 저장 사이 간격.
  static const _gather = Duration(milliseconds: 300);
  static const _gap = Duration(seconds: 2);

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  /// 테스트에서 서버 읽기·쓰기를 대신한다.
  @visibleForTesting
  Future<Map<String, dynamic>> Function(String uid)? readOverride;
  @visibleForTesting
  Future<void> Function(String uid, Map<String, Object?> fields)? writeOverride;

  /// [_backfill]이 끝나면 부른다. 친구에게 보이는 요약을 새로 만드는 데 쓴다.
  Future<void> Function(String uid)? onBackfilled;

  Future<Map<String, dynamic>> _read(String uid) async =>
      readOverride != null
          ? await readOverride!(uid)
          : (await UserDocLoader.instance.fetch(uid)).data() ?? const {};

  /// 서버의 지금 값을 읽고 [change]가 돌려준 필드를 쓴다. 그 사이 다른 기기가 끼어들지 못한다.
  Future<void> _transact(
    String uid,
    Map<String, Object?> Function(Map<String, dynamic> server) change,
  ) async {
    if (writeOverride != null) {
      final fields = change(await _read(uid));
      if (fields.isNotEmpty) await writeOverride!(uid, fields);
      return;
    }
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final server = (await tx.get(_doc(uid))).data() ?? const <String, dynamic>{};
      final fields = change(server);
      if (fields.isEmpty) return;
      tx.set(_doc(uid), {...fields, 'lastUpdated': FieldValue.serverTimestamp()},
          SetOptions(merge: true));
    }, timeout: const Duration(seconds: 15));
  }

  Future<void> _send(String uid, Map<String, Object?> fields) =>
      writeOverride?.call(uid, fields) ??
      _doc(uid).set({...fields, 'lastUpdated': FieldValue.serverTimestamp()},
          SetOptions(merge: true));

  /// 서버를 아직 못 읽어 기기 기록과 맞추지 못한 상태.
  bool get needsRetry => _uid != null && !_paused && !_settled;

  bool get _settled => _owned && _held.isEmpty && _baseline == null;

  /// Provider가 이 계정의 서버 문서를 그대로 써도 되는가.
  bool canUseServer(String uid) => _uid == uid && _settled && _pending.isEmpty;

  /// 서버 기록과는 맞췄지만 방금 한 저장이 아직 서버에 닿지 않았다.
  bool hasUnsentSave(String uid) => _uid == uid && _settled && _pending.isNotEmpty;

  /// 로그인 화면 처리 중에는 이전 화면의 Provider가 남긴 저장을 내보내지 않는다.
  void pause() => _paused = true;
  void resume() {
    _paused = false;
    _schedule(_gather);
  }

  void _forgetPending() {
    _epoch++;
    _timer?.cancel();
    for (final w in _watchers) {
      w.cancel();
    }
    _watchers.clear();
    _seen.clear();
    _pending.clear();
    _bases.clear();
    _extras = {};
    _fresh.clear();
    _changed = {};
    _toFill.clear();
    _leftKept = false;
    _filled.clear();
    _unsent = {};
    _failures = 0;
  }

  void close() {
    _forgetPending();
    _signedOutChanges = false;
    _uid = null;
    _owned = false;
    _hydrated = false;
    _writable = {};
    _held = {};
    _heldFrom = {};
    _baseline = null;
  }

  /// [uid]의 기록을 연다. 기기 기록과 서버를 맞춰야 하면 최대 [limit] 동안 시도한다.
  Future<void> open(String uid, {Duration limit = const Duration(seconds: 8)}) async {
    final prefs = await SharedPreferences.getInstance();
    _forgetPending();
    _prefs = prefs;
    await _finishMove(prefs);
    await _fillLeft(prefs);
    if (!prefs.containsKey(_ownerKey)) {
      // 이 기능이 처음 도는 기기. 이미 로그인돼 있으므로 지금 기록은 이 계정 것이다.
      final regionOwner = prefs.getString(_oldRegionOwnerKey) ?? '';
      if (regionOwner.isNotEmpty && regionOwner != uid) {
        // 지역 기록은 다른 계정 것이라고 적혀 있다 (그 계정 서버에 있다).
        await prefs.remove('visited_subregions');
        await prefs.remove('region_visit_records');
      }
      await _markCityKeysIfNew(prefs);
      // 이 기기에 다른 계정의 흔적이 있으면 누구 기록인지 확실하지 않아 스스로 올리지 않는다.
      if (_accountTraces(prefs).every((u) => u == uid)) await prefs.setString(_backfillKey, uid);
      await prefs.setString(_ownerKey, uid);
    }
    var owner = prefs.getString(_ownerKey) ?? '';
    // 서버와 못 맞춘 채 로그아웃한 계정이 있으면 그 기록은 게스트 것이 아니다.
    final waiting = owner.isEmpty ? _heldOwner(prefs) ?? _liveOwner(prefs) : null;
    if (waiting != null && waiting != uid) owner = waiting;
    if (owner.isNotEmpty && owner != uid) {
      await _stash(prefs, owner, guest: waiting != null);
      await _restore(prefs, uid);
    } else if (owner.isEmpty && waiting == null && prefs.containsKey('$_stashPrefix$uid')) {
      await _addGuestToStash(prefs, uid);
      await _restore(prefs, uid);
    }
    _uid = uid;
    _hydrated = prefs.getBool(_hydratedKey) ?? false;
    _held = _readHeld(prefs, uid, 'fields');
    _heldFrom = _readHeld(prefs, uid, 'from');
    _owned = prefs.getString(_ownerKey) == uid;
    _baseline = _owned ? await _signedOutBaseline(prefs, uid) : null;
    _signedOutChanges = _baseline != null;
    if (_owned) _addUnsent(prefs);
    if (!_owned && !prefs.containsKey(_guestBaseKey)) {
      await prefs.setString(_guestBaseKey, jsonEncode(_deviceValues(prefs)));
    }
    _writable = {
      for (final f in recordFields)
        if (!isEmptyRecordValue(f.field, prefs.get(f.key))) f.field,
    };
    if (!canUseServer(uid)) {
      // 못 보낸 저장만 있으면 기기 기록으로 바로 시작해도 되므로 오래 기다리지 않는다.
      final onlyUnsent = _owned && _held.isEmpty && !_signedOutChanges;
      const short = Duration(seconds: 4);
      try {
        await _adopt(prefs, uid, await _read(uid).timeout(onlyUnsent && limit > short ? short : limit));
      } catch (e) {
        debugPrint('[UserRecords] 서버 기록을 아직 읽지 못함: ${e.runtimeType}');
      }
    }
    // 화면은 이 뒤에 만들어져 기기 값을 읽는다.
    if (_uid == uid) _seen.addAll(_rawValues(prefs));
  }

  static Map<String, Object?> _rawValues(SharedPreferences prefs) => {
    for (final f in recordFields)
      f.field: prefs.get(f.key),
  };

  /// 지난번에 서버까지 못 보낸 저장을, 로그아웃 중 바뀐 것처럼 고치기 전 값과 견주게 한다.
  void _addUnsent(SharedPreferences prefs) {
    final bases = <String, Object?>{};
    for (final f in recordFields) {
      final raw = prefs.getString('$_basePrefix${f.field}');
      if (raw == null) continue;
      try {
        bases[f.field] = (jsonDecode(raw) as List).single;
      } catch (_) {
        bases[f.field] = null;
      }
    }
    if (bases.isEmpty) return;
    _unsent = bases.keys.toSet();
    _baseline = {...(_baseline ?? _deviceValues(prefs)), ...bases};
  }

  /// 로그인 없이 시작한 기기: 지금 기록이 누구 것인지 한 번 적어 둔다.
  Future<void> openGuest() async {
    close();
    final prefs = await SharedPreferences.getInstance();
    await _finishMove(prefs);
    await _fillLeft(prefs);
    if (!prefs.containsKey(_ownerKey)) {
      await _markCityKeysIfNew(prefs);
      final empty = !_hasRecords(_deviceValues(prefs));
      if (empty) await prefs.setBool(_guestSureKey, true);
      final earlier = empty ? '' : _earlierAccount(prefs);
      if (_accountTraces(prefs).length == 1 && earlier == _accountTraces(prefs).single) {
        await prefs.setString(_backfillKey, earlier);
      }
      await prefs.setString(_ownerKey, earlier);
    }
    final owner = prefs.getString(_ownerKey)!;
    if (owner.isEmpty || prefs.containsKey(_signedOutKey)) return;
    await prefs.setString(
      _signedOutKey,
      jsonEncode({'uid': owner, 'fields': _deviceValues(prefs)}),
    );
  }

  /// 옛 도시 기록이 없는 기기는 이름을 이전할 것이 없다. 서버에서 온 기록은 이미 새
  /// 이름일 수 있으므로 건드리지 않게 표시해 둔다.
  Future<void> _markCityKeysIfNew(SharedPreferences prefs) async {
    if (isEmptyRecordValue('', prefs.get('city_visit_details_v3'))) {
      await prefs.setBool(cityKeyMigrationField, true);
    }
  }

  /// 이 기능 전부터 있던 기록의 주인. 예전 로그인이 남긴 키로 알아내고, 흔적이 없으면
  /// 로그인한 적 없는 기기로 본다('').
  static String _earlierAccount(SharedPreferences prefs) {
    final regionOwner = prefs.getString(_oldRegionOwnerKey) ?? '';
    if (regionOwner.isNotEmpty) return regionOwner;
    final found = _accountTraces(prefs);
    if (found.isEmpty) return '';
    return found.length == 1 ? found.single : _unknownOwner;
  }

  /// 예전 버전이 이 기기에 남긴 계정들의 흔적.
  static Set<String> _accountTraces(SharedPreferences prefs) {
    const perAccount = [
      'country_regions_notice_v1_seen_',
      'trip_logs_synced_',
      'trip_logs_deleted_',
    ];
    return {
      for (final key in prefs.getKeys())
        for (final prefix in perAccount)
          if (key.startsWith(prefix)) key.substring(prefix.length),
      prefs.getString('discover_legacy_owner') ?? '',
      prefs.getString(_oldRegionOwnerKey) ?? '',
    }..remove('');
  }

  static bool _hasRecords(Map<String, Object?> device) => recordFields
      .any((f) => !f.isSetting && !isEmptyRecordValue(f.field, device[f.field]));

  static String? _liveOwner(SharedPreferences prefs) {
    final move = prefs.getString(_moveKey) ?? '';
    return move.startsWith('live:') ? move.substring(5) : null;
  }

  static String? _heldOwner(SharedPreferences prefs) {
    try {
      return (jsonDecode(prefs.getString(_heldKey) ?? '{}') as Map)['uid'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// [uid]가 로그아웃한 순간의 값. 그 뒤 바뀐 것이 없으면 null.
  Future<Map<String, Object?>?> _signedOutBaseline(
    SharedPreferences prefs,
    String uid,
  ) async {
    final raw = prefs.getString(_signedOutKey);
    if (raw == null) return null;
    try {
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      final before = saved['fields'] as Map<String, dynamic>;
      final now = _deviceValues(prefs);
      if (saved['uid'] == uid &&
          recordFields.any((f) => !sameRecordValue(f.field, before[f.field], now[f.field]))) {
        return before;
      }
    } catch (e) {
      debugPrint('[UserRecords] 로그아웃 중 기록을 확인하지 못함: $e');
    }
    await prefs.remove(_signedOutKey);
    return null;
  }

  /// 못 맞춘 기록을 다시 맞춘다. 성공하면 true — 화면의 Provider를 새로 만들어야 한다.
  /// 서버를 읽은 뒤 [ready]가 false면 화면을 바꿀 수 없는 때이므로 다음으로 미룬다.
  Future<bool> retry({bool Function()? ready}) async {
    final uid = _uid;
    if (uid == null || !needsRetry) return false;
    try {
      if (!await flush(uid)) return false;
      final server = await _read(uid);
      if (_uid != uid || !needsRetry || ready?.call() == false) return false;
      final prefs = await SharedPreferences.getInstance();
      final done = await _adopt(prefs, uid, server, ready: ready);
      // 곧 새 화면이 기기 값을 읽는다. 그 전에 옛 화면이 저장하면 옛 값과 견줘야 한다.
      if (done) _watch(_rawValues(prefs));
      return done;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _adopt(
    SharedPreferences prefs,
    String uid,
    Map<String, dynamic> server, {
    bool Function()? ready,
  }) async {
    final waiting = {..._held};
    final guest = prefs.getString(_ownerKey) != uid;
    final device = _deviceValues(prefs);
    final serverMs = switch (server['lastUpdated']) {
      final Timestamp at => at.millisecondsSinceEpoch,
      _ => null,
    };
    final plan = planRecords(
      server: server,
      device: device,
      deviceIsGuest: guest,
      guestIsSure: prefs.getBool(_guestSureKey) ?? false,
      baseline: _baseline,
      deviceNewer: {
        for (final mark in _syncMarks.entries)
          if (serverMs != null && prefs.get(mark.key) is int)
            if (prefs.getInt(mark.key)! > serverMs) mark.value,
      },
      unsent: _unsent,
      held: guest ? _sinceSignIn(prefs, waiting, device) : waiting,
      heldFrom: _heldFrom,
    );
    if (guest && _hasRecords(device) && serverHasRecords(server)) {
      // 화면에서 사라지는 게스트 기록이 있을 수 있어 통째로 남겨 둔다.
      await _copyGuest(prefs, device);
    }
    var sent = true;
    if (plan.upload.isNotEmpty) {
      try {
        await _send(uid, {
          for (final e in plan.upload.entries) e.key: e.value ?? FieldValue.delete(),
          if (plan.upload.containsKey('region_visit_records'))
            'region_visit_records_at': FieldValue.serverTimestamp(),
        }).timeout(const Duration(seconds: 10));
      } on TimeoutException {
        sent = false;
        // 오프라인이면 Firestore가 들고 있다가 연결되면 보낸다.
      }
      // 보내는 사이 다른 화면을 열었으면 기기 쪽은 다음 번에 바꾼다.
      if (ready?.call() == false) return false;
    }
    if (_uid != uid) return false;
    // 보내는 사이 고친 것이 있으면 덮지 않고 다음 번에 다시 맞춘다.
    if (_baseline != null &&
        recordFields.any((f) => !sameRecordValue(f.field, device[f.field], _deviceValues(prefs)[f.field]))) {
      return false;
    }
    await _apply(prefs, plan.local);
    for (final mark in _syncMarks.entries) {
      if (guest || plan.local.containsKey(mark.value)) await prefs.remove(mark.key);
    }
    await prefs.remove(_signedOutKey);
    await prefs.remove(_guestBaseKey);
    await prefs.remove(_guestSureKey);
    for (final field in _unsent) {
      await prefs.remove('$_basePrefix$field');
    }
    _unsent = {};
    _baseline = null;
    _signedOutChanges = false;
    await prefs.setString(_ownerKey, uid);
    await prefs.setBool(_hydratedKey, true);
    _hydrated = true;
    // 맞추는 동안 새로 보류된 저장은 다음 번에 더한다.
    _held.removeWhere((field, value) => waiting.containsKey(field) && waiting[field] == value);
    _heldFrom.removeWhere((field, value) => !_held.containsKey(field));
    await _saveHeld();
    _owned = true;
    if (sent) await _dropLiveStash(prefs, uid);
    UserDocLoader.instance.invalidate();
    return true;
  }

  static Future<void> _copyGuest(SharedPreferences prefs, Map<String, Object?> device) =>
      prefs.setString(
        '${_stashPrefix}guest_${DateTime.now().millisecondsSinceEpoch}',
        jsonEncode({for (final e in device.entries) recordFieldByName[e.key]!.key: e.value}),
      );

  /// 로그인한 뒤 서버를 기다리는 동안 저장한 종류에서 그 전 게스트 기록을 뺀다. 로그아웃한
  /// 뒤 다시 고쳤을 수 있으므로 저장할 때의 값이 아니라 지금 기기 값으로 센다.
  Map<String, Object?> _sinceSignIn(
    SharedPreferences prefs,
    Map<String, Object?> held,
    Map<String, Object?> device,
  ) {
    try {
      final before = jsonDecode(prefs.getString(_guestBaseKey) ?? '{}') as Map<String, dynamic>;
      return {
        for (final field in held.keys)
          field: _heldFrom.containsKey(field)
              ? held[field]
              : recordAdditions(field, before[field], device[field]),
      };
    } catch (_) {
      return held;
    }
  }

  /// Provider가 쓸 서버 문서를 읽은 직후: 기기에 없던 종류를 채워 두어, 다음에 오프라인으로
  /// 열어도 "없음"과 "못 읽음"을 구분할 수 있게 한다. 서버에 없는 종류를 올리는 것은 옛
  /// 버전에서 넘어온 첫 번째뿐이다([_backfill]). 그 뒤로는 다른 기기에서 초기화한 것일 수 있다.
  Future<void> hydrate(String uid, Map<String, dynamic> server) async {
    if (!canUseServer(uid)) return;
    final prefs = await SharedPreferences.getInstance();
    // 화면이 고치기 전의 기기 값을 지금 떠 두고, 앱 시작을 늦추지 않게 뒤에서 올린다.
    if (prefs.getString(_backfillKey) == uid) {
      unawaited(_backfill(prefs, uid, _deviceValues(prefs)));
    }
    await _dropLiveStash(prefs, uid);
    if (_hydrated) {
      _watch(server);
      return;
    }
    final plan = planRecords(
      server: server,
      device: _deviceValues(prefs),
      deviceIsGuest: false,
    );
    final later = {
      for (final e in plan.local.entries)
        if (_takenByScreen.contains(e.key)) e.key: e.value,
    };
    final now = {
      for (final e in plan.local.entries)
        if (!later.containsKey(e.key)) e.key: e.value,
    };
    await _apply(prefs, now);
    if (!canUseServer(uid)) return;
    // 여기서 채운 종류는 화면이 받아 갔는지 알 수 없으므로, 빈 값에서 고친 것으로 본다(지우지 않음).
    for (final field in now.keys) {
      _filled[field] = prefs.get(recordFieldByName[field]!.key);
    }
    _toFill.addAll(later);
    _watch(server);
    _hydrated = true;
    await prefs.setBool(_hydratedKey, true);
  }

  /// 다른 기기에서 전체 초기화한 계정인가. 옛 버전은 기록을 저장할 때마다 lastUpdated를 함께
  /// 적고, 초기화는 기록만 지우고 lastUpdated는 남긴다. 거주 국가는 앱을 켜면 다시 올라간다.
  static bool _wasReset(Map<String, dynamic> server) =>
      server['lastUpdated'] != null &&
      !recordFields.any((f) =>
          f.field != 'homeCountryIsoA3' &&
          f.field != cityKeyMigrationField &&
          f.field != 'subregionKeyMigrationVersion' &&
          server[f.field] != null);

  bool _backfilling = false;

  /// 옛 버전에서 로그인할 때 못 올라간 기록을 올린다. 서버에 아예 없는 종류만 채우고, 서버에
  /// 있는 값과 기기 기록은 바꾸지 않는다. 실패하면 다음에 앱을 켤 때 다시 한다.
  Future<void> _backfill(SharedPreferences prefs, String uid, Map<String, Object?> device) async {
    if (_backfilling) return;
    _backfilling = true;
    final epoch = _epoch;
    var waiting = false;

    Map<String, Object?> missing(Map<String, dynamic> server) {
      if (epoch != _epoch || _uid != uid || _paused) throw StateError('stopped');
      if (_wasReset(server)) return const {};
      final out = <String, Object?>{};
      for (final f in recordFields) {
        if (f.isSetting || f.sensitive || server[f.field] != null) continue;
        // 방금 고친 것은 [_flush]가 새 값으로 올린다.
        if (_pending.containsKey(f.field) || isEmptyRecordValue(f.field, device[f.field])) continue;
        final marks = recordFields.where((m) => m.isSetting && m.follows == f.field);
        // 서버에는 이름 이전 표시가 있는데 기기 기록은 이전 전이면, 이전이 끝난 뒤 올린다.
        if (marks.any((m) => device[m.field] == null && server[m.field] != null)) {
          waiting = true;
          continue;
        }
        out[f.field] = device[f.field];
        for (final m in marks) {
          if (device[m.field] != null) out[m.field] = device[m.field];
        }
      }
      return out;
    }

    try {
      try {
        await _transact(uid, missing);
      } on FirebaseException catch (e) {
        if (e.code != 'invalid-argument') rethrow;
        // 한 종류가 너무 커서 거절됐으면 나머지라도 올라가게 하나씩 보낸다.
        for (final f in recordFields.where((f) => !f.isSetting)) {
          try {
            await _transact(uid, (server) {
              final all = missing(server);
              return {
                for (final e in all.entries)
                  if (e.key == f.field || all.containsKey(f.field) && recordFieldByName[e.key]!.isSetting &&
                      recordFieldByName[e.key]!.follows == f.field)
                    e.key: e.value,
              };
            });
          } on FirebaseException catch (e) {
            if (e.code != 'invalid-argument') rethrow;
            waiting = true;
          }
        }
      }
      if (epoch != _epoch) return;
      UserDocLoader.instance.invalidate();
      await onBackfilled?.call(uid);
      if (!waiting && epoch == _epoch) await prefs.remove(_backfillKey);
    } catch (e) {
      debugPrint('[UserRecords] 빠진 기록 올리기를 미룸: ${e.runtimeType}');
    } finally {
      _backfilling = false;
    }
  }

  /// 화면이 [server] 값을 받아 가면 기기 값도 그렇게 바뀐다. 그때부터 그 값을 기준으로 삼는다.
  /// 아직 안 받아 간 화면의 저장을 새 값과 견주면, 못 본 기록을 지운 것으로 잘못 알게 된다.
  void _watch(Map<String, Object?> server) {
    for (final w in _watchers) {
      w.cancel();
    }
    _watchers.clear();
    _changed = {};
    _fresh
      ..clear()
      ..addAll({
        for (final f in recordFields)
          if (server.containsKey(f.field)) f.field: server[f.field],
      });
    // UserDocLoader가 같은 문서를 20초 동안 나눠 준다.
    for (final ms in const [0, 50, 200, 1000, 2000, 4000, 8000, 15000, 22000, 25000]) {
      _watchers.add(Timer(Duration(milliseconds: writeOverride == null ? ms : 0), _observe));
    }
    unawaited(_observeSoon());
    if (_toFill.isNotEmpty) {
      _watchers.add(Timer(Duration(milliseconds: writeOverride == null ? 26000 : 0), _keepLeft));
    }
  }

  /// 읽는 동안 고친 것이 있는 화면은 서버 값을 받아 가자마자 이어서 저장한다. 그 사이에도 본다.
  Future<void> _observeSoon() async {
    final epoch = _epoch;
    for (var i = 0; i < 60 && epoch == _epoch && _fresh.isNotEmpty; i++) {
      await null;
      _observe(sure: true);
    }
  }

  /// 아직 열지 않은 화면의 기록도 다음에 오프라인으로 켰을 때 보이게 적어 둔다. 지금 채우면
  /// 나중에 그 화면이 받아 갔는지 알 수 없으므로, 다음에 앱을 켤 때 채운다([_fillLeft]).
  void _keepLeft() {
    _toFill.removeWhere((field, value) => _prefs?.get(recordFieldByName[field]!.key) != null);
    _leftKept = true;
    _saveLeft();
  }

  void _saveLeft() {
    final prefs = _prefs;
    if (prefs == null) return;
    unawaited(_toFill.isEmpty ? prefs.remove(_leftKey) : prefs.setString(_leftKey, jsonEncode(_toFill)));
  }

  /// 화면이 [field]를 받아 갔거나 저장했다.
  void _notLeft(String field) {
    if (!_toFill.containsKey(field)) return;
    _toFill.remove(field);
    if (_leftKept) _saveLeft();
  }

  static Future<void> _fillLeft(SharedPreferences prefs) async {
    final raw = prefs.getString(_leftKey);
    if (raw == null) return;
    try {
      for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries) {
        final f = recordFieldByName[e.key];
        if (f != null && !prefs.containsKey(f.key)) await _put(prefs, f.key, e.value, f.kind);
      }
    } catch (e) {
      debugPrint('[UserRecords] 남겨 둔 기록을 채우지 못함: $e');
    }
    await prefs.remove(_leftKey);
  }

  /// [sure]면 서버 값과 똑같을 때만 받아 간 것으로 본다.
  void _observe({bool sure = false}) {
    final prefs = _prefs;
    if (prefs == null || _uid == null) return;
    for (final field in _fresh.keys.toList()) {
      if (_pending.containsKey(field)) continue;
      final now = prefs.get(recordFieldByName[field]!.key);
      if (_sameRaw(now, _seen[field])) continue;
      if (_filled.containsKey(field) && _sameRaw(now, _filled[field])) continue;
      // 이름을 고쳐 저장하는 화면도 있어, 서버 값과 달라도 두 번 이어 같으면 받아 간 것이다.
      if (_sameRaw(now, _fresh[field]) ||
          (!sure && _changed.containsKey(field) && _sameRaw(_changed[field], now))) {
        _seen[field] = now;
        _fresh.remove(field);
        _notLeft(field);
      } else if (!sure) {
        _changed[field] = now;
      }
    }
  }

  static bool _sameRaw(Object? a, Object? b) => a is List && b is List ? listEquals(a, b) : a == b;

  /// users/{uid}에 [fields]를 저장한다. 오프라인이면 서버 쓰기가 끝나지 않으므로 기다리지
  /// 않는다. 서버에 무엇이 있는지 아직 모르는 필드는 보류한다.
  void write(String uid, Map<String, Object?> fields) {
    if (_paused) return;
    if (_uid != uid) return;
    // 처음부터 모두 기본값인 저장은 고르지 않은 것이 아니라 초기화한 것이다.
    final reset = fields.entries.every((e) => _defaults.containsKey(e.key)
        ? sameRecordValue(e.key, e.value, _defaults[e.key])
        : isEmptyRecordValue(e.key, e.value));
    Object? unpicked(String field) => reset ? null : _defaults[field];
    if (_baseline case final baseline?) {
      // 기기에 저장된 값을 통째로 서버와 맞출 참이다.
      if (_signedOutChanges) return;
      fields.forEach((field, value) {
        if (recordFieldByName.containsKey(field) && _unsent.add(field)) {
          _keepBase(field, baseline[field] ??= unpicked(field));
        }
      });
      return;
    }
    final send = <String, Object?>{};
    var heldChanged = false;
    fields.forEach((field, value) {
      final leader = recordFieldByName[field]?.follows ?? field;
      if (_owned && !_held.containsKey(field) && (_hydrated || _writable.contains(leader))) {
        send[field] = value;
      } else if (value is FieldValue || isEmptyRecordValue(field, value)) {
        // 빈 값은 "지웠다"인지 "아직 못 불러왔다"인지 알 수 없으므로 보내지 않는다.
        if (_held.containsKey(field)) heldChanged = true;
        _held.remove(field);
        _heldFrom.remove(field);
      } else if (recordFieldByName.containsKey(field)) {
        if (isPickedSetting(field) && !_held.containsKey(field)) {
          _heldFrom[field] = _seen[field] ?? unpicked(field);
        }
        _held[field] = value;
        heldChanged = true;
      }
    });
    if (heldChanged) unawaited(_saveHeld());
    if (send.isEmpty) return;
    // 표에 없는 부속 필드(저장 시각 등)는 본 필드가 나갈 때만 함께 보낸다.
    final extras = {
      for (final e in fields.entries)
        if (!recordFieldByName.containsKey(e.key)) e.key: e.value,
    };
    send.forEach((field, value) {
      _notLeft(field);
      if (!_bases.containsKey(field)) {
        // 서버에서 읽은 설정을 화면이 쓰지 않았으면, 읽는 동안 초기화한 것이다.
        final ignored = _fresh[field] != null;
        _keepBase(field, _bases[field] = _seen[field] ?? (ignored ? null : unpicked(field)));
      }
      _pending[field] = value;
      _seen[field] = value is FieldValue ? null : value;
    });
    _extras.addAll(extras);
    // 방금 바뀐 문서를 다시 여는 화면이 저장 전 값을 받지 않게 한다.
    UserDocLoader.instance.invalidate();
    _failures = 0;
    if (_timer?.isActive != true || _waitingToRetry) _schedule(_gather);
  }

  bool _waitingToRetry = false;

  void _keepBase(String field, Object? base) {
    unawaited(_prefs?.setString('$_basePrefix$field', jsonEncode([base])));
  }

  void _schedule(Duration delay, {bool retry = false}) {
    if (_pending.isEmpty || _paused || _flight != null) return;
    _timer?.cancel();
    _waitingToRetry = retry;
    if (retry && writeOverride != null) return;
    _timer = Timer(writeOverride == null ? delay : Duration.zero, () => unawaited(_flush()));
  }

  /// 기다리던 저장을 서버에 보내 본다. 모두 닿았으면 true.
  Future<bool> flush(String uid) async {
    for (var i = 0; i < 3 && _uid == uid && _pending.isNotEmpty && !_paused; i++) {
      final failures = _failures;
      _timer?.cancel();
      await _flush();
      if (_failures > failures) break;
    }
    return _uid == uid && _pending.isEmpty;
  }

  Future<void> _flush() => _flight ??= _flushOnce().whenComplete(() {
    _flight = null;
    if (_failures == 0) {
      _schedule(_gap);
    } else if (_failures <= 4 || _offline) {
      // 연결이 돌아올 때까지 이어서 해 본다. 다른 까닭이면 몇 번만 하고 다음 저장이나 실행 때 한다.
      _schedule(Duration(seconds: _failures < 3 ? 5 * _failures : 30), retry: true);
    }
  });

  bool _offline = false;

  Future<void> _flushOnce([String? only]) async {
    final uid = _uid;
    final prefs = _prefs;
    if (uid == null || prefs == null || _pending.isEmpty || _paused) return;
    final epoch = _epoch;
    var sent = <String, Object?>{};
    var extras = <String, Object?>{};
    try {
      await _transact(uid, (server) {
        // 부딪치면 다시 불리므로 그때그때 가장 새 값을 쓴다.
        if (epoch != _epoch || _paused) throw StateError('stopped');
        sent = {
          for (final e in _pending.entries)
            if (only == null || e.key == only) e.key: e.value,
        };
        extras = {..._extras};
        final changed = <String, Object?>{};
        sent.forEach((field, value) {
          final merged = value is FieldValue
              ? value
              : mergeForSave(field, _bases[field], server[field], value);
          if (merged is FieldValue || !sameRecordValue(field, merged, server[field])) {
            changed[field] = merged;
          }
        });
        return changed.isEmpty ? changed : {...changed, ...extras};
      });
    } catch (e) {
      debugPrint('[UserRecords] 서버 저장을 미룸: ${e.runtimeType}');
      if (epoch != _epoch) return;
      final before = _failures;
      if (sent.length > 1 && e is FirebaseException && e.code == 'invalid-argument') {
        // 문서 크기 제한처럼 한 종류 때문에 거절됐으면, 나머지까지 막히지 않게 따로 보낸다.
        var failed = false;
        for (final field in sent.keys.toList()) {
          _failures = 0;
          await _flushOnce(field);
          if (epoch != _epoch) return;
          failed |= _failures > 0;
        }
        _failures = failed ? before + 1 : 0;
        return;
      }
      _failures++;
      _offline = e is! FirebaseException ||
          const {'unavailable', 'deadline-exceeded', 'aborted', 'unknown'}.contains(e.code);
      return;
    }
    if (epoch != _epoch) {
      // 보내는 사이 로그아웃했다. 이미 서버에 반영됐으니 다시 보내지 않게 한다.
      if (_uid != null || prefs.getString(_ownerKey) != uid) return;
      for (final e in sent.entries) {
        if (_sameRaw(prefs.get(recordFieldByName[e.key]!.key), e.value)) {
          await prefs.remove('$_basePrefix${e.key}');
        }
      }
      return;
    }
    _failures = 0;
    sent.forEach((field, value) {
      if (identical(_pending[field], value) || _pending[field] == value) {
        _pending.remove(field);
        _bases.remove(field);
        unawaited(prefs.remove('$_basePrefix$field'));
      } else {
        _keepBase(field, _bases[field] = value is FieldValue ? null : value);
      }
    });
    _extras.removeWhere((key, value) => identical(extras[key], value));
    UserDocLoader.instance.invalidate();
  }

  // ── 전체 초기화 ─────────────────────────────────────────────────────────

  /// 이 계정의 서버 기록을 지운다. 서버에 닿지 못하면 예외를 던지고 아무것도 지우지 않는다.
  Future<void> deleteServerRecords(String uid) async {
    // 보내던 저장이 지운 뒤에 도착해 되살리지 않게 끝나기를 기다린다.
    await _flight;
    await _doc(uid).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 12));
    await _doc(uid).set({
      for (final f in recordFields) f.field: FieldValue.delete(),
      'region_visit_records_at': FieldValue.delete(),
      'ai_analysis_updated_at': FieldValue.delete(),
    }, SetOptions(merge: true)).timeout(const Duration(seconds: 20));
  }

  /// 기기 기록을 지운 뒤 주인을 다시 적는다. [uid]가 null이면 게스트.
  Future<void> markCleared(String? uid) async {
    final prefs = await SharedPreferences.getInstance();
    // 방금 지운 기록의 보관본이 남아 있으면 되살아나지 않게 함께 지운다.
    await _finishMove(prefs);
    _forgetPending();
    _prefs = prefs;
    _signedOutChanges = false;
    for (final key in prefs.getKeys().where((k) => k.startsWith(_basePrefix)).toList()) {
      await prefs.remove(key);
    }
    final live = _liveOwner(prefs);
    if (live != null) await _dropLiveStash(prefs, live);
    if (uid != null) await prefs.remove('$_stashPrefix$uid');
    await prefs.setString(_ownerKey, uid ?? '');
    await prefs.setBool(_hydratedKey, uid != null);
    await prefs.remove(_heldKey);
    await prefs.remove(_leftKey);
    await prefs.remove(_signedOutKey);
    await prefs.remove(_guestBaseKey);
    await prefs.remove(_backfillKey);
    await prefs.setBool(_guestSureKey, true);
    _held = {};
    _baseline = null;
    _uid = uid;
    _hydrated = uid != null;
    _owned = uid != null;
    UserDocLoader.instance.invalidate();
  }

  // ── 기기 저장소 ─────────────────────────────────────────────────────────

  Map<String, Object?> _deviceValues(SharedPreferences prefs) => {
    for (final f in recordFields)
      if (prefs.containsKey(f.key))
        f.field: f.field == 'saved_airlines_data'
            ? slimAirlinesJson('${prefs.get(f.key)}')
            : prefs.get(f.key),
  };

  Future<void> _apply(SharedPreferences prefs, Map<String, Object?> values) async {
    for (final entry in values.entries) {
      final f = recordFieldByName[entry.key]!;
      await _put(prefs, f.key, entry.value, f.kind);
    }
  }

  static Future<void> _put(
    SharedPreferences prefs,
    String key,
    Object? value, [
    RecordKind? kind,
  ]) async {
    if (value is List) {
      await prefs.setStringList(key, [for (final v in value) '$v']);
    } else if (value is String && (kind == null || kind == RecordKind.string)) {
      await prefs.setString(key, value);
    } else if (value is bool && (kind == null || kind == RecordKind.boolean)) {
      await prefs.setBool(key, value);
    } else if (value is num && (kind == null || kind == RecordKind.integer)) {
      await prefs.setInt(key, value.toInt());
    } else {
      await prefs.remove(key);
    }
  }

  Map<String, Object?> _readHeld(SharedPreferences prefs, String uid, String part) {
    try {
      final saved = jsonDecode(prefs.getString(_heldKey) ?? '{}') as Map<String, dynamic>;
      if (saved['uid'] == uid) return {...?saved[part] as Map<String, dynamic>?};
    } catch (_) {}
    return {};
  }

  Future<void> _saveHeld() async {
    final prefs = await SharedPreferences.getInstance();
    await _writeHeld(prefs, _uid, _held, _heldFrom);
  }

  static Future<void> _writeHeld(
    SharedPreferences prefs,
    String? uid,
    Map<String, Object?> held, [
    Map<String, Object?> from = const {},
  ]) async {
    if (held.isEmpty || uid == null) {
      await prefs.remove(_heldKey);
    } else {
      await prefs.setString(_heldKey, jsonEncode({'uid': uid, 'fields': held, 'from': from}));
    }
  }

  static Set<String> _movedKeys(SharedPreferences prefs) => {
    for (final f in recordFields) f.key,
    _hydratedKey,
    _heldKey,
    _leftKey,
    _signedOutKey,
    _guestSureKey,
    _guestBaseKey,
    ...prefs.getKeys().where((k) => _isSideKey(k) || k.startsWith(_basePrefix)),
  }.where(prefs.containsKey).toSet();

  /// 다른 계정으로 바뀔 때 이전 계정의 기기 기록을 치워 둔다 (지우지 않는다).
  Future<void> _stash(SharedPreferences prefs, String owner, {bool guest = false}) async {
    await prefs.setString(
      '$_stashPrefix$owner',
      jsonEncode({
        for (final k in _movedKeys(prefs)) k: prefs.get(k),
        if (guest) _stashedGuestKey: true,
      }),
    );
    await prefs.setString(_moveKey, 'stash:$owner');
    await _finishMove(prefs);
  }

  /// 도중에 앱이 꺼진 옮기기를 이어서 끝낸다. 보관본은 이미 완전하므로 다시 만들지 않는다.
  Future<void> _finishMove(SharedPreferences prefs) async {
    final move = prefs.getString(_moveKey) ?? '';
    if (move.startsWith('restore:')) return _restore(prefs, move.substring(8));
    if (!move.startsWith('stash:')) return;
    for (final k in _movedKeys(prefs)) {
      await prefs.remove(k);
    }
    await prefs.setString(_ownerKey, '');
    await prefs.setBool(_guestSureKey, true);
    await _markCityKeysIfNew(prefs);
    await prefs.remove(_moveKey);
  }

  /// 서버 저장을 확인했으니 되돌린 보관본을 지운다.
  Future<void> _dropLiveStash(SharedPreferences prefs, String uid) async {
    if (prefs.getString(_moveKey) != 'live:$uid') return;
    await prefs.remove('$_stashPrefix$uid');
    await prefs.remove(_moveKey);
  }

  /// 로그인 전에 쌓은 기록을 [uid]의 보관본에 더한다. 겹치면 보관본을 지키고, 더한 것은
  /// 로그아웃한 동안 더한 것처럼 서버와 맞춘다.
  Future<void> _addGuestToStash(SharedPreferences prefs, String uid) async {
    final guest = _deviceValues(prefs);
    if (!_hasRecords(guest)) return;
    await _copyGuest(prefs, guest);
    if (!(prefs.getBool(_guestSureKey) ?? false)) return;
    try {
      final key = '$_stashPrefix$uid';
      final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      final before = {
        for (final f in recordFields)
          if (saved.containsKey(f.key)) f.field: saved[f.key],
      };
      final plan = planRecords(server: before, device: guest, deviceIsGuest: true);
      if (saved[_stashedGuestKey] != true) {
        saved[_signedOutKey] ??= jsonEncode({'uid': uid, 'fields': before});
      }
      for (final e in {...plan.local, ...plan.upload}.entries) {
        if (e.value != null) saved[recordFieldByName[e.key]!.key] = e.value;
      }
      await prefs.setString(key, jsonEncode(saved));
    } catch (e) {
      debugPrint('[UserRecords] 보관한 기록에 더하지 못함: $e');
    }
  }

  /// 보관본을 기기로 되돌린다. 보관본은 서버 저장을 확인한 뒤에 지운다.
  Future<void> _restore(SharedPreferences prefs, String uid) async {
    final raw = prefs.getString('$_stashPrefix$uid');
    if (raw == null) return;
    final Map<String, dynamic> saved;
    try {
      saved = jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[UserRecords] 보관한 기록을 되돌리지 못함: $e');
      await prefs.remove(_moveKey);
      return;
    }
    final guest = saved.remove(_stashedGuestKey) == true;
    await prefs.setString(_moveKey, 'restore:$uid');
    for (final k in _movedKeys(prefs)) {
      if (!saved.containsKey(k)) await prefs.remove(k);
    }
    for (final e in saved.entries) {
      await _put(prefs, e.key, e.value);
    }
    await prefs.setString(_ownerKey, guest ? '' : uid);
    await prefs.setString(_moveKey, 'live:$uid');
  }
}
