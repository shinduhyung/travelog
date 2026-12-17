// 실행: node --test free_order_check.test.js  (네트워크·실제 DB 접근 없음)
const test = require('node:test');
const assert = require('node:assert');
const { isFreeOrder } = require('./free_order_check');

// rounds[i] = i번째 조회에서 보이는 이벤트 목록 (알림이 늦게 도착하는 상황 재현)
function fakeDb(rounds = [[]]) {
  let n = 0;
  const q = { f: null, v: null };
  const api = {
    where(f, _op, v) { q.f = f; q.v = v; return api; },
    limit() { return api; },
    async get() {
      const evs = rounds[Math.min(n++, rounds.length - 1)];
      return { docs: evs.filter((e) => e[q.f] === q.v).map((e) => ({ data: () => e })) };
    },
  };
  return { collection: () => api, calls: () => n };
}
const opt = { sleep: async () => {} };
const M = 'travelog_premium_monthly';
const run = (db, a) => isFreeOrder(db, a, opt);

test('Android 체험(총액 0)은 무료', async () => {
  assert.equal(await run(fakeDb(), { platform: 'android', orderId: 'G1', order: { productId: M }, androidTotalMicros: 0 }), true);
});
test('Android 유료는 조회 대기 없이 유료', async () => {
  const db = fakeDb();
  assert.equal(await run(db, { platform: 'android', orderId: 'G1', order: { productId: M }, androidTotalMicros: 2990000 }), false);
  assert.equal(db.calls(), 0);
});
test('Android 주문 조회 실패 시 freeTrial 기록으로 판정', async () => {
  const db = fakeDb([[{ latestOrderId: 'G1', offerPhase: 'freeTrial' }]]);
  assert.equal(await run(db, { platform: 'android', orderId: 'G1', order: { productId: M } }), true);
});
test('iOS 앱이 먼저 쓴 체험: 늦게 온 애플 알림의 0원으로 무료', async () => {
  const db = fakeDb([[], [], [{ transactionId: 'T1', priceMicros: 0 }]]);
  assert.equal(await run(db, { platform: 'ios', orderId: 'T1', order: { productId: M, priceAmountMicros: 2990000 } }), true);
});
test('iOS 유료', async () => {
  const db = fakeDb([[{ transactionId: 'T1', priceMicros: 2990000 }]]);
  assert.equal(await run(db, { platform: 'ios', orderId: 'T1', order: { productId: M } }), false);
});
test('iOS 서버가 0원으로 표시한 주문은 바로 무료', async () => {
  const db = fakeDb();
  assert.equal(await run(db, { platform: 'ios', orderId: 'T1', order: { productId: M, isPromoOverride: true } }), true);
  assert.equal(db.calls(), 0);
});
test('iOS 알림이 끝내 안 오면 유료로 취급', async () => {
  const db = fakeDb();
  assert.equal(await run(db, { platform: 'ios', orderId: 'T1', order: { productId: M } }), false);
  assert.equal(db.calls(), 10);
});
test('iOS 평생권은 기다리지 않음', async () => {
  const db = fakeDb();
  assert.equal(await run(db, { platform: 'ios', orderId: 'T1', order: { productId: 'travelog_lifetime', isLifetime: true } }), false);
  assert.equal(db.calls(), 0);
});
