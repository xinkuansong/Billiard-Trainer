let phase = CommandLine.arguments[1]
let version = Int(CommandLine.arguments[2])!
let interrupted = CommandLine.arguments[3] == "abrupt"
let legacy = CommandLine.arguments[4] == "legacy"
let store = URL(fileURLWithPath:"fixture.store")
let marker = store.appendingPathExtension("dose-v3-pending")
let names = ["drill_c001","drill_c013","drill_c026","drill_c056"]
let old = [6,6,2,12]
let expected = [6,3,1,4]
let list = URL(fileURLWithPath:"model.ids")
func seed() throws {
    let schema = version == 1 ? Schema(versionedSchema:QiuJiSchemaV1.self) : Schema(versionedSchema:QiuJiSchemaV2.self)
    let db = try ModelContainer(for:schema,configurations:[ModelConfiguration(schema:schema,url:store,cloudKitDatabase:.none)])
    let c = ModelContext(db)
    let p = QiuJiSchemaV2.CustomPlan(name:"fixture",sessionsPerWeek:3)
    c.insert(p)
    var ids = [p.id]
    for i in names.indices {
        let d = QiuJiSchemaV2.CustomPlanDrill(drillId:names[i],drillNameZh:"sample",sets:old[i],ballsPerSet:10,order:i)
        c.insert(d); p.drills.append(d); ids.append(d.id)
    }
    if version == 1 {
        let t = QiuJiSchemaV1.TrainingSession()
        let d = QiuJiSchemaV1.DrillEntry(drillId:names[0],drillNameZh:"sample")
        let s = QiuJiSchemaV1.DrillSet(setNumber:1,targetBalls:15,madeBalls:4)
        let a = QiuJiSchemaV1.AngleTestResult(actualAngle:45,userAngle:47,pocketType:"corner")
        c.insert(t); c.insert(d); d.session = t; c.insert(s); s.entry = d; c.insert(a)
        ids += [t.id,d.id,s.id,a.id]
    } else {
        let t = QiuJiSchemaV3.TrainingSession()
        let d = QiuJiSchemaV3.DrillEntry(drillId:names[0],drillNameZh:"sample")
        let s = QiuJiSchemaV3.DrillSet(setNumber:1,targetBalls:15,madeBalls:4)
        let a = QiuJiSchemaV3.AngleTestResult(actualAngle:45,userAngle:47,pocketType:"corner")
        let parent = QiuJiSchemaV3.TrainingSession(kind:"cognitive")
        a.sessionId = parent.id; c.insert(parent)
        c.insert(t); c.insert(d); d.session = t; c.insert(s); s.entry = d; c.insert(a)
        ids += [t.id,d.id,s.id,a.id,parent.id]
    }
    let q = QiuJiSchemaV3.SyncPendingItem(entityType:"TrainingSession",entityId:ids[5],operation:"create")
    c.insert(q); ids.append(q.id)
    try c.save()
    try JSONEncoder().encode(ids).write(to:list)
}
func verifyV7() throws {
    let db = try ModelContainerFactory.makeContainer(at:store)
    let c = ModelContext(db)
    let plans = try c.fetch(FetchDescriptor<CustomPlan>())
    precondition(plans.count == 1 && plans[0].ownerKey == "guest:fixture")
    let p = plans[0]
    let rows = p.drills.sorted{$0.order < $1.order}
    precondition(rows.map(\.drillId) == names)
    let actual = rows.map(\.roundsPerFormation)
    var target = interrupted && legacy ? old : expected
    if phase == "edited" { target[1] = 5 }
    precondition(actual == target,"unexpected volume \(actual) instead of \(target)")
    let sessions = try c.fetch(FetchDescriptor<TrainingSession>())
    let answers = try c.fetch(FetchDescriptor<AngleTestResult>())
    let pending = try c.fetch(FetchDescriptor<SyncPendingItem>())
    precondition(sessions.count == version && answers.count == 1 && pending.count == 1)
    let t = sessions.first{$0.kind == "drill"}!, d = t.drillEntries.first!, s = d.sets.first!
    let a = answers[0], q = pending[0]
    precondition(t.drillEntries.count == 1 && d.sets.count == 1 && s.targetBalls == 15 && s.madeBalls == 4)
    precondition(a.userAngle == 47 && a.actualAngle == 45 && q.entityId == t.id)
    precondition(sessions.allSatisfy{$0.ownerKey == p.ownerKey} && a.ownerKey == p.ownerKey && q.ownerKey == p.ownerKey)
    var ids = [p.id] + rows.map(\.id) + [t.id,d.id,s.id,a.id]
    if version == 2 {
        let parent = sessions.first{$0.kind == "cognitive"}!
        precondition(a.sessionId == parent.id)
        ids.append(parent.id)
    }
    ids.append(q.id)
    let stored = try JSONDecoder().decode([UUID].self,from:Data(contentsOf:list))
    precondition(ids == stored && !FileManager.default.fileExists(atPath:marker.path))
    if phase == "edit" { rows[1].roundsPerFormation = 5; try c.save() }
    print("V\(version)",legacy ? "legacy" : "candidate",interrupted ? "abrupt" : "normal",phase,actual,"IDs",ids.count)
}
if phase == "seed" { try seed() } else { try verifyV7() }
