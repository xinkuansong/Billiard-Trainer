// Research-only fixture. Native SCNView; no manually stepped renderer.
private final class MotionSyncProbe: @unchecked Sendable {
    let lock = NSLock()
    let staged: Bool
    var active = false
    var pending: (simd_float4x4, CGFloat)?
    var inputID = 0
    var sampledID = 0
    var inputTime = 0.0
    var simTime: Float = 0
    var samples = [[String: Any]]()
    var inputs = [[String: Any]]()
    var start = 0.0
    init(staged: Bool) { self.staged = staged }
    func offer(_ transform: simd_float4x4, _ fov: CGFloat) -> Bool {
        lock.lock(); defer { lock.unlock() }
        pending = (transform, fov)
        return staged
    }
    func input(_ index: Int, scheduled: Double, x: Double) {
        lock.lock(); defer { lock.unlock() }
        inputID = index; inputTime = CACurrentMediaTime()
        inputs.append(["id": index, "scheduled": scheduled, "actual": inputTime-start, "x": x])
    }
    func update(camera: SCNNode) {
        lock.lock(); let p = pending; sampledID = inputID; lock.unlock()
        if staged, let p {
            SCNTransaction.begin(); SCNTransaction.disableActions = true
            camera.simdTransform = p.0
            camera.camera?.fieldOfView = p.1
            SCNTransaction.commit()
        }
    }
    func sample(_ renderer: SCNSceneRenderer, at time: Double, camera: SCNNode, cue: SCNNode) {
        let cam = camera.presentation.simdWorldTransform
        let ball = cue.presentation.simdWorldPosition
        let model = cue.simdWorldPosition
        let projected = renderer.projectPoint(SCNVector3(ball))
        lock.lock(); defer { lock.unlock() }
        guard active else { return }
        func values(_ v: SIMD3<Float>) -> [Float] { [v.x,v.y,v.z] }
        samples.append(["wall": CACurrentMediaTime()-start, "renderTime": time,
            "simTime": simTime, "latestInput": inputID, "sampledInput": sampledID,
            "inputAge": CACurrentMediaTime()-inputTime,
            "ball": values(ball), "ballModel": values(model), "screen": [projected.x,projected.y,projected.z],
            "camera": [cam.columns.0.x,cam.columns.0.y,cam.columns.0.z,cam.columns.0.w,
                       cam.columns.1.x,cam.columns.1.y,cam.columns.1.z,cam.columns.1.w,
                       cam.columns.2.x,cam.columns.2.y,cam.columns.2.z,cam.columns.2.w,
                       cam.columns.3.x,cam.columns.3.y,cam.columns.3.z,cam.columns.3.w]])
    }
}

