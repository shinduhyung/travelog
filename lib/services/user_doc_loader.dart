import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/visit_photos.dart';

// Loads users/{uid} for the providers' initial load, always from the server.
//
// Why: right after sign-in, AuthProvider writes a few profile fields to this
// same doc. If Firestore briefly considers itself offline at that moment, a
// default get() resolves from the local cache, which then holds only that
// pending partial write — the doc "exists" with no visit data and no error.
// That is how a fresh install / tutorial login showed every stat as 0 until
// the app was reopened. Source.server either returns the real doc or throws,
// and the callers already fall back to local data on error.
//
// All providers rebuilt by the login remount read the same doc within a few
// seconds, so one in-flight request is shared instead of ~20 separate reads.
class UserDocLoader {
  UserDocLoader._();
  static final UserDocLoader instance = UserDocLoader._();

  static const Duration _shareWindow = Duration(seconds: 20);
  static const Duration _attemptTimeout = Duration(seconds: 6);
  static const int _maxAttempts = 3;

  String? _uid;
  DateTime? _startedAt;
  Future<DocumentSnapshot<Map<String, dynamic>>>? _inFlight;

  /// 다음 load()가 서버를 새로 읽게 한다.
  void invalidate() => _inFlight = null;

  Future<DocumentSnapshot<Map<String, dynamic>>> load(String uid) {
    // 기기 기록과 서버를 아직 맞추지 못한 계정: Provider가 서버 값으로 로그인 전 기록을
    // 덮어쓰지 않도록 기기 기록만 쓰게 한다. 맞춘 뒤 Provider가 새로 만들어진다.
    if (UserRecords.instance.hasUnsentSave(uid)) {
      // 방금 한 저장이 서버에 닿은 뒤에 읽어야 그 저장이 화면에서 사라지지 않는다.
      return UserRecords.instance.flush(uid).then((sent) =>
          sent ? load(uid) : throw StateError('records not saved yet'));
    }
    if (!UserRecords.instance.canUseServer(uid)) {
      return Future.error(StateError('records not reconciled yet'));
    }
    final shared = _inFlight;
    if (shared != null &&
        _uid == uid &&
        DateTime.now().difference(_startedAt!) < _shareWindow) {
      return shared;
    }
    _uid = uid;
    _startedAt = DateTime.now();
    final future = _loadAndHydrate(uid);
    _inFlight = future;
    // A failed load must not be handed to later callers.
    future.then((doc) => backUpPhotos(doc.data()), onError: (Object _) {
      if (identical(_inFlight, future)) _inFlight = null;
    });
    return future;
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _loadAndHydrate(String uid) async {
    final doc = await fetch(uid);
    await UserRecords.instance.hydrate(uid, doc.data() ?? const {});
    return doc;
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> fetch(String uid) async {
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    Object? lastError;
    for (var attempt = 1; attempt <= _maxAttempts; attempt++) {
      try {
        // A documentId query instead of ref.get(): a doc-level listen can resume
        // from a saved token and hand back a stale partial cached copy as
        // "from server"; a fresh query target always returns the full server doc
        // (and rewrites the cached copy, healing devices already stuck).
        DocumentSnapshot<Map<String, dynamic>>? doc;
        var via = 'query';
        try {
          final query = await FirebaseFirestore.instance
              .collection('users')
              .where(FieldPath.documentId, isEqualTo: uid)
              .limit(1)
              .get(const GetOptions(source: Source.server))
              .timeout(_attemptTimeout);
          if (query.docs.isNotEmpty) doc = query.docs.first;
        } on FirebaseException catch (e) {
          // If security rules reject the query form, the plain doc read still works.
          if (e.code != 'permission-denied') rethrow;
          debugPrint('⚠️ [UserDocLoader] query denied, falling back to doc read');
        }
        if (doc == null) {
          via = 'doc';
          doc = await ref.get(const GetOptions(source: Source.server)).timeout(_attemptTimeout);
        }
        debugPrint('📥 [UserDocLoader] users/$uid loaded from server via $via '
            '(attempt $attempt, exists=${doc.exists}, keys=${doc.data()?.length ?? 0})');
        return doc;
      } catch (e) {
        lastError = e;
        debugPrint('⚠️ [UserDocLoader] attempt $attempt failed: $e');
        if (attempt < _maxAttempts) {
          await Future.delayed(Duration(milliseconds: 600 * attempt));
        }
      }
    }
    throw lastError!;
  }
}
