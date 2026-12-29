import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/social/social_hub.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:provider/provider.dart';

/// An invite to a friend's trip, waiting for an answer.
class TripInvite {
  const TripInvite({
    required this.id,
    required this.from,
    required this.fromName,
    required this.title,
    required this.trip,
  });

  final String id, from, fromName, title;

  /// The record as [TripLogEntry.toMap] wrote it, without photos.
  final Map<String, dynamic> trip;
}

class TripCompanions {
  TripCompanions._();

  static Future<Map<String, dynamic>> _call(Map<String, dynamic> data) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable('socialTripShare')
        .call<Object?>(data);
    return jsonDecode(jsonEncode(result.data)) as Map<String, dynamic>;
  }

  /// Signed in with an account friends can know.
  static bool get available {
    final user = FirebaseAuth.instance.currentUser;
    return user != null && !user.isAnonymous;
  }

  static Future<Map<String, String>> friendNames() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    final friends = await db.collection('users').doc(uid).collection('friends').get();
    final names = <String, String>{};
    await Future.wait([
      for (final f in friends.docs)
        db.collection('profiles').doc(f.id).get().then((p) {
          names[f.id] = p.data()?['displayName']?.toString() ?? 'Traveler';
        }),
    ]);
    return names;
  }

  /// Friend uid → waiting | accepted | declined.
  static Future<Map<String, String>> status(String tripId) async {
    final out = await _call({'action': 'status', 'tripId': tripId});
    return Map<String, String>.from(out['friends'] as Map? ?? const {});
  }

  static Future<void> invite(String friendUid, TripLogEntry entry) => _call({
    'action': 'send',
    'to': friendUid,
    'trip': sharedRecord(entry),
  });

  static Future<List<TripInvite>> invites() async {
    final out = await _call({'action': 'list'});
    return [
      for (final m in out['invites'] as List? ?? const [])
        TripInvite(
          id: m['id'] as String,
          from: m['from'] as String,
          fromName: m['fromName'] as String? ?? 'Traveler',
          title: m['title'] as String? ?? '',
          trip: Map<String, dynamic>.from(m['trip'] as Map),
        ),
    ];
  }

  static Future<void> respond(String id, bool accept) =>
      _call({'action': 'respond', 'id': id, 'accept': accept});
}

/// The record a companion receives: the same trip, except the photo files,
/// which exist only on the phone that took them.
Map<String, dynamic> sharedRecord(TripLogEntry entry) {
  Object? strip(Object? v) => switch (v) {
    Map() => {
      for (final e in v.entries)
        if (e.key != 'photos' && e.key != 'cover') e.key as String: strip(e.value),
    },
    List() => [for (final x in v) strip(x)],
    _ => v,
  };
  final map = entry.toMap();
  for (final key in ['summary', 'extra']) {
    if (map[key] case final String text) {
      map[key] = jsonEncode(strip(jsonDecode(text)));
    }
  }
  return map;
}

/// The same invite always becomes the same log, so accepting twice on two
/// phones does not make a copy.
TripLogEntry entryFromInvite(TripInvite invite) => TripLogEntry.fromMap({
  ...invite.trip,
  'id': 'shared_${invite.from}_${invite.trip['id']}',
});

// ─── Inviting ──────────────────────────────────────────────────────────────

Future<void> showTripCompanions(BuildContext context, TripLogEntry entry) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _CompanionSheet(entry: entry),
    );

class _CompanionSheet extends StatefulWidget {
  const _CompanionSheet({required this.entry});

  final TripLogEntry entry;

  @override
  State<_CompanionSheet> createState() => _CompanionSheetState();
}

class _CompanionSheetState extends State<_CompanionSheet> {
  Map<String, String>? _friends;
  Map<String, String> _status = const {};
  final _busy = <String>{};
  var _failed = false;

