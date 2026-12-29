const test = require('node:test');
const assert = require('node:assert');
const {countCall, callerKey} = require('./usage_limit');

function fakeDb() {
  const docs = {};
  return {
    docs,
    doc: (path) => path,
    async runTransaction(fn) {
      await fn({
        getAll: async (...refs) => refs.map((r) => ({get: (k) => docs[r]?.[k]})),
        set: (ref, data) => { docs[ref] = data; },
      });
    },
  };
}
const user = (uid) => ({auth: {uid}});
const limits = {name: 'x', perCaller: 2, total: 3};
const day1 = new Date('2026-12-24T10:00:00Z');

test('한 사람 한도와 전체 한도, 다음 날 초기화', async () => {
  const db = fakeDb();
  await countCall(db, user('a'), limits, day1);
  await countCall(db, user('a'), limits, day1);
  await assert.rejects(countCall(db, user('a'), limits, day1), {code: 'resource-exhausted'});
  await countCall(db, user('b'), limits, day1);
  await assert.rejects(countCall(db, user('c'), limits, day1), {code: 'resource-exhausted'});
  await countCall(db, user('a'), limits, new Date('2026-12-25T00:00:01Z'));
  assert.equal(db.docs['api_usage/x__total'].count, 1);
});

test('게스트는 IP 해시로 구분하고 원래 IP는 남기지 않는다', () => {
  const a = callerKey({rawRequest: {ip: '1.2.3.4'}});
  assert.notEqual(a, callerKey({rawRequest: {ip: '1.2.3.5'}}));
  assert.ok(a.startsWith('ip_') && !a.includes('1.2.3.4'));
});
