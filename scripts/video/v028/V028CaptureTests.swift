import UIKit
import simd

// Appended to the W3 Job builder in an isolated test target only.
private func xyz(_ p: SCNVector3) -> [Float] { [p.x,p.y,p.z] }
private func flat(_ p: SCNVector3) -> SIMD2<Float> { SIMD2(p.x,p.z) }
private func vec(_ p: SCNVector3) -> SIMD3<Float> { SIMD3(p.x,p.y,p.z) }

@MainActor
final class V028CaptureTests: XCTestCase {
    private let size = CGSize(width:1920,height:1080)
    private let radius = BallPhysics.radius
    private let fps = 60
    private struct Ghost {
        let scene: AngleTrainingScene
        let ghost: SCNVector3
        let clothY: Float
    }
    // INSERT GHOST

    // JSONSerialization can bridge an IEEE Float as NSDecimalNumber. A conditional
    // cast of a whole array fails when even one Double is not exactly representable.
    private func numbers(_ value: Any?) throws -> [Float] {
        try XCTUnwrap(value as? [NSNumber]).map { Float($0.doubleValue) }
    }

    private func read(_ file: URL) throws -> Row {
        try XCTUnwrap(JSONSerialization.jsonObject(with:Data(contentsOf:file)) as? Row)
    }

