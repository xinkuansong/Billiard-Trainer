import XCTest
import SceneKit
import CryptoKit
@testable import CuePhys

// Test-only. run-w2.sh injects the source fingerprint into the isolated test copy.
private typealias Row = [String: Any]
private typealias AC = AngleSceneCalculator
private typealias Geometry = AimingMethodsGeometry
private let setup = AimingCorrectionMath.teachingSetup()
private let ballD = Double(BallPhysics.diameter)
private let degrees = 180.0 / Double.pi
private func xz(_ v: SCNVector3) -> [Float] { [v.x,v.z] }
private func point(_ v: SCNVector3) -> CGPoint { CGPoint(x: CGFloat(v.x), y: CGFloat(v.z)) }
private func aim(_ t: SCNVector3) -> SCNVector3 {
    AC.effectivePocketAimPoint(targetBall: t, pocketIndex: setup.pocketIndex, surfaceY: setup.surfaceY)
}
private func length(_ ct: Int, _ cut: Int) -> Double {
    let a = Double(cut)/degrees
    return sqrt(pow(Double(ct)/100,2)-pow(ballD*sin(a),2)) - ballD*cos(a)
}
private func encoded(_ rows: Any) throws -> Data {
    try JSONSerialization.data(withJSONObject: rows, options: [.sortedKeys])
}
private func digest(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x",$0) }.joined()
}

// All inputs are integral degrees, cm, dm/s and hundredths of R. TP=0 retains the W1 target.
private struct Job {
    let ct, cut, tp, speed, x, y: Int
    init(_ ct: Int, _ cut: Int = 30, _ tp: Int = 0, _ speed: Int = 20, _ x: Int = 0, _ y: Int = 0) {
        self.ct=ct; self.cut=cut; self.tp=tp; self.speed=speed; self.x=x; self.y=y
    }
    var id: String { [ct,cut,tp,speed,x,y].map(String.init).joined(separator:"_") }
    func target(turn: Double = 0) -> SCNVector3 {
        let t = setup.target
        if tp == 0 { return t }
        let p = aim(t)
        let a = atan2(Double(p.z-t.z),Double(p.x-t.x)) + turn/degrees
        let dx = Float(cos(a)*Double(tp)/100), dz = Float(sin(a)*Double(tp)/100)
        var pos = t
        for _ in 0..<12 {
            let q = aim(pos)
            pos = SCNVector3(q.x-dx, setup.surfaceY, q.z-dz)
        }
        return pos
    }
    func input() -> ShotInput {
        let t = target()
        let s = Geometry.scene(cutAngleDeg: CGFloat(cut), cueDistance: CGFloat(length(ct,cut)),
                               target: point(t), pocket: point(aim(t)))
        var i = AimingCorrectionMath.makeInput(velocity: Float(speed)/10, spinX: Float(x)/100,
                                               spinY: Float(y)/100, setup: setup)
        i.targetBall = t
        i.cueBall = SCNVector3(Float(s.cue.x),setup.surfaceY,Float(s.cue.y))
        return i
    }
}
private func reachable(_ input: ShotInput, _ dir: SCNVector3) -> Bool {
    func center(_ v: SCNVector3) -> SCNVector3 { SCNVector3(v.x,input.surfaceY+BallPhysics.radius,v.z) }
    return CueStrikeAccess(cue: center(input.cueBall), aim: dir, obstacles: [center(input.targetBall)],
                           surfaceY: input.surfaceY).isAvailable(spinX: Double(input.spinX), spinY: Double(input.spinY))
}

