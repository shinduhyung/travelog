// 제휴 관리자 페이지 로컬 테스트 (가짜 Firestore 사용, 네트워크/운영 데이터 접근 없음).
// 실행: node scripts/test_partner_admin.js
const assert = require("assert");
const admin = require("firebase-admin");
const { summarize, handle, handleAction } = require("../partner_admin");
const { renderAdminPage } = require("../partner_admin_page");

const T = admin.firestore.Timestamp;
const at = (y, m, d) => T.fromDate(new Date(Date.UTC(y, m - 1, d)));

function fakeDb(seed) {
  const cols = Object.fromEntries(Object.entries(seed).map(([c, docs]) => [c, { ...docs }]));
  const col = (name) => (cols[name] ??= {});
  const reads = [];
  const list = (name, fields) => ({ docs: Object.entries(col(name)).map(([id, d]) => ({
    id, data: () => (fields ? Object.fromEntries(fields.filter((f) => f in d).map((f) => [f, d[f]])) : d),
  })) });
  return {
    _cols: cols,
    _reads: reads,
    collection(name) {
      return {
        async get() { reads.push({ name, fields: null }); return list(name); },
        select(...fields) { return { async get() { reads.push({ name, fields }); return list(name, fields); } }; },
        doc: (id) => ({
          async get() { const d = col(name)[id]; return { exists: !!d, data: () => d }; },
          async create(d) { if (col(name)[id]) { const e = new Error("already exists"); e.code = 6; throw e; } col(name)[id] = { ...d }; },
          async update(p) { Object.assign(col(name)[id], p); },
        }),
      };
    },
  };
}

function fakeRes() {
  const r = { headers: {}, code: null, body: "", location: null };
  r.set = (k, v) => { r.headers[k] = v; return r; };
  r.status = (c) => { r.code = c; return r; };
  r.type = () => r;
  r.send = (b) => { r.body = b; return r; };
  r.redirect = (c, l) => { r.code = c; r.location = l; };
  return r;
}

const ev = (partnerId, status, started, extra = {}) =>
  ({ partnerId, platform: "android", code: partnerId.toUpperCase(), regionCode: "US", status, startedAt: started, isTest: false, ...extra });

const TOKEN = "a".repeat(64);
const seed = () => ({
  app_secrets: { partner_admin: { token: TOKEN } },
  partners: {
    acme: { name: "Acme <b>", token: "acme-token-000000000000000", codes: ["ACME"], rewardPerTrial: 1, rewardPerConversion: 3, minPayout: 10 },
    small: { name: "Small", token: "small-token-00000000000000", codes: ["SMALL"] },
    test: { name: "Test Partner", token: "test-token-000000000000000", codes: ["TESTCODE"], countTestPurchases: true },
  },
  partner_events: {
    // acme: 체험 8건, 그중 11월 전환 2건 + 12월 전환 1건
    ...Object.fromEntries([1, 2, 3, 4, 5].map((i) => [`a${i}`, ev("acme", "trial", at(2026, 12, i), { purchaseToken: "SECRET-TOKEN" })])),
    a6: ev("acme", "paid", at(2026, 10, 1), { convertedAt: at(2026, 11, 1) }),
    a7: ev("acme", "paid", at(2026, 10, 2), { convertedAt: at(2026, 11, 30) }),
    a8: ev("acme", "paid", at(2026, 11, 3), { convertedAt: at(2026, 12, 3) }),
    a9: ev("acme", "trial", at(2026, 12, 9), { isTest: true }),
    s1: ev("small", "trial", at(2026, 12, 1), { trialCanceledAt: at(2026, 12, 2) }),
    t1: ev("test", "paid", at(2026, 12, 1), { convertedAt: at(2026, 12, 2) }),
  },
});

let n = 0;
const ok = (m) => { n++; console.log("  ok:", m); };
const now = new Date(Date.UTC(2026, 11, 15));

async function load(db) {
  const res = fakeRes();
  await handle({ method: "GET", query: { t: TOKEN } }, res, db);
  return res;
}

