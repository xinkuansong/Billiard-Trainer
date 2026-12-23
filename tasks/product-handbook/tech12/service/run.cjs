// Run from a disposable folder. No HTTP, identity provider or MongoDB.
const fs = require('node:fs'), path = require('node:path'), assert = require('node:assert/strict')
const root = path.resolve(__dirname,'../../../..')
const app = require('node:module').createRequire(path.join(root,'backend/package.json'))
const mongoose = app('mongoose')
const User = app('./src/models/User')
const {CustomFormation,FormationChange} = app('./src/models/CustomFormation')
const {changes,mutate,validateMutation} = app('./src/services/customFormation')
const {serialize,deserialize} = app('bson')
const users = {A:new mongoose.Types.ObjectId(),B:new mongoose.Types.ObjectId()}
const sequence = new Map([[users.A,0],[users.B,0]])
const rows = [], history = []
const one = data => filter => ({session:()=>({lean:()=>data.find(r=>Object.entries(filter).every(([key,value])=>String(r[key])===String(value)))})})
mongoose.connection.transaction = fn=>fn({})
User.findOneAndUpdate = ({_id},{$inc})=>({lean:()=>{
    sequence.set(_id,sequence.get(_id)+$inc.formationSequence)
    return {formationSequence:sequence.get(_id)}
}})
User.findOne = ({_id})=>({lean:()=>({formationSequence:sequence.get(_id)})})
CustomFormation.findOne = one(rows)
FormationChange.findOne = one(history)
async function store(model,doc){
    const value = new model(doc)
    await value.validate()
    return deserialize(serialize(value.toObject()))
}
CustomFormation.updateOne = async(filter,{$set})=>{
    const row = await store(CustomFormation,{...filter,...$set})
    const current = one(rows)(filter).session().lean()
    if(current) rows[rows.indexOf(current)] = row
    else rows.push(row)
}
FormationChange.create = async ([doc])=>history.push(await store(FormationChange,doc))
FormationChange.find = ({userId,sequence:s})=>({sort:()=>({limit:n=>({lean:()=>history.filter(r=>r.userId.equals(userId)&&r.sequence>s.$gt&&r.sequence<=s.$lte).slice(0,n)})})})
const lines = (file,start=1,end)=>fs.readFileSync(path.join(root,'CuePhys',file+'.swift'),'utf8').split('\n').slice(start-1,end).join('\n')
const service = (name,...range)=>lines('Data/Services/'+name,...range)
const formation = (name,...range)=>lines('Features/CustomFormationPractice/CustomFormation'+name,...range)
const source = ['import Foundation','import CryptoKit',service('APIClient',62,88),service('APIClient',128,129),service('APIClient',132,133),
  service('DrillContentService',354,357),lines('Core/PositionPlay/PositionPlayModels',15,77),
  'enum AngleSceneCalculator {',...lines('Core/Scene/AngleSceneCalculator').split('\n').filter(l=>/static let inner(Length|Width):/.test(l)),'}',
  formation('Session',342,345),'}',formation('Session',348,356),'}',formation('Library',4,98),
  service('CustomFormationStore',70),service('CustomFormationSyncService',1,17),service('CustomFormationSyncService',32),
  fs.readFileSync(path.join(__dirname,'probe.swift'),'utf8')].join('\n')
const scratch = fs.mkdtempSync(path.join(require('node:os').tmpdir(),'tech12-parity-'))
let initial, replay=false, conflict=false, pulls=0
async function run(){
    const child = require('node:child_process').spawn('/usr/bin/swift',['-module-cache-path',path.join(require('node:os').tmpdir(),'tech12-parity-cache'),'-e',source],{cwd:scratch,stdio:['pipe','pipe','inherit']})
    const exit = new Promise(resolve=>child.once('exit',resolve))
    for await(const line of require('node:readline').createInterface({input:child.stdout})){
        const {owner,method,id,body,query} = JSON.parse(line)
        const user = users[owner]
        assert(user)
        if(method==='get'){
            pulls++
            child.stdin.write(JSON.stringify(await changes(user,query))+'\n')
            continue
        }
        if(owner==='B') body.operationId=initial.operationId // force collision across synthetic accounts
        const result = await mutate(user,validateMutation(id,body,method==='delete'))
        if(!initial){
            assert.equal(history.length,1)
            assert.equal(result.record.revision,1)
            initial=body
            child.stdin.write('DROP\n')
            continue
        }
        if(owner==='A' && body.operationId===initial.operationId){
            assert.deepEqual(body,initial)
            assert.equal(result.record.revision,1)
            assert.equal(rows.find(r=>r.userId.equals(user)).revision,2)
            replay=true
        }
        if(result.conflict) {
            assert.equal(body.baseRevision,2)
            assert.equal(result.record.revision,3)
            conflict=true
        }
        child.stdin.write(JSON.stringify(result)+'\n')
    }
    assert.equal(await exit,0)
    assert(replay && conflict)
    assert.equal(rows.length,3)
    assert.equal(history.length,6)
    console.log('PASS Swift repository + sync service / Node service + Mongoose validation / in-memory BSON')
    console.log('PASS dropped rev1, peer rev2, delayed receipt rev1, conflict 2 vs 3, uploaded copy, tombstone rev4')
    console.log('PASS same clientId and operationId across accounts, drawing present/absent, ISO date .875 -> .000')
    console.log({pulls,rows:rows.length,changes:history.length,sequences:[...sequence.values()]})
}
run().catch(e=>{console.error(e);process.exit(1)})
