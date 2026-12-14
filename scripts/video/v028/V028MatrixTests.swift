import UIKit
// Compiled after V028DistanceTests.swift in a single test-only file. Its Job, sample,
// shot and Sampler implementations are reused unchanged for the registered grid.
// For matrix evidence expose both sources. A disagreement quarantines the pair;
// the fixed W2 fixture still enforces its original strict XCTAssertEqual checks.
private func snapshotEvidence(_ p: ShotPrediction, _ h: TrajectoryRecorder.BallContactSnapshot,
                              _ observed: ShotPrediction.CueImpact) -> Row {
    var info: Row = ["center":xz(observed.center), "ball":observed.ball, "time":observed.time]
    if let other = observed.targetCenter { info["other"] = xz(other) }
    if let frames = p.recorder?.framesByBallName[ShotInput.cueBallName] {
        info["cueFrames"] = frames.filter { $0.time == h.time }.map { xz($0.position) }
    }
    if let frames = p.recorder?.framesByBallName[ShotInput.targetBallName] {
        info["targetFrames"] = frames.filter { $0.time >= h.time-1e-5 && $0.time <= h.time }
            .map { [$0.time,$0.velocity.x,$0.velocity.z] }
    }
    return info
}

private let scanProcess = UUID().uuidString
private let scanRoot = URL(fileURLWithPath:v028Storage,isDirectory:true)
private let scanID = digest(Data([v028SourceID,UIDevice.current.systemVersion,
    ProcessInfo.processInfo.operatingSystemVersionString,
    ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? "unknown"].joined(separator:"/").utf8))
private let scanCache = scanRoot.appendingPathComponent(scanID,isDirectory:true)
private let scanSize = 175

private func grid(_ index: Int) -> [Job] {
    let ct = [30,60,90,120][index/48]
    let tp = [30,60,100][index%3]
    let cut = index/3%16*5
    var jobs = [Job]()
    for speed in [12,16,20,25,30] {
        for x in stride(from:-45,through:45,by:15) {
            for y in [-40,-30,0,30,40] { jobs.append(Job(ct,cut,tp,speed,x,y)) }
        }
    }
    return jobs
}

private func checkpoint(_ name:String, _ values:Row) throws {
    var data = values
    data["process"] = scanProcess
    data["pid"] = ProcessInfo.processInfo.processIdentifier
    data["build"] = v028SourceID
    data["scan"] = scanID
    try encoded(data).write(to:scanRoot.appendingPathComponent(name+".json"),options:.atomic)
}
private func previous(_ name:String) throws -> Row {
    let raw = try Data(contentsOf:scanRoot.appendingPathComponent(name+".json"))
    let info = try XCTUnwrap(JSONSerialization.jsonObject(with:raw) as? Row)
    XCTAssertEqual(info["scan"] as? String,scanID)
    XCTAssertNotEqual(info["process"] as? String,scanProcess)
    return info
}

// Save every committed frame and event timestamp. Equal-time frames keep their insertion order.
private func v028RecordFrames(_ i:ShotInput, _ offset:Float?) throws -> Row {
    let p = ShotPredictor.predictForPositionSolve(i,aimOffset:offset,includePresentation:true)
    let rec = try XCTUnwrap(p.recorder)
    var result: Row = ["eventTimes":p.events.map(\.time),"duration":rec.duration,
                       "offset":try XCTUnwrap(p.aimOffsetUsed),"shaft":xz(try XCTUnwrap(p.strikeDirection)),
                       "settled":p.hasFinalTableState, "direct":ShotPredictor.isDirectPot(p,pocketIndex:i.pocketIndex)]
    for name in [ShotInput.cueBallName,ShotInput.targetBallName] {
        let frames = try XCTUnwrap(rec.framesByBallName[name])
        XCTAssertFalse(frames.isEmpty)
        result[name] = frames.map { f -> Row in
            let pos=f.position, v=f.velocity, w=f.angularVelocity
            return ["t":f.time,"p":[pos.x,pos.y,pos.z],"v":[v.x,v.y,v.z],
                    "w":[w.x,w.y,w.z,w.w],"state":f.state.rawValue]
        }
    }
    return result
}

private final class BatchResults: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var values = Array(repeating:-1,count:4)
    func set(_ i:Int,_ n:Int) {
        lock.lock()
        values[i] = n
        lock.unlock()
    }
}

final class V028MatrixTests: XCTestCase {
    private func part(_ index:Int) throws -> (rows:[Row], computed:Int) {
        try Sampler(directory:scanCache,source:scanID).run(grid(index),size:scanSize)
    }

