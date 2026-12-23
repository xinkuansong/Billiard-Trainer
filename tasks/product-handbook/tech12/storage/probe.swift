func check(_ ok: Bool, _ line: Int = #line) {
    guard ok else { print("FAIL", line); exit(1) }
}
let stage = CommandLine.arguments[1]
let owner = OwnerKey.account("fixture")
let start = ISO8601DateFormatter().date(from:"2026-12-31T23:59:00+08:00")!
let end = start.addingTimeInterval(120)
func url(_ path: String) -> URL { URL(fileURLWithPath:path) }
let schema = Schema([TrainingSession.self,DrillEntry.self,DrillSet.self,AngleTestResult.self,SyncPendingItem.self])
func db(_ name:String) throws -> ModelContainer {
    try ModelContainer(for:schema,configurations:[ModelConfiguration(schema:schema,url:url(name),cloudKitDatabase:.none)])
}
let a = try db("a.store")
let c = ModelContext(a)
c.autosaveEnabled = false
let cal = Calendar.current
let west = stage == "west"
check(cal.timeZone.identifier == (west ? "America/Los_Angeles" : "Asia/Shanghai"))
let defaults = UserDefaults(suiteName:UUID().uuidString)!
func ledger(_ now:Date) -> TrainingQuotaLedger {
    TrainingQuotaLedger(namespace:"probe",defaults:defaults,now:{now},calendar:{cal},fileURL:url("ledger"))
}
let encoder = JSONEncoder()
encoder.dateEncodingStrategy = .iso8601
let decoder = JSONDecoder()
decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy
if stage == "write" {
    let measured = MainActor.assumeIsolated { () -> TimeInterval? in
        let clock = DrillRecordOptions()
        clock.appear(now:start)
        clock.disappear(minimized:true)
        clock.appear(now:start.addingTimeInterval(85))
        return clock.finishInterval(now:end)
    }
    var score = DrillSetData(id:1,madeBalls:4,duration:measured)
    for input in ["","0","3","-1","999999999999999999999999999","x"] {
        score.editTarget(input)
        check(score.hasInvalidScore && score.targetBalls == 15 && score.madeBalls == 4)
    }
    score.editTarget("１５")
    check(!score.hasInvalidScore && score.durationSeconds == 120)
    typealias Draft = TrainingCompletionDraft
    func entry(_ name:String,_ n:Int,_ target:Int) -> Draft.Entry {
        let sets = (1...n).map { i -> Draft.SetValue in
            let active = name == "main" && i == 1
            return .init(number:i,target:active ? score.targetBalls : target,made:active ? score.madeBalls : 0,
                formationToken:"f",formationName:"fixture",duration:active ? score.durationSeconds : nil)
        }
        return .init(drillID:name,name:name,note:"",criteria:"",unit:"球",sets:sets)
    }
    let draft = Draft(owner:owner,scheduledItemIDs:[],planID:nil,note:"",records:[
        .init(provenance:nil,minutes:score.durationSeconds! / 60,entries:[entry("warm",5,10),entry("main",7,15)],completesCourse:true)])
    draft.stage(c,end:end)
    check(try c.fetchCount(FetchDescriptor<DrillSet>()) == 12)
    c.rollback()
    check(try c.fetchCount(FetchDescriptor<TrainingSession>()) == 0)
    check(try c.fetchCount(FetchDescriptor<SyncPendingItem>()) == 0)
    draft.stage(c,end:end)
    let parent = TrainingSession(kind:"cognitive",ownerKey:owner)
    parent.date = start
    parent.totalDurationMinutes = 1
    c.insert(parent)
    let child = AngleTestResult(actualAngle:30,userAngle:32,pocketType:"corner",sessionId:parent.id,ownerKey:owner)
    child.date = start
    c.insert(child)
    for (kind,id) in [(SyncEntityType.trainingSession,parent.id),(SyncEntityType.angleTestResult,child.id)] {
        c.insert(SyncPendingItem(entityType:kind,entityId:id,operation:SyncOperation.create,ownerKey:owner))
    }
    check(try ledger(start).reserve(child.id,limit:5,premium:false))
    try c.save()
    let key = "_1@" + UUID().uuidString
    let v = FormationVertex(x:0,z:0), w = FormationVertex(x:0.5,z:0)
    let template = CustomFormationTemplate(name:"fixture",updatedAt:end,ballKeys:[key],
        board:.init(onTable:["cueBall":.init(x:0.25,y:0.25),key:.init(x:0.5,y:0.25)]),
        drawing:.init(vertices:[v,w],lines:[.init(start:v.id,end:w.id,balls:[key])]))
    try encoder.encode(template).write(to:url("template"))
    print("PASS six invalid targets, correction, 120s interval, staged rollback and save")
}
func verify(_ ctx: ModelContext, pending:Bool) throws {
    let rows = try ctx.fetch(FetchDescriptor<TrainingSession>())
    let angles = try ctx.fetch(FetchDescriptor<AngleTestResult>())
    let queue = try ctx.fetch(FetchDescriptor<SyncPendingItem>())
    check(rows.count == 2 && angles.count == 1 && rows.allSatisfy{$0.ownerKey == owner})
    let row = rows.first{$0.kind == "drill"}!, parent = rows.first{$0.kind == "cognitive"}!, child = angles[0]
    check(parent.date == start && child.date == start && child.sessionId == parent.id && child.ownerKey == owner)
    check(child.actualAngle == 30 && child.userAngle == 32 && child.pocketType == "corner")
    check(row.date == end && parent.totalDurationMinutes == 1 && row.totalDurationMinutes == 2)
    check(try ctx.fetchCount(FetchDescriptor<DrillSet>()) == 12)
    check(try ctx.fetchCount(FetchDescriptor<DrillEntry>()) == 2)
    let source = TrainingSummarySource(session:row,revision:UUID())
    let stats = source.drills.sorted{$0.orderIndex < $1.orderIndex}
    check(stats.map(\.drillID) == ["warm","main"] && stats.map(\.sets) == [5,7])
    check(stats.map(\.made) == [0,4] && stats.map(\.target) == [50,105])
    for entry in row.drillEntries {
        let sets = entry.sets.sorted{$0.setNumber < $1.setNumber}
        check(sets.map(\.setNumber) == Array(1...sets.count))
        for set in sets {
            let first = entry.drillId == "main" && set.setNumber == 1
            check(set.madeBalls == (first ? 4 : 0) && set.durationSeconds == (first ? 120 : nil))
            check(set.targetBalls == (entry.drillId == "main" ? 15 : 10) && set.formationToken == "f" && set.formationName == "fixture")
        }
    }
    check(queue.count == (pending ? 3 : 0))
    if pending {
        check(Set(queue.map(\.entityId)) == [row.id,parent.id,child.id])
        check(queue.allSatisfy{$0.operation == "create" && $0.ownerKey == owner})
        let receipt = TrainingConsumptionReceipt(questionID:child.id,acceptedAt:child.date,charged:true)
        if stage == "write" { check(try ledger(start).used() == 0) }
        else {
            try ledger(end).accept(receipt)
            try ledger(end).accept(receipt)
            check(try ledger(start).used() == 1)
            check(try ledger(end).used() == (west ? 1 : 0))
        }
        if stage == "write" || stage == "retry" {
            try encoder.encode(rows.map(TrainingSessionDTO.init(from:))).write(to:url("sessions"))
            try encoder.encode(angles.map(AngleTestDTO.init(from:))).write(to:url("answers"))
        }
    }
    let days = Set(rows.map{cal.startOfDay(for:$0.date)})
    check(days.count == (west ? 1 : 2) && cal.component(.year,from:row.date) == (west ? 2026 : 2027))
    print(stage,pending ? "A" : "B",cal.timeZone.identifier,"PASS days",days.count,"quota",try ledger(end).used(),"score 4/155 pending",queue.count)
}
try verify(c,pending:true)
if ["restore","east","west"].contains(stage) {
    let b = try db("b.store")
    let dest = ModelContext(b)
    if stage == "restore" {
        let sessions = try decoder.decode([TrainingSessionDTO].self,from:Data(contentsOf:url("sessions.out")))
        let answers = try decoder.decode([AngleTestDTO].self,from:Data(contentsOf:url("answers.out")))
        Restore().apply(sessions,answers,owner,dest)
        try dest.save()
        let original = try decoder.decode(CustomFormationTemplate.self,from:Data(contentsOf:url("template")))
        let restored = try decoder.decode(CustomFormationTemplate.self,from:Data(contentsOf:url("template.out")))
        check(original.id == restored.id && original.name == restored.name && original.updatedAt == restored.updatedAt)
        check(original.board.onTable == restored.board.onTable && original.ballKeys == restored.ballKeys && original.drawing == restored.drawing)
    }
    try verify(dest,pending:false)
    func ids(_ ctx:ModelContext) throws -> Set<UUID> {
        Set(try ctx.fetch(FetchDescriptor<TrainingSession>()).map(\.id) + ctx.fetch(FetchDescriptor<AngleTestResult>()).map(\.id))
    }
    check(try ids(dest) == ids(c))
}