(async () => {
  let db = fakeDb(seed());
  const view = () => {
    const c = db._cols;
    return summarize({
      partners: Object.entries(c.partners).map(([id, d]) => ({ ...d, id })),
      events: Object.values(c.partner_events).map((v) => ({ ...v, startedAt: v.startedAt.toDate(), trialCanceled: !!v.trialCanceledAt, convertedAt: v.convertedAt?.toDate() ?? null })),
      payouts: Object.entries(c.partner_payouts ?? {}).map(([id, v]) => ({ ...v, id, paidAt: v.paidAt.toDate() })),
      now,
    });
  };
  const row = (id) => view().rows.find((r) => r.id === id);

  let s = view();
  assert.deepEqual(s.rows.map((r) => r.id), ["acme", "small"]);
  assert.deepEqual(s.testRows.map((r) => r.id), ["test"]); ok("테스트 업체는 실제 업체 목록에서 제외");
  assert.equal(s.events.length, 9); assert.equal(s.testEvents.length, 2); ok("테스트 업체 기록과 실제 업체의 테스트 결제는 따로");
  const a = row("acme");
  assert.deepEqual([a.trials, a.active, a.converted, a.ended], [8, 5, 3, 0]); ok("건수: 체험 8, 체험 중 5, 전환 3");
  assert.equal(a.earned, 17); assert.equal(a.waiting, 3); assert.equal(a.payNow, 14); assert.equal(a.carried, 0);
  ok("지급: 누적 $17 중 이번 달 전환 $3은 대기, 지금 $14");
  const sm = row("small");
  assert.deepEqual([sm.payNow, sm.carried, sm.ended], [0, 1, 1]); ok("지급: 최소 $10 미만은 $0, $1 이월, 체험 해지는 Ended");
  assert.equal(s.payoutDate.toISOString().slice(0, 10), "2026-12-31"); ok("지급일 = 이번 달 말");

  // 접근 보호
  for (const t of ["", "short", "b".repeat(64), TOKEN + "a"]) {
    const res = fakeRes();
    await handle({ method: "GET", query: { t } }, res, db);
    assert.equal(res.code, 404); assert.equal(res.body, "Not found");
  }
  { const res = fakeRes(); await handle({ method: "POST", query: { t: "b".repeat(64) }, body: { action: "pay", partnerId: "acme", amount: "14.00" } }, res, db);
    assert.equal(res.code, 404); assert.ok(!db._cols.partner_payouts); }
  { const res = fakeRes(); await handle({ method: "GET", query: { t: TOKEN } }, res, fakeDb({ partners: {} })); assert.equal(res.code, 404); }
  ok("토큰이 없거나 틀리면 404, 기록도 안 됨");

  let res = await load(db);
  assert.equal(res.code, 200);
  assert.match(res.headers["X-Robots-Tag"], /noindex/); assert.equal(res.headers["Referrer-Policy"], "no-referrer"); ok("noindex·no-referrer 헤더");
  assert.match(res.body, /Acme &lt;b&gt;/); assert.doesNotMatch(res.body, /Acme <b>/); ok("업체 이름 이스케이프");
  assert.match(res.body, /partnerStats\?t=acme-token-000000000000000/); ok("업체 전용 페이지 링크");
  assert.doesNotMatch(res.body, /SECRET-TOKEN/);
  const evRead = db._reads.find((r) => r.name === "partner_events");
  assert.ok(evRead.fields && !evRead.fields.includes("purchaseToken") && !evRead.fields.includes("originalTransactionId"));
  ok("구매 토큰·거래 id는 읽지도 표시하지도 않음");
  assert.match(res.body, /class="big">\$14\.00</); ok("상단: 지금 줄 금액 $14.00");

  // 지급 기록
  assert.equal(await handleAction(db, { action: "pay", partnerId: "acme", amount: "99.00" }, now), "stale");
  assert.equal(await handleAction(db, { action: "pay", partnerId: "small", amount: "0.00" }, now), "stale");
  assert.equal(await handleAction(db, { action: "pay", partnerId: "test", amount: "4.00" }, now), "stale");
  assert.equal(Object.keys(db._cols.partner_payouts).length, 0); ok("금액이 다르거나, 줄 것이 없거나, 테스트 업체면 기록 안 함");
  res = fakeRes();
  await handle({ method: "POST", query: { t: TOKEN }, body: { action: "pay", partnerId: "acme", amount: "14.00" } }, res, db);
  assert.equal(res.code, 303); assert.match(res.location, /done=paid/); ok("지급 기록 후 다시 GET으로 이동");
  assert.equal(await handleAction(db, { action: "pay", partnerId: "acme", amount: "14.00" }, now), "stale");
  assert.equal(Object.keys(db._cols.partner_payouts).length, 1); ok("같은 지급을 두 번 기록하지 않음");
  assert.deepEqual([row("acme").paidOut, row("acme").payNow, row("acme").carried], [14, 0, 0]); ok("기록 후 줄 금액 $0");

  // 지급 뒤 환불 -> 다음 지급에서 차감
  db._cols.partner_events.a6 = { ...db._cols.partner_events.a6, status: "refunded" };
  assert.deepEqual([row("acme").payNow, row("acme").carried], [0, -3]); ok("지급 뒤 환불 $3은 다음 지급에서 차감");
  res = await load(db);
  assert.match(res.body, /\$3\.00 to deduct next time/); assert.match(res.body, />Refunded</); ok("화면에 차감 표시");

  // 취소
  assert.equal(await handleAction(db, { action: "void", payoutId: "nope" }, now), "stale");
  assert.equal(await handleAction(db, { action: "void", payoutId: "acme_1" }, now), "undone");
  assert.equal(await handleAction(db, { action: "void", payoutId: "acme_1" }, now), "stale");
  assert.equal(row("acme").paidOut, 0); assert.equal(row("acme").payNow, 11);
  assert.ok(db._cols.partner_payouts.acme_1.voidedAt); ok("취소는 삭제하지 않고 표시만, 금액 복구");
  assert.equal(await handleAction(db, { action: "pay", partnerId: "acme", amount: "11.00" }, now), "paid");
  assert.ok(db._cols.partner_payouts.acme_2); ok("취소 뒤 다시 기록 가능");

  // 업체 전용 페이지의 지급 내역 (renderPartnerPage의 선택 인자 payouts)
  {
    const { renderPartnerPage } = require("../partner_page");
    const partner = { name: "P", codes: ["C"], rewardPerTrial: 1, rewardPerConversion: 3, minPayout: 10 };
    const evs = Array.from({ length: 12 }, (_, i) => ({ code: "C", platform: "android", regionCode: "US", status: "trial", startedAt: new Date(Date.UTC(2026, 11, 1 + i)) }));
    const plain = renderPartnerPage({ partner, events: evs, now });
    assert.equal(renderPartnerPage({ partner, events: evs, now, payouts: [] }), plain);
    assert.doesNotMatch(plain, /Payments sent to you|Paid to you so far/); ok("업체 페이지: 지급 기록이 없으면 화면이 예전과 똑같다");
    assert.match(plain, /You've reached the \$10\.00 payout minimum/);
    const paid = renderPartnerPage({ partner, events: evs, now, payouts: [{ amount: 12, paidAt: new Date(Date.UTC(2026, 11, 10)) }] });
    assert.match(paid, /Payments sent to you/); assert.match(paid, /Paid to you so far<\/dt><dd>\$12\.00/); assert.match(paid, />\$12\.00</);
    assert.match(paid, /Confirmed earnings<\/div>\s*<div class="big">\$12\.00/);
    assert.match(paid, /\$10\.00 to go until the \$10\.00 payout minimum/); assert.match(paid, /style="width:0\.0%"/);
    ok("업체 페이지: 지급 내역·받은 금액 표시, 최소 지급액 판단은 남은 금액 기준");
  }

  // 업체가 없거나 기록이 없을 때
  const empty = renderAdminPage(summarize({ partners: [], events: [], payouts: [], now }));
  assert.match(empty, /No real partners yet/); assert.match(empty, /\$0\.00/); ok("빈 상태");
  console.log("\nALL " + n + " CHECKS PASSED");
})().catch((e) => { console.error("FAILED:", e.stack); process.exit(1); });
