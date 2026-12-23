// Offline adapter. Run the actual service methods with SQLite replacing MongoDB IO.
const { DatabaseSync } = require("node:sqlite");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const app = require("node:module").createRequire(require("node:path").resolve(__dirname,"../../../../backend/package.json"));
const mongoose = app("mongoose");
const User = app("./src/models/User");
const { CustomFormation, FormationChange } = app("./src/models/CustomFormation");
const { saveSyncRecord } = app("./src/services/syncRecord");
const { validateMutation, mutate } = app("./src/services/customFormation");
const db = new DatabaseSync("relay.sqlite");
db.exec("CREATE TABLE IF NOT EXISTS rows(kind TEXT,owner TEXT,id TEXT,data TEXT,PRIMARY KEY(kind,owner,id))");
const owner = "000000000000000000000001";
const read = path => JSON.parse(fs.readFileSync(path));
const put = (kind,id,data) => db.prepare("INSERT OR REPLACE INTO rows VALUES(?,?,?,?)").run(kind,owner,id,JSON.stringify(data));
const get = (kind,id) => JSON.parse(db.prepare("SELECT data FROM rows WHERE kind=? AND owner=? AND id=?").get(kind,owner,id)?.data ?? "null");
const rows = kind => db.prepare("SELECT data FROM rows WHERE kind=? AND owner=?").all(kind,owner).map(r=>JSON.parse(r.data));
mongoose.connection.transaction = async fn => {
    db.exec("BEGIN");
    try { const value = await fn({}); db.exec("COMMIT"); return value; }
    catch (e) { db.exec("ROLLBACK"); throw e; }
};
User.findOneAndUpdate = filter => {
    assert.equal(filter._id,owner);
    return {lean:()=>({formationSequence:rows("change").length+1})};
};
const retry = process.argv[2] === "retry";
async function main() {
    for (const [kind,file,count] of [["TrainingSession","sessions",2],["AngleTest","answers",1]]) {
        const Model = app("./src/models/"+kind);
        Model.findOne = filter => ({session:()=>{
            assert.equal(filter.userId,owner);
            const row = get(kind,filter.clientId);
            return row && Model.hydrate(row);
        }});
        Model.prototype.save = async function() {
            await this.validate();
            put(kind,this.clientId,this.toObject());
        };
        for (const input of read(file)) {
            const previous = get(kind,input.clientId);
            const result = await saveSyncRecord(Model,owner,input);
            assert.equal(result.status,retry ? 200 : 201);
            if (retry) assert.equal(get(kind,input.clientId)._id,previous._id);
        }
        assert.equal(rows(kind).length,count);
        if (retry) fs.writeFileSync(file+".out",JSON.stringify(rows(kind)));
    }
    for (const [Model,kind,key] of [[FormationChange,"change","operationId"],[CustomFormation,"template","clientId"]]) {
        Model.findOne = filter => ({session:()=>({lean:()=>get(kind,filter[key])})});
    }
    CustomFormation.updateOne = async (filter,update) => {
        const doc = new CustomFormation({userId:owner,...update.$set});
        await doc.validate(); put("template",doc.clientId,doc);
    };
    FormationChange.create = async ([input]) => {
        const doc = new FormationChange(input);
        await doc.validate(); put("change",doc.operationId,doc);
    };
    const template = read("template");
    const body = {template,baseRevision:0,schemaVersion:1,operationId:"00000000-0000-4000-8000-000000000001"};
    const apply = data => mutate(owner,validateMutation(template.id,data,false));
    const result = await apply(body);
    assert.equal(result.conflict,false);
    assert.equal(result.record.revision,1);
    assert.equal(rows("change").length,1);
    assert.equal(rows("template").length,1);
    assert.deepEqual(result.record.template,template);
    if (retry) {
        await assert.rejects(apply({...body,template:{...template,name:"changed"}}),{status:409});
        const bad = structuredClone(body);
        bad.template.drawing.lines[0].start = body.operationId;
        assert.throws(()=>validateMutation(template.id,bad,false),{status:422});
        fs.writeFileSync("template.out",JSON.stringify(result.record.template));
    }
    console.log("PASS SQLite service adapter",retry ? "200 x3, template receipt replay, 409/422" : "201 x3, template rev1, no response delivered");
}
main().catch(e=>{console.error(e);process.exitCode=1;});
