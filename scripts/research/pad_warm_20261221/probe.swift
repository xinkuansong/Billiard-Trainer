
import UIKit
import SceneKit

// Compiled into the isolated copy only. All event times share one monotonic clock.
final class PadWarmProbe: NSObject, @unchecked Sendable {
    static let shared = PadWarmProbe()
    static let options = ProcessInfo.processInfo.environment
    static let candidate = options["PAD_MODE"] != "base"
    static let duration = Int(options["PAD_DURATION"] ?? "") ?? 2000
    static let route = options["PAD_ROUTE"] ?? "daily"
    private let lock = NSLock()
    private let start = CACurrentMediaTime()
    private var events = [String:Double]()
    private var sceneID: ObjectIdentifier?
    private var rendererID: ObjectIdentifier?
    private var didStart = false
    private var didFinish = false
    @MainActor private var display: CADisplayLink?
    @MainActor private var isIdle: (() -> Bool)?
    @MainActor private var last: Double = 0
    @MainActor private var gap: Double = 0
    @MainActor private var samples = 0
    @MainActor private var routed = false
    @MainActor private var saved = false
    static func mark(_ name: String) {
        let p = shared, t = CACurrentMediaTime()
        p.lock.lock(); defer { p.lock.unlock() }
        if p.events[name] == nil { p.events[name] = (t-p.start)*1000 }
    }
    static func step(_ name: String) { mark((Thread.isMainThread ? "ui." : "bg.") + name) }
    @MainActor static func welcome() {
        guard options["PAD_ID"] != nil else { return }; mark("welcome")
        let p = shared
        guard p.display == nil else { return }
        let d = CADisplayLink(target: p, selector: #selector(tick))
        p.display = d
        d.add(to: .main, forMode: .common)
        DispatchQueue.main.asyncAfter(deadline: .now()+11) { p.save() }
    }
    @MainActor static func enter(_ router: AppRouter) {
        guard options["PAD_ID"] != nil, !shared.routed else { return }
        mark("home")
        shared.routed = true
        DispatchQueue.main.async {
            if route == "daily" {
                mark("action")
                router.trainingPath.append(TrainingRoute.dailyClearance)
                DispatchQueue.main.async { mark("nextMainTurn") }
            } else {
                mark("switchTab")
                router.selectedTab = .angle
                DispatchQueue.main.asyncAfter(deadline: .now()+0.35) {
                    mark("action")
                    router.anglePath.append(AngleRoute.positionPlayComposer)
                    DispatchQueue.main.async { mark("nextMainTurn") }
                }
            }
        }
    }
    @MainActor static func bind(_ scene: SCNScene, idle: @escaping () -> Bool) {
        let p = shared
        p.isIdle = idle
        p.lock.lock(); p.sceneID = ObjectIdentifier(scene); p.lock.unlock()
        mark("setup")
    }
    static func frame(_ scene: SCNScene, _ renderer: SCNSceneRenderer, will: Bool) {
        let p = shared
        p.lock.lock(); defer { p.lock.unlock() }
        guard !p.didFinish, p.sceneID == ObjectIdentifier(scene), p.events["configured"] != nil else { return }
        let id = ObjectIdentifier(renderer as AnyObject)
        if will && !p.didStart { p.rendererID = id; p.didStart = true }
        if !will && p.didStart && id == p.rendererID {
            p.events["frame"] = (CACurrentMediaTime()-p.start)*1000
            p.didFinish = true
        }
    }
    @MainActor @objc private func tick() {
        let t = CACurrentMediaTime()
        if !routed {
            if last > 0 { gap = max(gap, t-last) }
            last = t; samples += 1
        } else {
            Self.mark("nextTick")
        }
        lock.lock(); let finished = didFinish; let active = events["action"] != nil; lock.unlock()
        if active { Self.mark("tickAfterAction") }
        if finished && isIdle?() == true {
            Self.mark("ready")
            display?.invalidate()
            DispatchQueue.main.asyncAfter(deadline:.now()+1.65) { self.save() }
        }
    }
    @MainActor private func save() {
        guard !saved else { return }
        saved = true
        lock.lock(); let copy = events; lock.unlock()
        let info = ProcessInfo.processInfo
        var task = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue:task)/4)
        let kr = withUnsafeMutablePointer(to:&task) {
            $0.withMemoryRebound(to:integer_t.self, capacity:Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        let data: [String:Any] = ["events":copy, "mode":Self.candidate ? "fast":"base", "duration":Self.duration,
          "route":Self.route, "id":Self.options["PAD_ID"] ?? "manual", "pid":info.processIdentifier,
          "thermal":info.thermalState.rawValue, "lowPower":info.isLowPowerModeEnabled,
          "footprintMB":kr == KERN_SUCCESS ? Double(task.phys_footprint)/1e6 : -1,
          "maxGapMS":gap*1000, "ticks":samples]
        do {
            let raw = try JSONSerialization.data(withJSONObject:data, options:.sortedKeys)
            try raw.write(to: URL.documentsDirectory.appending(path:"PadWarm.json"), options:.atomic)
            print("PADWARM_RESULT " + String(decoding:raw,as:UTF8.self))
            fflush(stdout)
        } catch { print("PADWARM_ERROR \(error)") }
    }
}
