@MainActor
struct FormationRESTBackend: CustomFormationSyncBackend {
    func call<T: Decodable>(_ request: [String: Any]) throws -> T {
        let data = try JSONSerialization.data(withJSONObject: request)
        FileHandle.standardOutput.write(data + Data([10]))
        guard let line = readLine(), line != "DROP" else { throw URLError(.timedOut) }
        return try dec.decode(T.self, from: Data(line.utf8))
    }
    func mutate(_ op: FormationMutation, userID: String) async throws -> FormationMutationResponse {
        try call(["owner":userID, "method":op.deleted ? "delete":"put",
                  "id":op.clientId.uuidString,"body":JSONSerialization.jsonObject(with: enc.encode(op))])
    }
    func changes(after: Int, through: Int?, userID: String) async throws -> FormationChangePage {
        var query = ["after":String(after)]
        if let through { query["through"] = String(through) }
        return try call(["owner":userID,"method":"get","query":query])
    }
}
func check(_ value: Bool, line: Int = #line) {
    if !value { FileHandle.standardError.write(Data("Failed at \(line)\n".utf8)); exit(1) }
}
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let a = CustomFormationRepository(ownerKey:"A",directory:root.appendingPathComponent("one"))
let b = CustomFormationRepository(ownerKey:"A",directory:root.appendingPathComponent("two"))
let c = CustomFormationRepository(ownerKey:"B",directory:root.appendingPathComponent("two"))
let service = CustomFormationSyncService()
@MainActor func sync(_ repo:CustomFormationRepository, failed:Bool = false, full:Bool = false) async throws {
    let result = await service.sync(userID:repo.ownerKey,repository:repo,full:full,shouldContinue:{ true })
    check(result.failed == failed)
    check(try repo.load().pendingCount == (failed ? 1:0))
}
let keys = [1,8].map { PositionPlayBall.instanceKey(number:$0) }
let v = FormationVertex(x:-0.5,z:0), w = FormationVertex(x:0.5,z:0)
let drawing = FormationDrawing(vertices:[v,w], lines:[FormationLine(start:v.id,end:w.id,balls:keys.reversed())])
let board = BoardSnapshot(onTable:["cueBall":.init(x:0.2,y:0.4), keys[0]:.init(x:0.3,y:0.25), keys[1]:.init(x:0.7,y:0.25)])
let original = CustomFormationTemplate(name:"测试🏆",updatedAt:Date(timeIntervalSince1970:1700000000.875),ballKeys:keys,board:board,drawing:drawing)
let id = original.id
try a.put(original)
try await sync(a,failed:true)
check(try a.load().meta(id).pending != nil)
try await sync(b)
let restored = try b.load().templates[0]
check(restored.sameContent(as:original))
check(restored.updatedAt.timeIntervalSince1970 == 1700000000)
try await sync(c)
check(try c.load().templates.isEmpty)
var separate = original
separate.name = "B"
separate.drawing = nil
try c.put(separate)
try await sync(c)
var winner = restored
winner.name = "远端"
try b.put(winner)
try await sync(b)
try await sync(a)
check(try a.load().templates[0].sameContent(as:winner))
var loser = restored
loser.name = "离线"
try a.put(loser)
winner.name = "更新"
try b.put(winner)
try await sync(b)
try await sync(a,failed:true)
let conflict = try a.load()
check(conflict.templates.count == 2 && conflict.templates.contains { $0.sameContent(as:winner) })
let copy = conflict.templates.first { $0.id != id }!
check(copy.name == "离线 冲突副本" && copy.drawing == drawing && copy.board.onTable == board.onTable)
try await sync(a)
try await sync(b)
check(try b.load().templates.contains { $0.sameContent(as:copy) })
_ = try b.remove(id)
try await sync(b)
try await sync(a,full:true)
let end = try a.load()
check(end.templates.count == 1 && end.templates[0].sameContent(as:copy))
check(end.meta(id).deleted && end.meta(id).revision == 4)
try await sync(c,full:true)
let other = try c.load()
check(other.templates.count == 1 && other.templates[0].sameContent(as:separate))
