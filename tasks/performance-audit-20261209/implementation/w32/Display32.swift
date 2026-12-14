// Isolated diagnostic target only. The observer calls the original implementation
// exactly once and never changes the drawable, order or presentation policy.
import ObjectiveC
import Metal
import QuartzCore

extension CAMetalLayer {
    @objc dynamic func w32_observeDrawable() -> CAMetalDrawable? {
        let begin = CACurrentMediaTime()
        let d = w32_observeDrawable()
        let end = CACurrentMediaTime()
        if let d { Display32.shared.observe(self, d, begin, end) }
        return d
    }
}

private func bits32(_ m: simd_float4x4) -> [UInt32] {
    (0..<4).flatMap { column in (0..<4).map { m[column][$0].bitPattern } }
}

private final class Display32: NSObject, @unchecked Sendable {
    static let shared = Display32()
    private let wave = Wave27.shared
    private let guardLock = NSLock()
    private let work = DispatchQueue(label:"display32.encode",qos:.userInteractive)
    private var buffer = [[String:Any]]()
    private var monitor: CAMetalLayer?
    private var tag = 0
    private var layerIDs = Set<ObjectIdentifier>()
    private var nextID = 0
    private var targetScene: ObjectIdentifier?
    private var observed = false
    private var lastResource = 0
    @MainActor weak var view: SCNView?
    @MainActor var running = false
    @MainActor var split = false
    @MainActor private var origin: SCNVector3?
    @MainActor private var link: CADisplayLink?
    @MainActor private var device32: MTLDevice!
    @MainActor private var host: UIView?
    @MainActor private var count = 0
    @MainActor private var capture = false
    @MainActor private var phase = -1
    private var worker: Worker32?