private func shot(_ i: ShotInput, _ offset: Float?) -> Row {
    let p = ShotPredictor.predictForPositionSolve(i, aimOffset: offset, includePresentation: true)
    let c = ShotInput.cueBallName, t = ShotInput.targetBallName
    let outcome = AccuracyShotJudgement.evaluate(p,pocketIndex: i.pocketIndex)
    var row: Row = ["settled":p.hasFinalTableState, "outcome":outcome.rawValue, "scratch":p.cuePocketed,
                    "termination":p.termination.map { String(describing:$0) } ?? "missing"]
    var contacts = 0
    var events = [[String]]()
    for e in p.events {
        switch e.kind {
        case let .ballBall(a,b):
            if a == t || b == t { contacts += 1 }
            events.append(["hit",a,b])
        case let .pocket(a,b):
            events.append(["pot",a,b])
            if a == t { row["pocket"] = b }
        case let .ballCushion(a): events.append(["rail",a,e.cushionIndex.map { String($0) } ?? "?"])
        }
    }
    row["events"] = events
    row["contacts"] = contacts
    row["direct"] = p.hasFinalTableState && ShotPredictor.isDirectPot(p,pocketIndex:i.pocketIndex)
    if let dir = p.strikeDirection { row["shaft"] = xz(dir); row["access"] = reachable(i,dir) }
    if let a = p.aimOffsetUsed { row["offset"] = a }
    if let v = p.recorder?.framesByBallName[c]?.first?.velocity { row["v0"] = xz(v) }
    if let d = p.objectDepartureDir { row["out"] = xz(d) }
    if let hit = p.recorder?.firstBallContacts[c], let obs = p.firstCueImpact {
        let b = hit.incoming, w = b.angularVelocity
        XCTAssertEqual(hit.time,obs.time)
        XCTAssertEqual(hit.other.name,obs.ball)
        XCTAssertEqual(xz(b.position),xz(obs.center))
        if let center = obs.targetCenter { XCTAssertEqual(xz(hit.other.position),xz(center)) }
        row["first"] = hit.other.name
        row["impact"] = xz(b.position)
        row["other"] = xz(hit.other.position)
        row["v"] = xz(b.velocity)
        row["w"] = [w.x,w.y,w.z]
        row["state"] = b.state.rawValue
        row["time"] = hit.time
        if let frame = p.recorder?.framesByBallName[t]?.first(where:{
            $0.time == hit.time && hypotf($0.velocity.x,$0.velocity.z)>0
        }) { row["targetVelocity"] = xz(frame.velocity) }
    }
    return row
}

private func sample(_ job: Job) throws -> Row {
    var row: Row = ["id":job.id]
    func excluded(_ reason: String) -> Row { row["exclude"] = reason; return row }
    guard Double(job.ct)/100 > ballD else { return excluded("overlap") }
    let i = job.input(), t = i.targetBall, c = i.cueBall, p = aim(t)
    row["C"] = xz(c); row["T"] = xz(t); row["P"] = xz(p)
    let r = BallPhysics.radius
    func inside(_ v: SCNVector3) -> Bool {
        abs(v.x) <= AC.innerLength/2-r && abs(v.z) <= AC.innerWidth/2-r
    }
    guard inside(t), inside(c) else { return excluded("table") }
    guard abs(c.distanceXZ(to:t)-Float(job.ct)/100)<1e-6,
          job.tp == 0 || abs(t.distanceXZ(to:p)-Float(job.tp)/100)<1e-5 else { return excluded("distance") }
    guard hypotf(i.spinX,i.spinY) <= CuePhysics.miscueLimitFraction else { return excluded("tip") }
    guard AC.isPocketReachable(target:t,pocketIndex:i.pocketIndex,surfaceY:i.surfaceY),
          AC.trainingHasCleanPocketPath(target:t,aim:p,pocketIndex:i.pocketIndex) else { return excluded("pocket") }
    var seed = ShotPrediction()
    guard let ctx = ShotPredictor.prepareAim(i,into:&seed) else { return excluded(seed.infeasibleReason) }
    row["G"] = xz(ctx.ghost)
    guard let cut = seed.cutAngleDeg, abs(cut-Double(job.cut))<0.05 else { return excluded("angle") }
    row["measured"] = cut
    guard inside(ctx.ghost), !AC.isCuePathBlockedByCushion(from:c,to:ctx.ghost) else { return excluded("corridor") }
    guard reachable(i,ctx.aimDir) else { return excluded("accessA") }
    let a = shot(i,0), b = shot(i,nil)
    row["A"] = a; row["B"] = b
    guard b["access"] as? Bool == true else { return excluded("accessB") }
    if let offset = b["offset"] as? Float {
        let replay = shot(i,offset)
        row["replay"] = try encoded(b) == encoded(replay)
    }
    return row
}

// A shard is reusable only for the exact ordered jobs, source and payload digest.
private struct Sampler {
    let directory: URL
    let source: String
    func run(_ jobs:[Job], size:Int, stop:Int = .max) throws -> (rows:[Row], computed:Int) {
        var rows = [Row](), computed = 0
        for index in stride(from:0,to:min(stop,jobs.count),by:size) {
            let slice = jobs[index..<min(index+size,jobs.count)]
            let ids = slice.map(\.id)
            let key = digest(Data(([source]+ids).joined(separator:"/").utf8))
            let file = directory.appendingPathComponent(key+".json")
            if let data = try? Data(contentsOf:file),
               let wrapper = try? JSONSerialization.jsonObject(with:data) as? Row,
               wrapper["key"] as? String == key, let hash = wrapper["sha"] as? String,
               let raw = wrapper["payload"] as? String, let bytes = Data(base64Encoded:raw),
               digest(bytes) == hash, let cached = try? JSONSerialization.jsonObject(with:bytes) as? [Row],
               cached.compactMap({ $0["id"] as? String }) == ids, cached.count == ids.count {
                rows += cached
                continue
            }
            let part = try slice.map { j in try autoreleasepool { try sample(j) } }
            let bytes = try encoded(part)
            let blob:Row = ["key":key,"sha":digest(bytes),"payload":bytes.base64EncodedString()]
            try encoded(blob).write(to:file,options:.atomic)
            computed += part.count
            rows += part
        }
        return (rows,computed)
    }
}

