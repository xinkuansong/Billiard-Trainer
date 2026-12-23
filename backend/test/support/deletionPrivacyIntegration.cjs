// Synthetic accounts only. Never use an application URI, real Apple endpoint or live backup.
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { once } = require("node:events");
const { randomBytes } = require("node:crypto");
const path = require("node:path");
const fs = require("node:fs/promises");
const os = require("node:os");
const mongoose = require("mongoose");
const runtime = path.resolve(__dirname, "../../../output/custom-formation-sync-20261019/runtime/node_modules/mongodb-memory-server");
process.env.MONGOMS_RUNTIME_DOWNLOAD = "false";
const { MongoMemoryReplSet } = require(runtime);

test("pending deletion minimizes data, retry and restore respect ownership", async t => {
  const binary = path.join(runtime, "mongodb-binaries/mongod-arm64-darwin-7.0.24");
  await fs.access(binary);
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), "cuephys-deletion-"));
  const avatars = path.join(dir, "avatars");
  Object.assign(process.env, {
    NODE_ENV: "test", AVATAR_STORAGE_DIR: avatars,
    JWT_SECRET: randomBytes(32).toString("hex"), JWT_REFRESH_SECRET: randomBytes(32).toString("hex"),
    DELETION_CHECKPOINT_DIR: path.join(dir, "checkpoints"),
  });
  const ledger = require("../../src/services/deletionLedger");
  const deletion = require("../../src/services/accountDeletion");
  const { writeAvatar, readAvatar } = require("../../src/services/avatarStorage");
  const { ageDistribution } = require("../../src/scripts/ageDistribution");
  const User = require("../../src/models/User");
  const Training = require("../../src/models/TrainingSession");
  const Angle = require("../../src/models/AngleTest");
  const { CustomFormation, FormationChange } = require("../../src/models/CustomFormation");
  const owned = [Training, Angle, CustomFormation, FormationChange];
  const token = require("./testSession");
  let server, mongo;
  t.after(async () => {
    if (server) await new Promise(resolve => server.close(resolve));
    await ledger.closeLedger();
    await mongoose.disconnect();
    if (mongo) await mongo.stop();
    await fs.rm(dir, { recursive: true, force: true });
  });
  mongo = await MongoMemoryReplSet.create({
    binary: { systemBinary: binary, version: "7.0.24" },
    replSet: { count: 1, ip: "127.0.0.1", storageEngine: "wiredTiger" },
    instanceOpts: [{ args: ["--wiredTigerCacheSizeGB", "0.25"] }],
  });
  await mongoose.connect(mongo.getUri("privacy_test"));
  process.env.DELETION_LEDGER_URI = mongo.getUri("privacy_deletions");
  await fs.mkdir(process.env.DELETION_CHECKPOINT_DIR);
  await ledger.initializeLedger();
  await Promise.all([User, ...owned].map(m => m.init()));
  let offline = true;
  const revocations = [];
  t.mock.method(require("../../src/services/appleGrant"), "revoke", async (_, subject) => {
    revocations.push(subject);
    if (offline) throw new Error("synthetic outage");
  });
  const { createApp, listenForAPI } = require("../../src/app");
  server = listenForAPI(createApp(), 0, "production");
  await once(server, "listening");
  const call = (key, route = "/user/profile", method = "GET") =>
    fetch("http://127.0.0.1:" + server.address().port + route, {
      method, headers: { Authorization: "Bearer " + key },
    });

  async function seed(subject, byte) {
    const user = await User.create({
      provider: "apple", appleUserId: subject, appleGrant: "fixture", wechatIdentity: "fixture-" + subject,
      ageBand: "18-24", ageSurveyLogin: true, birthDate: "2005-01-01",
      email: subject + "@example.invalid", displayName: subject, avatarRevision: 1,
    });
    const key = await token(user._id);
    const photo = Buffer.from([255,216,byte,255,217]);
    await writeAvatar(avatars, user.id, 1, photo);
    const common = { userId: user._id, clientId: "same", date: new Date() };
    await Training.create({ ...common, note: "fixture" });
    await Angle.create({ ...common, actualAngle: 10, userAngle: 9, pocketType: "side" });
    await CustomFormation.create({ ...common, revision: 1, deleted: false, schemaVersion: 1, modifiedAt: common.date });
    await FormationChange.create({ ...common, sequence: 1, operationId: "same", digest: "fixture", record: { revision: 1 } });
    return { id: user.id, key, photo };
  }
  const a = await seed("a", 1), b = await seed("b", 2);
  const snapshot = await User.collection.findOne({ _id: new mongoose.Types.ObjectId(a.id) });
  const data = await Promise.all(owned.map(m => m.findOne({ userId: a.id }).lean()));
  async function verifyIsolation() {
    assert.equal((await call(a.key)).status, 401);
    assert.equal((await call(b.key)).status, 200);
    for (const model of owned) {
      assert.equal(await model.countDocuments({ userId: a.id }), 0);
      assert.equal(await model.countDocuments({ userId: b.id }), 1);
    }
    await assert.rejects(readAvatar(avatars, a.id, 1), { code: "ENOENT" });
    assert.deepEqual(await readAvatar(avatars, b.id, 1), b.photo);
    assert.equal((await ageDistribution()).answered, 1);
  }

  assert.equal((await ageDistribution()).answered, 2);
  assert.equal((await call(a.key)).status, 200);
  const response = await call(a.key, "/user/account", "DELETE");
  assert.equal(response.status, 202);
  assert.equal((await response.json()).appleRevocation, "pending");
  const frozen = await User.collection.findOne({ _id: snapshot._id });
  assert.equal(frozen.deletionPending, true);
  assert.equal(frozen.appleGrant, "fixture");
  assert.equal((await ledger.readDeletions()).get(a.id), "requested");
  await verifyIsolation();
  const removed = ["ageBand", "ageSurveyLogin", "birthDate", "email", "displayName", "avatarRevision", "authSessions"];
  assert.deepEqual(removed.filter(k => Object.hasOwn(frozen, k)), []);
  offline = false;
  await User.updateOne({ _id: a.id }, { $set: { appleRevokeLeaseUntil: new Date(0) } });
  await deletion.resumePendingDeletions(avatars);
  assert.equal(await User.exists({ _id: a.id }), null);
  assert.equal((await ledger.readDeletions()).get(a.id), "completed");
  await verifyIsolation();

  // Replay a pre-deletion snapshot while retaining the independent ledger.
  await User.collection.insertOne(snapshot);
  for (const [index, model] of owned.entries()) await model.collection.insertOne(data[index]);
  await writeAvatar(avatars, a.id, 1, a.photo);
  await deletion.reconcileRestoredAccounts(avatars);
  await deletion.reconcileRestoredAccounts(avatars);
  assert.equal(await User.exists({ _id: a.id }), null);
  assert.deepEqual(revocations, ["a", "a"]);
  await verifyIsolation();
});
