// lib/services/game_scores_sync_service.dart
//
// Syncs every mini-game's local SharedPreferences data (leaderboards, the
// Respawn "My Country" setting, and each game's one-free-Insane-trial flag)
// to/from Firestore, keyed by the signed-in user's uid.
//
// This is intentionally NOT a per-game solution. Every game's score service
// already writes its own well-known SharedPreferences key(s):
//
//   which_is_farther_scores_<difficulty>
//   border_chain_scores_<difficulty>
//   flag_guess_scores_<difficulty>
//   timezone_impostor_scores_<difficulty>
//   higher_or_lower_scores_<metric>_<difficulty>
//   respawn_home_country_code
//   insane_trial_used_<gameKey>
//
// Rather than hardcoding every difficulty/metric combination (which breaks
// the moment a new difficulty or metric is added), this service scans
// SharedPreferences for anything matching a known PREFIX and syncs whatever
// it finds. New difficulties/metrics are picked up automatically.
//
// Wired into the same "upload on login" / "reload on login" pipeline the
// other providers use (see main.dart's _handlePendingLoginAction), and called
// again after every finished game so later scores are saved too -- this
// service isn't a ChangeNotifier/Provider, just a plain singleton, so it's
// called directly rather than via context.read<...>().

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GameScoresSyncService {
  GameScoresSyncService._();

  static final GameScoresSyncService instance = GameScoresSyncService._();

  static const String _collection = 'game_scores';

  /// Any SharedPreferences key starting with one of these belongs to a
  /// mini-game and should be synced.
  static const List<String> _keyPrefixes = [
    'which_is_farther_scores_',
    'border_chain_scores_',
    'flag_guess_scores_',
    'timezone_impostor_scores_',
    'higher_or_lower_scores_',
    'airport_code_scores_',
    'insane_trial_used_',
  ];

  /// Exact (non-prefixed) keys that also belong to a mini-game.
  static const List<String> _exactKeys = [
    'respawn_home_country_code',
  ];

  /// The account the game data on this device belongs to. Signing out leaves
  /// the data in place, so without this the next account would inherit it.
  static const String _ownerKey = 'game_scores_owner_uid';

  /// Another account's game data, put aside until it signs in here again.
  static const String _asidePrefix = 'game_scores_aside_';

  static const int _maxStoredRecords = 20;
  static const Duration _serverTimeout = Duration(seconds: 20);

  static bool _keyBelongsToGames(String key) {
    if (_exactKeys.contains(key)) return true;
    return _keyPrefixes.any((prefix) => key.startsWith(prefix));
  }

  /// Merges this device's game data with the signed-in user's document and
  /// writes the result to both. Called on sign-up and after every finished
  /// game. Safe to call even if nothing has been played yet.
  Future<void> uploadLocalToFirestore() => _sync(preferServer: false);

  /// The same merge after signing in to an existing account, so leaderboards,
  /// the Respawn home country, and Insane-trial-used flags all follow the
  /// account rather than staying stuck on one device. The account's own
  /// Respawn home country wins over this device's.
  Future<void> reloadFromServer() => _sync(preferServer: true);

  Future<void> _sync({required bool preferServer}) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      final prefs = await SharedPreferences.getInstance();
      await claimLocalData(prefs, uid);

      // Must be the server's own copy: writing on top of an unknown or stale
      // one could replace a longer leaderboard. If it can't be read, the data
      // stays on this device and goes up after the next game.
      final ref = FirebaseFirestore.instance.collection(_collection).doc(uid);
      final doc = await ref
          .get(const GetOptions(source: Source.server))
          .timeout(_serverTimeout);
      if (FirebaseAuth.instance.currentUser?.uid != uid) return;

      final server = doc.data() ?? const <String, dynamic>{};
      final local = _localData(prefs);
      final merged = merge(local, server, preferServer: preferServer);

      for (final entry in merged.entries) {
        if (entry.value != local[entry.key]) {
          await _setLocal(prefs, entry.key, entry.value);
        }
      }
      final changed = {
        for (final entry in merged.entries)
          if (entry.value != server[entry.key]) entry.key: entry.value,
      };
      if (changed.isEmpty) return;
      await ref.set(changed, SetOptions(merge: true));
      debugPrint('[GameScoresSyncService] uploaded ${changed.length} game key(s)');
    } catch (e) {
      debugPrint('[GameScoresSyncService] sync error: $e');
    }
  }

  // Score leaderboards are stored as JSON-encoded strings; the Insane-trial
  // flags are bools; the Respawn home country is a plain string. All three
  // round-trip cleanly through Firestore as-is.
  static Map<String, Object> _localData(SharedPreferences prefs) {
    final data = <String, Object>{};
    for (final key in prefs.getKeys()) {
      if (!_keyBelongsToGames(key)) continue;
      final value = prefs.get(key);
      if (value is String || value is bool) data[key] = value!;
    }
    return data;
  }

  static Future<void> _setLocal(
    SharedPreferences prefs,
    String key,
    Object? value,
  ) async {
    if (value is String) await prefs.setString(key, value);
    if (value is bool) await prefs.setBool(key, value);
  }

  /// Makes the game data on this device [uid]'s. Another account's data is put
  /// aside, never uploaded and never lost; data without an owner (played before
  /// signing in) joins [uid].
  @visibleForTesting
  static Future<void> claimLocalData(SharedPreferences prefs, String uid) async {
    final owner = prefs.getString(_ownerKey);
    if (owner == uid) return;
    if (owner != null) {
      final data = _localData(prefs);
      await prefs.setString('$_asidePrefix$owner', jsonEncode(data));
      for (final key in data.keys) {
        await prefs.remove(key);
      }
    }
    await prefs.setString(_ownerKey, uid);

    final aside = prefs.getString('$_asidePrefix$uid');
    if (aside == null) return;
    final restored = merge(
      _localData(prefs),
      jsonDecode(aside) as Map<String, dynamic>,
      preferServer: false,
    );
    for (final entry in restored.entries) {
      await _setLocal(prefs, entry.key, entry.value);
    }
    await prefs.remove('$_asidePrefix$uid');
  }

  /// Leaderboards keep the best runs of both sides, a used trial stays used,
  /// and for anything else [preferServer] decides.
  @visibleForTesting
  static Map<String, Object> merge(
    Map<String, dynamic> local,
    Map<String, dynamic> server, {
    required bool preferServer,
  }) {
    final merged = <String, Object>{};
    for (final key in {...local.keys, ...server.keys}) {
      if (!_keyBelongsToGames(key)) continue;
      final Object? a = local[key];
      final Object? b = server[key];
      final Object? value;
      if (a is bool && b is bool) {
        value = a || b;
      } else if (a is String && b is String && key.contains('_scores_')) {
        value = _mergeLeaderboards(a, b, preferServer: preferServer);
      } else {
        value = preferServer ? (b ?? a) : (a ?? b);
      }
      if (value is String || value is bool) merged[key] = value!;
    }
    return merged;
  }

  static String _mergeLeaderboards(
    String local,
    String server, {
    required bool preferServer,
  }) {
    if (local == server) return local;
    final a = _records(local);
    final b = _records(server);
    if (a == null && b == null) return preferServer ? server : local;
    if (a == null) return server;
    if (b == null) return local;
    // The same run has the same time stamp on both sides.
    final runs = <String, Map<String, dynamic>>{
      for (final run in [...b, ...a]) '${run['playedAt']}|${run['score']}': run,
    }.values.toList()
      ..sort((x, y) => (y['score'] as num).compareTo(x['score'] as num));
    return jsonEncode(runs.take(_maxStoredRecords).toList());
  }

  /// Null when [raw] is not a readable leaderboard.
  static List<Map<String, dynamic>>? _records(String raw) {
    try {
      final runs = (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      return runs.every((run) => run['score'] is num) ? runs : null;
    } catch (_) {
      return null;
    }
  }
}
