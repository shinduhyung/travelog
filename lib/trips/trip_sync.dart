import 'package:jidoapp/models/trip_log_entry.dart';

/// What one exchange with the server has to change on each side.
class TripSyncPlan {
  final List<TripLogEntry> entries, save, upload;
  final Set<String> deleteLocal, deleteRemote;

  const TripSyncPlan({
    required this.entries,
    required this.save,
    required this.upload,
    required this.deleteLocal,
    required this.deleteRemote,
  });
}

/// Merges the logs of this phone and the server.
///
/// [synced] are the logs this phone has already seen on the server: one of them
/// missing there now was deleted on another phone. [deleted] were deleted here
/// but possibly not on the server yet. [unreadable] exist on the server but
/// could not be read, so they are left alone.
TripSyncPlan planTripSync({
  required List<TripLogEntry> local,
  required List<TripLogEntry> remote,
  required Set<String> synced,
  required Set<String> deleted,
  Set<String> unreadable = const {},
}) {
  final remoteById = {for (final e in remote) e.id: e};
  final localIds = {for (final e in local) e.id};
  final entries = <TripLogEntry>[], save = <TripLogEntry>[], upload = <TripLogEntry>[];
  final deleteLocal = <String>{};
  final never = DateTime.utc(1970);

  for (final mine in local) {
    final theirs = remoteById[mine.id];
    if (theirs == null) {
      if (unreadable.contains(mine.id)) {
        entries.add(mine);
      } else if (synced.contains(mine.id)) {
        deleteLocal.add(mine.id);
      } else {
        entries.add(mine);
        upload.add(mine);
      }
      continue;
    }
    final order = (mine.updatedAt ?? never).compareTo(theirs.updatedAt ?? never);
    if (order < 0) {
      entries.add(theirs);
      save.add(theirs);
    } else {
      entries.add(mine);
      if (order > 0 || (order == 0 && mine.settled && !theirs.settled)) upload.add(mine);
    }
  }
  for (final theirs in remote) {
    if (localIds.contains(theirs.id) || deleted.contains(theirs.id)) continue;
    entries.add(theirs);
    save.add(theirs);
  }
  entries.sort((a, b) => b.date.compareTo(a.date));
  return TripSyncPlan(
    entries: entries,
    save: save,
    upload: upload,
    deleteLocal: deleteLocal,
    deleteRemote: deleted.intersection(remoteById.keys.toSet()),
  );
}
