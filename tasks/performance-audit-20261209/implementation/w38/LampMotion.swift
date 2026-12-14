
#if DEBUG
// Isolated W38 diagnostic.
import UIKit
import SceneKit
import Metal
import QuartzCore

// The temporary table remains a native SCNView. Both surfaces accept local UIKit points.
@MainActor protocol Projection38: AnyObject {
    var scene:SCNScene? {get}
    var pointOfView:SCNNode? {get}
    func projectPoint(_ point:SCNVector3) -> SCNVector3
    func unprojectPoint(_ point:SCNVector3) -> SCNVector3
}
extension SCNView: Projection38 {}
typealias Plane38 = UIView & Projection38

class Host38:UIView, Projection38 {
    override class var layerClass:AnyClass { CAMetalLayer.self }
    let device:MTLDevice? = MTLCreateSystemDefaultDevice()
    private(set) lazy var core = Draw38(device!)
    var metal:CAMetalLayer { layer as! CAMetalLayer }
    var colorPixelFormat:MTLPixelFormat { metal.pixelFormat }
    var scene:SCNScene? {
        get {core.renderer.scene}
        set {core.renderer.scene=newValue}
    }
    var pointOfView:SCNNode? {
        get {core.renderer.pointOfView}
        set {core.renderer.pointOfView=newValue}
    }
    var delegate:SCNSceneRendererDelegate? {
        get {core.renderer.delegate}
        set {core.renderer.delegate=newValue}
    }
    var isJitteringEnabled:Bool {core.renderer.isJitteringEnabled}
    var sceneTime:TimeInterval {core.renderer.sceneTime}
    var autoenablesDefaultLighting:Bool {core.renderer.autoenablesDefaultLighting}
    var allowsCameraControl:Bool { get {false} set {precondition(!newValue)} }
    var antialiasingMode:SCNAntialiasingMode = .multisampling4X {
        didSet {precondition(antialiasingMode == .multisampling4X)}
    }
    var preferredFramesPerSecond=60
    var rendersContinuously:Bool { get {false} set {precondition(!newValue)} }
    var isPlaying=false {
        didSet {
            guard isPlaying != oldValue else {return}
            core.renderer.isPlaying=isPlaying
            if trace { LampMotion.shared.log(["k":"active36","t":CACurrentMediaTime(),"value":isPlaying]) }
            if isPlaying { sinceWake=0 }
        }
    }
    var trace=false
    private var sinceWake=0
    private var serial=0
    override init(frame:CGRect) {
        super.init(frame:frame)
        metal.device=device
        metal.pixelFormat = .bgra8Unorm_srgb
        metal.colorspace=CGColorSpace(name:CGColorSpace.sRGB)
        metal.framebufferOnly=true
        isOpaque=true
    }
    required init?(coder:NSCoder) { fatalError("No storyboard") }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let window {contentScaleFactor=window.screen.scale}
        resize38()
    }
    private func resize38() {
        let size=CGSize(width:(bounds.width*contentScaleFactor).rounded(),height:(bounds.height*contentScaleFactor).rounded())
        if size.width>0 && size.height>0 && size != metal.drawableSize {metal.drawableSize=size}
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        resize38()
    }
    func issue38(_ target:Double) {
        guard window != nil, bounds.width>0, bounds.height>0, scene != nil, pointOfView != nil else {return}
        resize38()
        sinceWake+=1
        serial+=1
        let issued=CACurrentMediaTime()
        let id=serial
        if trace {LampMotion.shared.log(["k":"issued","seq":id,"t":issued,"wakeIndex":sinceWake,"target":target])}
        core.issue(metal,id,issued,target,trace,sinceWake)
    }
    func projectPoint(_ point:SCNVector3)->SCNVector3 {
        let p=core.renderer.projectPoint(point)
        return local38(p,Float(bounds.height),Float(contentScaleFactor))
    }
    private func pixels(_ p:CGPoint)->CGPoint {
        CGPoint(x:p.x*contentScaleFactor,y:(bounds.height-p.y)*contentScaleFactor)
    }
    func unprojectPoint(_ point:SCNVector3)->SCNVector3 {
        let px=pixels(CGPoint(x:CGFloat(point.x),y:CGFloat(point.y)))
        return core.renderer.unprojectPoint(SCNVector3(Float(px.x),Float(px.y),point.z))
    }
    func hitTest(_ point:CGPoint,options:[SCNHitTestOption:Any]?)->[SCNHitTestResult] {
        core.renderer.hitTest(pixels(point),options:options)
    }
}

func local38(_ p:SCNVector3,_ h:Float,_ scale:Float)->SCNVector3 {
    SCNVector3(p.x/scale,h-p.y/scale,p.z)
}