extension P01CameraIntegrationTests {
    @MainActor
    func testMotionSynchronizationABResearch() async throws {
        let (vm, rig, unusedRenderer) = try await liveBoardFixture()
        unusedRenderer.scene = nil
        defer { vm.cancelInteractiveTrajectoryPreview() }
        vm.selectPocket(at: 0)
        try await waitForSelectionPrediction(vm)
        settle(rig)
        let solved = try XCTUnwrap(vm.solvedShot)
        let recorder = try XCTUnwrap(solved.prediction.recorder)
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let camera = try XCTUnwrap(vm.scene.cameraNode)
        let board = vm.scene.allBallNodes.mapValues { ($0.simdTransform, $0.opacity, $0.isHidden) }
        let bookmark = try XCTUnwrap(rig.p01Snapshot)
        let sceneWindow = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previous = sceneWindow.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: sceneWindow)
        let vc = UIViewController(); window.rootViewController = vc
        window.makeKeyAndVisible()
        let view = SCNView(frame: .init(x:0,y:0,width:874,height:402))
        vc.view.addSubview(view)
        view.center = CGPoint(x:vc.view.bounds.midX,y:vc.view.bounds.midY)
        if vc.view.bounds.height > vc.view.bounds.width { view.transform = CGAffineTransform(rotationAngle: .pi/2) }
        view.scene = vm.scene; view.pointOfView = camera
        view.preferredFramesPerSecond = 60; view.antialiasingMode = .multisampling4X
        let c = AngleSceneView.Coordinator(scene:vm.scene,cameraMode:.perspective3D,interactionMode:.cameraControl)
        c.scnView=view; c.contentIsAnimating=true
        view.delegate=c.frameDelegate
        c.onCameraObservationBegan = { rig.prepareTemporaryObservation(cue: SCNVector3(bookmark.shot.cue), aim: SCNVector3(bookmark.shot.aim)) }
        c.onCameraObservationEnded = { rig.endTemporaryObservation() }
        let pan=TableAimBoundaryTests.Pan();view.addGestureRecognizer(pan);c.panGesture=pan
        let oldRate = UserPreferences.shared.renderFrameRate
        defer {
            rig.researchPoseSink=nil; c.frameDelegate.researchUpdate=nil; c.frameDelegate.researchRender=nil
            c.stopRenderLoop(); view.isPlaying=false; view.scene=nil
            window.isHidden=true;previous?.makeKeyAndVisible();UserPreferences.shared.renderFrameRate=oldRate
        }
        c.startRenderLoop()
        try await Task.sleep(nanoseconds:1_000_000_000)
        let point = stride(from: CGFloat(120), through: 700, by: 20).compactMap { x -> CGPoint? in
            let p=CGPoint(x:x,y:180);return c.allowsPanStart(at:p) ? p:nil
        }.first
        let startPoint=try XCTUnwrap(point)
        var results=[[String:Any]]()
        // Controls and reversed ordering prevent a single warmup/order effect being called a fix.
        for (run, mode) in ["ball-only","A","B","B","A","camera-only"].enumerated() {
            rig.researchPoseSink=nil
            c.frameDelegate.researchUpdate=nil;c.frameDelegate.researchRender=nil
            for (key,node) in vm.scene.allBallNodes {
                node.removeAllActions()
                if let saved=board[key] { node.simdTransform=saved.0;node.opacity=saved.1;node.isHidden=saved.2 }
            }
            XCTAssertTrue(vm.requestPlayerView(.thirdPerson,animated:false,resetThirdPerson:true))
            settle(rig)
            let initialCamera=camera.simdTransform
            rig.beginP01RollingShot(cue:cue.position,aim:solved.prediction.aimDirection)
            let playback=TrajectoryPlayback(recorder:recorder,surfaceY:vm.scene.surfaceY+BallPhysics.radius)
            let probe=MotionSyncProbe(staged:mode == "B")
            rig.researchPoseSink = { probe.offer($0,$1) }
            c.frameDelegate.researchUpdate = { _,_ in probe.update(camera:camera) }
            c.frameDelegate.researchRender = { renderer,time in probe.sample(renderer,at:time,camera:camera,cue:cue) }
            playback.researchTimeSink = { t in probe.lock.lock();probe.simTime=t;probe.lock.unlock() }
            let label=UILabel(frame:.init(x:15,y:15,width:350,height:35));label.text="Research \(run): \(mode)";label.textColor = .white;label.backgroundColor = .black;view.addSubview(label)
            try await Task.sleep(nanoseconds:300_000_000)
            probe.start=CACurrentMediaTime();probe.active=true
            let speed = max(0.05, playback.duration/6)
            if mode != "camera-only" {
                for key in vm.onTableKeys {
                    guard let node=vm.scene.allBallNodes[key] else { continue }
                    let name=PositionPlayShotSolver.predName(boardKey:key,shot:solved.shot)
                    if let action=playback.action(for:node,ballName:name,speed:speed,removeOnPocket:false) { researchStartAction(node, action) }
                }
            }
            // Exact same 240 event positions at 60 Hz; delivery timestamps retained.
            if mode != "ball-only" {
                try await Task.sleep(nanoseconds:500_000_000)
                pan.point=startPoint;pan.phase = .began;c.handlePan(pan)
                for i in 1...240 {
                    let deadline=probe.start+0.5+Double(i)/60
                    let remaining=deadline-CACurrentMediaTime()
                    if remaining>0 { try await Task.sleep(nanoseconds:UInt64(remaining*1e9)) }
                    let x=160*sin(Double(i)/240*2*Double.pi)
                    probe.input(i,scheduled:0.5+Double(i)/60,x:x)
                    pan.point=CGPoint(x:startPoint.x+x,y:startPoint.y);pan.phase = .changed;c.handlePan(pan)
                }
                pan.phase = .ended;c.handlePan(pan)
            }
            let remaining=probe.start+6.4-CACurrentMediaTime()
            if remaining>0 { try await Task.sleep(nanoseconds:UInt64(remaining*1e9)) }
            probe.lock.lock();probe.active=false;let frames=probe.samples;let inputs=probe.inputs;probe.lock.unlock()
            XCTAssertGreaterThan(frames.count,60)
            if mode != "ball-only" { XCTAssertEqual(inputs.count,240) }
            let changed=frames.filter { row in
                let a=row["camera"] as! [Float]
                return abs(a[12]-initialCamera.columns.3.x)+abs(a[14]-initialCamera.columns.3.z)>0.001
            }.count
            if mode != "ball-only" { XCTAssertGreaterThan(changed,30,"Gesture must actually move camera") }
            results.append(["run":run,"mode":mode,"frames":frames,"inputs":inputs,"duration":playback.duration,"speed":speed,"startPoint":[startPoint.x,startPoint.y],"cameraChangedFrames":changed])
            let pic=XCTAttachment(image:view.snapshot());pic.name="sync-\(run)-\(mode)";pic.lifetime = .keepAlways;add(pic)
            label.removeFromSuperview()
            rig.endP01RollingShot()
        }
        let data=try JSONSerialization.data(withJSONObject:results,options:[.sortedKeys])
        let attachment=XCTAttachment(data:data,uniformTypeIdentifier:"public.json")
        attachment.name="motion-sync-frames.json";attachment.lifetime = .keepAlways;add(attachment)
    }
}

@MainActor private func researchStartAction(_ node: SCNNode, _ action: SCNAction) {
    node.runAction(action, forKey: "sync-research", completionHandler: nil)
}
