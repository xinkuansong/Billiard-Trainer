// Run only with the task-owned Mongo memory-server runtime; never connects to configured services.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const fs = require('node:fs/promises');
const { randomUUID } = require('node:crypto');
const { MongoMemoryReplSet } = require(path.join(process.env.AUTH_TEST_RUNTIME, 'node_modules/mongodb-memory-server'));
const mongoose = require('mongoose');
const apple = require('apple-signin-auth');
apple.verifyIdToken = async token => ({ sub: token });
const User = require('../../src/models/User');
const { issueSession } = require('../../src/services/authSessions');
const { signAccessToken, signRefreshToken } = require('../../src/utils/jwt');
const { createApp } = require('../../src/app');

test('real MongoDB auth session lifecycle', async t => {
  const mongo = await MongoMemoryReplSet.create({ replSet: { count: 1 }, instanceOpts: [{ args: ['--wiredTigerCacheSizeGB', '0.25'] }] });
  let server;
  try {
    await mongoose.connect(mongo.getUri('auth_sessions_test'));
    await User.init();
    process.env.DELETION_LEDGER_URI = mongo.getUri('auth_sessions_deletion_test');
    process.env.DELETION_CHECKPOINT_DIR = path.join(process.env.AUTH_TEST_WORK, 'checkpoints');
    await fs.mkdir(process.env.DELETION_CHECKPOINT_DIR);
    await require('../../src/services/deletionLedger').initializeLedger();
    server = createApp().listen(0, '127.0.0.1');
    await new Promise(resolve => server.once('listening', resolve));
    const base = `http://127.0.0.1:${server.address().port}`;
    const call = async (route, method = 'GET', body, token) => {
      const r = await fetch(base + route, { method, headers: { 'Content-Type':'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) }, ...(body ? { body: JSON.stringify(body) } : {}) });
      return { status: r.status, body: await r.json() };
    };
    const fixture = async () => {
      const identity = randomUUID();
      const user = await User.create({ provider:'apple', appleUserId:identity });
      const login = async () => {
        const r = await call('/auth/login-apple', 'POST', { identityToken:identity, age14Confirmed:true, createIfMissing:false });
        assert.equal(r.status, 200, JSON.stringify(r.body)); return r.body;
      };
      return { user, login };
    };
    const refresh = token => call('/auth/refresh', 'POST', { refreshToken: token });
    const profile = token => call('/user/profile', 'GET', undefined, token);
    const logout = token => call('/auth/logout', 'DELETE', undefined, token);
    await t.test('two logins refresh independently and logout revokes only its session', async () => {
      const { user, login } = await fixture(); const a = await login(), b = await login();
      const [ra, rb] = await Promise.all([refresh(a.refreshToken), refresh(b.refreshToken)]);
      assert.equal(ra.status, 200); assert.equal(rb.status, 200);
      const stored = await User.findById(user.id);
      assert.equal(stored.authSessions.length, 2);
      assert.ok(stored.authSessions.every(s => /^[a-f0-9]{64}$/.test(s.refreshHash)));
      assert.equal((await logout(ra.body.accessToken)).status, 200);
      assert.equal((await profile(ra.body.accessToken)).status, 401);
      assert.equal((await refresh(ra.body.refreshToken)).status, 401);
      assert.equal((await profile(rb.body.accessToken)).status, 200);
      assert.equal((await refresh(rb.body.refreshToken)).status, 200);
    });
    await t.test('expired access can logout with refresh, including a concurrent rotation', async () => {
      const { user, login } = await fixture(); const a = await login(), b = await login();
      const sid = require('../../src/utils/jwt').verifyRefreshToken(a.refreshToken).sid;
      const expired = require('jsonwebtoken').sign({ sub:user.id, sid, age14:true }, require('../../src/config').jwtSecret, { expiresIn:-1 });
      const rotated = await refresh(a.refreshToken); assert.equal(rotated.status, 200);
      assert.equal((await call('/auth/logout', 'DELETE', { refreshToken:a.refreshToken }, expired)).status, 200);
      assert.equal((await refresh(rotated.body.refreshToken)).status, 401);
      assert.equal((await profile(b.accessToken)).status, 200);
    });
    await t.test('single-use rotation has one atomic winner', async () => {
      const { login } = await fixture(); const a = await login();
      const results = await Promise.all(Array.from({ length: 6 }, () => refresh(a.refreshToken)));
      assert.equal(results.filter(r => r.status === 200).length, 1);
      assert.equal(results.filter(r => r.status === 401).length, 5);
      assert.equal((await refresh(results.find(r => r.status === 200).body.refreshToken)).status, 200);
    });
    await t.test('legacy refresh migrates once without disturbing new device', async () => {
      const { user, login } = await fixture();
      const legacy = signRefreshToken(user.id), oldAccess = signAccessToken(user.id);
      await User.updateOne({ _id:user.id }, { $set:{ refreshToken:legacy } });
      const b = await login(); assert.equal((await profile(oldAccess)).status, 200);
      const migrated = await refresh(legacy); assert.equal(migrated.status, 200);
      assert.equal((await refresh(legacy)).status, 401);
      assert.equal((await profile(oldAccess)).status, 401);
      await logout(oldAccess);
      assert.equal((await profile(migrated.body.accessToken)).status, 200);
      assert.equal((await refresh(b.refreshToken)).status, 200);
      assert.equal((await User.findById(user.id)).refreshToken, undefined);
    });
    await t.test('legacy logout leaves independently logged-in device active', async () => {
      const { user, login } = await fixture(); const legacy = signRefreshToken(user.id);
      await User.updateOne({ _id:user.id }, { $set:{ refreshToken:legacy } });
      const b = await login(); await logout(signAccessToken(user.id));
      assert.equal((await refresh(legacy)).status, 401);
      assert.equal((await profile(b.accessToken)).status, 200);
    });
    await t.test('binding rejects refresh from another session and revoked session', async () => {
      const { login } = await fixture(); const a = await login(), b = await login();
      const bind = (access, refreshToken) => call('/auth/bind-apple', 'POST', { identityToken:'unused', refreshToken }, access);
      assert.equal((await bind(a.accessToken, b.refreshToken)).status, 401);
      await logout(a.accessToken);
      assert.equal((await bind(a.accessToken, a.refreshToken)).status, 401);
      assert.equal((await profile(b.accessToken)).status, 200);
    });
    await t.test('expired session cannot access profile or rotate', async () => {
      const { user, login } = await fixture(); const a = await login();
      await User.updateOne({ _id:user.id }, { $set:{ 'authSessions.0.expiresAt':new Date(0) } });
      assert.equal((await profile(a.accessToken)).status, 401);
      assert.equal((await refresh(a.refreshToken)).status, 401);
      await login(); assert.equal((await User.findById(user.id)).authSessions.length, 1);
    });
    await t.test('account deletion revokes all sessions and old credentials', async () => {
      const user = await User.create({ provider:'wechat' });
      const a = issueSession(user.id), b = issueSession(user.id), legacy = signRefreshToken(user.id);
      await User.updateOne({ _id:user.id }, { $set:{ authSessions:[a.session,b.session], refreshToken:legacy } });
      assert.equal((await call('/user/account', 'DELETE', undefined, a.accessToken)).status, 200);
      for (const token of [a.refreshToken,b.refreshToken,legacy]) assert.equal((await refresh(token)).status, 401);
      assert.equal((await profile(b.accessToken)).status, 401);
      assert.equal(await User.findById(user.id), null);
      assert.equal((await call('/user/account', 'DELETE', undefined, a.accessToken)).status, 200);
    });
    await t.test('logged-out device cannot start account deletion', async () => {
      const { user, login } = await fixture(); const a = await login(), b = await login();
      await logout(a.accessToken);
      assert.equal((await call('/user/account', 'DELETE', undefined, a.accessToken)).status, 401);
      assert.ok(await User.findById(user.id));
      assert.equal((await profile(b.accessToken)).status, 200);
    });
  } finally {
    if (server) await new Promise(resolve => server.close(resolve));
    await mongoose.disconnect(); await mongo.stop();
  }
});
