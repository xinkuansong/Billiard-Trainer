const { createRequire } = require('node:module');
const { randomUUID } = require('node:crypto');
const fs = require('node:fs');
const assert = require('node:assert/strict');
const req = createRequire(process.cwd() + '/package.json');
req('dotenv').config(); process.env.NODE_ENV = 'production';
const config = req('./src/config');
const mongoose = req('mongoose');
const User = req('./src/models/User');
const statePath = '/root/auth-sessions-20261211/native-fixture-state.json';
(async () => {
  await mongoose.connect(config.mongodbUri);
  try {
    if (process.argv[2] === 'cleanup') {
      const state = JSON.parse(fs.readFileSync(statePath));
      const result = await User.deleteOne({ _id: state.accountID, appleUserId: state.identity });
      assert.equal(await User.countDocuments({ _id: state.accountID }), 0);
      fs.unlinkSync(statePath);
      console.log(JSON.stringify({ cleanup: 'verified', deleted: result.deletedCount }));
      return;
    }
    assert.equal(process.argv[2], 'seed');
    assert.ok(!fs.existsSync(statePath));
    const identity = `native-auth-smoke-${randomUUID()}`;
    const user = await User.create({ provider: 'apple', appleUserId: identity });
    fs.writeFileSync(statePath, JSON.stringify({ accountID: user.id, identity }), { mode: 0o600 });
    req('apple-signin-auth').verifyIdToken = async token => {
      assert.equal(token, identity); return { sub: identity };
    };
    const server = req('./src/app').createApp().listen(0, '127.0.0.1');
    await new Promise(resolve => server.once('listening', resolve));
    try {
      const devices = {};
      for (const udid of process.argv.slice(3)) {
        const r = await fetch(`http://127.0.0.1:${server.address().port}/auth/login-apple`, {
          method: 'POST', headers: { 'Content-Type':'application/json' },
          body: JSON.stringify({ identityToken: identity, age14Confirmed: true, createIfMissing: false })
        });
        assert.equal(r.status, 200);
        const pair = await r.json();
        const sid = req('./src/utils/jwt').verifyRefreshToken(pair.refreshToken).sid;
        devices[udid] = { refreshToken: pair.refreshToken,
          accessToken: req('jsonwebtoken').sign({ sub: user.id, sid, age14: true }, config.jwtSecret, { expiresIn: -1 }) };
      }
      // Caller captures stdout directly into a protected temporary file; never display it.
      process.stdout.write(JSON.stringify({ accountID: user.id, devices }));
    } finally { await new Promise(resolve => server.close(resolve)); }
  } finally { await mongoose.disconnect(); }
})().catch(e => { console.error(e.name); process.exitCode = 1; });
