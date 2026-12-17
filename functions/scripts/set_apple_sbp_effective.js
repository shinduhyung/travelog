// Record when the App Store Small Business Program (15% commission) starts applying,
// so the revenue dashboard computes iOS net revenue at 15% for purchases on/after it.
// Writes Firestore dashboard_config/apple_fees.smallBusinessEffectiveDate.
//
// Apple: proceeds are adjusted 15 days after the end of the Apple fiscal month in
// which enrollment is approved. Pass that start date (YYYY-MM-DD, Pacific time).
//
// Usage (from the jidoapp/functions folder):
//   node scripts/set_apple_sbp_effective.js 2026-12-14 [approvedOn=2026-11-20]
//   node scripts/set_apple_sbp_effective.js --check
//
// Auth: same as set_admin_claim.js (gcloud application-default login).

const admin = require("firebase-admin");

async function main() {
  const [arg, approved] = process.argv.slice(2);
  if (!arg) {
    console.error("Usage: node scripts/set_apple_sbp_effective.js <YYYY-MM-DD> [approvedOn] | --check");
    process.exit(1);
  }
  admin.initializeApp({ projectId: "proboscis-2025" });
  const ref = admin.firestore().collection("dashboard_config").doc("apple_fees");
  if (arg === "--check") {
    const snap = await ref.get();
    const d = snap.data() || {};
    console.log("apple_fees:", {
      ...d,
      smallBusinessEffectiveDate: d.smallBusinessEffectiveDate?.toDate?.().toISOString() ?? null,
    });
    return;
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(arg)) throw new Error(`bad date: ${arg}`);
  // Midnight Pacific (Apple's reporting day). PST is UTC-8 from November to March.
  const effective = new Date(`${arg}T08:00:00Z`);
  await ref.set(
    {
      smallBusinessEffectiveDate: admin.firestore.Timestamp.fromDate(effective),
      smallBusinessApprovedOn: approved || null,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
  console.log(`set smallBusinessEffectiveDate=${effective.toISOString()} approvedOn=${approved || "-"}`);
}

main().catch((e) => {
  console.error("ERR", e.message);
  process.exit(1);
});
