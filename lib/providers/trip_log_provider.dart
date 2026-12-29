import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/models/country_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:jidoapp/services/storage_service.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/services/aero_data_box_service.dart';
import 'package:jidoapp/trips/trip_facts.dart';
import 'package:jidoapp/trips/trip_reread.dart';
import 'package:jidoapp/trips/trip_settle.dart';
import 'package:jidoapp/trips/trip_sync.dart';
import 'package:jidoapp/services/photo_backup.dart';
import 'package:jidoapp/utils/city_list_v2.dart';
import 'package:jidoapp/utils/visit_photos.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'package:jidoapp/trips/trip_shift.dart';

class TripLogProvider with ChangeNotifier {
  final AiService _aiService;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Map<String, String> _countryNameToIsoMap = {};

  List<TripLogEntry> _entries = [];
  bool _isLoading = true;
  bool _disposed = false;
  DateTime? _lastSync;

  /// Analyses running in this session, by entry; the number tells a newer run
  /// from the one it replaced.
  final Map<String, int> _runs = {};

  List<TripLogEntry> get entries => _entries;
  bool get isLoading => _isLoading;

  TripLogEntry? entryById(String id) =>
      _entries.where((e) => e.id == id).firstOrNull;

  TripLogProvider(this._aiService) {
    PhotoBackup.instance.addListener(_changed);
    _loadEntries();
  }