// One serial command encoder. Each active page tick schedules exactly one draw.
// The only blocking layer call precedes any renderer access on this queue.
final class Draw38:@unchecked Sendable {
    let renderer:SCNRenderer
    let device:MTLDevice
    let commands:MTLCommandQueue
    let queue=DispatchQueue(label:"daily38",qos:.userInteractive)
    var targets:(MTLTexture,MTLTexture)?
    init(_ d:MTLDevice) {
        device=d
        renderer=SCNRenderer(device:d,options:nil)
        commands=d.makeCommandQueue()!
    }
    func issue(_ layer:CAMetalLayer,_ id:Int,_ issued:Double,_ target:Double,_ trace:Bool,_ index:Int) {
        queue.async { [self] in
            autoreleasepool { draw(layer,id,issued,target,trace,index) }
        }
    }
    private func attachments(_ dest:MTLTexture)->(MTLTexture,MTLTexture)? {
        if let pair=targets, pair.0.width==dest.width,pair.0.height==dest.height,pair.0.pixelFormat==dest.pixelFormat {return pair}
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:dest.pixelFormat,width:dest.width,height:dest.height,mipmapped:false)
        td.textureType = .type2DMultisample
        td.sampleCount=4
        td.usage = .renderTarget
        td.storageMode = .memoryless
        guard let color=device.makeTexture(descriptor:td) else {return nil}
        td.pixelFormat = .depth32Float_stencil8
        guard let depth=device.makeTexture(descriptor:td) else {return nil}
        targets=(color,depth)
        return targets
    }
    private func draw(_ layer:CAMetalLayer,_ id:Int,_ issued:Double,_ target:Double,_ trace:Bool,_ index:Int) {
        let rec=LampMotion.shared
        let t=CACurrentMediaTime()
        guard let d=layer.nextDrawable() else {rec.log(["k":"failed","t":t,"seq":id,"why":"drawable"]);return}
        let end=CACurrentMediaTime()
        guard let (ms,depth)=attachments(d.texture),let cmd=commands.makeCommandBuffer() else {
            rec.log(["k":"failed","t":t,"seq":id,"why":"resources"]);return
        }
        if trace {
            d.addPresentedHandler { obj in
                rec.log(["k":"on","custom":true,"j":id,"t":obj.presentedTime,"callback":CACurrentMediaTime()])
            }
            rec.log(["k":"get","custom":true,"j":id,"t":t,"end":end,"main":Thread.isMainThread,
                     "w":d.texture.width,"h":d.texture.height,"format":d.texture.pixelFormat.rawValue,
                     "samples":ms.sampleCount,"colorBytes":ms.allocatedSize,"depthBytes":depth.allocatedSize,
                     "colorStorage":ms.storageMode.rawValue,"depthStorage":depth.storageMode.rawValue,
                     "drawable":d.drawableID,"texture":String(describing:ObjectIdentifier(d.texture))])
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
        renderer.render(atTime:start,viewport:CGRect(x:0,y:0,width:ms.width,height:ms.height),commandBuffer:cmd,passDescriptor:pass)
        let encoded=CACurrentMediaTime()
        cmd.addCompletedHandler { buf in
            if trace || buf.status != .completed {
                rec.log(["k":trace ? "gpu":"failed","seq":id,"t":buf.gpuStartTime,"end":buf.gpuEndTime,
                         "status":buf.status.rawValue,"error":buf.error?.localizedDescription ?? ""])
            }
        }
        cmd.present(d)
        cmd.commit()
        if trace {
            rec.log(["k":"submit","t":t,"seq":id,"target":target,"issued":issued,"start":start,"encoded":encoded,"end":CACurrentMediaTime()])
            if index<=4 {capture38(renderer,id,index)}
        }
    }
}

