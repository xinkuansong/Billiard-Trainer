// Persist a real session for locally seeded integration accounts.
const User = require('../../src/models/User');
const { issueSession } = require('../../src/services/authSessions');
module.exports = async function testAccessToken(userID) {
  const { accessToken, session } = issueSession(String(userID));
  await User.updateOne({ _id:userID }, { $push:{ authSessions:session } });
  return accessToken;
};
