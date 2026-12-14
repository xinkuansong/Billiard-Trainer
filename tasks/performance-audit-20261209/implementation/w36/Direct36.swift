
#if DEBUG
// Isolated diagnostic target only. The observer calls the original implementation
// exactly once and never changes the drawable, order or presentation policy.
import ObjectiveC
import Metal
import QuartzCore

extension CAMetalLayer {
    @objc dynamic func w33_observeDrawable() -> CAMetalDrawable? {
        let begin = CACurrentMediaTime()
        let d = w33_observeDrawable()
        let end = CACurrentMediaTime()
        if let d { LampMotion.shared.observe(self, d, begin, end) }
        return d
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
    private var observed = false
    private weak var directLayer:CAMetalLayer?
    private let direct = ProcessInfo.processInfo.arguments.contains("-direct36")
    @MainActor private var worker:Direct36?
    @MainActor private var canvas:Surface36?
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
    func observe(_ layer:CAMetalLayer,_ d:CAMetalDrawable,_ begin:Double,_ end:Double) {
        guardLock.lock()
        let own = layer === directLayer
        let matching = layerIDs.contains(ObjectIdentifier(layer))
        nextID += 1
        let id=nextID
        guardLock.unlock()
        guard own || matching else {return}
        d.addPresentedHandler { [self] item in
            log(["k":"on","custom":own,"j":id,"t":item.presentedTime,"callback":CACurrentMediaTime()])
        }
        log(["k":"get","custom":own,"j":id,"t":begin,"end":end,"w":d.texture.width,"h":d.texture.height,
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
        guard let orig=class_getInstanceMethod(CAMetalLayer.self,#selector(CAMetalLayer.nextDrawable)),
              let wrap=class_getInstanceMethod(CAMetalLayer.self,#selector(CAMetalLayer.w33_observeDrawable))
              else {finish("observer unavailable");return}
        guardLock.lock()
        targetScene=ObjectIdentifier(vm.scene)
        layerIDs=Set(metal.map{ObjectIdentifier($0)})
        guardLock.unlock()
        method_exchangeImplementations(orig,wrap)
        observed=true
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
        if direct && !prepare36(vm,v,n) { finish("direct setup");return }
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
            if let w=worker {
                DispatchQueue.main.asyncAfter(deadline:.now()+0.42) {
                    w.stop36()
                }
            }
            DispatchQueue.main.asyncAfter(deadline:.now()+1.15) {
                guard self.worker == nil else {self.finish("direct failed to stop");return}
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
        if i==0 {worker?.start36(); vm.setAimTableDragging(true)}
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
    @MainActor private func prepare36(_ vm:PositionPlayViewModel,_ v:SCNView,_ n:Int)->Bool {
        guard let l=v.layer as? CAMetalLayer,let parent=v.superview,let delegate=v.delegate,let pov=v.pointOfView,
              l.pixelFormat == .bgra8Unorm_srgb, l.drawableSize.width > 0, l.drawableSize.height > 0 else { return false }
        let c=Surface36(frame:v.frame)
        c.isUserInteractionEnabled=false
        c.contentScaleFactor=v.contentScaleFactor
        let s=c.layer as! CAMetalLayer
        s.device=device32
        s.pixelFormat=l.pixelFormat
        s.colorspace=l.colorspace
        s.framebufferOnly=l.framebufferOnly
        s.drawableSize=l.drawableSize
        s.maximumDrawableCount=l.maximumDrawableCount
        guard let w=Direct36(layer:s,dev:device32) else {return false}
        v.isPlaying=false
        v.rendersContinuously=false
        v.isHidden=true
        v.scene=nil
        parent.insertSubview(c,aboveSubview:v)
        w.renderer.scene=vm.scene
        w.renderer.pointOfView=pov
        w.renderer.autoenablesDefaultLighting=v.autoenablesDefaultLighting
        w.renderer.delegate=delegate
        w.renderer.isPlaying=true
        canvas=c
        worker=w
        guardLock.lock()
        directLayer=s
        guardLock.unlock()
        log(["k":"directSetup","n":n,"t":CACurrentMediaTime(),"size":[w.ms.width,w.ms.height],
            "sampleCount":w.ms.sampleCount,"format":s.pixelFormat.rawValue,"frames":s.maximumDrawableCount,
            "color":w.ms.allocatedSize,"depth":w.depth.allocatedSize,"rect":NSCoder.string(for:c.frame)])
        return true
    }
    @MainActor func stopped36() {
        guard let v=view,let w=worker,let scene=w.renderer.scene,let pov=w.renderer.pointOfView else {finish("lost view");return}
        w.renderer.isPlaying=false
        w.renderer.delegate=nil
        w.renderer.scene=nil
        canvas?.removeFromSuperview()
        canvas=nil
        guardLock.lock()
        directLayer=nil
        guardLock.unlock()
        worker=nil
        v.scene=scene
        v.pointOfView=pov
        v.isHidden=false
        log(["k":"restored","t":CACurrentMediaTime()])
    }
    @MainActor private func save(_ file:String) {
        guardLock.lock();let events=buffer;guardLock.unlock()
        write(file,["events":events])
    }
    @MainActor private func finish(_ status:String) {
        running=false
        Mark36.set(false)
        selected=false
        if observed,let orig=class_getInstanceMethod(CAMetalLayer.self,#selector(CAMetalLayer.nextDrawable)),
           let wrap=class_getInstanceMethod(CAMetalLayer.self,#selector(CAMetalLayer.w33_observeDrawable)) {
            method_exchangeImplementations(orig,wrap)
            observed=false
        }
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

#if DEBUG
private final class Surface36:UIView {
    override class var layerClass:AnyClass { CAMetalLayer.self }
}

private final class Direct36:NSObject,@unchecked Sendable {
    let renderer:SCNRenderer
    let layer:CAMetalLayer
    let q:MTLCommandQueue
    let ms:MTLTexture
    let depth:MTLTexture
    private let state=NSLock()
    private var stopped=false
    private var seq=0
    private let rec=LampMotion.shared
    init?(layer:CAMetalLayer,dev:MTLDevice) {
        self.layer=layer
        renderer=SCNRenderer(device:dev,options:nil)
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:layer.pixelFormat,
            width:Int(layer.drawableSize.width),height:Int(layer.drawableSize.height),mipmapped:false)
        td.textureType = .type2DMultisample
        td.sampleCount=4
        td.usage = .renderTarget
        td.storageMode = .private
        guard let q=dev.makeCommandQueue(),let col=dev.makeTexture(descriptor:td) else {return nil}
        self.q=q
        ms=col
        td.pixelFormat = .depth32Float_stencil8
        guard let z=dev.makeTexture(descriptor:td) else {return nil}
        depth=z
        super.init()
    }
    func start36(){
        let thread=Thread { [self] in
            let dl=CADisplayLink(target:self,selector:#selector(tick36(_:)))
            dl.preferredFramesPerSecond=60
            dl.add(to:.current,forMode:.default)
            let deadline=CACurrentMediaTime()+6
            while !isStopped && CACurrentMediaTime()<deadline {
                autoreleasepool {
                    _ = RunLoop.current.run(mode:.default,before:Date(timeIntervalSinceNow:0.05))
                }
            }
            dl.invalidate()
            rec.log(["k":"threadEnd","t":CACurrentMediaTime(),"stopped":isStopped])
            DispatchQueue.main.async { LampMotion.shared.stopped36() }
        }
        thread.name="Direct36"
        thread.qualityOfService = .userInteractive
        thread.start()
    }
    private var isStopped: Bool { state.lock();defer{state.unlock()};return stopped }
    func stop36(){state.lock();stopped=true;state.unlock()}
    @objc private func tick36(_ link:CADisplayLink) {
        guard !isStopped else {return}
        seq+=1
        let id=seq
        let t=CACurrentMediaTime()
        guard let d=layer.nextDrawable(),let draw=q.makeCommandBuffer() else {
            rec.log(["k":"failed","t":t,"seq":id]);return
        }
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=ms
        pass.colorAttachments[0].resolveTexture=d.texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
        pass.depthAttachment.texture=depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.stencilAttachment.texture=depth
        pass.stencilAttachment.loadAction = .clear
        pass.stencilAttachment.storeAction = .dontCare
        let start=CACurrentMediaTime()
        renderer.render(atTime:start,viewport:CGRect(x:0,y:0,width:ms.width,height:ms.height),commandBuffer:draw,passDescriptor:pass)
        let encoded=CACurrentMediaTime()
        draw.addCompletedHandler { [rec] cmd in
            rec.log(["k":"gpu","seq":id,"t":cmd.gpuStartTime,"end":cmd.gpuEndTime,
                     "status":cmd.status.rawValue,"error":cmd.error?.localizedDescription ?? ""])
        }
        draw.present(d)
        draw.commit()
        rec.log(["k":"submit","t":t,"seq":id,"target":link.targetTimestamp,"start":start,"encoded":encoded,"end":CACurrentMediaTime()])
    }
}
#endif
