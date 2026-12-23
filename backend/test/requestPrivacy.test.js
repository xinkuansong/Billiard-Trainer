const assert = require("node:assert/strict");
const { once } = require("node:events");
const { test } = require("node:test");
const { createApp, listenForAPI } = require("../src/app");

test("private API errors never allow caching, including authorization rejections", async t => {
  const server = createApp().listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  const base = "http://127.0.0.1:" + server.address().port;
  for (const path of ["/user/profile", "/user/avatar?v=1", "/training-sessions", "/angle-tests", "/custom-formations"]) {
    const response = await fetch(base + path);
    assert.equal(response.status, 401, path);
    assert.equal(response.headers.get("cache-control"), "no-store", path);
  }
  const login = await fetch(base + "/auth/login-apple", {
    method: "POST", headers: { "content-type": "application/json" }, body: "{}",
  });
  assert.equal(login.status, 403);
  assert.equal(login.headers.get("cache-control"), "no-store");
  assert.equal((await fetch(base + "/health")).headers.get("cache-control"), null);
});

test("two accounts with the same avatar revision get uncached, distinct profile and image responses", async t => {
  const fs = require("node:fs/promises");
  const path = require("node:path");
  const config = require("../src/config");
  const User = require("../src/models/User");
  const { signAccessToken } = require("../src/utils/jwt");
  const { writeAvatar } = require("../src/services/avatarStorage");
  const dir = await fs.mkdtemp(path.join(require("node:os").tmpdir(), "cuephys-avatar-"));
  const previous = { avatarStorageDir: config.avatarStorageDir, jwtSecret: config.jwtSecret };
  t.after(async () => {
    Object.assign(config, previous);
    await fs.rm(dir, { recursive: true, force: true });
  });
  config.avatarStorageDir = dir;
  config.jwtSecret = "test-only-private-response-isolation";
  t.mock.method(User, "exists", async () => true);
  t.mock.method(User, "findOne", ({ _id }) => ({
    select: () => ({ lean: async () => ({ _id, avatarRevision: 1 }) }),
  }));
  const server = createApp().listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  const base = "http://127.0.0.1:" + server.address().port;
  for (const index of [1, 2]) {
    const id = String(index).repeat(24);
    const headers = { authorization: "Bearer " + signAccessToken(id) };
    const bytes = Buffer.from([0xff, 0xd8, index, 0xff, 0xd9]);
    await writeAvatar(dir, id, 1, bytes);
    const avatar = await fetch(base + "/user/avatar?v=1", { headers });
    assert.equal(avatar.status, 200);
    assert.deepEqual(Buffer.from(await avatar.arrayBuffer()), bytes);
    assert.equal(avatar.headers.get("cache-control"), "no-store");
    const profile = await fetch(base + "/user/profile", { headers });
    assert.equal(profile.status, 200);
    assert.equal((await profile.json()).id, id);
    assert.equal(profile.headers.get("cache-control"), "no-store");
  }
});

test("production API binds only to IPv4 loopback", async t => {
  const server = listenForAPI(createApp(), 0, "production");
  t.after(() => server.close());
  await once(server, "listening");
  assert.equal(server.address().address, "127.0.0.1");
  const response = await fetch("http://127.0.0.1:" + server.address().port + "/health");
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { status: "ok" });
});

test("request errors keep status but expose no body, path, query, header or exception", async t => {
  const logs = [];
  t.mock.method(console, "error", (...args) => logs.push(args));
  const server = createApp().listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  const base = "http://127.0.0.1:" + server.address().port;
  for (const [body, status] of [
    ['{"displayName":"PRIVATE_BODY",bad}', 400],
    ['{"displayName":"PRIVATE_BODY","extra":"' + "a".repeat(2 ** 21) + '"}', 413],
  ]) {
    const response = await fetch(base + "/PRIVATE_PATH?q=PRIVATE_QUERY", {
      method: "POST", body, headers: { "content-type": "application/json", authorization: "Bearer PRIVATE_HEADER" },
    });
    assert.equal(response.status, status);
    assert.deepEqual(await response.json(), { message: status === 413 ? "请求内容过大" : "请求格式无效" });
    assert.deepEqual(logs.pop(), [{ event: "api-request-failed", status }]);
    assert.equal(logs.length, 0);
  }
  const response = await fetch(base + "/auth/login-apple", {
    method: "POST", body: "{}", headers: { "content-type": "application/json" },
  });
  assert.equal(response.status, 403);
  assert.equal((await response.json()).code, "AGE_CONFIRMATION_REQUIRED");

  const Drill = require("../src/models/Drill");
  t.mock.method(Drill, "find", () => { throw new Error("PRIVATE_DATABASE_DETAIL"); });
  const failed = await fetch(base + "/drills");
  assert.equal(failed.status, 500);
  assert.equal(failed.headers.get("cache-control"), "no-store");
  assert.deepEqual(await failed.json(), { message: "服务暂时不可用，请稍后重试" });
  assert.deepEqual(logs, [[{ event: "api-request-failed", status: 500 }]]);
});

test("unknown routes never reflect the path or cache the error", async t => {
  const server = createApp().listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  for (const [method, path] of [["GET", "/PRIVATE_PATH"], ["POST", "/auth/PRIVATE_PATH"]]) {
    const response = await fetch("http://127.0.0.1:" + server.address().port + path + "?q=PRIVATE_QUERY", { method });
    assert.equal(response.status, 404);
    const body = await response.text();
    assert.doesNotMatch(body, /PRIVATE_/);
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.deepEqual(JSON.parse(body), { message: "请求的内容不存在" });
  }
});