  @override
  void initState() {
    super.initState();
    if (TripCompanions.available) _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final friends = await TripCompanions.friendNames();
      var status = <String, String>{};
      try {
        status = await TripCompanions.status(widget.entry.id);
      } catch (e) {
        debugPrint('Trip invite status unavailable: $e');
      }
      if (!mounted) return;
      setState(() {
        _friends = friends;
        _status = status;
      });
    } catch (e) {
      debugPrint('Friends unavailable: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _invite(String uid) async {
    setState(() => _busy.add(uid));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await TripCompanions.invite(uid, widget.entry);
      if (mounted) setState(() => _status = {..._status, uid: 'waiting'});
    } catch (e) {
      debugPrint('Trip invite failed: $e');
      messenger.showSnackBar(
        SnackBar(content: Text(tr('Could not send the invite. Please try again.'))),
      );
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _busy.remove(uid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final friends = _friends;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Invite friends to this trip'), style: TripText.section),
            const SizedBox(height: 4),
            Text(
              tr('Once a friend accepts, the same trip appears in their Trip Logs. Photos stay on your phone.'),
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 12),
            if (!TripCompanions.available)
              Text(tr('Sign in to invite friends.'))
            else if (_failed)
              TextButton(onPressed: _load, child: Text(tr('Retry')))
            else if (friends == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (friends.isEmpty)
              Text(tr('No friends yet. Add a friend first.'))
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final f in friends.entries)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          child: Text(f.value.characters.first.toUpperCase()),
                        ),
                        title: Text(f.value, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: switch (_status[f.key]) {
                          'accepted' => Text(tr('Joined')),
                          'waiting' => Text(tr('Invited')),
                          _ => FilledButton(
                            onPressed: _busy.contains(f.key) ? null : () => _invite(f.key),
                            child: Text(tr('Invite')),
                          ),
                        },
                      ),
                  ],
                ),
              ),
            if (TripCompanions.available) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  SocialHub.openFriends(context);
                },
                icon: const Icon(Icons.person_add_alt_1),
                label: Text(tr('Add friend')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Answering ─────────────────────────────────────────────────────────────

/// The invites waiting for this traveller; nothing when there are none.
class TripInvitesCard extends StatefulWidget {
  const TripInvitesCard({super.key, this.ask = false});

  /// Also asks in a window, so that an invite cannot be scrolled past.
  final bool ask;

  @override
  State<TripInvitesCard> createState() => _TripInvitesCardState();
}

class _TripInvitesCardState extends State<TripInvitesCard> {
  List<TripInvite> _invites = const [];
  final _busy = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!TripCompanions.available) return;
    try {
      final invites = await TripCompanions.invites();
      if (!mounted) return;
      setState(() => _invites = invites);
      if (widget.ask) await _ask(invites);
    } catch (e) {
      debugPrint('Trip invites unavailable: $e');
    }
  }

  /// One window per invite. Closing it leaves the invite waiting on the card.
  Future<void> _ask(List<TripInvite> invites) async {
    for (final invite in invites) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final accept = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('🧳 ${tr('Trip invites')}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(invite.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              const SizedBox(height: 4),
              Text(tr('From ${invite.fromName}')),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('Decline')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('Accept')),
            ),
          ],
        ),
      );
      if (accept == null || !mounted) return;
      await _answer(invite, accept);
    }
  }

  Future<void> _answer(TripInvite invite, bool accept) async {
    setState(() => _busy.add(invite.id));
    final provider = context.read<TripLogProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (accept) {
        final entry = entryFromInvite(invite);
        if (provider.entryById(entry.id) == null) await provider.addEntries([entry]);
      }
      await TripCompanions.respond(invite.id, accept);
      if (mounted) {
        setState(() => _invites = [for (final i in _invites) if (i.id != invite.id) i]);
      }
      if (accept) {
        messenger.showSnackBar(
          SnackBar(content: Text(tr('Trip added to your Trip Logs.'))),
        );
      }
    } catch (e) {
      debugPrint('Trip invite answer failed: $e');
      messenger.showSnackBar(
        SnackBar(content: Text(tr('Could not update request. Please try again.'))),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(invite.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_invites.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F5F0),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '🧳 ${tr('Trip invites')} (${_invites.length})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Colors.black87),
          ),
          for (final invite in _invites) ...[
            const SizedBox(height: 12),
            Text(
              invite.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black87),
            ),
            Text(
              tr('From ${invite.fromName}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy.contains(invite.id) ? null : () => _answer(invite, false),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Decline'), maxLines: 1)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy.contains(invite.id) ? null : () => _answer(invite, true),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Accept'), maxLines: 1)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
