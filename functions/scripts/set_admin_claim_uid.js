// Grant/check the admin custom claim on a Firebase Auth account by UID.
// Used for anonymous accounts that have no email (e.g. the revenue dashboard app).
//
// Usage (from the jidoapp/functions folder):
//   node scripts/set_admin_claim_uid.js <uid>           -> grant admin
//   node scripts/set_admin_claim_uid.js <uid> --check   -> show current claims
//
// Auth: same as set_admin_claim.js (gcloud application-default login).

const admin = require("firebase-admin");

async function main() {
  const [uid, flag] = process.argv.slice(2);
  if (!uid || (flag && flag !== "--check")) {
    console.error("Usage: node scripts/set_admin_claim_uid.js <uid> [--check]");
    process.exit(1);
  }
  admin.initializeApp({ projectId: "proboscis-2025" });
  const user = await admin.auth().getUser(uid);
  if (flag === "--check") {
    console.log(`${uid} claims:`, user.customClaims || {});
    return;
  }
  await admin.auth().setCustomUserClaims(uid, { ...(user.customClaims || {}), admin: true });
  const after = await admin.auth().getUser(uid);
  console.log(`${uid} (anonymous=${after.providerData.length === 0}) claims:`, after.customClaims);
}

main().catch((e) => {
  console.error("ERR", e.message);
  process.exit(1);
});