final class V028DistanceTests: XCTestCase {
    private func attach(_ obj: Row, _ name: String) throws {
        let a = XCTAttachment(data:try encoded(obj),uniformTypeIdentifier:"public.json")
        a.name = name+".json"
        a.lifetime = .keepAlways
        add(a)
    }

    func test_geometryAndWindows() throws {
        var geometry = [Row](), windows = [Row](), bounds = [Row]()
        for ct in [30,60,90,120] {
            for cut in stride(from:-75,through:75,by:5) {
                let l = length(ct,cut)
                let s = Geometry.scene(cutAngleDeg:CGFloat(cut),cueDistance:CGFloat(l),
                                       target:point(setup.target),pocket:point(aim(setup.target)))
                let g = s.ghost, c = s.cue, q = s.targetContact, a = s.cueContact
                let u = s.aimDir, r = Geometry.ballRadius
                XCTAssertEqual(hypot(s.target.x-c.x,s.target.y-c.y),CGFloat(ct)/100,accuracy:1e-8)
                XCTAssertEqual(q.x-a.x,g.x-c.x,accuracy:1e-8)
                XCTAssertEqual(q.y-a.y,g.y-c.y,accuracy:1e-8)
                let d = Geometry.pipeAxesDistance(scene:s,trialAngleDeg:CGFloat(cut))
                XCTAssertEqual(d,2*r,accuracy:1e-8)
                if cut == 30 {
                    XCTAssertEqual(Geometry.pipeVerdict(scene:s,trialAngleDeg:29.9).verdict,.tooThick)
                    XCTAssertEqual(Geometry.pipeVerdict(scene:s,trialAngleDeg:30.1).verdict,.tooThin)
                }
                let overlap = Geometry.classicOverlap(cutAngleDegrees:Double(abs(cut)))
                XCTAssertEqual(overlap,1-abs(sin(Double(cut)/degrees)),accuracy:1e-8)
                func error(_ from:CGPoint) -> [Double] {
                    let x = Double(q.x-from.x), z = Double(q.y-from.y)
                    let delta = atan2(Double(u.x)*z-Double(u.y)*x,Double(u.x)*x+Double(u.y)*z)
                    return [delta*degrees,1000*l*sin(delta)]
                }
                let v = s.pocket, f = r/hypot(v.x-c.x,v.y-c.y)
                let approx = CGPoint(x:c.x+f*(v.x-c.x),y:c.y+f*(v.y-c.y))
                let wrong = error(c)
                XCTAssertEqual(abs(wrong[0]),Double(Geometry.misleadAngleDeg(scene:s)),accuracy:0.00001)
                geometry.append(["ct":ct,"cut":cut,"overlap":overlap,"pipe":d,"point":wrong,"parallel":error(approx)])
            }
            let input = Job(ct).input()
            let base = try XCTUnwrap(shot(input,nil)["offset"] as? Float)
            // Automated offsets can pocket the object and scratch. Only bracket a verified success.
            var anchor = base
            var seed = shot(input,base)
            var trials = [seed]
            if seed["direct"] as? Bool != true {
                search: for k in 1...40 {
                    for side:Float in [-1,1] {
                        let candidate = base+side*Float(k)*0.025*Float.pi/180
                        let attempt = shot(input,candidate)
                        trials.append(attempt)
                        if attempt["direct"] as? Bool == true {
                            anchor = candidate; seed = attempt
                            break search
                        }
                    }
                }
            }
            guard seed["direct"] as? Bool == true else {
                bounds.append(["ct":ct,"base":base,"unknown":trials])
                continue
            }
            for sign:Float in [-1,1] {
                var inside = anchor, outside = anchor
                var yes = seed, no = yes
                XCTAssertEqual(yes["direct"] as? Bool,true)
                for k in 1...100 {
                    outside = anchor+sign*Float(k)*0.025*Float.pi/180
                    no = shot(input,outside)
                    guard no["outcome"] as? String != "technicalFailure" else { throw NSError(domain:"unresolved",code:1) }
                    if no["direct"] as? Bool == false { break }
                    inside = outside; yes = no
                }
                XCTAssertEqual(no["direct"] as? Bool,false)
                for _ in 0..<9 {
                    let mid = (outside+inside)/2
                    let probe = shot(input,mid)
                    guard probe["outcome"] as? String != "technicalFailure" else { throw NSError(domain:"unresolved",code:2) }
                    if probe["direct"] as? Bool == true { inside = mid; yes = probe }
                    else { outside = mid; no = probe }
                }
                bounds.append(["ct":ct,"base":base,"trials":trials,"in":yes,"out":no])
            }
        }
        for (tp,turn) in [(0,0),(30,0),(60,0),(100,0),(60,10)] {
            let target = Job(60,30,tp).target(turn:Double(turn))
            var w = AC.defenseCleanWindow(target,pocketIndex:setup.pocketIndex,stepDegrees:0.025)
            let fine = AC.defenseCleanWindow(target,pocketIndex:setup.pocketIndex,stepDegrees:0.0125)
            XCTAssertEqual(w["edgeStates"] as? [Bool],[false,false])
            let width = try XCTUnwrap(w["totalWidthDegrees"] as? Double)
            XCTAssertGreaterThan(width,0)
            XCTAssertEqual(width,try XCTUnwrap(fine["totalWidthDegrees"] as? Double),accuracy:0.0001)
            w.removeValue(forKey:"geometry")
            w["fineIntervals"] = fine["intervals"]
            w["P"] = xz(aim(target)); w["tp"] = tp; w["turn"] = turn
            windows.append(w)
        }
        try attach(["geometry":geometry,"windows":windows,"bounds":bounds],"W2-boundaries")
    }