  @override
  void dispose() {
    _disposed = true;
    PhotoBackup.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void updateCountryData(Map<String, String> newMap) {
    _countryNameToIsoMap = newMap;
  }

  (List<City>, List<Country>)? _places;
  bool _settling = false;

  /// Called whenever the cities or countries change.
  void updatePlaces(List<City> cities, List<Country> countries) {
    if (!cityListV2Active || cities.isEmpty || countries.isEmpty) return;
    _places = (cities, countries);
    if (_entries.any((e) => !e.settled)) scheduleMicrotask(_settle);
  }

  /// Brings the logs of older versions to the names of the city list.
  Future<void> _settle() async {
    final places = _places;
    if (places == null || _settling || _disposed) return;
    _settling = true;
    try {
      for (final old in [..._entries]) {
        if (old.settled || old.analysis == TripAnalysis.pending) continue;
        final now = settleTrip(old, PlaceIndex.of(places.$1, places.$2));
        final index = _entries.indexWhere((e) => identical(e, old));
        if (index == -1) continue;
        _entries[index] = now;
        // Not an edit: the time of the last one stays.
        await StorageService.instance.create(now);
        unawaited(_upload(now));
      }
    } catch (e) {
      debugPrint('Trip cities not settled: $e');
    } finally {
      _settling = false;
      _changed();
    }
  }

  CollectionReference<Map<String, dynamic>> _remote(String uid) =>
      _firestore.collection('users').doc(uid).collection('trip_logs');

  Future<void> _loadEntries() async {
    _isLoading = true;
    _changed();
    try {
      final foreign = await _foreign();
      _entries = [
        for (final e in await StorageService.instance.readAllLogs())
          if (!foreign.contains(e.id))
          // The app was closed while the AI was reading: offer to try again.
          e.analysis == TripAnalysis.pending
              ? e.copyWith(analysis: TripAnalysis.failed)
              : e,
      ];
    } catch (e) {
      debugPrint('Error loading trip logs: $e');
    } finally {
      // Local logs show at once; the server may take a while or be offline.
      _isLoading = false;
      _changed();
    }
    await _settle();
    await sync();
    _backUpAllPhotos();
  }

  void _backUpAllPhotos() {
    backUpPhotos([
      for (final e in _entries)
        [
          e.photos,
          for (final n in e.stops.values) [n.photos, n.cover],
          if (e.summary case final s?) ...[
            for (final l in s.landmarks) l.photos,
            for (final d in s.dayTrips) d.photos,
            for (final n in s.dayNotes) n.photos,
          ],
        ],
    ]);
  }

  // ─── Sync ───────────────────────────────────────────────────────────────

  static String _syncedKey(String uid) => 'trip_logs_synced_$uid';
  static String _deletedKey(String uid) => 'trip_logs_deleted_$uid';
  static const _ownersKey = 'trip_logs_owners';

  static Map<String, String> _owners(SharedPreferences prefs) {
    try {
      return Map<String, String>.from(
          jsonDecode(prefs.getString(_ownersKey) ?? '{}') as Map);
    } catch (_) {
      return {};
    }
  }

  /// Remembers whose logs these are. A guest account cannot be signed in to
  /// again, so its logs move on with the traveller and get no owner.
  Future<void> _own(Iterable<String> ids) async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) return;
    final prefs = await SharedPreferences.getInstance();
    final owners = _owners(prefs);
    final fresh = [for (final id in ids) if (owners[id] != user.uid) id];
    if (fresh.isEmpty) return;
    for (final id in fresh) {
      owners[id] = user.uid;
    }
    await prefs.setString(_ownersKey, jsonEncode(owners));
  }

  /// Logs on this phone that belong to another account. They stay on the phone
  /// for when that account is back, but are neither shown nor uploaded.
  static Future<Set<String>> foreignOwnedTripIds(
    SharedPreferences prefs,
    String? currentUid,
  ) async {
    return {
      for (final e in _owners(prefs).entries)
        if (e.value.isNotEmpty && e.value != currentUid) e.key,
    };
  }

  Future<Set<String>> _foreign() async {
    final prefs = await SharedPreferences.getInstance();
    return foreignOwnedTripIds(prefs, _auth.currentUser?.uid);
  }

  /// Exchanges logs with the server: the newer edit wins, and a log deleted on
  /// another phone goes away here too.
  Future<void> sync({bool force = true}) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final last = _lastSync;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 1)) {
      return;
    }
    _lastSync = DateTime.now();
    try {
      final remote = _remote(user.uid);
      final prefs = await SharedPreferences.getInstance();
      // Read before the snapshot: a log added while it loads must not look as
      // if it had been on the server and was deleted there.
      final synced =
          (prefs.getStringList(_syncedKey(user.uid)) ?? const []).toSet();
      // From the server only: the offline cache may be empty, which would look
      // as if every log had been deleted.
      final snapshot =
          await remote.get(const GetOptions(source: Source.server));
      final remoteLogs = <TripLogEntry>[];
      final unreadable = <String>{};
      for (final doc in snapshot.docs) {
        try {
          final log =
              TripLogEntry.fromMap(_firestoreToModelMap(doc.id, doc.data()));
          // The phone that was reading it may have been closed meanwhile.
          final stuck = log.analysis == TripAnalysis.pending &&
              !_runs.containsKey(log.id) &&
              DateTime.now().difference(log.updatedAt ?? log.date) >
                  const Duration(minutes: 3);
          remoteLogs.add(
              stuck ? log.copyWith(analysis: TripAnalysis.failed) : log);
        } catch (e) {
          unreadable.add(doc.id);
          debugPrint('Unreadable trip log ${doc.id}: $e');
        }
      }

      final foreign = await _foreign();
      final deleted =
          (prefs.getStringList(_deletedKey(user.uid)) ?? const []).toSet();
      if (_auth.currentUser?.uid != user.uid || _disposed) return;
      final plan = planTripSync(
        local: [for (final e in _entries) if (!foreign.contains(e.id)) e],
        remote: remoteLogs,
        unreadable: unreadable,
        synced: synced,
        deleted: deleted,
      );

      _entries = plan.entries;
      _changed();
      unawaited(_settle());
      for (final id in plan.deleteLocal) {
        await StorageService.instance.delete(id);
      }
      await _own([for (final e in plan.entries) e.id]);
      // Any of them may be edited or deleted while this runs: always send and
      // keep the current one.
      for (final entry in plan.save) {
        if (identical(entryById(entry.id), entry)) {
          await StorageService.instance.create(entry);
        }
      }

      for (final entry in plan.upload) {
        final now = entryById(entry.id);
        if (now == null) continue;
        await remote.doc(entry.id).set(now.toMap());
        if (entryById(entry.id) == null) await remote.doc(entry.id).delete();
      }
      for (final id in plan.deleteRemote) {
        await remote.doc(id).delete();
      }
      final added =
          (prefs.getStringList(_syncedKey(user.uid)) ?? const []).toSet();
      await prefs.setStringList(
          _syncedKey(user.uid),
          {
            for (final e in plan.entries) e.id,
            ...added.difference(synced),
          }.toList());
      // Only what this run knew of: more may have been deleted meanwhile.
      final waiting = prefs.getStringList(_deletedKey(user.uid)) ?? const [];
      await prefs.setStringList(_deletedKey(user.uid),
          [for (final id in waiting) if (!deleted.contains(id)) id]);
    } catch (e) {
      debugPrint('Trip log sync postponed: $e');
    }
  }

  /// Saves on this phone first, then sends it. A failed upload is caught up by
  /// the next [sync], so being offline never loses a log.
  Future<void> _store(TripLogEntry entry) async {
    final saved = entry.copyWith(updatedAt: DateTime.now());
    await StorageService.instance.create(saved);
    await _own([saved.id]);
    final index = _entries.indexWhere((e) => e.id == saved.id);
    if (index == -1) {
      _entries.insert(0, saved);
    } else {
      _entries[index] = saved;
    }
    _changed();
    unawaited(_upload(saved));
  }

  Future<void> _upload(TripLogEntry entry) async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await _remote(user.uid).doc(entry.id).set(entry.toMap());
      final prefs = await SharedPreferences.getInstance();
      final synced = prefs.getStringList(_syncedKey(user.uid)) ?? const [];
      if (!synced.contains(entry.id)) {
        await prefs.setStringList(_syncedKey(user.uid), [...synced, entry.id]);
      }
    } catch (e) {
      debugPrint('Trip log upload postponed: $e');
    }
  }

  // ─── Editing ────────────────────────────────────────────────────────────

  /// Saves the log right away. With [analyze] the AI reads it in the
  /// background; [TripLogEntry.analysis] tells how that went.
  Future<TripLogEntry> addEntry({
    required String title,
    required String content,
    DateTime? startDate,
    DateTime? endDate,
    List<String> photos = const [],
    bool analyze = true,
  }) async {
    final entry = TripLogEntry(
      id: const Uuid().v4(),
      title: title,
      content: content,
      date: DateTime.now(),
      startDate: startDate,
      endDate: endDate,
      photos: photos,
      analysis: analyze ? TripAnalysis.pending : TripAnalysis.none,
    );
    final first = _entries.isEmpty;
    await _store(entry);
    TripAds.instance.recorded(first: first);
    if (analyze) unawaited(analyzeEntry(entry.id));
    return entry;
  }

  /// Saves trips that are already complete: built from visits, or in the
  /// trip builder. One with a known id takes the place of the old one.
  Future<void> addEntries(Iterable<TripLogEntry> trips) async {
    final first = _entries.isEmpty;
    for (final trip in trips) {
      // Cities picked by hand win over an AI that is still reading.
      if (trip.analysis != TripAnalysis.pending) _runs.remove(trip.id);
      await _store(trip);
    }
    TripAds.instance.recorded(first: first);
  }

  PlaceIndex get _placeIndex => _places != null
      ? PlaceIndex.of(_places!.$1, _places!.$2)
      : PlaceIndex.last ?? PlaceIndex(const [], const []);

  static bool _sameCalendarDay(DateTime? a, DateTime? b) =>
      a == null || b == null
          ? a == b
          : a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> updateEntry({
    required String id,
    required String title,
    required String content,
    DateTime? startDate,
    DateTime? endDate,
    List<String>? photos,
    bool analyze = false,
  }) async {
    final old = entryById(id);
    if (old == null) return;
    // A trip moved as a whole takes its stops along. One that only got longer
    // or shorter leaves them where they are.
    final fallbackFacts = old.startDate == null && old.summary != null
        ? TripFacts.of(old, _placeIndex)
        : null;
    final from = old.startDate ?? fallbackFacts?.start;
    final to = old.endDate ?? old.startDate ?? fallbackFacts?.end ?? from;
    final moved = from == null || to == null || startDate == null
        ? 0
        : daysBetween(from, startDate);
    final whole = moved != 0 &&
        daysBetween(startDate!, endDate ?? startDate) == daysBetween(from!, to!);
    final datesChanged =
        !_sameCalendarDay(old.startDate, startDate) ||
        !_sameCalendarDay(old.endDate, endDate);
    final summary = old.summary;
    final String? Function()? nextItinerary;
    if (whole && old.itineraryEdited && old.generatedItinerary != null) {
      nextItinerary = () => shiftItinerary(old.generatedItinerary!, moved);
    } else if (!old.itineraryEdited && (whole || datesChanged)) {
      nextItinerary = () => null;
    } else {
      nextItinerary = null;
    }
    await _store(old.copyWith(
      summary: whole && summary != null ? shiftSummary(summary, moved) : null,
      found: whole && old.found != null ? shiftSummary(old.found!, moved) : null,
      generatedItinerary: nextItinerary,
      title: title,
      content: content,
      startDate: () => startDate,
      endDate: () => endDate,
      photos: photos,
    ));
    TripAds.instance.recorded();
    if (analyze) unawaited(analyzeEntry(id));
  }

  Future<void> setFlags(String id, List<String>? flags) async {
    final entry = entryById(id);
    if (entry == null) return;
    await _store(entry.copyWith(flags: () => flags));
    TripAds.instance.recorded();
  }

  /// Where the trip starts and ends without counting as visited; null for none.
  Future<void> setHome(String id, TripHome? home) async {
    final entry = entryById(id);
    if (entry == null) return;
    await _store(entry.copyWith(home: () => home));
    TripAds.instance.recorded();
  }

  Future<void> setStopNote(String id, String stop, TripStopNote note) async {
    final entry = entryById(id);
    if (entry == null) return;
    final stops = {...entry.stops, stop: note};
    if (note.isEmpty) stops.remove(stop);
    await _store(entry.copyWith(stops: stops));
    TripAds.instance.recorded();
  }

  Future<void> addPhotos(String id, List<String> photos) async {
    final entry = entryById(id);
    if (entry != null) {
      await _store(entry.copyWith(photos: [...entry.photos, ...photos]));
      TripAds.instance.recorded();
    }
  }

  Future<void> deleteEntry(String id) async {
    _runs.remove(id);
    await StorageService.instance.delete(id);
    _entries.removeWhere((e) => e.id == id);
    _changed();

    final user = _auth.currentUser;
    final prefs = await SharedPreferences.getInstance();
    // Signed out, the log may still belong to the account that was here.
    final uid = user?.uid ?? _owners(prefs)[id];
    if (uid == null) return;
    // Remember it first: offline, the next sync finishes the job instead of
    // bringing the log back.
    final key = _deletedKey(uid);
    await prefs
        .setStringList(key, [...?prefs.getStringList(key), id]);
    if (user == null) return;
    unawaited(_remote(user.uid)
        .doc(id)
        .delete()
        .catchError((e) => debugPrint('Trip log delete postponed: $e')));
  }

  // ─── AI ─────────────────────────────────────────────────────────────────

  /// Lets the AI read the notes (again). The old result stays if it fails.
  Future<void> analyzeEntry(String id) async {
    final entry = entryById(id);
    if (entry == null) return;
    if (entry.plainText.isEmpty) {
      await _store(entry.copyWith(analysis: TripAnalysis.none));
      return;
    }
    final run = (_runs[id] ?? 0) + 1;
    _runs[id] = run;
    if (entry.analysis != TripAnalysis.pending) {
      await _store(entry.copyWith(analysis: TripAnalysis.pending));
    }

    AiSummary? summary;
    try {
      summary = await _aiService.getSummaryFromText(
        entry.content,
        _countryNameToIsoMap,
        AeroDataBoxService(),
        start: entry.startDate,
        end: entry.endDate,
        writtenOn: entry.date,
      );
    } catch (e) {
      debugPrint('Trip analysis failed: $e');
    }

    // Deleted, or edited again while the AI was reading.
    final now = entryById(id);
    if (now == null || _runs[id] != run || _disposed) return;
    _runs.remove(id);
    if (summary == null) {
      await _store(now.copyWith(analysis: TripAnalysis.failed));
    } else if (summary.isEmpty) {
      await _store(now.copyWith(analysis: TripAnalysis.empty));
    } else {
      await _store(now.copyWith(
        summary: keepOwn(
          summary.keepingNotesOf(now.summary),
          now.summary,
          now.found,
          summaryEdited: now.summaryEdited,
        ),
        found: summary,
        // Still holds what was added or changed by hand.
        summaryEdited: now.summaryEdited,
        analysis: TripAnalysis.done,
        settled: true,
        generatedItinerary: now.itineraryEdited ? null : () => null,
      ));
    }
  }

  Future<String> getOrGenerateItinerary(String entryId) async {
    final entry = entryById(entryId);
    if (entry == null) return "Error: Log not found";
    // Older versions saved the AI's error text as the itinerary: try those again.
    final saved = entry.generatedItinerary;
    if (saved != null && saved.isNotEmpty && !AiService.isFailure(saved)) {
      return saved;
    }
    return regenerateItinerary(entryId);
  }

  Future<String> regenerateItinerary(String entryId) async {
    final entry = entryById(entryId);
    if (entry == null) return "";
    final summary = entry.summary;
    // Without a text there is nothing for the AI to read, and it does not know
    // what was corrected by hand.
    if (summary != null && (entry.fromVisits || entry.summaryEdited || entry.plainText.isEmpty)) {
      return itineraryFromSummary(summary);
    }
    final itinerary =
        await _aiService.getItineraryFromText(entry.content, entry.title);
    if (AiService.isFailure(itinerary)) return itinerary;
    final now = entryById(entryId);
    if (now != null && !_disposed) {
      await _store(now.copyWith(
          generatedItinerary: () => itinerary, itineraryEdited: false));
    }
    return itinerary;
  }

  Future<void> saveUserEditedItinerary(String entryId, String newItinerary) async {
    final entry = entryById(entryId);
    if (entry == null) return;
    await _store(entry.copyWith(
        generatedItinerary: () => newItinerary, itineraryEdited: true));
    TripAds.instance.recorded();
  }

  bool _hasStayNamed(AiSummary summary, String target) {
    final places = _placeIndex;
    for (final g in summary.cities) {
      for (final c in g.cities) {
        final name = places.stay(g.countryName, c.name).$1;
        if (name == target || c.name == target) return true;
      }
    }
    return false;
  }

  /// With [renamed] the notes and photos of a stop follow it to its new name.
  /// [flags] take the place of flags picked by hand.
  Future<void> updateEntrySummary(String entryId, AiSummary newSummary,
      {(String, String)? renamed, List<String>? flags}) async {
    final entry = entryById(entryId);
    if (entry == null) return;
    final notes = {...entry.stops};
    if (renamed case (final from, final to) when from != to) {
      final stillHasFrom = _hasStayNamed(newSummary, from);
      final fromNote = stillHasFrom ? notes[from] : notes.remove(from);
      if (fromNote != null) {
        final existingTo = notes[to];
        notes[to] = existingTo == null
            ? fromNote
            : mergeStopNotes(existingTo, fromNote);
      }
    }
    final stale = !entry.itineraryEdited &&
        changesItinerary(entry.summary ?? AiSummary(), newSummary);
    await _store(entry.copyWith(
      summary: newSummary,
      found: entry.found ?? (entry.fromVisits ? null : (entry.summary ?? AiSummary())),
      stops: notes,
      flags: flags == null ? null : () => flags,
      generatedItinerary: stale ? () => null : null,
      summaryEdited: true,
      analysis: TripAnalysis.done,
    ));
    TripAds.instance.recorded();
  }

  // Firestore 데이터 변환 헬퍼
  Map<String, dynamic> _firestoreToModelMap(String docId, Map<String, dynamic> data) {
    final Map<String, dynamic> map = Map.from(data);
    map['id'] = docId;

    if (map['date'] is Timestamp) {
      map['date'] = (map['date'] as Timestamp).toDate().toIso8601String();
    }

    return map;
  }

  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  // sync는 merge 방식이라 로컬 데이터가 남으므로
  // 다른 계정 소유 로그는 보존하고 현재 계정 데이터만 초기화한 뒤 Firestore에서 새로 로드
  Future<void> reloadFromServer() async {
    _runs.clear();
    final user = _auth.currentUser;
    _isLoading = user != null;
    _changed();
    var loadedFromRemote = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (user == null) {
        final foreign = await foreignOwnedTripIds(prefs, null);
        await StorageService.instance.clearTripLogsExcept(foreign);
        _entries = [];
        return;
      }
      // First the server's answer: without it the logs here must stay.
      final snapshot = await _remote(user.uid)
          .get(const GetOptions(source: Source.server));
      final foreign = await foreignOwnedTripIds(prefs, user.uid);
      await StorageService.instance.clearTripLogsExcept(foreign);
      _entries = [];
      for (final doc in snapshot.docs) {
        try {
          var entry =
              TripLogEntry.fromMap(_firestoreToModelMap(doc.id, doc.data()));
          if (entry.analysis == TripAnalysis.pending) {
            entry = entry.copyWith(analysis: TripAnalysis.failed);
          }
          await StorageService.instance.create(entry);
          _entries.add(entry);
        } catch (e) {
          debugPrint('Unreadable trip log ${doc.id}: $e');
        }
      }
      _entries.sort((a, b) => b.date.compareTo(a.date));
      await _own([for (final e in _entries) e.id]);
      await prefs.setStringList(
        _syncedKey(user.uid),
        [for (final e in _entries) e.id],
      );
      await prefs.remove(_deletedKey(user.uid));
      loadedFromRemote = true;
    } catch (e) {
      debugPrint("Error reloading trip logs from server: $e");
    } finally {
      _isLoading = false;
      _changed();
    }
    if (loadedFromRemote) {
      await _settle();
      _backUpAllPhotos();
    }
  }

  // ─── 케이스 1: 로컬 데이터를 Firestore로 업로드 ─────────────────────────
  Future<void> uploadLocalToFirestore() async {
    final foreign = await _foreign();
    for (final entry in [..._entries]) {
      if (!foreign.contains(entry.id)) await _upload(entry);
    }
    await _own([for (final e in _entries) if (!foreign.contains(e.id)) e.id]);
  }
}
