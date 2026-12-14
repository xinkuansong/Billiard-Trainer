const { createHash, randomUUID } = require("node:crypto");
const { signAccessToken, signRefreshToken, verifyRefreshToken } = require("../utils/jwt");

const hashToken = token => createHash("sha256").update(token).digest("hex");
const validSessionID = value => typeof value === "string" && /^[0-9a-f-]{36}$/i.test(value);

function issueSession(userID, sessionID = randomUUID()) {
  const refreshToken = signRefreshToken(userID, sessionID);
  return {
    accessToken: signAccessToken(userID, sessionID), refreshToken,
    session: { id: sessionID, refreshHash: hashToken(refreshToken),
      expiresAt: new Date(verifyRefreshToken(refreshToken).exp * 1000) },
  };
}

// One element must satisfy all predicates; separate dotted fields could match different devices.
function sessionFilter(payload, refreshToken) {
  if (payload.sid === undefined) return refreshToken
    ? { refreshToken } : { refreshToken: { $exists: true, $ne: null } };
  if (!validSessionID(payload.sid)) throw Object.assign(new Error("登录会话无效"), { status: 401 });
  return { authSessions: { $elemMatch: { id: payload.sid, expiresAt: { $gt: new Date() },
    ...(refreshToken ? { refreshHash: hashToken(refreshToken) } : {}) } } };
}

module.exports = { issueSession, sessionFilter, validSessionID };
