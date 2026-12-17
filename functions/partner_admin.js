// 앱 주인 전용 제휴 관리자 페이지: 업체별 실적·총합·지급할 금액. 화면은 partner_admin_page.js.
//
// 접근: https://us-central1-proboscis-2025.cloudfunctions.net/partnerAdmin?t=<토큰>
//   토큰은 Firestore app_secrets/partner_admin {token}에만 있다 (git에 없음, 클라이언트는 admin 계정만 읽을 수 있음).
//   만들기·바꾸기: node scripts/set_partner_admin_token.js [--rotate]
//
// 지급 계산
//   체험 시작 보상: 이번 달 말 지급분에 바로 포함.
//   유료 전환 보상: 전환된 달의 다음 달 말부터 지급분에 포함 (월 구분은 UTC). 환불 건은 빠진다.
//   지급할 금액 = 지급 대상 합계 - 기록해 둔 지급액. 업체별 minPayout 미만이면 이월.
//   지급 뒤 환불되면 대상 합계가 줄어 다음 지급에서 자동으로 차감된다.
//
// Firestore
//   partners, partner_events: 읽기만 한다. partner_events는 필요한 필드만 읽는다 (구매 토큰·거래 id는 읽지 않음).
//   partner_payouts/{partnerId_n} { partnerId, amount, currency, paidAt, voidedAt }  — 이 페이지의 "지급 기록" 버튼이 쓴다.
//     돈을 보내는 기능은 없다. 주인이 PayPal로 보낸 뒤 남기는 메모다. 취소는 삭제 대신 voidedAt 표시.
// 이 파일은 푸시 알림을 보내지 않는다.

const crypto = require("crypto");
const { onRequest } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const { renderAdminPage } = require("./partner_admin_page");

const EVENT_FIELDS = ["partnerId", "code", "regionCode", "startedAt", "platform", "status", "trialCanceledAt", "convertedAt", "isTest"];

// 테스트 업체는 총합·지급액에서 뺀다. 테스트 결제를 세는 설정(countTestPurchases)이 켜진 업체도 테스트로 본다.
function isTestPartner(p) {
  return p.id === "test" || p.isTest === true || p.countTestPurchases === true;
}

const cents = (x) => Math.round(Number(x) * 100);

function summarize({ partners, events, payouts, now = new Date() }) {
  const monthStart = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1);
  const payoutDate = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + 1, 0));

  // 업체 문서가 지워졌어도 기록이 합계에서 조용히 사라지지 않게 자리를 만든다.
  const byId = new Map(partners.map((p) => [p.id, p]));
  for (const x of [...events, ...payouts]) {
    if (!byId.has(x.partnerId)) byId.set(x.partnerId, { id: x.partnerId, name: `${x.partnerId} (removed)`, token: null });
  }

  const all = [...byId.values()].map((p) => {
    const test = isTestPartner(p);
    // 테스트 업체는 모든 기록을, 실제 업체는 테스트 결제를 뺀 기록을 센다.
    const mine = events.filter((e) => e.partnerId === p.id && (test || !e.isTest));
    const rewardC = cents(p.rewardPerTrial ?? 1);
    const convC = cents(p.rewardPerConversion ?? 3);
    const minC = cents(p.minPayout ?? 10);
    const paidEvents = mine.filter((e) => e.status === "paid");
    const matured = paidEvents.filter((e) => (e.convertedAt ?? e.startedAt).getTime() < monthStart).length;
    const earnedC = mine.length * rewardC + paidEvents.length * convC;
    const waitingC = (paidEvents.length - matured) * convC;
    const paidC = payouts.filter((x) => x.partnerId === p.id && !x.voidedAt).reduce((s, x) => s + cents(x.amount), 0);
    const balanceC = earnedC - waitingC - paidC;
    const payNowC = balanceC > 0 && balanceC >= minC ? balanceC : 0;
    return {
      id: p.id,
      name: p.name ?? p.id,
      token: p.token ?? null,
      codes: p.codes ?? [],
      currency: p.currency ?? "USD",
      rewardPerTrial: rewardC / 100,
      rewardPerConversion: convC / 100,
      test,
      trials: mine.length,
      active: mine.filter((e) => e.status === "trial" && !e.trialCanceled).length,
      converted: paidEvents.length,
      ended: mine.filter((e) => e.status === "expired" || e.status === "refunded" || (e.status === "trial" && e.trialCanceled)).length,
      earned: earnedC / 100,
      waiting: waitingC / 100,
      paidOut: paidC / 100,
      payNow: payNowC / 100,
      carried: (balanceC - payNowC) / 100, // 최소 금액 미만 이월분. 지급 뒤 환불이 있으면 음수.
    };
  }).sort((a, b) => b.trials - a.trials || a.name.localeCompare(b.name));

  const rows = all.filter((r) => !r.test);
  const testRows = all.filter((r) => r.test);
  const rowById = new Map(all.map((r) => [r.id, r]));
  const sorted = [...events].sort((a, b) => b.startedAt - a.startedAt);
  const isTestEvent = (e) => rowById.get(e.partnerId).test || e.isTest === true;

  return {
    now,
    payoutDate,
    rows,
    testRows,
    events: sorted.filter((e) => !isTestEvent(e)),
    testEvents: sorted.filter(isTestEvent),
    rowById,
    payouts: payouts.filter((x) => !x.voidedAt && !rowById.get(x.partnerId).test).sort((a, b) => b.paidAt - a.paidAt),
  };
}

