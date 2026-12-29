// Seasonal Lifetime sales (Christmas 2026, New Year 2027): who may see them,
// and the one-time push of each.
// Lifetime owners are excluded by account, by device and by what their own app
// reports, and everything is checked again right before sending.
const { onCall } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const admin = require("firebase-admin");
const { createHash } = require("node:crypto");

const LIFETIME_IDS = ["travelog_lifetime", "travelog_lifetime_christmas", "travelog_lifetime_newyear"];
// Each sale has a master switch, off until both stores are ready:
//   app_config/<...>_sale {enabled: true, enabledAtMs: <when it was turned on>}
const CHRISTMAS = {
  name: "christmas",
  start: Date.UTC(2026, 11, 15),
  end: Date.UTC(2027, 0, 1),
  switch: "app_config/christmas_sale",
  signups: "christmas_sale_2026",
  text: require("./christmas_sale_text.json"),
  pushType: "new_landmarks",
  color: "#D62F3C",
};
const NEW_YEAR = {
  name: "newyear",
  start: Date.UTC(2027, 0, 1),
  end: Date.UTC(2027, 1, 1),
  switch: "app_config/newyear_sale",
  signups: "newyear_sale_2027",
  text: require("./newyear_sale_text.json"),
  // Opens the paywall with the offer.
  pushType: "christmas_sale",
  color: "#0F7C8C",
};
// The sale that is on, or the next one; null once all are over.
const saleAt = (now) => [CHRISTMAS, NEW_YEAR].find((s) => now < s.end) ?? null;
const HOUR = 3600e3;

const str = (v, max) => (typeof v === "string" && v.length > 0 && v.length <= max ? v : null);

// Any Lifetime order counts, refunded ones too.
function ownersFrom(orders) {
  const uids = new Set(), devices = new Set();
  for (const o of orders) {
    if (!LIFETIME_IDS.includes(o.productId) && o.isLifetime !== true) continue;
    if (o.uid) uids.add(o.uid);
    if (o.deviceId) devices.add(o.deviceId);
  }
  return { uids, devices };
}

// When the sale was switched on, or null while it is off.
async function enabledAt(db, sale) {
  const s = (await db.doc(sale.switch).get()).data();
  return s?.enabled === true && Number.isFinite(s.enabledAtMs) ? s.enabledAtMs : null;
}

// The status call is open to guests, so repeat calls reuse the list for a few
// minutes. The push itself always loads it fresh.
let ownersCache = null;
let ownersCachedAt = 0;
async function cachedOwners(db) {
  if (!ownersCache || Date.now() - ownersCachedAt > 5 * 60e3) {
    ownersCache = await loadOwners(db);
    ownersCachedAt = Date.now();
  }
  return ownersCache;
}

async function loadOwners(db) {
  // Two queries: older records could lack one of the fields.
  const [byId, byFlag] = await Promise.all([
    db.collection("orders").where("productId", "in", LIFETIME_IDS).get(),
    db.collection("orders").where("isLifetime", "==", true).get(),
  ]);
  return ownersFrom([...byId.docs, ...byFlag.docs].map((d) => d.data()));
}

// Pure so it can be tested: should this signup get the push now?
function shouldSend(s, owners, now, saleOnAt, sale = CHRISTMAS) {
  if (now < sale.start || now >= sale.end) return false;
  if (s.eligible !== true || s.sentAt || !s.token) return false;
  // Existing users only: people who installed after the sale opened see it in the app.
  if (!saleOnAt || now < saleOnAt || !s.installedAtMs || s.installedAtMs >= saleOnAt) return false;
  if ((s.uid && owners.uids.has(s.uid)) || (s.deviceId && owners.devices.has(s.deviceId))) return false;
  // They saw the offer in the app when signing up; wait before the reminder.
  if (now - s.createdAtMs < 12 * HOUR) return false;
  const localHour = new Date(now + (s.utcOffsetMinutes ?? 0) * 60e3).getUTCHours();
  return localHour >= 10 && localHour < 20;
}

// One push per person: a signup is keyed by token, so a new token, a second
// device or a reinstall must not bring a second one. Anyone already sent to,
// by uid or device, is skipped, and the rest are deduped among themselves.
function onePerPerson(docs, isDue) {
  const seen = new Set();
  const mark = (v) => { if (v.uid) seen.add("u:" + v.uid); if (v.deviceId) seen.add("d:" + v.deviceId); };
  const known = (v) => (v.uid && seen.has("u:" + v.uid)) || (v.deviceId && seen.has("d:" + v.deviceId));
  docs.forEach((d) => { if (d.data().sentAt) mark(d.data()); });
  const out = [];
  for (const d of docs) {
    const v = d.data();
    if (!isDue(d) || known(v)) continue;
    mark(v);
    out.push(d);
  }
  return out;
}

