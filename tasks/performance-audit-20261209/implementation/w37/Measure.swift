
#if DEBUG
// Isolated diagnostic. Only the original SCNView handles input, projection, and rendering.
import UIKit
import Metal
import SceneKit
import QuartzCore

// Only installed in the standalone diagnostic build. The frame holds one
// drawable until SceneKit asks for it. No background prefetch or extra queue.
private final class EarlySurface37: CAMetalLayer {
    private struct Slot {
        var drawable: CAMetalDrawable
        var thread: UInt64
        var first: Double
        var ready: Double
    }
    private let mutex37 = NSLock()
    private var slot37: Slot?
    private var active37 = false
    func setActive37(_ enabled: Bool) {
        mutex37.lock()
        let extra = slot37
        active37 = enabled
        slot37 = nil
        mutex37.unlock()
        if extra != nil { LampMotion.shared.log(["k":"orphan37","t":CACurrentMediaTime()]) }
    }
    func prepare37() {
        mutex37.lock()
        guard active37 else {mutex37.unlock(); return}
        let unused = slot37 != nil
        slot37 = nil
        mutex37.unlock()
        if unused {LampMotion.shared.log(["k":"orphan37","t":CACurrentMediaTime()])}
        let start = CACurrentMediaTime()
        guard !Thread.isMainThread, let drawable = super.nextDrawable() else {
            LampMotion.shared.log(["k":"skip37","t":start,"main":Thread.isMainThread])
            return
        }
        let ready = CACurrentMediaTime()
        mutex37.lock()
        if active37 { slot37 = Slot(drawable:drawable,thread:pthread_self_id37(),first:start,ready:ready) }
        mutex37.unlock()
    }
    override func nextDrawable() -> CAMetalDrawable? {
        let consume = CACurrentMediaTime()
        mutex37.lock()
        let slot=slot37
        let active=active37
        slot37=nil
        mutex37.unlock()
        guard active else {return super.nextDrawable()}
        if let x=slot, x.thread==pthread_self_id37(), x.drawable.layer === self,
           x.drawable.texture.width == Int(drawableSize.width), x.drawable.texture.height == Int(drawableSize.height),
           x.drawable.texture.pixelFormat == pixelFormat, x.drawable.texture.device === device {
            LampMotion.shared.observe37(self,x.drawable,x.first,x.ready,consume,true)
            return x.drawable
        }
        let d=super.nextDrawable()
        let end=CACurrentMediaTime()
        if let d {LampMotion.shared.observe37(self,d,consume,end,consume,false)}
        else {LampMotion.shared.log(["k":"noDrawable37","t":consume])}
        return d
    }
    private func pthread_self_id37() -> UInt64 {
        var value: UInt64=0
        pthread_threadid_np(nil,&value)
        return value
    }
}

private func bits32(_ m: simd_float4x4) -> [UInt32] {
    (0..<4).flatMap { column in (0..<4).map { m[column][$0].bitPattern } }
}

final class LampMotion: NSObject, @unchecked Sendable {
    private let independentInput36 = DispatchQueue(label:"aim36",qos:.userInteractive)
    @MainActor private var loop36:CFRunLoopObserver?
    @MainActor private func schedule36(_ vm:PositionPlayViewModel,_ n:Int) {
        let mask = CFRunLoopActivity.beforeSources.rawValue | CFRunLoopActivity.beforeWaiting.rawValue | CFRunLoopActivity.afterWaiting.rawValue
        let obs = CFRunLoopObserverCreateWithHandler(nil,mask,true,0) { _,a in
            LampMotion.shared.log(["k":"loop","t":CACurrentMediaTime(),"phase":a.rawValue])
        }
        loop36=obs
        CFRunLoopAddObserver(CFRunLoopGetMain(),obs,.commonModes)
        let offset = CACurrentMediaTime()+0.08
        let base = DispatchTime.now()+0.08
        for i in 0...72 {
            let interval = Double(i)/60.0
            independentInput36.asyncAfter(deadline:base+interval) { [self] in
                let src = CACurrentMediaTime()
                DispatchQueue.main.async {
                    let entry = CACurrentMediaTime()
                    guard self.running,self.armNumber==n else { return }
                    self.log(["k":"arrival","n":n,"i":72*n+i,"t":entry,"due":offset+interval,"src":src])
                    self.step(vm,n,i)
                }
            }
        }
    }

