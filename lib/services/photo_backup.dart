import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps a copy of the traveller's photos in their account, so that they are
/// there on the next phone. Records hold only a file name; the copy is
/// user_photos/{uid}/{file name}, readable by its owner alone (storage.rules).
///
/// Everything here runs behind the screen and gives up quietly: without a
/// network, an account or the rules, photos stay on the phone as before.
class PhotoBackup extends ChangeNotifier {
  PhotoBackup._();
  static final instance = PhotoBackup._();

  /// The rules refuse anything larger.
  static const maxBytes = 20 * 1024 * 1024;

  static final _inRecords = RegExp(r'visit_photos[\\/]+([\w-]+\.\w+)');
  static final _name = RegExp(r'^[\w-]+\.\w+$');

  /// Names of the photos that [records], in any form, speak of.
  static Set<String> namesIn(Object? records) => {
    for (final m in _inRecords.allMatches('$records')) m[1]!,
  };

  final _queue = <String, Future<void> Function(String uid)>{};
  final _tried = <String>{};
  bool _running = false;

  /// Guests cannot sign in on another phone, so their photos stay here.
  static String? get _uid {
    if (Firebase.apps.isEmpty) return null;
    final user = FirebaseAuth.instance.currentUser;
    return user == null || user.isAnonymous ? null : user.uid;
  }

  static Reference _remote(String uid, String name) =>
      FirebaseStorage.instance.ref('user_photos/$uid/$name');

  static String _doneKey(String uid) => 'photos_backed_up_$uid';

  /// Copies [file] to the account unless that was done before.
  void keep(File file) {
    final name = p.basename(file.path);
    _add('up', name, (uid) async {
      final prefs = await SharedPreferences.getInstance();
      final done = prefs.getStringList(_doneKey(uid)) ?? const [];
      if (done.contains(name) || !await file.exists() || await file.length() > maxBytes) return;
      await _remote(uid, name).putFile(file, SettableMetadata(contentType: _type(name)));
      await _markDone(uid, name);
    });
  }

  /// Brings the photo [target] back from the account; listeners hear of it.
  void bring(File target) {
    final name = p.basename(target.path);
    _add('down', name, (uid) async {
      if (await target.exists()) return;
      await target.parent.create(recursive: true);
      // A download cut short must not pass for the photo.
      final part = File('${target.path}.part');
      await _remote(uid, name).writeToFile(part);
      await part.rename(target.path);
      await _markDone(uid, name);
      notifyListeners();
    });
  }

  Future<void> remove(String name) async {
    final uid = _uid;
    if (uid == null || !_name.hasMatch(name)) return;
    _queue.remove('up $name');
    try {
      await _remote(uid, name).delete();
    } catch (e) {
      debugPrint('Photo copy not deleted: $e');
    }
  }

  Future<void> _markDone(String uid, String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_doneKey(uid), {...?prefs.getStringList(_doneKey(uid)), name}.toList());
  }

  /// Each photo is tried once a session and account.
  void _add(String way, String name, Future<void> Function(String uid) job) {
    final uid = _uid;
    if (uid == null || !_name.hasMatch(name) || !_tried.add('$uid $way $name')) return;
    _queue['$way $name'] = (now) async {
      // Another account signed in meanwhile: the photo is not theirs.
      if (now == uid) await job(uid);
    };
    if (!_running) unawaited(_run());
  }

  /// One at a time, photos that are missing on the screen first.
  Future<void> _run() async {
    _running = true;
    while (_queue.isNotEmpty) {
      final key = _queue.keys.firstWhere((k) => k.startsWith('down'), orElse: () => _queue.keys.first);
      final job = _queue.remove(key)!;
      final uid = _uid;
      if (uid == null) continue;
      try {
        await job(uid);
      } catch (e) {
        debugPrint('Photo $key: $e');
      }
    }
    _running = false;
  }

  static String _type(String name) => switch (p.extension(name).toLowerCase()) {
    '.png' => 'image/png',
    '.webp' => 'image/webp',
    '.gif' => 'image/gif',
    '.heic' || '.heif' => 'image/heic',
    _ => 'image/jpeg',
  };
}
