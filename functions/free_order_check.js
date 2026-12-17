// 0원 주문(무료 체험 시작·무료 코드)인지 판정한다. notifyNewSubscription이 푸시/PC 폭죽을 막는 데 쓴다.
//
// 앱은 체험 시작도 일반 구매처럼 정가로 orders에 저장하므로 주문 문서만으로는 알 수 없다.
//   Android: Play orders.get의 실제 결제 총액(total)이 0이면 무료. 조회에 실패하면 생애주기 기록으로 판단.
//   iOS:     서버가 만든 주문이면 isPromoOverride(price 0)로 바로 알고, 앱이 먼저 쓴 주문이면
//            애플 알림이 subscription_lifecycle_events에 남기는 실제 결제액을 잠시 기다려 확인한다.
// 끝까지 확인이 안 되면 false(유료로 취급) — 진짜 결제 알림을 놓치지 않기 위해서다.

const EVENTS = 'subscription_lifecycle_events';

const sleepMs = (ms) => new Promise((r) => setTimeout(r, ms));

async function isFreeOrder(db, { platform, orderId, order, androidTotalMicros = null },
  { waitMs = 45000, stepMs = 5000, sleep = sleepMs } = {}) {
  if (order.isPromoOverride === true) return true;
  // 평생권은 체험이 없다.
  if (order.isLifetime === true || String(order.productId ?? '').includes('lifetime')) {
    return platform === 'android' && androidTotalMicros === 0;
  }
  if (platform === 'android' && androidTotalMicros != null) return androidTotalMicros === 0;
  if (platform !== 'android' && platform !== 'ios') return false;

  const field = platform === 'ios' ? 'transactionId' : 'latestOrderId';
  for (let waited = 0; ; waited += stepMs) {
    try {
      const snap = await db.collection(EVENTS).where(field, '==', orderId).limit(10).get();
      for (const doc of snap.docs) {
        const e = doc.data();
        if (platform === 'ios' && e.priceMicros != null) return e.priceMicros === 0;
        if (platform === 'android' && e.offerPhase) return e.offerPhase === 'freeTrial';
      }
    } catch (e) {
      console.error(`[free-check] lookup failed (${orderId}):`, e.message ?? e);
    }
    if (waited >= waitMs) break;
    await sleep(stepMs);
  }
  console.warn(`[free-check] ${platform} ${orderId}: price not confirmed, treating as paid`);
  return false;
}

module.exports = { isFreeOrder };
