// Explicit production diagnostic: run on the server from the backend directory.
// Only synthetic accounts created by this process are modified. Secrets/tokens stay in memory.
// Apple verification is substituted ONLY in this short-lived loopback probe process;
// the public PM2 service is never patched. All refresh/profile/logout checks use public HTTPS.
const assert = require('node:assert/strict');
const { createRequire } = require('node:module');
const { randomUUID } = require('node:crypto');
const req = createRequire(process.cwd() + '/package.json');
req('dotenv').config();
process.env.NODE_ENV = 'production';
assert.equal(req('./src/config/productionPreflight').productionPreflight(process.env).ok, true);
const mongoose = req('mongoose');
const config = req('./src/config');
const User = req('./src/models/User');
const jwt = req('./src/utils/jwt');
const prefix = `auth-smoke-${randomUUID()}`;
const identities = new Set();
const created = [];
const checks = [];
let server;
const publicBase = 'https://api.cuephys.com';
const call = async (base, route, method = 'GET', body, token) => {
  const r = await fetch(base + route, { method, signal: AbortSignal.timeout(15000),
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...(body ? { body: JSON.stringify(body) } : {}) });
  return { status: r.status, body: await r.json() };
};
const ok = (name) => { checks.push(name); console.log(JSON.stringify({ check: name, passed: true })); };
const profile = t => call(publicBase, '/user/profile', 'GET', undefined, t);
const refresh = t => call(publicBase, '/auth/refresh', 'POST', { refreshToken: t });
const logout = pair => call(publicBase, '/auth/logout', 'DELETE', { refreshToken: pair.refreshToken }, pair.accessToken);

(async () => {
  try {
    await mongoose.connect(config.mongodbUri);
    assert.equal((await call(publicBase, '/health')).status, 200);
    ok('public HTTPS health');
    req('apple-signin-auth').verifyIdToken = async token => {
      assert.ok(identities.has(token), 'Probe refuses non-fixture identity');
      return { sub: token };
    };
    server = req('./src/app').createApp().listen(0, '127.0.0.1');
    await new Promise(resolve => server.once('listening', resolve));
    const probeBase = `http://127.0.0.1:${server.address().port}`;
    const fixture = async suffix => {
      const identity = `${prefix}-${suffix}`;
      identities.add(identity);
      const u = await User.create({ provider: 'apple', appleUserId: identity });
      created.push(u._id);
      return { user: u, login: async () => {
        const r = await call(probeBase, '/auth/login-apple', 'POST',
          { identityToken: identity, age14Confirmed: true, createIfMissing: false });
        assert.equal(r.status, 200, 'Deployed login route failed');
        assert.equal(r.body.user.id, u.id);
        return r.body;
      } };
    };
    const { user, login } = await fixture('devices');
    const a = await login(); const b = await login();
    assert.notEqual(jwt.verifyRefreshToken(a.refreshToken).sid, jwt.verifyRefreshToken(b.refreshToken).sid);
    assert.equal((await profile(a.accessToken)).status, 200);
    assert.equal((await profile(b.accessToken)).status, 200);
    const rows = (await User.findById(user.id)).authSessions;
    assert.equal(rows.length, 2);
    assert.ok(rows.every(s => /^[a-f0-9]{64}$/.test(s.refreshHash)));
    ok('two deployed login calls create independent hashed sessions');
    const [ra, rb] = await Promise.all([refresh(a.refreshToken), refresh(b.refreshToken)]);
    assert.equal(ra.status, 200); assert.equal(rb.status, 200);
    assert.equal((await profile(ra.body.accessToken)).status, 200);
    assert.equal((await profile(rb.body.accessToken)).status, 200);
    ok('two clients refresh independently over public HTTPS');
    const races = await Promise.all(Array.from({ length: 4 }, () => refresh(ra.body.refreshToken)));
    assert.equal(races.filter(r => r.status === 200).length, 1);
    assert.equal(races.filter(r => r.status === 401).length, 3);
    const winner = races.find(r => r.status === 200).body;
    assert.equal((await profile(rb.body.accessToken)).status, 200);
    ok('one refresh winner without invalidating other device');
    assert.equal((await logout(winner)).status, 200);
    assert.equal((await profile(winner.accessToken)).status, 401);
    assert.equal((await refresh(winner.refreshToken)).status, 401);
    assert.equal((await profile(rb.body.accessToken)).status, 200);
    const b2 = await refresh(rb.body.refreshToken); assert.equal(b2.status, 200);
    ok('device A logout revokes A only');
    const a2 = await login();
    assert.equal((await profile(b2.body.accessToken)).status, 200);
    await logout(winner); // A delayed old logout must not revoke the new login.
    assert.equal((await profile(a2.accessToken)).status, 200);
    ok('relogin and delayed logout preserve new and other sessions');
    const sid = jwt.verifyRefreshToken(a2.refreshToken).sid;
    const expired = req('jsonwebtoken').sign({ sub: user.id, sid, age14: true }, config.jwtSecret, { expiresIn: -1 });
    const a3 = await refresh(a2.refreshToken); assert.equal(a3.status, 200);
    await logout({ accessToken: expired, refreshToken: a2.refreshToken });
    assert.equal((await refresh(a3.body.refreshToken)).status, 401);
    assert.equal((await profile(b2.body.accessToken)).status, 200);
    ok('expired access and rotated refresh can still logout own device');
    const legacy = await fixture('legacy');
    const oldRefresh = jwt.signRefreshToken(legacy.user.id), oldAccess = jwt.signAccessToken(legacy.user.id);
    await User.updateOne({ _id: legacy.user.id }, { $set: { refreshToken: oldRefresh } });
    const modern = await legacy.login();
    assert.equal((await profile(oldAccess)).status, 200);
    const upgraded = await refresh(oldRefresh); assert.equal(upgraded.status, 200);
    assert.equal((await refresh(oldRefresh)).status, 401);
    assert.equal((await profile(oldAccess)).status, 401);
    assert.equal((await profile(modern.accessToken)).status, 200);
    assert.equal((await profile(upgraded.body.accessToken)).status, 200);
    ok('legacy credentials migrate once alongside independent new login');
    // Invalid external identities must still be rejected by the unmodified public service.
    assert.equal((await call(publicBase, '/auth/login-apple', 'POST',
      { identityToken: `${prefix}-invalid`, age14Confirmed: true, createIfMissing: false })).status, 401);
    ok('public Apple verification remains enabled');
    console.log(JSON.stringify({ result: 'passed', checks: checks.length,
      boundary: 'Synthetic identities; real deployed login implementation, database and public HTTPS sessions. Not physical-device OAuth.' }));
  } finally {
    if (server) await new Promise(resolve => server.close(resolve));
    if (created.length) {
      const deleted = await User.deleteMany({ _id: { $in: created }, appleUserId: { $in: [...identities] } });
      assert.equal(deleted.deletedCount, created.length);
      assert.equal(await User.countDocuments({ _id: { $in: created } }), 0);
      console.log(JSON.stringify({ cleanup: 'verified', syntheticAccounts: created.length }));
    }
    await mongoose.disconnect();
  }
})().catch(error => { console.error(JSON.stringify({ result: 'failed', name: error.name, message: error.message })); process.exitCode = 1; });
