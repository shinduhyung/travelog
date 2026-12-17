// 제휴 관리자 페이지(partnerAdmin) 접근 토큰을 만들고 링크를 보여준다.
// 사용 (functions 폴더에서):
//   node scripts/set_partner_admin_token.js            -> 없으면 만들고, 있으면 기존 링크 표시
//   node scripts/set_partner_admin_token.js --rotate   -> 새 토큰으로 교체 (링크가 새어 나갔을 때)
// 인증: gcloud application-default login. 토큰은 Firestore에만 저장하고 git에 넣지 않는다.
const crypto = require("crypto");
const admin = require("firebase-admin");

(async () => {
  admin.initializeApp({ projectId: "proboscis-2025" });
  const ref = admin.firestore().collection("app_secrets").doc("partner_admin");
  const snap = await ref.get();
  let token = snap.exists ? snap.data().token : null;
  if (!token || process.argv.includes("--rotate")) {
    token = crypto.randomBytes(32).toString("hex");
    await ref.set({ token, createdAt: admin.firestore.FieldValue.serverTimestamp() });
    console.log("new token saved");
  }
  console.log(`https://us-central1-proboscis-2025.cloudfunctions.net/partnerAdmin?t=${token}`);
})().catch((e) => { console.error("ERR", e.message); process.exit(1); });
