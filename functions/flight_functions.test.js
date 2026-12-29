const test = require('node:test');
const assert = require('node:assert');
const admin = require('firebase-admin');
if (!admin.apps.length) admin.initializeApp({projectId: 'test'});
const flight = require('./flight_functions');
const {isDate, isBookableDate, lookupTtlMs} = flight._test;

const now = Date.parse('2026-12-24T12:00:00Z');

test('날짜 형식과 실제 날짜 확인', () => {
  assert.equal(isDate('2026-12-24'), true);
  assert.equal(isDate('2026-13-45'), false);
  assert.equal(isDate('2026/12/24'), false);
});

test('시차로 하루 전인 오늘은 허용, 지난 날짜와 먼 미래는 거절', () => {
  assert.equal(isBookableDate('2026-12-23', now), true);
  assert.equal(isBookableDate('2027-12-24', now), true);
  assert.equal(isBookableDate('2026-12-20', now), false);
  assert.equal(isBookableDate('2030-01-01', now), false);
});

test('지난 항공편은 한 달, 최근·예정·없음은 한 시간 보관', () => {
  const hour = 3600e3;
  assert.equal(lookupTtlMs({}, '2026-12-01', now), 720 * hour);
  assert.equal(lookupTtlMs({}, '2026-12-23', now), hour);
  assert.equal(lookupTtlMs(null, '2026-12-01', now), hour);
});

test('잘못된 입력은 외부 호출 전에 거절, 지난 날짜는 없음으로 응답', async () => {
  const price = (data) => flight.getFlightPrice.run({data});
  await assert.rejects(price({originIata: 'A/B', destinationIata: 'NRT', date: '2026-12-24'}), {code: 'invalid-argument'});
  await assert.rejects(price({originIata: 'ICN', destinationIata: 'NRT', date: 'x'}), {code: 'invalid-argument'});
  assert.equal((await price({originIata: 'icn', destinationIata: 'NRT', date: '2020-01-01'})).found, false);
});