    func testCapture() async throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath:try XCTUnwrap(env["V028_DIRECTORY"] ?? env["TEST_RUNNER_V028_DIRECTORY"]))
        let edit = try read(dir.appendingPathComponent("timeline.json"))
        let cases = try XCTUnwrap(edit["cases"] as? [String:Row])
        let chapters = try XCTUnwrap(edit["chapters"] as? [Row])
        let replay = try read(dir.appendingPathComponent("replay.json"))
        let rows = try XCTUnwrap(replay["cases"] as? [Row])
        let shots = try chapters.flatMap { try XCTUnwrap($0["shots"] as? [Row]) }
        #if V028_LESSON
        let requests = [("M","B","09.05"),("R60","A","08.02"),("R60","B","08.04")]
        #else
        let requests = [("M","B","09.05"),("R60","A","08.02"),("R60","B","08.04"),("N","B","08.10")]
        #endif
        for (alias,side,mirror) in requests {
            let identifier = try XCTUnwrap(cases[alias]?["id"] as? String)
            let raw = try XCTUnwrap(rows.first { $0["id"] as? String == identifier })
            let shot = try XCTUnwrap(shots.first { $0["id"] as? String == mirror })
            let clips = try XCTUnwrap(shot["playback"] as? [Row])
            let clip = try XCTUnwrap(clips.first { $0["side"] as? String == side })
            XCTAssertEqual(clip["id"] as? String,identifier)
            let output = dir.appendingPathComponent(alias+"-"+side)
            try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
            try await capture(raw,side:side,shot:shot,clip:clip,directory:output)
        }
    }

    // Compare every recorded state in insertion order, including duplicate times.
    private func checkRecord(_ p:ShotPrediction, input:ShotInput, source:Row, side:String) throws {
        let rec = try XCTUnwrap(p.recorder)
        let expected = try XCTUnwrap(source["frames"+side] as? Row)
        let verdict = try XCTUnwrap(source[side] as? Row)
        XCTAssertTrue(p.hasFinalTableState)
        XCTAssertEqual(AccuracyShotJudgement.evaluate(p,pocketIndex:input.pocketIndex).rawValue,verdict["outcome"] as? String)
        XCTAssertEqual(p.cuePocketed,verdict["scratch"] as? Bool)
        XCTAssertEqual(ShotPredictor.isDirectPot(p,pocketIndex:input.pocketIndex),expected["direct"] as? Bool)
        XCTAssertEqual(p.events.map(\.time),try numbers(expected["eventTimes"]))
        XCTAssertEqual(rec.duration,try XCTUnwrap(expected["duration"] as? NSNumber).floatValue)
        XCTAssertEqual(p.aimOffsetUsed,try XCTUnwrap(expected["offset"] as? NSNumber).floatValue)
        XCTAssertEqual(xz(try XCTUnwrap(p.strikeDirection)),try numbers(expected["shaft"]))
        let hit = try XCTUnwrap(p.firstCueImpact)
        XCTAssertEqual(hit.ball,ShotInput.targetBallName)
        XCTAssertEqual(hit.time,try XCTUnwrap(verdict["time"] as? NSNumber).floatValue)
        XCTAssertEqual(xz(hit.center),try numbers(verdict["impact"]))
        XCTAssertEqual(xz(try XCTUnwrap(hit.targetCenter)),try numbers(verdict["other"]))
        for name in [ShotInput.cueBallName,ShotInput.targetBallName] {
            let frames = try XCTUnwrap(rec.framesByBallName[name])
            let frozen = try XCTUnwrap(expected[name] as? [Row])
            XCTAssertEqual(frames.count,frozen.count)
            for (f,row) in zip(frames,frozen) {
                XCTAssertEqual(f.time,try XCTUnwrap(row["t"] as? NSNumber).floatValue)
                XCTAssertEqual(xyz(f.position),try numbers(row["p"]))
                XCTAssertEqual(xyz(f.velocity),try numbers(row["v"]))
                let w=f.angularVelocity
                XCTAssertEqual([w.x,w.y,w.z,w.w],try numbers(row["w"]))
                XCTAssertEqual(f.state.rawValue,row["state"] as? String)
            }
        }
    }

    private func capture(_ raw:Row, side:String, shot:Row, clip:Row, directory:URL) async throws {
        let id = try XCTUnwrap(raw["id"] as? String)
        let a = id.split(separator:"_").compactMap { Int($0) }
        guard a.count==6 else { throw NSError(domain:"Invalid shot ID",code:1) }
        let input = Job(a[0],a[1],a[2],a[3],a[4],a[5]).input()
        let p = ShotPredictor.predictForPositionSolve(input,aimOffset:side=="A" ? 0:nil,includePresentation:true)
        try checkRecord(p,input:input,source:raw,side:side)
        let rec = try XCTUnwrap(p.recorder)
        let hit = try XCTUnwrap(p.firstCueImpact)
        let aim = try XCTUnwrap(p.strikeDirection)
        let speed = Float(a[3])/10
        let scene = AngleTrainingScene()
        scene.setupScene()
        scene.setupVisualizationNodes()
        scene.setCameraMode(.perspective3D,animated:false)
        XCTAssertTrue(scene.applyTableStyle(.charcoal,showsSights:true))
        XCTAssertTrue(scene.applyClothColor(.green))
        let stick = try XCTUnwrap(scene.cueStick)
        XCTAssertTrue(stick.applyStyle(.inkDragon))
        scene.hideAllBalls()
        scene.hideAllVisualization()
        let bed = scene.surfaceY
        let height = bed+radius
        XCTAssertEqual(input.surfaceY,bed,accuracy:0.000001)
        XCTAssertEqual(radius,AC.ballRadius)
        scene.showBall(key:"_8",scenePosition:input.targetBall)
        scene.setCurrentTargetNumber(8)
        scene.showBall(key:PositionPlayBall.cueKey,scenePosition:input.cueBall)
        scene.setCueBallHomeOrientation(simd_quatf(angle:0,axis:SIMD3<Float>(0,1,0)))
        let white = try XCTUnwrap(scene.cueBallNode)
        let black = try XCTUnwrap(scene.allBallNodes["_8"])
        let c = white.position, t = black.position
        let pocket = AC.effectivePocketAimPoint(targetBall:t,pocketIndex:input.pocketIndex,surfaceY:bed)
        let g = AC.ghostBallPosition(targetBall:t,pocket:pocket,ballRadius:radius)
        for (key,point) in [("C",c),("T",t),("P",pocket),("G",g)] {
            XCTAssertEqual(xz(point),try numbers(raw[key]),key)
        }
        let access = try XCTUnwrap(scene.cueStrikeAccess(aim:aim))
        let pose = try XCTUnwrap(access.resolvedPose(spinX:Double(input.spinX),spinY:Double(input.spinY)))
        let playback = TrajectoryPlayback(recorder:rec,surfaceY:height)
        let follow = CueStroke.clampedFollowThroughPull(cueBallPosition:pose.pivot,aimDirection:aim,
            obstacleCenters:access.obstacles,elevation:pose.elevation,tipInset:pose.inset,surfaceY:bed,profile:access.profile)
        let endPull = max(follow,CueStroke.desiredFollowThroughPull(velocity:speed))
        let collision = CueClearance.firstCollisionTime(strikePosition:pose.pivot,aimDirection:aim,
            elevation:pose.elevation,endPull:endPull,holdDuration:CueStroke.exportFollowThroughHold,
            velocity:speed,ballsAt:{playback.allBallCentersByName(at:Float($0))})
        // These four shots must have a clear follow-through. Reject new cases that need early retraction.
        XCTAssertNil(collision)
        let u = simd_normalize(flat(aim))
        let initial = try XCTUnwrap(rec.framesByBallName[ShotInput.cueBallName]?.first?.velocity)
        let path = simd_normalize(flat(initial))
        func validAxis(_ axis:SIMD2<Float>) -> Bool { simd_distance(axis,u)<0.00001 }
        if input.spinX != 0 { XCTAssertFalse(validAxis(path)) }
        func cue(_ pull:Float) {
            scene.updateCueStick(cueBallPosition:pose.pivot,aimDirection:aim,pullBack:pull,
                elevationOverride:pose.elevation,tipInsetOverride:pose.inset,updatesCamera:false)
            let axis = stick.rootNode.convertVector(SCNVector3(0,0,-1),to:nil)
            XCTAssertTrue(validAxis(simd_normalize(flat(axis))))
        }
        cue(0)
        let model = try XCTUnwrap(stick.timingMotionNode)
        let (b0,b1) = model.boundingBox
        let tip = model.convertPosition(SCNVector3((b0.x+b1.x)/2,(b0.y+b1.y)/2,b0.z),to:nil)
        let back = stick.rootNode.convertVector(SCNVector3(0,0,1),to:nil)
        let rho = CuePhysics.tipCurvatureRadius
        let fromBall = vec(c)+simd_normalize(vec(pose.contact)-vec(c))*(radius+rho)
        let fromPole = vec(tip)+vec(back)*(rho-0.0001)
        XCTAssertLessThan(simd_distance(fromBall,fromPole),0.00001)
        XCTAssertEqual(simd_distance(vec(pose.contact),vec(c)),radius,accuracy:0.000001)
        let node = SCNNode()
        let camera = SCNCamera()
        camera.projectionDirection = .vertical
        camera.zNear=0.005
        camera.zFar=100
        camera.wantsExposureAdaptation=false
        node.camera=camera
        scene.rootNode.addChildNode(node)
        let renderer = SCNRenderer(device:nil,options:nil)
        renderer.scene=scene
        renderer.pointOfView=node
        renderer.autoenablesDefaultLighting=false
        renderer.delegate=scene.contactOcclusion
        let impact = SCNVector3(hit.center.x,height,hit.center.z)
        let aimEnd = SCNVector3(c.x+u.x*simd_distance(flat(c),flat(g)),height,c.z+u.y*simd_distance(flat(c),flat(g)))
        let focus = SCNVector3((t.x+g.x)/2,height,(t.z+g.z)/2)
        var views = [String:Row]()
        var active = ""
        func view(_ name:String) {
            if active==name { return }
            active=name
            SCNTransaction.begin()
            SCNTransaction.disableActions=true
            var look = focus
            var up = SCNVector3(0,1,0)
            if name=="eye" || name=="third" {
                let eye = name=="eye"
                let distance:Float = eye ? 0.90:1.65
                camera.usesOrthographicProjection=false
                camera.fieldOfView=eye ? 26:44
                node.position=SCNVector3(c.x-u.x*distance,bed+(eye ? 0.18:1.10),c.z-u.y*distance)
                look=eye ? SCNVector3((c.x+aimEnd.x)/2,height,(c.z+aimEnd.z)/2):SCNVector3(c.x,bed,c.z)
            } else {
                up=SCNVector3(0,0,-1)
                camera.usesOrthographicProjection=true
                switch name {
                case "table": look=SCNVector3(0,bed,0); camera.orthographicScale=0.86
                case "tip": look=c; camera.orthographicScale=0.063
                case "layout":
                    look=SCNVector3((c.x+t.x)/2,height,(c.z+t.z)/2)
                    camera.orthographicScale=Double(simd_distance(flat(c),flat(t)))*0.41
                default: camera.orthographicScale=0.093
                }
                node.position=SCNVector3(look.x,bed+1.8,look.z)
            }
            if camera.usesOrthographicProjection {
                // A vertical look-at introduces an unstable residual roll in SceneKit.
                // Right = world X, screen up = -Z, local back = Y.
                node.simdTransform = simd_float4x4(columns:(
                    SIMD4<Float>(1,0,0,0),SIMD4<Float>(0,0,-1,0),
                    SIMD4<Float>(0,1,0,0),SIMD4<Float>(node.simdPosition,1)))
            } else {
                node.look(at:look,up:up,localFront:SCNVector3(0,0,-1))
            }
            SCNTransaction.commit()
            SCNTransaction.flush()
            views[name]=["eye":xyz(node.position),"focus":xyz(look),"up":xyz(up),
                         "ortho":camera.usesOrthographicProjection,"scale":camera.orthographicScale,"fov":camera.fieldOfView]
        }
        func image(_ time:Double) -> UIImage {
            SCNTransaction.flush()
            return renderer.snapshot(atTime:time,with:size,antialiasingMode:.multisampling4X)
        }
        func pixel(_ v:SCNVector3) -> [Float] {
            let q=renderer.projectPoint(v)
            return [q.x,Float(size.height)-q.y,q.z]
        }
        var stills = [String:Row]()
        func still(_ key:String,_ angle:String,_ time:Float) throws {
            view(angle)
            try autoreleasepool {
                let photo=image(Double(time))
                try XCTUnwrap(photo.pngData()).write(to:directory.appendingPathComponent(key+".png"))
                let middle = pixel(node.convertPosition(SCNVector3(0,0,-1),to:nil))
                XCTAssertEqual(middle[0],960,accuracy:0.1)
                XCTAssertEqual(middle[1],540,accuracy:0.1)
                let marks = ["cue":white.position,"object":black.position,"contact":pose.contact,
                             "tip":tip,"impact":impact,"G":g,"P":pocket,"direction":aimEnd]
                stills[key]=["rig":angle,"t":time,"world":marks.mapValues(xyz),"pixels":marks.mapValues(pixel)]
            }
        }
        #if !V028_LESSON
        view("eye")
        for _ in 0..<3 { autoreleasepool { _ = image(0) } }
        try still("tip","tip",0)
        cue(CueStroke.addressPull)
        try still("eye","eye",0)
        try still("third","third",0)
        try still("start","table",0)
        let baseline = scene.rootNode.childNodes
        try installOverlapGhost(Ghost(scene:scene,ghost:g,clothY:bed))
        let line = scene.addLine(from:c,to:aimEnd,color:.white,radius:0.0016,placement:.table,layer:.aiming)
        let pot = scene.addDashedLine(from:t,to:pocket,color:.black,radius:0.0014,dash:0.015,gap:0.008,placement:.table,layer:.aiming)
        try still("layout","layout",0)
        try still("ghost","macro",0)
        try still("aim","eye",0)
        line.removeFromParentNode()
        pot.removeFromParentNode()
        scene.ghostBallNode?.isHidden=true
        for extra in scene.rootNode.childNodes where !baseline.contains(extra) { extra.removeFromParentNode() }
        #endif
        let objects = [(ShotInput.cueBallName,white),(ShotInput.targetBallName,black)]
        // Fixed phase boundaries: a frame sampled out of order must not inherit another camera's spin.
        var poses = [String:[simd_quatf]]()
        for (name,ball) in objects {
            let frames = try XCTUnwrap(rec.framesByBallName[name])
            var saved = [ball.simdOrientation]
            for (lo,hi) in zip(frames,frames.dropFirst()) {
                if hi.time>lo.time && lo.state != .pocketed {
                    let mid = try XCTUnwrap(playback.stateAt(ballName:name,time:(lo.time+hi.time)/2))
                    let delta = BallSpinIntegrator.delta(angularVelocity:mid.angularVelocity,dt:hi.time-lo.time)
                    saved.append(simd_normalize(delta*saved.last!))
                } else { saved.append(saved.last!) }
            }
            poses[name]=saved
        }
        let stroke = CueStroke.totalDuration(velocity:speed)
        func seek(_ time:Float) throws {
            let tau = max(time,0)
            SCNTransaction.begin()
            SCNTransaction.disableActions=true
            defer { SCNTransaction.commit() }
            for (name,ball) in objects {
                let frames = try XCTUnwrap(rec.framesByBallName[name])
                let idx = try XCTUnwrap(frames.lastIndex { $0.time<=tau })
                let base = frames[idx]
                let phase = try XCTUnwrap(playback.stateAt(ballName:name,time:tau))
                let mid = try XCTUnwrap(playback.stateAt(ballName:name,time:(base.time+tau)/2))
                let delta = BallSpinIntegrator.delta(angularVelocity:mid.angularVelocity,dt:tau-base.time)
                ball.simdOrientation=simd_normalize(delta*poses[name]![idx])
                ball.position=phase.position
                let alpha=playback.collectionOpacity(ballName:name,time:tau)
                ball.opacity=alpha ?? 1
                ball.isHidden=phase.motionState == .pocketed && alpha == nil
                if phase.motionState != .pocketed && alpha == nil {
                    XCTAssertEqual(phase.position.y,height,accuracy:0.000001)
                }
            }
            if time<0 {
                cue(CueStroke.pullBack(at:max(0,stroke+Double(time)),velocity:speed))
            } else if Double(time)<=CueStroke.followThroughDuration+CueStroke.exportFollowThroughHold {
                cue(CueClearance.pullBackAfterContact(tau:Double(time),endPull:endPull,velocity:speed))
            } else { scene.hideCueStick() }
        }
        let start = try XCTUnwrap(shot["start"] as? Int)
        let launch = try XCTUnwrap(clip["launch"] as? Int)
        let settled = try XCTUnwrap(clip["settled"] as? Int)
        let end = try XCTUnwrap(shot["end"] as? Int)
        XCTAssertEqual(launch+Int(ceil(Double(rec.duration)*Double(fps))),settled)
        XCTAssertLessThan(settled,end)
        let evt = try XCTUnwrap(clip["events"] as? [Row])
        XCTAssertEqual(evt.first?["frame"] as? Int,launch+Int(round(Double(hit.time)*Double(fps))))
        #if V028_LESSON
        try await lesson(scene:scene, camera:camera, node:node, white:white, black:black,
                         c:c, t:t, g:g, pocket:pocket, shaft:u, strike:pose.contact,
                         id:id, side:side, launch:launch, hit:hit.time, directory:directory,
                         seek:seek, image:image, pixel:pixel)
        #else
        for (key,time) in [("before",hit.time-1/120),("contact",hit.time),("after",hit.time+1/120)] {
            try seek(time)
            try still(key,"macro",time)
            if key=="contact" {
                XCTAssertEqual(xz(white.position),xz(hit.center))
                XCTAssertEqual(xz(black.position),xz(try XCTUnwrap(hit.targetCenter)))
                try still("impact","table",time)
            }
        }
        for (key,time) in [("middle",rec.duration/2),("end",rec.duration)] {
            try seek(time)
            try still(key,"table",time)
        }
        for (index,event) in p.events.enumerated() {
            if case .pocket = event.kind {
                let time = event.time-1/60
                try seek(time)
                try still("pot-"+String(index),"table",time)
            }
        }
        // 60 fps inspection segment. The same entry also exports the complete W4 interval.
        let env=ProcessInfo.processInfo.environment
        let full=(env["V028_FULL"] ?? env["TEST_RUNNER_V028_FULL"])=="1"
        let range = full ? start..<end : (launch-18)..<(launch+42)
        let writer=try VideoWriter(url:directory.appendingPathComponent("motion.mp4"),
            size:size,fps:fps,averageBitRate:24_000_000)
        var log = [Row]()
        let began = Date()
        view("table")
        for frame in range {
            try autoreleasepool {
                let time=Float(Double(frame-launch)/Double(fps))
                try seek(time)
                let picture = image(Double(frame-start)/Double(fps))
                try writer.append(XCTUnwrap(picture.cgImage))
                let entry:Row=["frame":frame,"time":time,"cue":xyz(white.position),"object":xyz(black.position)]
                log.append(entry)
                if frame==launch || frame==range.lowerBound || frame==range.upperBound-1 {
                    try XCTUnwrap(picture.pngData()).write(to:directory.appendingPathComponent("frame-\(frame).png"))
                }
            }
            if frame%12==0 { await Task.yield() }
        }
        try await writer.finish()
        let manifest:Row = ["id":id,"side":side,"source":digest(try encoded(raw)),
            "bed":bed,"shaft":xz(aim),"initial":xz(initial),"direction":xz(aimEnd),
            "strike":xyz(pose.contact),"pivot":xyz(pose.pivot),"tip":xyz(tip),"back":xyz(back),
            "tipRadius":rho,"elevation":pose.elevation,"endPull":endPull,
            "impact":xyz(impact),"time":hit.time,"duration":rec.duration,
            "shot":shot["id"]!,"launch":launch,"frames":log,"views":views,"stills":stills,
            "runtime":UIDevice.current.systemVersion,"motionSeconds":Date().timeIntervalSince(began)]
        try encoded(manifest).write(to:directory.appendingPathComponent("capture.json"),options:.atomic)
        #endif
        renderer.scene=nil
    }
}
