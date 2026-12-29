// 외부 유료 API 호출 수 제한: 부르는 사람별 + 전체 일일 한도 (trip_log_ai.js의 countCall과 같은 방식).
// 캐시로 답한 요청은 세지 않도록, 실제로 외부에 요청하기 직전에 부른다.
//
//   api_usage/{name}__total, api_usage/{name}_{uid 또는 ip_해시}   { day, count }
// 클라이언트 접근은 firestore.rules 기본 거부.

const crypto = require('crypto');
const {HttpsError} = require('firebase-functions/v2/https');

// 로그인했으면 uid, 게스트면 IP의 해시(원래 IP는 저장하지 않는다).
function callerKey(request) {
  if (request.auth?.uid) return request.auth.uid;
  const ip = String(request.rawRequest?.ip ?? 'unknown');
  return `ip_${crypto.createHash('sha256').update(ip).digest('hex').slice(0, 32)}`;
}

async function countCall(db, request, {name, perCaller, total}, now = new Date()) {
  const day = now.toISOString().slice(0, 10);
  const callerRef = db.doc(`api_usage/${name}_${callerKey(request)}`);
  const totalRef = db.doc(`api_usage/${name}__total`);
  await db.runTransaction(async (tx) => {
    const [caller, all] = await tx.getAll(callerRef, totalRef);
    const used = (snap) => (snap.get('day') === day ? snap.get('count') : 0);
    if (used(caller) >= perCaller || used(all) >= total) {
      console.warn(`[usage] ${name} daily limit reached: caller ${used(caller)}, total ${used(all)}`);
      throw new HttpsError('resource-exhausted', 'Daily limit reached.');
    }
    tx.set(callerRef, {day, count: used(caller) + 1});
    tx.set(totalRef, {day, count: used(all) + 1});
  });
}

module.exports = {countCall, callerKey};
