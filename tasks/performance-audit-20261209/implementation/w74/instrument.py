"""W74 isolated instrumentation. The pre-draw and camera handoff stay in W61 order."""
from compose import *

def timed(t,anchor,tag,indent=8):
    space=' '*indent
    name='cueStart74' if tag=='cue' else 'start74'
    return once(t,anchor,anchor+'\n'+space+'let '+name+'=Intervals74.shared.tick()\n'+space+'defer { Intervals74.shared.end("'+tag+'",'+name+') }')

def sceneSpans(src):
    t=(src/vm).read_text()
    for anchor,tag in [
        ('    private func requestLiveTrajectoryPreview(preservingObservation: Bool) {','previewRequest'),
        ('    private func refreshFreeAimOverlay(showsIdealDirection: Bool = true) {','overlay'),
        ('    private func refreshFreeAimDirectionLine() {','line'),
        ('    private func drawFreeAimPreviewLine(preservingObservation: Bool = true) {','lineAndCue'),
        ('    private func drawTrajectory(_ solved: SolvedShot) {','trajectory'),
        ('    private func nudgeFreeAim(byDegrees delta: Float, tableAimCamera: CameraRig?) {','nudge')]:
        t=timed(t,anchor,tag)
    t=timed(t,'        // C4 / D-v19-3：预览线同现杆，实时跟随 `freeAimDir`。','cue')
    for marker,stmt in [('route','self.drawTrajectory(preview)'),('apply','self.applySolvedShot(completed, bankCatalog: [], bankIndex: 0)')]:
        line=next(l for l in t.splitlines() if l.strip()==stmt)
        t=once(t,line+'\n',line+'\n'+line[:line.index('self.')]+f'Native66.shared.event71(self,"{marker}End",gen)\n')
    assert t.count('private static let livePreviewInterval: TimeInterval = 1.0 / 24.0')==1
    (src/vm).write_text(t)
    f=src/scene
    t=timed(f.read_text(),'        cameraRig?.twoViewTableSightlinesClear = { [weak self] eye, points in','sight',12)
    t=timed(t,'            return points.allSatisfy { point in','segment',16)
    f.write_text(t)
    f=src/camera
    t=timed(f.read_text(),'    private func applyP01Pose() {','pose')
    k='        if cameraNode.simdTransform != transform { cameraNode.simdTransform = transform }'
    t=once(t,k,'        let tx74=Intervals74.shared.tick()\n'+k)
    k='        SCNTransaction.commit()\n    }\n    /// Freeze at the presented frame'
    t=once(t,k,k.replace('commit()','commit()\n        Intervals74.shared.end("poseWriteThroughCommit",tx74)'))
    f.write_text(t)
