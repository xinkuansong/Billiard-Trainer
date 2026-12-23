const test = require("node:test");
const assert = require("node:assert/strict");
const { issueSession } = require("../src/services/authSessions");
const User = require("../src/models/User");
const auth = require("../src/middleware/auth");
const routes = require("../src/routes/auth");

const day = 86400000;
const base = Date.parse("2026-12-20T08:00:00.000Z");
const userID = "507f1f77bcf86cd799439011";
const refresh = routes.stack.find(layer => layer.route?.path === "/refresh" && layer.route.methods.post)
  .route.stack[0].handle;

// Only the clock and database row are simulated. Run the actual access middleware
// and refresh handler, including token verification and session rotation.
function fixture(t) {
  const RealDate = Date;
  let now = base;
  global.Date = class extends RealDate {
    constructor(...args) { super(...(args.length ? args : [now])); }
    static now() { return now; }
  };
  t.after(() => { global.Date = RealDate; });
  let { session, accessToken, refreshToken } = issueSession(userID);
  assert.equal(session.expiresAt.getTime(), base + 30 * day);
  function matches(filter) {
    const match = filter.authSessions.$elemMatch;
    assert.equal(filter._id, userID);
    assert.equal(match.expiresAt.$gt.getTime(), now);
    return match.id === session.id && session.expiresAt > match.expiresAt.$gt &&
      (!match.refreshHash || match.refreshHash === session.refreshHash);
  }
  t.mock.method(User, "exists", async filter => matches(filter));
  t.mock.method(User, "updateOne", async (filter, update) => {
    if (!matches(filter)) return { matchedCount: 0 };
    assert.equal(filter.authSessions.$elemMatch.refreshHash, session.refreshHash);
    const next = update.$set["authSessions.$.refreshHash"];
    assert.notEqual(next, session.refreshHash);
    session.refreshHash = next;
    session.expiresAt = update.$set["authSessions.$.expiresAt"];
    assert.equal(session.expiresAt.getTime(), now + 30 * day);
    return { matchedCount: 1 };
  });
  const response = () => ({
    code: 200, status(value) { this.code = value; return this; }, json(value) { this.body = value; }
  });
  async function profile() {
    const req = { headers: { authorization: "Bearer " + accessToken } };
    const res = response();
    for (const check of auth) {
      let passed = false;
      await check(req, res, error => { if (error) throw error; passed = true; });
      if (!passed) { assert.equal(res.code, 401); return res.code; }
    }
    return res.code;
  }
  return async offset => {
    now = base + offset;
    const sequence = [await profile()];
    if (sequence[0] === 401) {
      const res = response();
      await refresh({ body: { refreshToken } }, res, error => { throw error; });
      sequence.push(res.code);
      if (res.code === 200) {
        ({ accessToken, refreshToken } = res.body);
        sequence.push(await profile());
      }
    }
    return sequence;
  };
}

const renewed = [401, 200, 200];
const expired = [401, 401];
for (const [name, offset, expected] of [
  ["one hour minus one second", 3599000, [200]],
  ["one hour", 3600000, renewed],
  ["next day", day, renewed],
  ["two days", 2 * day, renewed],
  ["30 days minus one second", 30 * day - 1000, renewed],
  ["exactly 30 days", 30 * day, expired],
  ["one calendar month (31 days)", 31 * day, expired],
  ["one year", 365 * day, expired]
]) {
  test("idle session at " + name, async t => {
    const result = await fixture(t)(offset);
    t.diagnostic("HTTP " + result.join(" -> "));
    assert.deepEqual(result, expected);
  });
}

test("successful rotations keep the same session active through day 31 and day 365", async t => {
  const open = fixture(t);
  for (const d of [14, 28, 31, ...Array.from({ length: 23 }, (_, i) => 45 + 14 * i), 365]) {
    const result = await open(d * day);
    assert.deepEqual(result, renewed, "day " + d);
    if ([31, 365].includes(d)) t.diagnostic("day " + d + " HTTP " + result.join(" -> "));
  }
});

test("expiry moves with the last successful rotation", async t => {
  const open = fixture(t);
  assert.deepEqual(await open(day), renewed);
  assert.deepEqual(await open(31 * day), expired);
});
