// The one push announcing the Christmas 2026 update, only to devices that have
// run the new version (release '2026-12' on their token), since older versions
// have nothing to show. Needs the firestore.rules that allow that field.
//
//   node scripts/send_update_push.js          -> dry run: counts only
//   node scripts/send_update_push.js --send   -> sends, once
//
// Devices that already got the sale push are left out, and every device is
// recorded before sending, so running it again never repeats a push.
// Auth: gcloud application-default login.

const admin = require("firebase-admin");
const { createHash } = require("node:crypto");

const SENT = "christmas_update_push";
const END = Date.UTC(2027, 0, 1);
const TEXT = require("./update_push_text.json");

async function main() {
  const send = process.argv.includes("--send");
  if (Date.now() >= END) throw new Error("The season is over.");
  admin.initializeApp({ projectId: "proboscis-2025" });
  const db = admin.firestore();
  const id = (token) => createHash("sha256").update(token).digest("hex");
  const [tokens, signups, sent] = await Promise.all([
    db.collection("fcm_tokens").get(),
    db.collection("christmas_sale_2026").get(),
    db.collection(SENT).get(),
  ]);
  const skip = new Set(sent.docs.map((d) => d.id));
  const lang = new Map();
  for (const d of signups.docs) {
    const v = d.data();
    lang.set(v.token, v.lang);
    if (v.sentAt) skip.add(d.id);
  }
  const due = new Map();
  for (const d of tokens.docs) {
    const v = d.data();
    if (v.release !== "2026-12" || !v.token || v.device === "revenue_dashboard" || skip.has(id(v.token))) continue;
    due.set(v.token, v.lang ?? lang.get(v.token) ?? "en");
  }
  console.log({ tokens: tokens.size, skipped: skip.size, due: due.size });
  if (!send) return console.log("Dry run. Add --send to send.");

  const list = [...due];
  let ok = 0;
  for (let i = 0; i < list.length; i += 400) {
    const chunk = list.slice(i, i + 400);
    const batch = db.batch();
    chunk.forEach(([token]) => batch.set(db.collection(SENT).doc(id(token)), { at: Date.now() }));
    await batch.commit();
    const res = await admin.messaging().sendEach(chunk.map(([token, code]) => {
      const [title, body] = TEXT[code] ?? TEXT.en;
      return {
        token,
        notification: { title, body },
        data: { type: "christmas_update" },
        android: { notification: { channelId: "daily_quiz", color: "#D62F3C", sound: "default" } },
        apns: { payload: { aps: { sound: "default" } } },
      };
    }));
    ok += res.successCount;
  }
  console.log(`sent ${ok} of ${list.length}`);
}

main().then(() => process.exit(0), (e) => {
  console.error(e.message);
  process.exit(1);
});
