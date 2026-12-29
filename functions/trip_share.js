'use strict';
// Trip companions: a traveller invites friends to a trip, and a friend who
// accepts gets the same record. Only this function reads and writes
// trip_shares, so no client rule opens it.
const {onCall, HttpsError} = require('firebase-functions/v2/https');
const admin = require('firebase-admin');

const options = {maxInstances: 2, timeoutSeconds: 60};
const MAX_BYTES = 300 * 1000;
const MAX_WAITING = 50;

const badId = (v) => typeof v !== 'string' || !v || v.length > 128 || v.includes('/');

exports.socialTripShare = onCall(options, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Please sign in.');
  const me = request.auth.uid;
  const {action} = request.data || {};
  const db = admin.firestore();
  const inbox = (uid) => db.collection('trip_shares').doc(uid).collection('incoming');
  const sent = (uid) => db.collection('trip_shares').doc(uid).collection('sent');

  if (action === 'send') {
    const {to, trip} = request.data;
    if (badId(to) || to === me) throw new HttpsError('invalid-argument', 'Choose a friend.');
    if (!trip || typeof trip !== 'object' || badId(trip.id)) {
      throw new HttpsError('invalid-argument', 'Invalid trip.');
    }
    if (Buffer.byteLength(JSON.stringify(trip)) > MAX_BYTES) {
      throw new HttpsError('invalid-argument', 'This trip is too large to share.');
    }
    const friend = await db.doc(`users/${me}/friends/${to}`).get();
    if (!friend.exists) throw new HttpsError('permission-denied', 'You are not friends.');
    const id = `${me}_${trip.id}`;
    const ref = inbox(to).doc(id);
    const [existing, waiting, profile] = await Promise.all([
      ref.get(),
      inbox(to).where('state', '==', 'waiting').count().get(),
      db.doc(`profiles/${me}`).get(),
    ]);
    // Accepted once is enough; a declined invite can be sent again.
    if (existing.exists && existing.data().state === 'accepted') return {state: 'accepted'};
    if (!existing.exists && waiting.data().count >= MAX_WAITING) {
      throw new HttpsError('resource-exhausted', 'Your friend has too many waiting invites.');
    }
    const batch = db.batch();
    batch.set(ref, {
      from: me,
      fromName: profile.data()?.displayName || 'Traveler',
      tripId: trip.id,
      title: String(trip.title || '').slice(0, 200),
      trip: JSON.stringify(trip),
      state: 'waiting',
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    batch.set(sent(me).doc(`${to}_${trip.id}`), {to, tripId: trip.id, state: 'waiting'});
    await batch.commit();
    return {state: 'waiting'};
  }

  if (action === 'status') {
    const {tripId} = request.data;
    if (badId(tripId)) throw new HttpsError('invalid-argument', 'Invalid trip.');
    const docs = await sent(me).where('tripId', '==', tripId).get();
    return {friends: Object.fromEntries(docs.docs.map((d) => [d.data().to, d.data().state]))};
  }

  if (action === 'list') {
    const docs = await inbox(me).where('state', '==', 'waiting').limit(MAX_WAITING).get();
    // Someone unfriended since inviting is not heard from any more.
    const friends = await db.collection('users').doc(me).collection('friends').get();
    const known = new Set(friends.docs.map((d) => d.id));
    return {
      invites: docs.docs.filter((d) => known.has(d.data().from)).map((d) => ({
        id: d.id,
        from: d.data().from,
        fromName: d.data().fromName,
        title: d.data().title,
        trip: JSON.parse(d.data().trip),
      })),
    };
  }

  if (action === 'respond') {
    const {id, accept} = request.data;
    if (badId(id) || typeof accept !== 'boolean') {
      throw new HttpsError('invalid-argument', 'Invalid response.');
    }
    const ref = inbox(me).doc(id);
    return db.runTransaction(async (tx) => {
      const doc = await tx.get(ref);
      if (!doc.exists) throw new HttpsError('not-found', 'This invite is no longer available.');
      const {from, tripId} = doc.data();
      const state = accept ? 'accepted' : 'declined';
      tx.update(ref, {state});
      tx.set(sent(from).doc(`${me}_${tripId}`), {to: me, tripId, state});
      return {state};
    });
  }

  throw new HttpsError('invalid-argument', 'Unknown action.');
});