// Capture the exact five closeup landmarks plus an optical axis and up/right probes.
// Native checks run only after the two measured phases and their memory snapshots.
private struct Sample38 {
    let seq:Int
    let index:Int
    let world:simd_float4x4
    let lens:SCNCamera
    let xyz:[SCNVector3]
    let raw:[SCNVector3]
}
private final class Landmarks38:@unchecked Sendable {
    static let shared=Landmarks38()
    let mutex=NSLock()
    var snapshots=[Sample38]()
}
private func capture38(_ renderer:SCNRenderer,_ seq:Int,_ index:Int) {
    guard let node=renderer.pointOfView?.presentation,let lens=node.camera?.copy() as? SCNCamera,
          let table=renderer.scene as? AngleTrainingScene else {return}
    let x=AngleSceneCalculator.innerLength/2, z=AngleSceneCalculator.innerWidth/2
    let y=table.surfaceY
    let xyz=[SCNVector3(-x,y,-z),SCNVector3(x,y,-z),SCNVector3(-x,y,z),SCNVector3(x,y,z),
             SCNVector3(0,y+AngleSceneCalculator.ballRadius,0),
             node.convertPosition(SCNVector3(0,0,-1),to:nil),
             node.convertPosition(SCNVector3(0.1,0,-1),to:nil),
             node.convertPosition(SCNVector3(0,0.1,-1),to:nil)]
    let sample=Sample38(seq:seq,index:index,world:node.simdWorldTransform,lens:lens,xyz:xyz,raw:xyz.map{renderer.projectPoint($0)})
    let c=Landmarks38.shared
    c.mutex.lock();c.snapshots.append(sample);c.mutex.unlock()
}
private func triple38(_ v:SCNVector3)->[Double] {[Double(v.x),Double(v.y),Double(v.z)]}
@MainActor private func compare38(_ host:Host38) {
    let c=Landmarks38.shared
    c.mutex.lock();let frames=c.snapshots;c.mutex.unlock()
    let ref=SCNView(frame:host.bounds,options:nil)
    ref.contentScaleFactor=host.contentScaleFactor
    let scene=SCNScene()
    let cam=SCNNode()
    scene.rootNode.addChildNode(cam)
    ref.scene=scene
    ref.pointOfView=cam
    ref.setNeedsLayout()
    ref.layoutIfNeeded()
    for f in frames {
        autoreleasepool {
            SCNTransaction.begin()
            SCNTransaction.animationDuration=0
            cam.camera=f.lens
            cam.simdWorldTransform=f.world
            SCNTransaction.commit()
            SCNTransaction.flush()
            _=ref.snapshot()
            let observed=f.raw.map {local38($0,Float(host.bounds.height),Float(host.contentScaleFactor))}
            let expected=f.xyz.map {ref.projectPoint($0)}
            let row:[String:Any]=["k":"projection","seq":f.seq,"index":f.index,
              "world":bits32(f.world),"nativePose":bits32(cam.presentation.simdWorldTransform),
              "xyz":f.xyz.map(triple38),"raw":f.raw.map(triple38),
              "points":observed.map(triple38),"native":expected.map(triple38),
              "size":[Double(host.bounds.width),Double(host.bounds.height)]]
            LampMotion.shared.log(row)
        }
    }
    ref.scene=nil
}
@MainActor private func check38(_ v:Host38,_ n:Int,_ name:String) {
    guard let camera=v.pointOfView?.presentation else {return}
    let taps=[CGPoint(x:v.bounds.midX,y:v.bounds.midY),CGPoint(x:v.bounds.width*0.25,y:v.bounds.height*0.75)]
    let roundTrip=taps.map { p -> [Double] in
        let at=SCNVector3(Float(p.x),Float(p.y),0.5)
        let q=v.projectPoint(v.unprojectPoint(at))
        return triple38(at)+triple38(q)
    }
    let axis=camera.convertPosition(SCNVector3(0,0,-1),to:nil)
    var row:[String:Any]=["k":"check","n":n,"name":name,"axis":triple38(v.projectPoint(axis)),
                           "taps":roundTrip,"frame":NSCoder.string(for:v.convert(v.bounds,to:v.window))]
    row["recognizers"]=v.gestureRecognizers?.map{String(describing:type(of:$0))} ?? []
    row["enabled"]=v.gestureRecognizers?.map{$0.isEnabled} ?? []
    row["bounds"]=NSCoder.string(for:v.bounds)
    LampMotion.shared.log(row)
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
    @MainActor func applies(_ v: Host38) -> Bool {selected && v === view}
    private var buffer = [[String:Any]]()
    private var targetScene:ObjectIdentifier?
    private var target38:ObjectIdentifier?
    @MainActor private func setTrace(_ v:Host38,_ value:Bool){
        guardLock.lock()
        targetScene=value ? v.scene.map(ObjectIdentifier.init) : nil
        target38=value ? ObjectIdentifier(v.core.renderer) : nil
        guardLock.unlock()
        v.trace=value
    }
    @MainActor weak var view: Host38?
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
        let tracked = targetScene == ObjectIdentifier(scene) && target38==ObjectIdentifier(renderer)
        let custom = !(renderer is SCNView)
        guardLock.unlock()
        guard tracked else {return}
        let t=CACurrentMediaTime()
        let m=renderer.pointOfView?.presentation.simdTransform ?? matrix_identity_float4x4
        log(["k":"will","custom":custom,"t":t,"pose":bits32(m)])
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
        guard let metalView=v.layer as? CAMetalLayer, metal.count==1,
              metalView.device === dev,metalView.pixelFormat == .bgra8Unorm_srgb else {finish("surface invalid");return}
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
        setTrace(v,true)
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
        row["surface38"]=view?.core.renderer.scene === s
        if let v=view {check38(v,n,name)}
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
                self.setTrace(v,false)
                self.save("phase"+String(n))
                if n==1 {compare38(v);self.finish("complete") }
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
        if let v=view {setTrace(v,false)}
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