async function loadData(db) {
  const [p, e, x] = await Promise.all([
    db.collection("partners").get(),
    db.collection("partner_events").select(...EVENT_FIELDS).get(),
    db.collection("partner_payouts").get(),
  ]);
  return {
    partners: p.docs.map((d) => ({ ...d.data(), id: d.id })),
    events: e.docs.map((d) => d.data()).map((v) => ({
      partnerId: v.partnerId,
      code: v.code,
      regionCode: v.regionCode ?? null,
      startedAt: v.startedAt.toDate(),
      platform: v.platform ?? "android",
      status: v.status ?? "trial",
      trialCanceled: !!v.trialCanceledAt,
      convertedAt: v.convertedAt?.toDate?.() ?? null,
      isTest: v.isTest === true,
    })),
    payouts: x.docs.map((d) => {
      const v = d.data();
      return { id: d.id, partnerId: v.partnerId, amount: v.amount, currency: v.currency, paidAt: v.paidAt.toDate(), voidedAt: v.voidedAt ?? null };
    }),
  };
}

// "지급 기록" / "취소" 버튼. 결과 코드만 돌려주고 화면은 다시 GET으로 그린다.
async function handleAction(db, body, now = new Date()) {
  const Timestamp = admin.firestore.Timestamp;
  if (body.action === "pay") {
    const data = await loadData(db);
    const row = summarize({ ...data, now }).rows.find((r) => r.id === body.partnerId);
    // 화면에서 본 금액과 지금 계산이 다르면 기록하지 않는다 (새로고침·이중 클릭 포함).
    if (!row || row.payNow <= 0 || cents(body.amount) !== cents(row.payNow)) return "stale";
    const n = data.payouts.filter((x) => x.partnerId === row.id).length;
    try {
      await db.collection("partner_payouts").doc(`${row.id}_${n + 1}`).create({
        partnerId: row.id, amount: row.payNow, currency: row.currency, paidAt: Timestamp.fromDate(now), voidedAt: null,
      });
    } catch (e) {
      if (e.code === 6 || /already exists/i.test(e.message ?? "")) return "stale";
      throw e;
    }
    return "paid";
  }
  if (body.action === "void") {
    const id = String(body.payoutId ?? "");
    if (!id || id.includes("/")) return "stale";
    const ref = db.collection("partner_payouts").doc(id);
    const snap = await ref.get();
    if (!snap.exists || snap.data().voidedAt) return "stale";
    await ref.update({ voidedAt: Timestamp.fromDate(now) });
    return "undone";
  }
  return "stale";
}

function sameToken(a, b) {
  const h = (s) => crypto.createHash("sha256").update(s).digest();
  return crypto.timingSafeEqual(h(a), h(b));
}

async function handle(req, res, db) {
  res.set("Cache-Control", "no-store");
  res.set("X-Robots-Tag", "noindex, nofollow");
  res.set("Referrer-Policy", "no-referrer");
  res.set("X-Frame-Options", "DENY");

  const token = String(req.query.t ?? "");
  if (token.length < 32) {
    res.status(404).send("Not found");
    return;
  }
  const secret = await db.collection("app_secrets").doc("partner_admin").get();
  const expected = secret.exists ? String(secret.data().token ?? "") : "";
  if (!expected || !sameToken(token, expected)) {
    res.status(404).send("Not found");
    return;
  }

  if (req.method === "POST") {
    const done = await handleAction(db, req.body ?? {});
    res.redirect(303, `?t=${encodeURIComponent(token)}&done=${done}`);
    return;
  }
  const summary = summarize(await loadData(db));
  res.status(200).type("html").send(renderAdminPage(summary, { notice: String(req.query.done ?? "") }));
}

exports.partnerAdmin = onRequest({ cors: false }, (req, res) => handle(req, res, admin.firestore()));

Object.assign(module.exports, { summarize, handle, handleAction, isTestPartner });
