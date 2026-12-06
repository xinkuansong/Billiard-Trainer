const assert = require("node:assert/strict");
const test = require("node:test");
const { wechatIdentity } = require("../src/services/wechatLogin");

function configured(t) {
  const values = {
    WECHAT_LOGIN_ENABLED: "true",
    WECHAT_APP_ID: "wx1234567890abcdef",
    WECHAT_APP_SECRET: "0123456789abcdef0123456789abcdef",
  };
  const previous = Object.fromEntries(Object.keys(values).map(key => [key, process.env[key]]));
  Object.assign(process.env, values);
  t.after(() => {
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
  });
  return values;
}

test("WeChat exchange fails closed when approval-gated login is disabled", async t => {
  configured(t);
  const fetch = t.mock.method(globalThis, "fetch", async () => { throw new Error("unexpected request"); });
  process.env.WECHAT_LOGIN_ENABLED = "false";
  await assert.rejects(
    () => wechatIdentity("fixture-code"),
    error => error?.status === 503 && error.message === "微信登录服务暂不可用"
  );
  assert.equal(fetch.mock.callCount(), 0);
});

test("WeChat exchanges the single-use code with the configured mobile app", async t => {
  const values = configured(t);
  const fetch = t.mock.method(globalThis, "fetch", async (url, options) => {
    assert.equal(url.origin + url.pathname, "https://api.weixin.qq.com/sns/oauth2/access_token");
    assert.deepEqual(Object.fromEntries(url.searchParams), {
      appid: values.WECHAT_APP_ID, secret: values.WECHAT_APP_SECRET,
      code: "one-use-code", grant_type: "authorization_code",
    });
    assert.equal(options.redirect, "error");
    assert.ok(options.signal instanceof AbortSignal);
    return Response.json({ openid: "valid_open-id", access_token: "provider-private-token", unionid: "not-the-account-key" });
  });
  assert.equal(await wechatIdentity("one-use-code"), values.WECHAT_APP_ID + ":valid_open-id");
  assert.equal(fetch.mock.callCount(), 1);
});

test("WeChat rejects invalid codes before contacting the provider", async t => {
  configured(t);
  const fetch = t.mock.method(globalThis, "fetch", async () => { throw new Error("unexpected request"); });
  for (const code of [undefined, null, 123, {}, "", "  ", "a".repeat(1025)]) {
    await assert.rejects(() => wechatIdentity(code), error => error.status === 400);
  }
  assert.equal(fetch.mock.callCount(), 0);
});

test("WeChat refuses missing credentials without sending a request", async t => {
  const values = configured(t);
  const fetch = t.mock.method(globalThis, "fetch", async () => { throw new Error("unexpected request"); });
  for (const key of ["WECHAT_APP_ID", "WECHAT_APP_SECRET"]) {
    delete process.env[key];
    await assert.rejects(() => wechatIdentity("valid-code"), error => error.status === 503);
    process.env[key] = values[key];
  }
  assert.equal(fetch.mock.callCount(), 0);
});

test("WeChat invalid, consumed and expired codes request fresh authorization", async t => {
  configured(t);
  for (const errcode of [40029, 40163, 42003]) {
    const fetch = t.mock.method(globalThis, "fetch", async () => Response.json({ errcode }));
    await assert.rejects(() => wechatIdentity("used-code"), error => error.status === 401);
    assert.equal(fetch.mock.callCount(), 1, "single-use codes must not be retried automatically");
    fetch.mock.restore();
  }
});

test("WeChat rejects provider errors, malformed identities and missing tokens", async t => {
  configured(t);
  for (const body of [null, {}, { errcode: 40013 }, { openid: "valid" },
    { openid: "bad/identity", access_token: "token" },
    { openid: "a".repeat(129), access_token: "token" },
    { openid: "valid", access_token: "" }]) {
    const fetch = t.mock.method(globalThis, "fetch", async () => Response.json(body));
    await assert.rejects(() => wechatIdentity("valid-code"), error => error.status === 503);
    fetch.mock.restore();
  }
});

test("WeChat upstream failures never expose credentials, codes or responses", async t => {
  configured(t);
  const privateText = "PRIVATE-provider-url-secret-code-token";
  const responses = [
    async () => { throw new Error(privateText); },
    async () => new Response(privateText, { status: 502 }),
    async () => new Response(privateText, { status: 200 }),
    async () => Response.json({ errcode: 40013, errmsg: privateText }),
  ];
  for (const respond of responses) {
    const fetch = t.mock.method(globalThis, "fetch", respond);
    await assert.rejects(() => wechatIdentity(privateText), error =>
      error.status === 503 && error.message === "微信登录服务暂不可用" && !error.stack.includes(privateText));
    assert.equal(fetch.mock.callCount(), 1);
    fetch.mock.restore();
  }
});

test("WeChat provider timeout returns a retryable error without retrying the code", async t => {
  configured(t);
  const timeout = t.mock.method(AbortSignal, "timeout", () => AbortSignal.abort(new DOMException("timeout", "TimeoutError")));
  const fetch = t.mock.method(globalThis, "fetch", async (_, { signal }) => {
    signal.throwIfAborted();
    throw new Error("request should already be aborted");
  });
  await assert.rejects(() => wechatIdentity("valid-code"), error => error.status === 503);
  assert.equal(timeout.mock.calls[0].arguments[0], 8000);
  assert.equal(fetch.mock.callCount(), 1);
});
