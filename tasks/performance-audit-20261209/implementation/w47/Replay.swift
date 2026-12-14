#if DEBUG
import UIKit
import SceneKit
import Combine

// Only compiled into the disposable snapshot. Inject at the page callback boundary,
// after the physical recognizer's point-to-angle conversion. Do not synthesize touches.
extension AngleSceneView.Coordinator {
    func begin47() -> Bool {
        guard let rig = scene.cameraRig, let context = currentP01PanContext(rig),
              resolveP01AimPan?() != nil, !p01AimPanActive else { return false }
        requestInteractiveFrames()
        p01PanContext = context
        p01AimPanActive = true
        onAimDragActiveChanged?(true)
        return true
    }

    func move47(_ delta: Float) -> Bool {
        validateP01Pan()
        guard p01AimPanActive, let handler = resolveP01AimPan?() else { return false }
        requestInteractiveFrames(wakeOnly: true)
        handler(delta)
        return true
    }

    func end47(cancelled: Bool) {
        if cancelled { discardP01Pan() } else { finishP01Pan() }
    }
}

@MainActor final class DailyReplay47 {
    static let shared = DailyReplay47()
    let control = ProcessInfo.processInfo.arguments.contains("-w47Control")
    let deltas: [UInt32] = INPUT47
    weak var bridge: AngleSceneView.Coordinator?
    var pages = 0, forwards = 0, published = 0, local = 0, intents = 0, visible = 0, draws = 0
    var wheel: BTAimWheel?
    var started = false
    var images = [String:Bool]()
    var results = [String:Any]()
    var steps = [[String:Any]]()
    var final = [String:Any]()
    var counts = [String:Any]()
    let dir = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
        .appendingPathComponent("DailyReplay47")
    func write(_ name:String, _ data:Data) {
        do {
            try FileManager.default.createDirectory(at:dir, withIntermediateDirectories:true)
            try data.write(to:dir.appendingPathComponent(name),options:.atomic)
        } catch { NSLog("W47 %@", String(describing:error)) }
    }
    func save(_ state:String) {
        results["pid"] = ProcessInfo.processInfo.processIdentifier
        results["status"] = state
        results["control"] = control
        results["steps"] = steps
        results["final"] = final
        results["counts"] = counts
        results["captures"] = images
        do { write("state.json", try JSONSerialization.data(withJSONObject:results,options:.sortedKeys)) }
        catch { NSLog("W47 %@", String(describing:error)) }
    }
    private func vector(_ v:SCNVector3) -> [UInt32] { [v.x.bitPattern,v.y.bitPattern,v.z.bitPattern] }
    private func camera(_ model:PositionPlayViewModel) -> [UInt32] {
        var matrix = model.scene.cameraNode.simdTransform
        return withUnsafeBytes(of:&matrix) { Array($0.bindMemory(to:UInt32.self)) }
    }
    private func reading(_ model:PositionPlayViewModel) -> [String:Any] {
        var result:[String:Any] = ["direction": model.currentPlayerAim.map(vector) ?? [],
            "gain":model.aimWheelDegreesPerPoint.bitPattern, "camera":camera(model),
            "wheel":model.isAimWheelDragging, "table":model.isAimTableDragging,
            "closeupEnabled":model.scene.tablePreferences?.enabled(.closeup) == true,
            "first":model.scene.cameraRig?.playerView == .firstPerson,
            "free":model.aimMode == .free, "focus":model.freeAimContact?.targetKey ?? ""]
        if let hit=model.freeAimContact {
            result["ghost"]=vector(hit.ghost)
            result["angle"]=hit.cutAngleDeg.bitPattern
        }
        return result
    }
    private func settled(_ model:PositionPlayViewModel) -> [String:Any] {
        var row=reading(model)
        row["computing"]=model.isComputing
        row["feasible"]=model.isFeasible
        row["busy"]=model.shotControlsBusy
        row["wheelGain"]=wheel?.degreesPerPoint.bitPattern ?? 0
        row["hudCue"]=model.scene.closeupCuePath.map(vector)
        row["hudObject"]=model.scene.closeupObjectPaths.mapValues { $0.map(vector) }
        row["fov"]=Double(model.scene.cameraNode.camera!.fieldOfView).bitPattern
        if let solved=model.solvedShot, let aim=model.currentPlayerAim {
            let pred=solved.prediction
            let expected=PositionPlayShotSolver.canvasDirection(fromScene:aim)
            row["current"]=solved.shot.freeAim?.x==expected.x && solved.shot.freeAim?.y==expected.y
            row["complete"]=pred.hasFinalTableState
            row["cue"]=pred.cuePath.map(vector)
            row["object"]=pred.objectPath.map(vector)
            row["extra"]=pred.extraBallPaths.mapValues { $0.map(vector) }
            row["final"]=pred.finalPositions.mapValues(vector)
            row["pocketed"]=pred.pocketedBalls
            row["firstContact"]=pred.firstContact.map(vector) ?? []
            row["strike"]=pred.strikeDirection.map(vector) ?? []
            row["time"]=pred.duration.bitPattern
            row["events"]=pred.events.map { [$0.time.bitPattern.description,String(describing:$0.kind)] }
        }
        return row
    }
    private func capture(_ model:PositionPlayViewModel,_ name:String) {
        guard let window=model.scene.closeupViewport?.window else { return }
        let image=UIGraphicsImageRenderer(bounds:window.bounds).image { _ in
            images[name]=window.drawHierarchy(in:window.bounds, afterScreenUpdates:true)
        }
        if let data=image.pngData() { write(name+".png",data) }
    }
    private func zero() { pages=0;forwards=0;published=0;local=0;intents=0;visible=0;draws=0 }
    private func report() -> [String:Int] {
        ["pages":pages,"forwarded":forwards,"published":published,"filtered":local,
         "intents":intents,"visible":visible,"draws":draws]
    }
    private func pause(_ ms:UInt64) async throws { try await Task.sleep(nanoseconds:ms*1_000_000) }
    private func wait(_ model:PositionPlayViewModel) async throws {
        for _ in 0..<120 {
            try await pause(25)
            if !model.isComputing && !model.shotControlsBusy && !model.cameraTransitionBusy && model.solvedShot != nil { break }
        }
        try await pause(700)
    }
    func replay(_ model:PositionPlayViewModel, setLoupe:@escaping (Bool)->Void) async {
        guard !started else { return }
        started=true
        defer { wheel=nil }
        save("entered")
        do {
            try await wait(model)
            guard let c=bridge, c.scene === model.scene, let view=model.scene.closeupViewport,
                  view.window != nil, view.pointOfView === model.scene.cameraNode,
                  model.scene.cameraRig?.playerView == .firstPerson, model.canNudgeP01TableAim,
                  model.scene.tablePreferences?.enabled(.closeup) == false,
                  model.aimMode == .free, !model.isComputing, wheel != nil else {save("entry mismatch");return}
            results["view"]=String(describing:type(of:view))
            results["dimensions"]=[view.bounds.width,view.bounds.height,view.contentScaleFactor]
            results["visibleBalls"]=model.scene.allBallNodes.filter{!$0.value.isHidden}.mapValues{vector($0.position)}
            results["mode"]=String(describing:model.scene.effectiveTrajectoryDetail)
            final["before"]=settled(model)
            capture(model,"before")
            try await pause(280)
            zero()
            guard c.begin47() else {save("no pan");return}
            let begin=CACurrentMediaTime()
            for (i,bits) in deltas.enumerated() {
                let n=intents
                guard c.move47(Float(bitPattern:bits)) else {save("interrupted \(i)");return}
                var shot=reading(model)
                shot["delta"]=bits
                shot["requests"]=intents-n
                steps.append(shot)
                try await pause(17)
            }
            results["elapsed"]=CACurrentMediaTime()-begin
            results["gainOnHandoff"]=wheel?.degreesPerPoint.bitPattern ?? 0
            counts["pan"]=report()
            c.end47(cancelled:false)
            try await wait(model)
            final["release"]=settled(model)
            counts["release"]=report()
            capture(model,"release")
            save("released")
            guard let w=wheel, let drag=w.onDragActiveChanged else {save("no wheel");return}
            zero()
            drag(true)
            w.onNudge(w.degreesPerPoint)
            steps.append(reading(model))
            try await pause(70)
            w.onNudge(-2*w.degreesPerPoint)
            steps.append(reading(model))
            drag(false)
            try await wait(model)
            final["wheel"]=settled(model)
            counts["wheel"]=report()
            setLoupe(true)
            try await pause(540)
            zero()
            guard c.begin47() else {save("no closeup pan");return}
            for bits in deltas.reversed() {
                guard c.move47(-Float(bitPattern:bits)) else {save("closeup interrupted");return}
                steps.append(reading(model))
                try await pause(17)
            }
            try await pause(220)
            results["hasSnapshot"]=model.closeupSnapshot != nil
            capture(model,"loupe")
            counts["loupe"]=report()
            c.end47(cancelled:true)
            try await wait(model)
            final["cancel"]=settled(model)
            counts["cancel"]=report()
            setLoupe(false)
            try await pause(620)
            zero()
            guard c.begin47(),c.move47(0.125) else {save("no restart");return}
            steps.append(reading(model))
            c.end47(cancelled:false)
            try await wait(model)
            final["restart"]=settled(model)
            counts["restart"]=report()
            results["idle"]=(!view.isPlaying)
            results["foreground"]=UIApplication.shared.applicationState == .active
            save("done")
        } catch {save(String(describing:error))}
    }
}
#endif