    func testSeed() throws {
        try FileManager.default.createDirectory(at:scanCache,withIntermediateDirectories:true)
        let initial = try part(68) // CT 60, 30 degrees, TP 100
        let cached = try part(68)
        XCTAssertEqual(cached.computed,0)
        try checkpoint("seed",["count":cached.rows.count,"computed":initial.computed,
                               "sha":digest(try encoded(cached.rows))])
    }

    func testResume() throws {
        let prev = try previous("seed")
        let restored = try part(68)
        XCTAssertEqual(restored.computed,0)
        let fresh = try grid(68).map { j in try autoreleasepool { try sample(j) } }
        let normalized = try JSONSerialization.jsonObject(with:encoded(fresh))
        let sha = digest(try encoded(normalized))
        XCTAssertEqual(digest(try encoded(restored.rows)),sha)
        XCTAssertEqual(prev["sha"] as? String,sha)
        try checkpoint("resume",["sha":sha,"computed":restored.computed,"fresh":fresh.count])
    }

    func testMatrix() throws {
        let resume = try previous("resume")
        XCTAssertEqual(resume["computed"] as? Int,0)
        let start = ProcessInfo.processInfo.systemUptime
        // Four independent numerical blocks, one simulator. Deterministic output order.
        var total = 0, counts = [Int]()
        for startIndex in stride(from:0,to:192,by:4) {
            let batch = BatchResults()
            DispatchQueue.concurrentPerform(iterations:4) { offset in
                do {
                    let n = try autoreleasepool { () throws -> Int in
                        let block = try self.part(startIndex+offset)
                        guard block.rows.count==scanSize else { throw NSError(domain:"row count",code:1) }
                        return block.computed
                    }
                    batch.set(offset,n)
                } catch { batch.set(offset,-1) }
            }
            guard !batch.values.contains(-1) else { throw NSError(domain:"incomplete shard",code:startIndex) }
            total += batch.values.reduce(0,+)
            counts += batch.values
            let elapsed = ProcessInfo.processInfo.systemUptime-start
            try checkpoint("progress",["shards":counts.count,"computed":total,"seconds":elapsed,"counts":counts])
        }
        XCTAssertEqual(counts[68],0)
        try checkpoint("matrix",["shards":counts.count,"computed":total,"counts":counts,
                                  "seconds":ProcessInfo.processInfo.systemUptime-start])
    }

    func testReplay() throws {
        let matrix = try previous("matrix")
        XCTAssertEqual(matrix["shards"] as? Int,192)
        let data = try Data(contentsOf:scanRoot.appendingPathComponent("picks.json"))
        let ids = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String])
        XCTAssertGreaterThan(ids.count,5)
        var results = [Row]()
        for id in ids {
            let parts = id.split(separator:"_").compactMap { Int($0) }
            guard parts.count==6 else { throw NSError(domain:"bad id",code:1) }
            let j = Job(parts[0],parts[1],parts[2],parts[3],parts[4],parts[5])
            let input = j.input()
            var row:Row
            if j.cut < 0 {
                var seed = ShotPrediction()
                let ctx = try XCTUnwrap(ShotPredictor.prepareAim(input,into:&seed))
                XCTAssertFalse(AC.isCuePathBlockedByCushion(from:input.cueBall,to:ctx.ghost))
                XCTAssertTrue(AC.trainingHasCleanPocketPath(target:input.targetBall,aim:ctx.aimPoint,pocketIndex:input.pocketIndex))
                let a = shot(input,0), b = shot(input,nil)
                let replay = shot(input,try XCTUnwrap(b["offset"] as? Float))
                row = ["id":id,"C":xz(input.cueBall),"T":xz(input.targetBall),"P":xz(ctx.aimPoint),
                       "G":xz(ctx.ghost),"A":a,"B":b,"replay":try encoded(b)==encoded(replay),
                       "measured":try XCTUnwrap(seed.cutAngleDeg)]
            } else { row = try sample(j) }
            for key in ["A","B"] {
                let summary = try XCTUnwrap(row[key] as? Row)
                let offset = try XCTUnwrap(summary["offset"] as? Float)
                let full = try v028RecordFrames(input,key=="A" ? 0 : nil)
                let explicit = try v028RecordFrames(input,offset)
                XCTAssertEqual(try encoded(full),try encoded(explicit),id+" "+key)
                row["frames"+key] = full
            }
            results.append(row)
        }
        // A separate control: change the tip but retain the actual centre-hit shaft.
        let main = Job(60,30,100).input()
        let chosen = try XCTUnwrap(shot(main,nil)["offset"] as? Float)
        let frozen = [-30,0,30].map { x in shot(Job(60,30,100,20,x,0).input(),chosen) }
        try checkpoint("replay",["cases":results,"frozen":frozen,"picksSHA":digest(data)])
    }
}