    static let shared = LampMotion()
    private let legacy = ProcessInfo.processInfo.arguments.contains("-oldRig")
    private let folder = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent("Live-"+String(ProcessInfo.processInfo.processIdentifier))
    @MainActor var didStart=false
    @MainActor func enter(_ vm: PositionPlayViewModel) {
        guard !didStart else { return }
        didStart=true
        write("started",["pid":ProcessInfo.processInfo.processIdentifier,"legacy":legacy])
        DispatchQueue.main.asyncAfter(deadline:.now()+2.5) {
            _=vm.requestPlayerView(.thirdPerson,resetThirdPerson:true)
            DispatchQueue.main.asyncAfter(deadline:.now()+1.5) {
                _=vm.requestPlayerView(.firstPerson)
                DispatchQueue.main.asyncAfter(deadline:.now()+2.5) {self.start(vm)}
            }
        }
    }
    func write(_ name:String,_ row:[String:Any]) {
        do {
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try JSONSerialization.data(withJSONObject:row).write(to:folder.appendingPathComponent(name+".json"),options:.atomic)
        } catch {NSLog("motion %@",String(describing:error))}
    }
    private let guardLock = NSLock()
    @MainActor weak var coordinator: AngleSceneView.Coordinator?
    @MainActor var selected = false
    @MainActor var armNumber = -1
    @MainActor func applies(_ v: SCNView) -> Bool {selected && v === view}
    private var buffer = [[String:Any]]()
    private var layerIDs = Set<ObjectIdentifier>()
    private var nextID = 0
    private var targetScene: ObjectIdentifier?
    private weak var surface37:EarlySurface37?
    private var targetID37:ObjectIdentifier?
    func update37(_ renderer:SCNSceneRenderer) {
        guardLock.lock()
        let surface = ObjectIdentifier(renderer) == targetID37 ? surface37 : nil
        guardLock.unlock()
        surface?.prepare37()
    }
    @MainActor weak var view: SCNView?
    @MainActor var running = false
    @MainActor private var origin: SCNVector3?
    @MainActor private var device32: MTLDevice!
    func log(_ row:[String:Any]) {
        guardLock.lock()
        buffer.append(row)
        guardLock.unlock()
    }
    func will(_ renderer: SCNSceneRenderer, _ scene: SCNScene) {
        guardLock.lock()
        let tracked = targetScene == ObjectIdentifier(scene)
        let custom = !(renderer is SCNView)
        guardLock.unlock()
        guard tracked else {return}
        let t=CACurrentMediaTime()
        let m=renderer.pointOfView?.presentation.simdTransform ?? matrix_identity_float4x4
        log(["k":"will","custom":custom,"t":t,"pose":bits32(m)])
    }
    func observe37(_ layer:CAMetalLayer,_ d:CAMetalDrawable,_ begin:Double,_ end:Double,_ consumed:Double,_ prepared:Bool) {
        guardLock.lock()
        let match = layer === surface37
        nextID += 1
        let id=nextID
        guardLock.unlock()
        guard match else {return}
        d.addPresentedHandler { [self] item in
            log(["k":"on","custom":false,"j":id,"t":item.presentedTime,"callback":CACurrentMediaTime()])
        }
        log(["k":"get","custom":false,"j":id,"t":begin,"end":end,"w":d.texture.width,"h":d.texture.height,
             "consume":consumed,"prepared":prepared,"main":Thread.isMainThread,
             "format":d.texture.pixelFormat.rawValue,"drawable":d.drawableID,"texture":String(describing:ObjectIdentifier(d.texture))])
    }
    @MainActor func start(_ vm: PositionPlayViewModel) {
        guard let v=vm.scene.closeupViewport, v.window != nil, let dev=v.device,
              v.antialiasingMode == .multisampling4X, vm.canNudgeP01TableAim,
              vm.scene.cameraRig?.playerView == .firstPerson else { finish("invalid entry"); return }
        coordinator=(v as? LayoutAwareSceneView)?.wakeCoordinator
        view=v
        device32=dev
        func layers(_ l:CALayer) -> [CALayer] { [l]+(l.sublayers ?? []).flatMap(layers) }
        let all=layers(v.layer)
        let metal=all.compactMap{$0 as? CAMetalLayer}
        UIDevice.current.isBatteryMonitoringEnabled=true
        let config:[String:Any]=["layers":all.map{String(describing:type(of:$0))},"width":v.bounds.width * v.contentScaleFactor,
            "height":v.bounds.height * v.contentScaleFactor,"fps":v.preferredFramesPerSecond,"format":v.colorPixelFormat.rawValue,
            "aa":v.antialiasingMode.rawValue,"scale":v.contentScaleFactor,"thermal":ProcessInfo.processInfo.thermalState.rawValue,
            "power":ProcessInfo.processInfo.isLowPowerModeEnabled,"charging":UIDevice.current.batteryState.rawValue,
            "level":UIDevice.current.batteryLevel,"brightness":v.window!.screen.brightness,
            "delegate":String(describing:v.delegate),"profile":vm.scene.renderingProfile.rawValue,
            "lighting":vm.scene.safeClothSupportState.probeCacheIdentity,"app":UIApplication.shared.applicationState.rawValue]
        write("config",config)
        var lights=[[String:Any]]()
        vm.scene.rootNode.enumerateChildNodes { node,_ in
            if let l=node.light {
                lights.append(["type":l.type.rawValue,"shadow":l.castsShadow,"intensity":Double(l.intensity)])
            }
        }
        write("rig",["lights":lights,"legacy":legacy])
        guard lights.count==(legacy ? 5:2),lights.filter({ ($0["shadow"] as? Bool)==true }).count==(legacy ? 1:0)
            else {finish("lights");return}
        guard let metalView=v.layer as? EarlySurface37, metal.count==1,
              metalView.device === dev,metalView.pixelFormat==v.colorPixelFormat else {finish("surface invalid");return}
        guardLock.lock()
        targetScene=ObjectIdentifier(vm.scene)
        targetID37=ObjectIdentifier(v)
        surface37=metalView
        guardLock.unlock()
        metalView.setActive37(true)
        running=true
        Mark36.set(true)
        guard coordinator?.scnView === v else {finish("coordinator mismatch");return}
        vm.setAimTableDragging(true)
        vm.nudgeP01TableFreeAim(byDegrees:0.14)
        vm.setAimTableDragging(false)
        guard let seed=vm.currentPlayerAim else {finish("no initial aim");return}
        origin=seed
        arm(vm,0)
    }
    @MainActor private func arm(_ vm: PositionPlayViewModel,_ n:Int) {
        guard let seed=origin, let v=view,v.window != nil else {finish("window lost");return}
        armNumber = -1
        selected=false
        guard let aim=vm.currentPlayerAim, aim.x.isFinite, seed.x.isFinite else {finish("aim");return}
        vm.nudgeP01TableFreeAim(byDegrees:0.14)
        log(["k":"arm","n":n,"t":CACurrentMediaTime()])
        DispatchQueue.main.asyncAfter(deadline:.now()+1.25) {self.idle(vm,n,0)}
    }
    @MainActor private func idle(_ vm:PositionPlayViewModel,_ n:Int,_ count:Int) {
        guard let v=view, v.window != nil,let c=coordinator, c.scnView === v else {finish("missing coordinator");return}
        if (v.isPlaying || vm.isComputing || !c.paused33) && count < 30 {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.1){self.idle(vm,n,count+1)}
            return
        }
        selected = !legacy
        armNumber=n
        state(vm,"before",n)
        schedule36(vm,n)
    }
    @MainActor private func state(_ vm:PositionPlayViewModel,_ name:String,_ n:Int) {
        let s=vm.scene
        func attached(_ node:SCNNode) -> Bool {
            var z:SCNNode?=node
            while let x=z {
                if x.isHidden || x.opacity<=0.001 {return false}
                if x === s.rootNode {return true}
                z=x.parent
            }
            return false
        }
        let trajectories=Mirror(reflecting:vm).children.first(where:{$0.label=="trajectoryNodes"})?.value as? [SCNNode]
        var row:[String:Any]=["k":name,"n":n,"t":CACurrentMediaTime(),"mem":device32.currentAllocatedSize,
              "fps":view?.preferredFramesPerSecond ?? -1,"playing":view?.isPlaying ?? false,
              "foreground":UIApplication.shared.applicationState == .active,"thermal":ProcessInfo.processInfo.thermalState.rawValue]
        row["balls"]=s.allBallNodes.values.filter{attached($0)}.count
        row["stick"]=s.cueStick.map{attached($0.rootNode)} ?? false
        row["paths"]=s.closeupCuePath.count
        row["lines"]=trajectories?.filter{attached($0)}.count ?? -1
        row["pending"]=vm.isComputing
        if let d=vm.currentPlayerAim {
            let expected=PositionPlayShotSolver.canvasDirection(fromScene:d)
            row["finalMatch"]=vm.solvedShot?.shot.freeAim?.x==expected.x && vm.solvedShot?.shot.freeAim?.y==expected.y
            row["complete"]=vm.solvedShot?.prediction.hasFinalTableState ?? false
            row["direction"]=[d.x.bitPattern,d.z.bitPattern]
        }
        row["first"]=s.cameraRig?.playerView == .firstPerson
        row["free"]=vm.aimMode == .free
        row["detail"]=String(describing:s.effectiveTrajectoryDetail)
        row["pose"]=bits32(s.cameraNode.simdTransform)
        row["visible"]=view?.window != nil && view?.isHidden == false
        row["paused"]=coordinator?.paused33 ?? false
        row["candidate"]=selected
        row["inWindow"]=view?.scene === vm.scene
        row["surface37"]=view?.layer === surface37
        row["gestures"]=view?.gestureRecognizers?.count ?? 0
        row["viewport"]=view === s.closeupViewport
        row["pointOfView"]=view?.pointOfView === s.cameraNode
        row["ortho"]=s.cameraNode.camera?.usesOrthographicProjection ?? true
        row["fov"]=Double(s.cameraNode.camera?.fieldOfView ?? -1)
        row["layerCount"]=(view?.layer as? CAMetalLayer)?.maximumDrawableCount ?? -1
        log(row)
    }
    @MainActor private func step(_ vm:PositionPlayViewModel,_ n:Int,_ i:Int) {
        guard ProcessInfo.processInfo.thermalState.rawValue < 2,UIApplication.shared.applicationState == .active else {finish("thermal or inactive");return}
        guard let c=coordinator,let v=view,c.scnView === v else {finish("lost coordinator");return}
        if i==72 {
            if let observer=loop36 { CFRunLoopRemoveObserver(CFRunLoopGetMain(),observer,.commonModes);loop36=nil }
            log(["k":"release","t":CACurrentMediaTime(),"n":n])
            vm.setAimTableDragging(false)
            DispatchQueue.main.asyncAfter(deadline:.now()+1.15) {
                self.state(vm,"after",n)
                self.save("phase"+String(n))
                if n==1 { self.finish("complete") }
                else {
                    _=vm.requestPlayerView(.thirdPerson,resetThirdPerson:true)
                    DispatchQueue.main.asyncAfter(deadline:.now()+1.75) {self.arm(vm,n+1)}
                }
            }
            return
        }
        let wake=CACurrentMediaTime()
        c.requestInteractiveFrames(wakeOnly:i>0)
        let woke=CACurrentMediaTime()
        if i==0 {vm.setAimTableDragging(true)}
        let id=72*n+i
        let delta:Float=i%36<18 ? 0.14 : -0.14
        let enabled=vm.canNudgeP01TableAim

        let begin=CACurrentMediaTime()
        let c0=clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        vm.nudgeP01TableFreeAim(byDegrees:delta)
        let end=CACurrentMediaTime()
        let cpu=Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)-c0)/1e6

        let aim=vm.currentPlayerAim ?? SCNVector3Zero
        log(["k":"input","n":n,"i":id,"wake":wake,"woke":woke,"fps":v.preferredFramesPerSecond,"playing":v.isPlaying,"delta":delta,"enabled":enabled,"start":begin,"end":end,"cpu":cpu,
            "pose":bits32(vm.scene.cameraNode.simdTransform),"aim":[aim.x.bitPattern,aim.y.bitPattern,aim.z.bitPattern]])
        log(["k":"post","n":n,"i":id,"t":CACurrentMediaTime()])
    }
    @MainActor private func save(_ file:String) {
        guardLock.lock();let events=buffer;guardLock.unlock()
        write(file,["events":events])
    }
    @MainActor private func finish(_ status:String) {
        running=false
        Mark36.set(false)
        selected=false
        surface37?.setActive37(false)
        guardLock.lock()
        targetScene=nil
        targetID37=nil
        guardLock.unlock()
        save("motion")
        write("done",["status":status,"pid":ProcessInfo.processInfo.processIdentifier,"time":CACurrentMediaTime()])
    }
}


struct Mark36 {
    private final class Gate: @unchecked Sendable { let mutex=NSLock();var enabled=false }
    private static let state=Gate()
    static func set(_ enabled:Bool) {
        state.mutex.lock();state.enabled=enabled;state.mutex.unlock()
    }
    let started:Double
    let cpu:UInt64
    init(){
        Self.state.mutex.lock();let on=Self.state.enabled;Self.state.mutex.unlock()
        self.started=on ? CACurrentMediaTime() : 0
        self.cpu=on ? clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) : 0
    }
    func end(_ label:String){
        guard started>0 else {return}
        let done=CACurrentMediaTime()
        let cost=Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)-cpu)/1e6
        LampMotion.shared.log(["k":"span","name":label,"t":started,"end":done,"cpu":cost,"main":Thread.isMainThread])
    }
}
#endif