exports.christmasSaleStatus = onCall({ maxInstances: 5, timeoutSeconds: 30 }, async (request) => {
  const now = Date.now();
  const sale = saleAt(now);
  if (!sale) return { eligible: false };
  const db = admin.firestore();
  const uid = request.auth?.uid ?? null;
  const deviceId = str(request.data?.deviceId, 200);
  const token = str(request.data?.token, 4096);
  const offset = Number(request.data?.utcOffsetMinutes);
  const installedAtMs = Number(request.data?.installedAtMs) || null;
  const lang = str(request.data?.lang, 20) ?? "en";
  const [owners, saleOnAt] = await Promise.all([cachedOwners(db), enabledAt(db, sale)]);
  const owns = request.data?.ownsLifetime !== false || !deviceId ||
    (uid && owners.uids.has(uid)) || owners.devices.has(deviceId);
  const eligible = saleOnAt !== null && !owns && now >= sale.start;

  if (token) {
    const ref = db.collection(sale.signups).doc(createHash("sha256").update(token).digest("hex"));
    await db.runTransaction(async (tx) => {
      const old = (await tx.get(ref)).data();
      tx.set(ref, {
        token, uid, deviceId, lang, installedAtMs,
        // Once seen as an owner, this device stays off the list.
        // Not tied to the switch, so people who update early still get the push.
        eligible: !owns && old?.ownsLifetime !== true,
        ownsLifetime: owns || old?.ownsLifetime === true,
        utcOffsetMinutes: Number.isFinite(offset) && Math.abs(offset) <= 14 * 60 ? offset : 0,
        createdAtMs: old?.createdAtMs ?? now,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
    });
  }
  return { eligible };
});

async function sendSalePush(sale) {
  const now = Date.now();
  if (now < sale.start || now >= sale.end) return;
  const db = admin.firestore();
  const saleOnAt = await enabledAt(db, sale);
  if (!saleOnAt) return;
  const owners = await loadOwners(db);
  const snap = await db.collection(sale.signups).where("eligible", "==", true).get();
  const due = onePerPerson(snap.docs, (d) => shouldSend(d.data(), owners, now, saleOnAt, sale));
  let ok = 0;
  for (let i = 0; i < due.length; i += 400) {
    const docs = due.slice(i, i + 400);
    // Marked before sending: a crash may skip someone, but nobody gets it twice.
    const batch = db.batch();
    docs.forEach((d) => batch.update(d.ref, { sentAt: admin.firestore.FieldValue.serverTimestamp() }));
    await batch.commit();
    const res = await admin.messaging().sendEach(docs.map((d) => ({
      token: d.data().token,
      notification: { title: (sale.text[d.data().lang] ?? sale.text.en)[0], body: (sale.text[d.data().lang] ?? sale.text.en)[1] },
      data: { type: sale.pushType },
      android: {
        ttl: Math.min(12 * HOUR, sale.end - now),
        notification: { channelId: "daily_quiz", color: sale.color, sound: "default" },
      },
      apns: {
        headers: { "apns-expiration": String(Math.floor(Math.min(now + 12 * HOUR, sale.end) / 1000)) },
        payload: { aps: { sound: "default" } },
      },
    })));
    ok += res.successCount;
  }
  console.log(`[${sale.name}] due=${due.length} sent=${ok} owners=${owners.uids.size}u/${owners.devices.size}d`);
}

exports.sendChristmasSalePush = onSchedule(
  { schedule: "5 * 15-31 12 *", timeZone: "Etc/UTC", maxInstances: 1, timeoutSeconds: 300 },
  () => sendSalePush(CHRISTMAS)
);

exports.sendNewYearSalePush = onSchedule(
  { schedule: "5 * * 1 *", timeZone: "Etc/UTC", maxInstances: 1, timeoutSeconds: 300 },
  () => sendSalePush(NEW_YEAR)
);

exports._test = {
  ownersFrom, shouldSend, onePerPerson, saleAt, CHRISTMAS, NEW_YEAR,
  SALE_START: CHRISTMAS.start, SALE_END: CHRISTMAS.end,
};
