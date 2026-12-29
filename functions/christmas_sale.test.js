const test = require("node:test");
const { describe } = test;
const assert = require("node:assert");
const { ownersFrom, shouldSend, SALE_START, SALE_END } = require("./christmas_sale")._test;

const now = SALE_START + 36 * 3600e3 + 12 * 3600e3 - 12 * 3600e3; // 16 Dec 12:00 UTC
const base = { eligible: true, token: "t", uid: "u", deviceId: "d", utcOffsetMinutes: 0, createdAtMs: SALE_START, installedAtMs: SALE_START - 1e9 };
const on = SALE_START; // switch turned on
const none = ownersFrom([]);

test("sends to a confirmed non-owner", () => assert.equal(shouldSend(base, none, now, on), true));
test("never sends to Lifetime owners, by account or device", () => {
  for (const o of [{ productId: "travelog_lifetime", uid: "u" }, { productId: "travelog_lifetime", deviceId: "d" },
    { productId: "travelog_lifetime_christmas", uid: "u" }, { isLifetime: true, uid: "u", status: "refunded" }]) {
    assert.equal(shouldSend(base, ownersFrom([o]), now, on), false);
  }
});
test("monthly and yearly subscribers still get it", () =>
  assert.equal(shouldSend(base, ownersFrom([{ productId: "travelog_premium_monthly", isLifetime: false, uid: "u" }]), now, on), true));
test("unconfirmed, already sent, night time, out of window", () => {
  assert.equal(shouldSend({ ...base, eligible: false }, none, now, on), false);
  assert.equal(shouldSend({ ...base, eligible: undefined }, none, now, on), false);
  assert.equal(shouldSend({ ...base, sentAt: 1 }, none, now, on), false);
  assert.equal(shouldSend({ ...base, utcOffsetMinutes: 660 }, none, now, on), false);
  assert.equal(shouldSend(base, none, SALE_END, on), false);
  assert.equal(shouldSend(base, none, SALE_START - 1, on), false);
});
test("switch off, new installs and unknown install dates get nothing", () => {
  assert.equal(shouldSend(base, none, now, null), false);
  assert.equal(shouldSend({ ...base, installedAtMs: on + 1 }, none, now, on), false);
  assert.equal(shouldSend({ ...base, installedAtMs: null }, none, now, on), false);
  assert.equal(shouldSend({ ...base, createdAtMs: now - 3600e3 }, none, now, on), false);
});

describe("onePerPerson", () => {
  const { onePerPerson } = require("./christmas_sale")._test;
  const D = (id, v) => ({ id, data: () => v });
  test("never a second push to the same account or device", () => {
    const docs = [
      D("old", { uid: "A", deviceId: "x", sentAt: 1 }),
      D("newToken", { uid: "A", deviceId: "x" }),
      D("b1", { uid: "B", deviceId: "y" }),
      D("b2", { uid: "B", deviceId: "z" }),
      D("c", { deviceId: "q" }),
      D("cAgain", { uid: "C", deviceId: "q" }),
    ];
    assert.deepEqual(onePerPerson(docs, (d) => !d.data().sentAt).map((d) => d.id), ["b1", "c"]);
  });
});

describe("New Year sale", () => {
  const { shouldSend, saleAt, CHRISTMAS, NEW_YEAR } = require("./christmas_sale")._test;
  test("follows Christmas and ends with January", () => {
    assert.equal(saleAt(Date.UTC(2026, 11, 31, 23)), CHRISTMAS);
    assert.equal(saleAt(Date.UTC(2027, 0, 1)), NEW_YEAR);
    assert.equal(saleAt(Date.UTC(2027, 1, 1)), null);
  });
  test("pushes only inside January, never to New Year Lifetime owners", () => {
    const at = Date.UTC(2027, 0, 5, 12);
    const s = { ...base, createdAtMs: NEW_YEAR.start };
    assert.equal(shouldSend(s, none, at, NEW_YEAR.start, NEW_YEAR), true);
    assert.equal(shouldSend(s, none, NEW_YEAR.end, NEW_YEAR.start, NEW_YEAR), false);
    const owners = ownersFrom([{ productId: "travelog_lifetime_newyear", uid: "u" }]);
    assert.equal(shouldSend(s, owners, at, NEW_YEAR.start, NEW_YEAR), false);
  });
});