def instrument(src):
    sceneSpans(src)
    t=(src/s).read_text()
    def change(a,b):
        nonlocal t
        t=once(t,a,b)
    change('com.youbilliards.w71native','com.youbilliards.w74direct')
    change('let flags=a.filter { $0.hasPrefix("-w71Arm") }','let flags=a.filter { $0.hasPrefix("-w74Arm") || $0.hasPrefix("-w71Arm") }')
    change('!a.contains("-daily.directRenderingTrial"),flags.count==1','a.contains("-daily.directRenderingTrial"),flags.count==1')
    change('        case "-w71Arm=A":return "A"\n        case "-w71Arm=B":return "B"','        case "-w74Arm=B":return "B"')
    change('        if daily,\n           ProcessInfo.processInfo.arguments.contains("-daily.directRenderingTrial")',
           '        if daily, Surface69.arm=="B",\n           ProcessInfo.processInfo.arguments.contains("-daily.directRenderingTrial")')
    page=(src/view).read_text()
    (src/view).write_text(once(page,'if isDailyClearance && !Native66.shared.started','if isDailyClearance && Surface69.arm=="B" && !Native66.shared.started'))
    change('    override class var layerClass:AnyClass {NativeLayer66.self}\n','')
    change('override class var layerClass:AnyClass { CAMetalLayer.self }','override class var layerClass:AnyClass { NativeLayer66.self }')
    change('guard renderer is LayoutAwareSceneView else','guard renderer is SCNRenderer else')
    change('func image71(_ view:SCNView','func image71(_ view:UIView')
    change('guard let v=model.scene.closeupViewport, let layer=v.layer as? NativeLayer66 else {save("no native");return}',
        '''guard let v=model.scene.closeupViewport,let direct=v.activeDirectTable,
              let layer=direct.layer as? NativeLayer66,direct.window != nil,
              direct.scene === model.scene,direct.pointOfView === model.scene.cameraNode,
              layer.pixelFormat == .bgra8Unorm_srgb,model.scene.cameraNode?.camera?.wantsHDR == true,
              Surface69.arm=="B" else {save("no direct");return}
        meta["direct74"]=String(describing:type(of:direct))
        meta["format74"]=layer.pixelFormat.rawValue
        meta["hdr74"]=true''')
    change('v.window != nil && model.scene.closeupViewport === v\n','v.window != nil && model.scene.closeupViewport === v && v.activeDirectTable === direct && direct.window != nil\n')
    change('!invalid,safety71(),c.scnView?.window != nil','!invalid,safety71(),c.scnView?.window != nil,c.scnView?.activeDirectTable != nil')
    change('        frames.watch65(probes)','        Intervals74.shared.begin()\n        frames.watch65(probes)')
    change('        input71=index','        input71=index\n        Intervals74.shared.step(index)')
    change('        frames.watch65([])','        frames.watch65([])\n        meta["intervals74"]=Intervals74.shared.finish()')
    change('        let wake: UInt64?\n    }','''        let wake: UInt64?
        let issued: Double
        let entered: Double
        let depth: Int
    }''')
    change('''        queue.async { [self] in
            requests.append(Request(layer: layer, token: token, wake: wake))''','''        let issued74=CACurrentMediaTime()
        queue.async { [self] in
            requests.append(Request(layer: layer, token: token, wake: wake, issued:issued74,
                                    entered:CACurrentMediaTime(),depth:requests.count))''')
    change('draw(d, token: token, wake: request.wake)','draw(d, token: token, wake: request.wake, request:request)')
    change('private func draw(_ d: CAMetalDrawable, token: TableDrawToken, wake: UInt64?) {','private func draw(_ d: CAMetalDrawable, token: TableDrawToken, wake: UInt64?, request:Request) {')
    change('''        cmd.addCompletedHandler { command in
            if command.status == .error { token.fail() }
        }''','''        let handle74=d.drawableID
        let issued74=request.issued, entered74=request.entered, depth74=request.depth
        let prePresent74=CACurrentMediaTime()
        cmd.addCompletedHandler { command in
            if command.status == .error { token.fail() }
            Frames66.shared.completion74(handle74,issued74,entered74,depth74,start,prePresent74,command)
        }''')
    change('    func watch65(_ n:[SCNNode])','''    func completion74(_ handle:Int,_ issued:Double,_ entered:Double,_ depth:Int,_ encode:Double,
                       _ prePresent:Double,_ cmd:MTLCommandBuffer) {
        let cb=CACurrentMediaTime()
        let row:[String:Any]=["event":"gpu74","drawable":handle,"issued":issued,"entered":entered,
            "depthAtEnter":depth,"encode":encode,"beforePresent":prePresent,"gpuStart":cmd.gpuStartTime,
            "gpuEnd":cmd.gpuEndTime,"completed":cmd.status == .completed,"callback":cb]
        lock.withLock { if !nodes.isEmpty { events.append(row) } }
    }
    func watch65(_ n:[SCNNode])''')
    change('let handle74=d.drawableID','let handle74=Int(d.drawableID)')
    (src/s).write_text(t+(h/'Intervals.swift.in').read_text())