    func test_distanceAndResume() throws {
        var jobs = [Job]()
        for ct in [30,60,90,120] {
            for (x,y) in [(0,0),(0,30),(0,-30),(30,0),(-30,0)] { jobs.append(Job(ct,30,0,20,x,y)) }
            for tp in [30,60,100] { jobs.append(Job(ct,30,tp)) }
        }
        for speed in [12,16,25,30] { jobs.append(Job(60,30,0,speed)) }
        for cut in stride(from:0,through:75,by:5) where cut != 30 { jobs.append(Job(60,cut,60)) }
        for x in [-45,-30,-15,0,15,30,45] {
            for y in [-40,-30,0,30,40] where x != 0 || y != 0 { jobs.append(Job(60,30,60,16,x,y)) }
        }
        jobs += [Job(5),Job(120,75,100),Job(120,75,30),Job(60,30,60,16)]
        XCTAssertEqual(Set(jobs.map(\.id)).count,jobs.count)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:dir) }
        func fresh(_ source:String = v028SourceID) -> Sampler { Sampler(directory:dir,source:source) }
        let start = ProcessInfo.processInfo.systemUptime
        let full = try fresh().run(jobs,size:jobs.count)
        let elapsed = ProcessInfo.processInfo.systemUptime-start
        let partial = try fresh().run(jobs,size:10,stop:30)
        let resumed = try fresh().run(jobs,size:10)
        XCTAssertEqual(full.computed,jobs.count)
        XCTAssertEqual(partial.computed,30)
        XCTAssertEqual(resumed.computed,jobs.count-30)
        let cached = try fresh().run(jobs,size:10)
        XCTAssertEqual(cached.computed,0)
        let whole = try fresh().run(jobs,size:jobs.count)
        XCTAssertEqual(whole.computed,0)
        let bytes = try encoded(whole.rows)
        XCTAssertEqual(bytes,try encoded(cached.rows))
        let changed = try fresh(v028SourceID+"!").run(jobs,size:10,stop:10)
        XCTAssertEqual(changed.computed,10)
        let key = digest(Data(([v028SourceID]+jobs.prefix(10).map(\.id)).joined(separator:"/").utf8))
        try Data("incomplete".utf8).write(to:dir.appendingPathComponent(key+".json"))
        let repaired = try fresh().run(jobs,size:10)
        XCTAssertEqual(repaired.computed,10)
        XCTAssertEqual(try encoded(fresh().run(jobs,size:10).rows),bytes)
        let stats:Row = ["source":v028SourceID,"seconds":elapsed,"bytes":bytes.count,"full":full.computed,
                        "partial":partial.computed,"resume":resumed.computed,"cache":cached.computed,
                        "changed":changed.computed,"repair":repaired.computed,"wholeSHA":digest(bytes),
                        "shardSHA":digest(try encoded(cached.rows))]
        try attach(["stats":stats,"rows":whole.rows,"pocket":setup.pocketIndex,"diameter":ballD],"W2")
    }
}
