// lib/providers/calendar_provider.dart

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/calendar/calendar_look.dart';
import 'package:jidoapp/models/calendar_memo_model.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';
import 'package:jidoapp/services/photo_backup.dart';
import 'package:jidoapp/utils/visit_photos.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class CalendarProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const _keyCalendarMemos = 'calendarMemos';
  static const _keyLook = 'calendarLook';
  static const _keyMarks = 'calendarMarks';

  List<CalendarMemoModel> _memos = [];
  CalendarLook _look = const CalendarLook();
  Map<String, CalMark> _marks = {};

  List<CalendarMemoModel> get memos => _memos;
  CalendarLook get look => _look;

  /// Stickers, colours and pictures the user put on days, months and trips.
  Map<String, CalMark> get marks => _marks;

  late final Future<void> _firstLoad;

  CalendarProvider() {
    PhotoBackup.instance.addListener(notifyListeners);
    _firstLoad = _load();
  }

  @override
  void dispose() {
    PhotoBackup.instance.removeListener(notifyListeners);
    super.dispose();
  }

  @override
  String get recordsName => 'calendar';

  @override
  Map<String, Object?> encodeRecords() => {
        _keyCalendarMemos: json.encode([for (final memo in _memos) memo.toJson()]),
        _keyLook: json.encode(_look.toJson()),
        _keyMarks: json.encode({for (final e in _marks.entries) e.key: e.value.toJson()}),
      };

  @override
  void decodeRecords(Map<String, Object?> values) {
    _memos = [];
    _look = const CalendarLook();
    _marks = {};
    values.forEach(_readField);
  }

  @override
  void saveRecords(Set<String> changed) {
    for (final key in changed) {
      _save(key);
    }
  }

  Future<void> _load() async {
    beginLoading();
    await _loadRecords();
  }

  Future<void> _loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    await _findPhotoFolder(prefs.getString(_keyCalendarMemos));
    final user = _auth.currentUser;
    applyLoaded(prefs, () => _readRecords(prefs, null), done: user == null);
    notifyListeners();
    if (user == null) return;
    Map<String, dynamic>? server;
    try {
      server = (await UserDocLoader.instance.load(user.uid)).data();
    } catch (e) {
      debugPrint("Failed to load the calendar from the server: $e");
    }
    await _findPhotoFolder(server?[_keyCalendarMemos]);
    applyLoaded(prefs, () => _readRecords(prefs, server));
    notifyListeners();
  }

  /// await 없이 한 번에 끝나야 한다 (RecordLoading.applyLoaded).
  void _readRecords(SharedPreferences prefs, Map<String, dynamic>? server) {
    for (final key in const [_keyCalendarMemos, _keyLook, _keyMarks]) {
      _readField(key, prefs.getString(key));
      final value = server?[key];
      if (value is String && _readField(key, value)) prefs.setString(key, value);
    }
  }

  /// 읽지 못하면 보이던 것을 그대로 둔다.
  bool _readField(String key, Object? value) {
    if (value is! String) return false;
    try {
      final data = json.decode(value);
      switch (key) {
        case _keyCalendarMemos:
          _memos = _readMemos(data as List);
        case _keyLook:
          _look = CalendarLook.fromJson(data as Map<String, dynamic>);
        case _keyMarks:
          _marks = {
            for (final e in (data as Map<String, dynamic>).entries)
              e.key: CalMark.fromJson(e.value as Map<String, dynamic>),
          };
      }
      return true;
    } catch (e) {
      debugPrint('Failed to read $key: $e');
      return false;
    }
  }

  String? _photoFolder;

  Future<void> _findPhotoFolder(Object? memos) async {
    if (_photoFolder != null || memos is! String || !memos.contains('memo_images')) return;
    try {
      _photoFolder = p.join((await getApplicationDocumentsDirectory()).path, 'memo_images');
    } catch (_) {}
  }

  /// iOS는 앱을 업데이트하면 문서 폴더 경로가 바뀐다. 저장된 전체 경로 대신
  /// 지금 폴더에서 같은 파일 이름을 찾는다.
  List<CalendarMemoModel> _readMemos(List items) {
    final memos = [for (final item in items) CalendarMemoModel.fromJson(item as Map<String, dynamic>)];
    final folder = _photoFolder;
    if (folder == null) return memos;
    return [
      for (final memo in memos)
        memo.withPhotos([
          for (final path in memo.allPhotos)
            path.contains('memo_images') ? p.join(folder, p.basename(path)) : path,
        ]),
    ];
  }

  Future<void> _save(String key) async {
    if (holdSave()) return;
    final value = encodeRecords()[key] as String;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
    final user = _auth.currentUser;
    if (user != null) UserRecords.instance.write(user.uid, {key: value});
  }

  Future<void> _saveMemos() => _save(_keyCalendarMemos);

  Future<void> setLook(CalendarLook look) async {
    _look = look;
    notifyListeners();
    await _save(_keyLook);
  }

  /// Changes what lies on [key], a day, month or trip; null takes it off.
  Future<void> setMark(String key, CalMark? mark) async {
    final oldCover = _marks[key]?.cover;
    if (oldCover != null && oldCover != mark?.cover) {
      _deleteFiles([oldCover]);
    }
    _marks = {..._marks}..remove(key);
    if (mark != null && !mark.isEmpty) _marks[key] = mark;
    notifyListeners();
    await _save(_keyMarks);
  }

  String newId() => const Uuid().v4();

  /// Adds the note, or replaces the one with its id.
  Future<void> saveMemo(CalendarMemoModel memo) async {
    final i = _memos.indexWhere((m) => m.id == memo.id);
    if (i == -1) {
      _memos.add(memo);
    } else {
      _deleteFiles(_memos[i].allPhotos.where((path) => !memo.allPhotos.contains(path)));
      _memos[i] = memo;
    }
    notifyListeners();
    await _saveMemos();
  }

  Future<void> deleteMemo(String memoId) async {
    final i = _memos.indexWhere((memo) => memo.id == memoId);
    if (i == -1) return;
    _deleteFiles(_memos.removeAt(i).allPhotos);
    notifyListeners();
    await _saveMemos();
  }

  void _deleteFiles(Iterable<String> paths) {
    for (final path in paths.toList()) {
      deletePhoto(path).catchError((Object e) => debugPrint('Photo not deleted: $e'));
    }
  }

  // 로컬 데이터를 먼저 비운 후 Firestore에서 새로 로드
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    await _loadRecords();
  }
}
