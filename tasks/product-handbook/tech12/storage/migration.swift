enum Step: SchemaMigrationPlan {
    static var schemas:[any VersionedSchema.Type] { [QiuJiSchemaV2.self,QiuJiSchemaV3.self] }
    static var stages:[MigrationStage] { [.lightweight(fromVersion:QiuJiSchemaV2.self,toVersion:QiuJiSchemaV3.self)] }
}
func migration(_ phase:String, interrupted:Bool) throws {
    typealias V2 = QiuJiSchemaV2
    typealias V3 = QiuJiSchemaV3
    let store = url(interrupted ? "interrupted.store" : "normal.store")
    let need = CustomPlanDoseMigration.storeNeedsNormalization(at:store)
    let ids = ["drill_c001","drill_c013","drill_c026","drill_c056"]
    let sets = [6,6,2,12]
    if phase == "seed" {
        let schema = Schema(versionedSchema:V2.self)
        let db = try ModelContainer(for:schema,configurations:[ModelConfiguration(schema:schema,url:store,cloudKitDatabase:.none)])
        let c = ModelContext(db)
        let p = V2.CustomPlan(name:"fixture",sessionsPerWeek:3)
        c.insert(p)
        for i in ids.indices {
            let d = V2.CustomPlanDrill(drillId:ids[i],drillNameZh:"sample",sets:sets[i],ballsPerSet:10,order:i)
            c.insert(d); p.drills.append(d)
        }
        let t = V3.TrainingSession()
        let d = V3.DrillEntry(drillId:ids[0],drillNameZh:"fixture")
        let s = V3.DrillSet(setNumber:1,targetBalls:15,madeBalls:4)
        let q = V3.SyncPendingItem(entityType:"TrainingSession",entityId:t.id,operation:"create")
        let parent = V3.TrainingSession(kind:"cognitive")
        let child = V3.AngleTestResult(actualAngle:25,userAngle:24,pocketType:"middle")
        child.sessionId = parent.id
        c.insert(t); c.insert(d); d.session = t; c.insert(s); s.entry = d
        c.insert(parent); c.insert(child); c.insert(q)
        try c.save()
        try JSONEncoder().encode([p.id,t.id,d.id,s.id,q.id,parent.id,child.id]).write(to:store.appendingPathExtension("ids"))
        return
    }
    check(need == (phase == "upgrade"))
    let schema = Schema(versionedSchema:V3.self)
    let db = try ModelContainer(for:schema,migrationPlan:Step.self,configurations:[ModelConfiguration(schema:schema,url:store,cloudKitDatabase:.none)])
    if need && !interrupted { try CustomPlanDoseMigration.normalizeMigratedVolume(in:db) }
    let c = ModelContext(db)
    let p = try c.fetch(FetchDescriptor<V3.CustomPlan>()).first!
    let sorted = p.drills.sorted{$0.order < $1.order}
    check(sorted.map(\.drillId) == ids)
    let actual = sorted.map(\.roundsPerFormation)
    check(actual == (interrupted ? sets : [6,3,1,4]))
    let all = try c.fetch(FetchDescriptor<V3.TrainingSession>())
    check(all.count == 2)
    let t = all.first{$0.kind == "drill"}!, parent = all.first{$0.kind == "cognitive"}!
    let d = t.drillEntries.first!, s = d.sets.first!
    let q = try c.fetch(FetchDescriptor<V3.SyncPendingItem>()).first!
    let child = try c.fetch(FetchDescriptor<V3.AngleTestResult>()).first!
    check(q.entityId == t.id && child.sessionId == parent.id && s.targetBalls == 15 && s.madeBalls == 4)
    let saved = try JSONDecoder().decode([UUID].self,from:Data(contentsOf:store.appendingPathExtension("ids")))
    check(saved == [p.id,t.id,d.id,s.id,q.id,parent.id,child.id])
    print(phase,interrupted ? "interrupted" : "normal","needsNormalization",need,"rounds",actual,"7 IDs preserved")
}
if ["seed","upgrade","reopen"].contains(CommandLine.arguments[1]) {
    for interrupted in [false,true] { try migration(CommandLine.arguments[1],interrupted:interrupted) }
    exit(0)
}