    func log(_ row:[String:Any]) {
        guardLock.lock()
        buffer.append(row)
        guardLock.unlock()
    }
    func will(_ renderer: SCNSceneRenderer, _ scene: SCNScene) {
        guardLock.lock()
        let tracked = targetScene == ObjectIdentifier(scene)
        let custom = worker?.renderer === renderer
        guardLock.unlock()
        guard tracked else {return}
        let t=CACurrentMediaTime()
        let m=renderer.pointOfView?.presentation.simdTransform ?? matrix_identity_float4x4
        log(["k":"will","custom":custom,"t":t,"pose":bits32(m)])
    }
    func observe(_ layer:CAMetalLayer,_ d:CAMetalDrawable,_ begin:Double,_ end:Double) {
        guardLock.lock()
        let own = layer === monitor
        let matching = layerIDs.contains(ObjectIdentifier(layer))
        nextID += 1
        let id=nextID
        if own {lastResource=id}
        guardLock.unlock()
        guard own || matching else {return}
        d.addPresentedHandler { [self] item in
            log(["k":"on","custom":own,"j":id,"t":item.presentedTime,"callback":CACurrentMediaTime()])
        }
        log(["k":"get","custom":own,"j":id,"t":begin,"end":end,"w":d.texture.width,"h":d.texture.height,
             "format":d.texture.pixelFormat.rawValue])
    }
    func resourceID() -> Int {
        guardLock.lock();defer{guardLock.unlock()}
        return lastResource
    }
    @MainActor func start(_ vm: PositionPlayViewModel) {
        guard let v=vm.scene.closeupViewport, v.window != nil, let dev=v.device,
              v.antialiasingMode == .multisampling4X, vm.canNudgeP01TableAim,
              vm.scene.cameraRig?.playerView == .firstPerson else { finish("invalid entry"); return }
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
        wave.save("config",config)
        guard let orig=class_getInstanceMethod(CAMetalLayer.self,#selector(CAMetalLayer.nextDrawable)),
              let wrap=class_getInstanceMethod(CAMetalLayer.self,#selector(CAMetalLayer.w32_observeDrawable))
              else {finish("observer unavailable");return}
        guardLock.lock()
        targetScene=ObjectIdentifier(vm.scene)
        layerIDs=Set(metal.map{ObjectIdentifier($0)})
        guardLock.unlock()
        method_exchangeImplementations(orig,wrap)
        observed=true
        running=true
        v.isPlaying=true
        vm.setAimTableDragging(true)
        vm.nudgeP01TableFreeAim(byDegrees:0.14)
        guard let seed=vm.currentPlayerAim else {finish("no initial aim");return}
        origin=seed
        DispatchQueue.main.asyncAfter(deadline:.now()+0.65){self.arm(vm,0)}
    }
    @MainActor private func arm(_ vm:PositionPlayViewModel,_ n:Int) {
        guard let v=view, let seed=origin, v.window != nil else {finish("window lost");return}
        phase=n
        if n==1 {
            let layer=v.layer as? CAMetalLayer ?? v.layer.sublayers?.compactMap{$0 as? CAMetalLayer}.first
            let dims=layer?.drawableSize ?? CGSize(width:v.bounds.width*v.contentScaleFactor,height:v.bounds.height*v.contentScaleFactor)
            let format=layer?.pixelFormat ?? v.colorPixelFormat
            guard format == .bgra8Unorm_srgb || format == .bgra8Unorm, dims.width>0, dims.height>0,
                  let parent=v.superview,let delegate=v.delegate,let pov=v.pointOfView else {finish("unsupported viewport");return}
            let canvas=Surface32(frame:v.frame)
            canvas.isUserInteractionEnabled=false
            canvas.contentScaleFactor=v.contentScaleFactor
            let surface=canvas.layer as! CAMetalLayer
            surface.device=device32
            surface.pixelFormat=format
            surface.colorspace=layer?.colorspace
            surface.framebufferOnly=false
            surface.drawableSize=dims
            surface.maximumDrawableCount=layer?.maximumDrawableCount ?? 3
            let before=device32.currentAllocatedSize
            guard let w=Worker32(layer:surface,dev:device32) else {finish("resource failure");return}
            split=true
            v.isPlaying=false
            v.rendersContinuously=false
            v.isHidden=true
            v.scene=nil
            parent.insertSubview(canvas,aboveSubview:v)
            host=canvas
            w.renderer.scene=vm.scene
            w.renderer.pointOfView=pov
            w.renderer.autoenablesDefaultLighting=v.autoenablesDefaultLighting
            w.renderer.delegate=delegate
            w.renderer.isPlaying=true
            guardLock.lock()
            monitor=surface
            worker=w
            guardLock.unlock()
            wave.save("resources",["before":before,"after":device32.currentAllocatedSize,
                 "resolve":w.outputs.map{$0.allocatedSize},"color":w.ms.allocatedSize,"depth":w.depth.allocatedSize,
                 "format":format.rawValue,"width":dims.width,"height":dims.height,"drawables":surface.maximumDrawableCount,
                 "sourceMetal":layer != nil,"framebufferOnly":layer?.framebufferOnly ?? true,
                 "sourceRect":NSCoder.string(for:v.frame),"rect":NSCoder.string(for:canvas.frame)])
            let display=CADisplayLink(target:self,selector:#selector(tick(_:)))
            display.preferredFramesPerSecond=v.preferredFramesPerSecond
            display.add(to:.main,forMode:.common)
            link=display
        }
        vm.setAimTableDragging(true)
        vm.seed32(seed)
        vm.nudgeP01TableFreeAim(byDegrees:0.14)
        log(["k":"arm","n":n,"t":CACurrentMediaTime()])
        DispatchQueue.main.asyncAfter(deadline:.now()+(n==1 || n==3 ? 1.8:0.85)) {
            self.state(vm,"before",n)
            self.step(vm,n,0)
        }
    }
    @MainActor @objc private func tick(_ link:CADisplayLink) {
        guard split,let w=worker else {return}
        count+=1
        let seq=count
        let now=CACurrentMediaTime()
        let target=link.targetTimestamp
        let read=capture
        guard let slot=w.reserve() else {log(["k":"busy","seq":seq,"t":now]);return}
        capture=false
        work.async {
            autoreleasepool {
                w.submit(slot,seq,now,target,read)
            }
        }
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
        row["first"]=s.cameraRig?.playerView == .firstPerson
        row["free"]=vm.aimMode == .free
        row["detail"]=String(describing:s.effectiveTrajectoryDetail)
        row["pose"]=bits32(s.cameraNode.simdTransform)
        row["visible"]=split ? (host?.window != nil && host?.isHidden == false && host?.frame == view?.frame) : (view?.window != nil && view?.isHidden == false)
        log(row)
    }
    @MainActor private func step(_ vm:PositionPlayViewModel,_ n:Int,_ i:Int) {
        guard ProcessInfo.processInfo.thermalState.rawValue < 2,UIApplication.shared.applicationState == .active else {finish("thermal or inactive");return}
        if i==72 {
            vm.setAimTableDragging(false)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.6) {
                self.state(vm,"after",n)
                if n==2 {self.capture=true}
                DispatchQueue.main.asyncAfter(deadline:.now()+(n==2 ? 0.65:0.15)) {self.advance(vm,n)}
            }
            return
        }
        let id=72*n+i
        let delta:Float=i%36<18 ? 0.14 : -0.14
        let enabled=vm.canNudgeP01TableAim
        wave.sampleIndex=id
        let begin=CACurrentMediaTime()
        let c0=clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        vm.nudgeP01TableFreeAim(byDegrees:delta)
        let end=CACurrentMediaTime()
        let cpu=Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)-c0)/1e6
        wave.sampleIndex = -1
        let aim=vm.currentPlayerAim ?? SCNVector3Zero
        wave.inputs.append(["i":id,"delta":delta,"enabled":enabled,"start":begin,"end":end,"cpu":cpu,
            "pose":bits32(vm.scene.cameraNode.simdTransform),"aim":[aim.x.bitPattern,aim.y.bitPattern,aim.z.bitPattern]])
        DispatchQueue.main.asyncAfter(deadline:.now()+0.011793){self.step(vm,n,i+1)}
    }
    @MainActor private func advance(_ vm:PositionPlayViewModel,_ n:Int) {
        save("phase"+String(n))
        if n==3 {finish("complete");return}
        guard n==2,let w=worker else {arm(vm,n+1);return}
        link?.invalidate()
        link=nil
        work.async {
            w.drain()
            DispatchQueue.main.async {
                guard let v=self.view else {self.finish("no restore");return}
                self.host?.removeFromSuperview()
                self.host=nil
                w.renderer.delegate=nil
                w.renderer.scene=nil
                self.guardLock.lock()
                self.monitor=nil
                self.worker=nil
                self.guardLock.unlock()
                self.split=false
                v.scene=vm.scene
                v.pointOfView=vm.scene.cameraNode
                v.isHidden=false
                v.isPlaying=true
                self.arm(vm,3)
            }
        }
    }
    @MainActor private func save(_ file:String) {
        guardLock.lock();let events=buffer;guardLock.unlock()
        wave.save(file,["events":events,"groups":wave.groups,"marks":wave.marks,"inputs":wave.inputs])
    }
    @MainActor private func finish(_ status:String) {
        running=false
        link?.invalidate()
        view?.isPlaying=false
        if observed,let orig=class_getInstanceMethod(CAMetalLayer.self,#selector(CAMetalLayer.nextDrawable)),
           let wrap=class_getInstanceMethod(CAMetalLayer.self,#selector(CAMetalLayer.w32_observeDrawable)) {
            method_exchangeImplementations(orig,wrap)
            observed=false
        }
        save("motion")
        wave.save("done",["status":status,"pid":ProcessInfo.processInfo.processIdentifier,"time":CACurrentMediaTime()])
    }
}

private final class Surface32:UIView {
    override class var layerClass:AnyClass { CAMetalLayer.self }
}

private final class Worker32: @unchecked Sendable {
    let renderer:SCNRenderer
    let layer:CAMetalLayer
    let q:MTLCommandQueue
    let ms:MTLTexture
    let depth:MTLTexture
    let outputs:[MTLTexture]
    private let lock=NSLock()
    private let pending=DispatchGroup()
    private var free=[0,1]
    private var encoding=false
    private let rec=Display32.shared
    init?(layer:CAMetalLayer,dev:MTLDevice) {
        self.layer=layer
        renderer=SCNRenderer(device:dev,options:nil)
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:layer.pixelFormat,
            width:Int(layer.drawableSize.width),height:Int(layer.drawableSize.height),mipmapped:false)
        td.usage=[.renderTarget,.shaderRead]
        td.storageMode = .private
        guard let q=dev.makeCommandQueue(),let a=dev.makeTexture(descriptor:td),let b=dev.makeTexture(descriptor:td) else {return nil}
        self.q=q
        outputs=[a,b]
        td.textureType = .type2DMultisample
        td.sampleCount=4
        td.usage = .renderTarget
        guard let ms=dev.makeTexture(descriptor:td) else {return nil}
        self.ms=ms
        td.pixelFormat = .depth32Float_stencil8
        guard let z=dev.makeTexture(descriptor:td) else {return nil}
        depth=z
    }
    func reserve() -> Int? {
        lock.lock();defer{lock.unlock()}
        guard !encoding,let i=free.popLast() else {return nil}
        encoding=true
        pending.enter()
        return i
    }
    func drain(){pending.wait()}
    private func release(_ slot:Int) {
        lock.lock()
        free.insert(slot,at:0)
        lock.unlock()
        pending.leave()
    }
    private func gpu(_ cmd:MTLCommandBuffer,_ seq:Int,_ kind:String) {
        rec.log(["k":kind,"seq":seq,"t":cmd.gpuStartTime,"end":cmd.gpuEndTime,
                 "status":cmd.status.rawValue,"error":cmd.error?.localizedDescription ?? ""])
    }
    func submit(_ slot:Int,_ seq:Int,_ tick:Double,_ target:Double,_ read:Bool) {
        defer {lock.lock();encoding=false;lock.unlock()}
        var handed=false
        defer {
            if !handed {
                rec.log(["k":"failed","seq":seq,"t":CACurrentMediaTime()])
                release(slot)
            }
        }
        let dest=outputs[slot]
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=ms
        pass.colorAttachments[0].resolveTexture=dest
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
        pass.depthAttachment.texture=depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.stencilAttachment.texture=depth
        pass.stencilAttachment.loadAction = .clear
        pass.stencilAttachment.storeAction = .dontCare
        guard let draw=q.makeCommandBuffer() else {return}
        let start=CACurrentMediaTime()
        renderer.render(atTime:target,viewport:CGRect(x:0,y:0,width:ms.width,height:ms.height),commandBuffer:draw,passDescriptor:pass)
        let encoded=CACurrentMediaTime()
        draw.addCompletedHandler{[self] cmd in gpu(cmd,seq,"gpuDraw")}
        draw.commit()
        let get=CACurrentMediaTime()
        guard let d=layer.nextDrawable(), d.texture.width==dest.width,d.texture.height==dest.height,
              d.texture.pixelFormat==dest.pixelFormat else {return}
        let acquired=CACurrentMediaTime()
        let j=rec.resourceID()
        let c0=clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        guard let copy=q.makeCommandBuffer(),let blit=copy.makeBlitCommandEncoder() else {return}
        blit.copy(from:dest,to:d.texture)
        if read {
            let row=((dest.width*4+255)/256)*256
            let bytes=row*dest.height
            if let a=dest.device.makeBuffer(length:bytes,options:.storageModeShared),
               let b=dest.device.makeBuffer(length:bytes,options:.storageModeShared) {
                memset(a.contents(),0,bytes)
                memset(b.contents(),0,bytes)
                for (t,out) in [(dest,a),(d.texture,b)] {
                    blit.copy(from:t,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),
                        sourceSize:MTLSize(width:t.width,height:t.height,depth:1),to:out,destinationOffset:0,
                        destinationBytesPerRow:row,destinationBytesPerImage:bytes)
                }
                copy.addCompletedHandler{ cmd in
                    let same=memcmp(a.contents(),b.contents(),bytes)==0
                    let p=b.contents().assumingMemoryBound(to:UInt32.self)
                    var colors=Set<UInt32>()
                    for y in stride(from:0,to:dest.height,by:13) {
                        for x in stride(from:0,to:dest.width,by:13) {colors.insert(p[y*row/4+x])}
                    }
                    Wave27.shared.save("pixels",["same":same,"colors":colors.count,"row":row,"seq":seq,"j":j,
                        "bytes":bytes,"status":cmd.status.rawValue])
                }
            }
        }
        blit.endEncoding()
        let built=CACurrentMediaTime()
        copy.addCompletedHandler{ [self] cmd in
            gpu(cmd,seq,"gpuCopy")
            release(slot)
        }
        copy.present(d)
        handed=true
        copy.commit()
        let submitted=CACurrentMediaTime()
        let cpu=Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)-c0)/1e6
        rec.log(["k":"frame","seq":seq,"slot":slot,"j":j,"tick":tick,"target":target,"t":start,"encoded":encoded,
                 "get":get,"acquired":acquired,"built":built,"end":submitted,"cpu":cpu,"read":read])
    }
}
